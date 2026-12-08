local Resources = require("src.core.resources")
local Localization = require("src.core.localization")
local Wobble = require("src.effects.wobble")

local NavigationBar = {}
NavigationBar.__index = NavigationBar

local TEXTURE_PATH = "assets/textures/background/bartex.png"
local TEXTURE_SCALE = 0.0325
local LINE_THICKNESS = 25
local EDGE_MSAA = 4 -- multisample anti-aliasing for smooth textured edges
local TEXSPEED = -0.1 -- texture flow speed in UV units per second (higher = faster)

-- Scrolls the texture along the stroke (U axis) for a fake flow effect.
local FLOW_SHADER = [[
extern number texOffset;
vec4 effect(vec4 color, Image tex, vec2 tc, vec2 sc) {
	vec2 uv = vec2(fract(tc.x + texOffset), tc.y);
	return Texel(tex, uv) * color;
}
]]

local function addVertex(vertices, x, y, u, v)
	vertices[#vertices + 1] = { x, y, u, v, 1, 1, 1, 1 }
end

local function addQuad(vertices, a, b, c, d)
	addVertex(vertices, a.x, a.y, a.u, a.v)
	addVertex(vertices, b.x, b.y, b.u, b.v)
	addVertex(vertices, c.x, c.y, c.u, c.v)
	addVertex(vertices, a.x, a.y, a.u, a.v)
	addVertex(vertices, c.x, c.y, c.u, c.v)
	addVertex(vertices, d.x, d.y, d.u, d.v)
end

local function buildMesh(points, thickness, texture, s)
	local vertices = {}
	local half = thickness / 2
	local count = #points / 2
	if count < 2 then
		return nil
	end

	local left = {}
	local right = {}
	local tangents = {}
	local normals = {}
	local lengths = { 0 }

	-- Length along the centerline. U follows this, so the texture/log grain
	-- travels in the direction of the stroke rather than screen X/Y.
	for i = 2, count do
		local dx = points[i * 2 - 1] - points[i * 2 - 3]
		local dy = points[i * 2] - points[i * 2 - 2]
		lengths[i] = lengths[i - 1] + math.sqrt(dx * dx + dy * dy)
	end

	for i = 1, count do
		local x = points[i * 2 - 1]
		local y = points[i * 2]
		local nx, ny, tx, ty

		if i == 1 then
			local dx = points[3] - points[1]
			local dy = points[4] - points[2]
			local len = math.sqrt(dx * dx + dy * dy)
			tx, ty = dx / len, dy / len
			nx, ny = -ty, tx
		elseif i == count then
			local dx = points[i * 2 - 1] - points[i * 2 - 3]
			local dy = points[i * 2] - points[i * 2 - 2]
			local len = math.sqrt(dx * dx + dy * dy)
			tx, ty = dx / len, dy / len
			nx, ny = -ty, tx
		else
			local dx1 = x - points[i * 2 - 3]
			local dy1 = y - points[i * 2 - 2]
			local len1 = math.sqrt(dx1 * dx1 + dy1 * dy1)
			local tx1, ty1 = dx1 / len1, dy1 / len1
			local nx1, ny1 = -ty1, tx1

			local dx2 = points[i * 2 + 1] - x
			local dy2 = points[i * 2 + 2] - y
			local len2 = math.sqrt(dx2 * dx2 + dy2 * dy2)
			local tx2, ty2 = dx2 / len2, dy2 / len2
			local nx2, ny2 = -ty2, tx2

			nx, ny = nx1 + nx2, ny1 + ny2
			local nlen = math.sqrt(nx * nx + ny * ny)
			if nlen < 0.0001 then
				nx, ny = nx1, ny1
				nlen = 1
			end
			nx, ny = nx / nlen, ny / nlen

			local miter = 1 / math.max(0.35, (nx * nx1 + ny * ny1))
			miter = math.max(-2.2, math.min(2.2, miter))
			nx, ny = nx * miter, ny * miter

			tx, ty = tx1 + tx2, ty1 + ty2
			local tlen = math.sqrt(tx * tx + ty * ty)
			if tlen < 0.0001 then
				tx, ty = tx1, ty1
			else
				tx, ty = tx / tlen, ty / tlen
			end
		end

		local u = lengths[i] * s
		left[i] = { x = x + nx * half, y = y + ny * half, u = u, v = 0 }
		right[i] = { x = x - nx * half, y = y - ny * half, u = u, v = thickness * s }

		tangents[i] = { tx, ty }
		normals[i] = { nx, ny }
	end

	-- Build cross-sections as one continuous strip: start-cap tip, body,
	-- end-cap tip. The caps use a semicircular half-width that shrinks to zero
	-- at the tip, so they are part of the strip instead of overlapping discs.
	-- Semi-transparent texture is then never blended twice at the joints.
	local capSteps = 12
	local slices = {}
	local vBottom = thickness * s

	-- start cap (tip -> body)
	local sx, sy = points[1], points[2]
	local stx, sty = tangents[1][1], tangents[1][2]
	local snx, sny = normals[1][1], normals[1][2]

	for j = capSteps, 1, -1 do
		local t = j / capSteps
		local a = -half * t
		local w = half * math.sqrt(math.max(0, 1 - t * t))
		local px = sx + stx * a
		local py = sy + sty * a
		local u = lengths[1] * s + a * s

		slices[#slices + 1] = {
			left = { x = px + snx * w, y = py + sny * w, u = u, v = 0 },
			right = { x = px - snx * w, y = py - sny * w, u = u, v = vBottom },
		}
	end

	-- body
	for i = 1, count do
		slices[#slices + 1] = { left = left[i], right = right[i] }
	end

	-- end cap (body -> tip)
	local ex, ey = points[count * 2 - 1], points[count * 2]
	local etx, ety = tangents[count][1], tangents[count][2]
	local enx, eny = normals[count][1], normals[count][2]

	for j = 1, capSteps do
		local t = j / capSteps
		local a = half * t
		local w = half * math.sqrt(math.max(0, 1 - t * t))
		local px = ex + etx * a
		local py = ey + ety * a
		local u = lengths[count] * s + a * s

		slices[#slices + 1] = {
			left = { x = px + enx * w, y = py + eny * w, u = u, v = 0 },
			right = { x = px - enx * w, y = py - eny * w, u = u, v = vBottom },
		}
	end

	for i = 1, #slices - 1 do
		addQuad(vertices, slices[i].left, slices[i + 1].left, slices[i + 1].right, slices[i].right)
	end

	local mesh = love.graphics.newMesh(vertices, "triangles", "static")
	mesh:setTexture(texture)
	return mesh
end

local function buildPoints(w, h)
	local ax, ay = (w / 2) - 555, h
	local bx, by = (w / 2), h - 280
	local cx, cy = (w / 2) + 555, h

	local function bezierSegment(x1, y1, x2, y2, cpx, cpy, steps, includeLast)
		local out = {}
		local last = includeLast and steps or (steps - 1)
		local curve = love.math.newBezierCurve(x1, y1, cpx, cpy, x2, y2)

		for i = 0, last do
			local t = i / steps
			local x, y = curve:evaluate(t)
			local dx, dy = x2 - x1, y2 - y1
			local len = math.sqrt(dx * dx + dy * dy)
			local nx, ny = -dy / len, dx / len
			local imperfection = math.sin((t * 6.5 + 1.7) * 2.1) * 3.2
			out[#out + 1] = x + nx * imperfection
			out[#out + 1] = y + ny * imperfection
		end

		return out
	end

	local points = {}
	local left = bezierSegment(ax, ay, bx, by, (ax + bx) / 2 + 18, (ay + by) / 2 + 8, 24, false)
	local right = bezierSegment(bx, by, cx, cy, (bx + cx) / 2 - 18, (by + cy) / 2 + 8, 24, true)

	for i = 1, #left do
		points[#points + 1] = left[i]
	end
	for i = 1, #right do
		points[#points + 1] = right[i]
	end

	return points
end

local function isSelected(item)
	return item.selected == true or item.focused == true
end

local function normalizeColour(c)
	-- Accept both {0..1} and {0..255} colour values.
	local r, g, b = (c and c[1]) or 1, (c and c[2]) or 1, (c and c[3]) or 1
	if r > 1 then
		r = r / 255
	end
	if g > 1 then
		g = g / 255
	end
	if b > 1 then
		b = b / 255
	end
	return r, g, b
end

local function makeFrameButton(options)
	local item = {
		label = options.label or "",
		labelSection = options.labelSection,
		labelKey = options.labelKey,
		iconKey = options.iconKey,
		action = options.action,

		x = 0,
		y = 0,
		width = 128, -- 32 * 4
		height = 128, -- 32 * 4

		-- state (used by UINavigation.rows)
		selected = false,
		focused = false,
		hover = 0,

		-- per-button visual indicators
		colour = options.colour or { 1, 1, 1 }, -- {r,g,b} tint (frame + strokes + label)
		colouralpha = options.colouralpha or 1, -- base alpha
		rotate = options.rotate or 0, -- radians, rotates button/frame

		-- Explicit regulation variables for each (wobble.lua module).
		-- wobrate is animated wobble amount (on when selected). distortion is
		-- the permanent base distortion amount (always on, from the beginning).
		wobrate = 1.8, -- wobble amount/amplitude (animated)
		wobspeed = 2.5, -- wobble animation speed
		wobseed = options.wobseed or 1.0, -- wobble seed/offset
		wobphase = 0, -- wobble phase (advance with dt * wobspeed)

		-- configured active amplitude (used when selected)
		activeWobrate = options.wobrate or 1.8,

		-- permanent distortion rate (always on, makes each frame different)
		distortion = options.distortion or 10,

		-- extra sprite in center (add when ready):
		-- sprite = Resources.image("assets/images/icons/" .. (options.iconKey or "") .. ".png"),
	}

	function item:contains(px, py)
		return px >= self.x and px <= self.x + self.width and py >= self.y and py <= self.y + self.height
	end

	function item:update(dt, mouseX, mouseY, mouseActive)
		-- UINavigation.rows sets selected/focused before calling update.
		-- Two states: selected -> wobble animation on, not selected -> wobble off.
		-- Distortion is always on (see distortion field).
		if isSelected(self) then
			self.wobrate = self.activeWobrate
			self.wobphase = self.wobphase + dt * self.wobspeed
		else
			self.wobrate = 0
			-- wobphase stays as-is (no animation when not selected)
		end

		local target = 0
		local mouseHover = mouseActive ~= false and self:contains(mouseX, mouseY)
		if mouseHover then
			target = 1
		elseif isSelected(self) then
			target = 0.45
		end
		self.hover = self.hover + (target - self.hover) * math.min((dt or 0) * 10, 1)
	end

	function item:click(px, py)
		if self:contains(px, py) and self.action then
			self.action()
			return true
		end
		return false
	end

	return item
end

local function makeTextButton(options)
	local item = {
		label = options.label or "",
		labelSection = options.labelSection,
		labelKey = options.labelKey,
		action = options.action,

		x = 0,
		y = 0,
		width = options.width or 325,
		height = options.height or 56,

		-- state (used by UINavigation.rows)
		selected = false,
		focused = false,
		hover = 0,

		-- per-button visual indicators
		colour = options.colour or { 1, 1, 1 },
		colouralpha = options.colouralpha or 1,
		rotate = options.rotate or 0, -- radians

		-- Explicit regulation variables for each (wobble.lua module).
		-- When selected: wobble animation is on. When not selected: wobrate = 0.
		wobrate = 1.2,
		wobspeed = 2.0,
		wobseed = options.wobseed or 1.0,
		wobphase = 0,
		activeWobrate = options.wobrate or 1.2,
	}

	function item:contains(px, py)
		return px >= self.x and px <= self.x + self.width and py >= self.y and py <= self.y + self.height
	end

	function item:update(dt, mouseX, mouseY, mouseActive)
		if isSelected(self) then
			self.wobrate = self.activeWobrate
			self.wobphase = self.wobphase + dt * self.wobspeed
		else
			self.wobrate = 0
		end

		local target = 0
		local mouseHover = mouseActive ~= false and self:contains(mouseX, mouseY)
		if mouseHover then
			target = 1
		elseif isSelected(self) then
			target = 0.45
		end
		self.hover = self.hover + (target - self.hover) * math.min((dt or 0) * 10, 1)
	end

	function item:click(px, py)
		if self:contains(px, py) and self.action then
			self.action()
			return true
		end
		return false
	end

	return item
end

local function layoutFramesAlongLine(frames, x1, y1, x2, y2, offsetX, offsetY)
	local count = #frames
	if count == 0 then
		return
	end

	-- More spacing: spread frames across a wider portion of the carcass line.
	-- offsetX/offsetY default to 0 so frames sit directly on the carcass.
	for i, frame in ipairs(frames) do
		local t = 0.16 + (i - 1) * (0.68 / math.max(1, count - 1))
		local cx = x1 + (x2 - x1) * t + (offsetX or 0)
		local cy = y1 + (y2 - y1) * t + (offsetY or 0)

		frame.x = cx - frame.width / 2
		frame.y = cy - frame.height / 2
	end
end

local function wobbleOffset(item, t)
	-- Per-button wobble (uses explicit variables from wobble.lua pattern).
	-- Returns 0 when not selected because wobrate is set to 0.
	local rate = item.wobrate or 0
	if rate == 0 then
		return 0
	end

	local seed = item.wobseed or 0
	local phase = item.wobphase or 0
	return math.sin((t * 11.0 + seed) * 3.7 + phase) * rate
end

-- Simple distorted frame: normal outer rectangle, inner wall randomly pushed
-- in/out (keeps corners stable). Distortion is always on; wobble adds when selected.
local function frameLoop(x, y, size, inset, item)
	local points = {}
	local segments = 10
	local ix, iy, iw = x + inset, y + inset, size - inset * 2

	local corners = {
		{ ix, iy },
		{ ix + iw, iy },
		{ ix + iw, iy + iw },
		{ ix, iy + iw },
	}

	for i = 1, 4 do
		local a = corners[i]
		local b = corners[(i % 4) + 1]
		local dx, dy = b[1] - a[1], b[2] - a[2]
		local len = math.sqrt(dx * dx + dy * dy)
		if len < 0.001 then
			len = 1
		end

		-- inward normal
		local nx, ny = -dy / len, dx / len
		local cx, cy = x + size / 2, y + size / 2
		local mx, my = (a[1] + b[1]) / 2, (a[2] + b[2]) / 2
		if (cx - mx) * nx + (cy - my) * ny < 0 then
			nx, ny = -nx, -ny
		end

		local from = (i == 1) and 0 or 1
		for j = from, segments do
			local t = j / segments
			local px = a[1] + dx * t
			local py = a[2] + dy * t

			if item then
				local edge = math.sin(t * math.pi) -- 0 at corners, 1 mid-edge
				local seed = item.wobseed or 1
				local d = item.distortion or 0
				local wave = math.sin(t * math.pi * 2 + seed * 1.7 + i * 2.3) * 0.6
					+ math.sin(t * math.pi * 3 + seed * 3.1 + i * 1.4) * 0.4
				local wob = wobbleOffset(item, t * 6 + i * 1.9) * 0.5
				local push = (wave * d + wob) * edge
				px = px + nx * push
				py = py + ny * push
			end

			points[#points + 1] = px
			points[#points + 1] = py
		end
	end

	return points
end

local function drawBand(outer, inner, r, g, b, a)
	local count = #outer / 2
	local verts = {}
	for i = 1, count do
		local ni = (i % count) + 1
		local ox1, oy1 = outer[i * 2 - 1], outer[i * 2]
		local ox2, oy2 = outer[ni * 2 - 1], outer[ni * 2]
		local ix1, iy1 = inner[i * 2 - 1], inner[i * 2]
		local ix2, iy2 = inner[ni * 2 - 1], inner[ni * 2]

		verts[#verts + 1] = { ox1, oy1, 0, 0, r, g, b, a }
		verts[#verts + 1] = { ox2, oy2, 0, 0, r, g, b, a }
		verts[#verts + 1] = { ix2, iy2, 0, 0, r, g, b, a }
		verts[#verts + 1] = { ox1, oy1, 0, 0, r, g, b, a }
		verts[#verts + 1] = { ix2, iy2, 0, 0, r, g, b, a }
		verts[#verts + 1] = { ix1, iy1, 0, 0, r, g, b, a }
	end

	love.graphics.setColor(1, 1, 1, 1)
	love.graphics.draw(love.graphics.newMesh(verts, "triangles", "static"))
end

local function scaleLoop(loop, cx, cy, s)
	local out = {}
	for i = 1, #loop, 2 do
		out[i] = cx + (loop[i] - cx) * s
		out[i + 1] = cy + (loop[i + 1] - cy) * s
	end
	return out
end

local function rotateLoop(loop, cx, cy, angle)
	if not angle or angle == 0 then
		return loop
	end
	local out = {}
	local c, s = math.cos(angle), math.sin(angle)
	for i = 1, #loop, 2 do
		local dx = loop[i] - cx
		local dy = loop[i + 1] - cy
		out[i] = cx + dx * c - dy * s
		out[i + 1] = cy + dx * s + dy * c
	end
	return out
end

local function drawFrameButton(frame)
	local x = frame.x
	local y = frame.y
	local size = frame.width
	local thickness = 18

	local selected = isSelected(frame)
	local cr, cg, cb = normalizeColour(frame.colour)
	local alpha = (frame.colouralpha or 1) * (selected and 1 or 0.55)

	-- Distorted frame ring: both edges follow the same wave => shaped frame.
	local outer = frameLoop(x, y, size, 0, frame)
	local inner = frameLoop(x, y, size, thickness, frame)

	-- Rotation (per-button)
	local cx, cy = x + size / 2, y + size / 2
	local rot = frame.rotate or 0
	outer = rotateLoop(outer, cx, cy, rot)
	inner = rotateLoop(inner, cx, cy, rot)

	-- Smooth glow (vector-scaled, not pixel blocks), 50% transparent.
	local glowAlpha = alpha * 0.50
	local glowSteps = {
		{ scale = 1.22, a = glowAlpha * 0.18 },
		{ scale = 1.14, a = glowAlpha * 0.28 },
		{ scale = 1.08, a = glowAlpha * 0.40 },
	}
	for _, g in ipairs(glowSteps) do
		drawBand(scaleLoop(outer, cx, cy, g.scale), scaleLoop(inner, cx, cy, g.scale), cr, cg, cb, g.a)
	end

	drawBand(outer, inner, cr, cg, cb, alpha)

	-- extra sprite in center (add when ready):
	-- local sprite = frame.sprite
	-- if sprite then
	-- 	local innerSize = size - 44
	-- 	local s = math.min(innerSize / sprite:getWidth(), innerSize / sprite:getHeight())
	-- 	local sw, sh = sprite:getWidth() * s, sprite:getHeight() * s
	-- 	love.graphics.setColor(cr, cg, cb, alpha)
	-- 	love.graphics.draw(sprite, cx - sw / 2, cy - sh / 2, rot, s, s)
	-- end
end

local function drawFrameLabel(frame, labelFont)
	if not isSelected(frame) or not frame.label or frame.label == "" then
		return
	end
	local cr, cg, cb = normalizeColour(frame.colour)
	love.graphics.setFont(labelFont)
	love.graphics.setColor(cr, cg, cb, frame.colouralpha or 1)
	love.graphics.printf(frame.label, frame.x - 40, frame.y - labelFont:getHeight() - 10, frame.width + 80, "center")
end

local function drawTextButton(item, font)
	local selected = isSelected(item)
	local cr, cg, cb = normalizeColour(item.colour)
	local alpha = (item.colouralpha or 1) * (selected and 1 or 0.45)

	local jx = wobbleOffset(item, 1.7)
	local jy = wobbleOffset(item, 2.9)
	local rot = item.rotate or 0
	local cx = item.x + item.width / 2 + jx
	local cy = item.y + item.height / 2 + jy

	love.graphics.push()
	love.graphics.translate(cx, cy)
	love.graphics.rotate(rot)
	love.graphics.setFont(font)
	love.graphics.setColor(cr, cg, cb, alpha)
	love.graphics.printf(item.label, -item.width / 2, -font:getHeight() / 2, item.width, "center")
	love.graphics.pop()
end

function NavigationBar.new(settings, callbacks)
	local self = setmetatable({}, NavigationBar)

	self.settings = settings
	self.callbacks = callbacks or {}

	-- section2 buttons
	-- bottom row structure/order (from navigation_bar_strangebackup.lua):
	-- left: Profile / Equipment / Shop, right: Options / Credits / Exit
	self.left = {
		makeFrameButton({
			iconKey = "profile",
			labelSection = "lobby",
			labelKey = "profile",
			action = self.callbacks.profile,
			colour = { 190, 190, 220 }, -- CHANGE COLOUR HERE (r,g,b or 0..255)
			colouralpha = 0.8, -- CHANGE ALPHA HERE
			wobseed = 3.1,
			wobrate = 8.8,
			distortion = 4, -- CHANGE DISTORTION RATE HERE
			rotate = 20,
		}),
		makeFrameButton({
			iconKey = "equipment",
			labelSection = "lobby",
			labelKey = "equipment",
			action = self.callbacks.equipment,
			colour = { 210, 210, 210 },
			colouralpha = 1,
			wobseed = 2.2,
			wobrate = 1.8,
			distortion = 7,
		}),
		makeFrameButton({
			iconKey = "shop",
			labelSection = "lobby",
			labelKey = "shop",
			action = self.callbacks.shop,
			colour = { 200, 200, 200 },
			colouralpha = 1,
			wobseed = 3.3,
			wobrate = 1.8,
			distortion = 9,
		}),
	}

	self.right = {
		makeFrameButton({
			iconKey = "options",
			labelSection = "lobby",
			labelKey = "options",
			action = self.callbacks.options,
			colour = { 210, 210, 210 },
			colouralpha = 1,
			wobseed = 4.4,
			wobrate = 1.8,
			distortion = 8,
		}),
		makeFrameButton({
			iconKey = "credits",
			labelSection = "lobby",
			labelKey = "credits",
			action = self.callbacks.credits,
			colour = { 200, 200, 200 },
			colouralpha = 1,
			wobseed = 5.5,
			wobrate = 1.8,
			distortion = 10,
		}),
		makeFrameButton({
			iconKey = "exit",
			labelSection = "lobby",
			labelKey = "exit",
			action = self.callbacks.exit,
			colour = { 0, 100, 0 }, -- example: green frame, stroke becomes *1.5
			colouralpha = 1,
			wobseed = 6.6,
			wobrate = 1.8,
			distortion = 8,
		}),
	}

	-- play buttons: MAP/MODE above, GO (PLAY) in center, MULTIPLAY below.
	-- No frame, just big text for now. (1.6x smaller than before)
	self.playSection = {
		makeTextButton({
			label = "MAP / MODE",
			labelSection = "lobby",
			labelKey = "playSetup",
			action = self.callbacks.playSetup,
			colour = { 1, 1, 1 },
			colouralpha = 1,
			wobseed = 7.1,
			wobrate = 1.0,
			width = 325,
			height = 56,
		}),
		makeTextButton({
			label = "GO",
			action = self.callbacks.play,
			colour = { 1, 1, 1 },
			colouralpha = 1,
			wobseed = 8.2,
			wobrate = 1.4,
			width = 275,
			height = 90,
		}),
		makeTextButton({
			label = "MULTIPLAY",
			labelSection = "lobby",
			labelKey = "multiplayer",
			action = self.callbacks.multiplayer,
			colour = { 1, 1, 1 },
			colouralpha = 1,
			wobseed = 9.3,
			wobrate = 1.0,
			width = 325,
			height = 56,
		}),
	}

	self.bottom = {}
	for _, button in ipairs(self.left) do
		self.bottom[#self.bottom + 1] = button
	end
	for _, button in ipairs(self.right) do
		self.bottom[#self.bottom + 1] = button
	end

	-- UINavigation.rows expects two independent focus rows:
	-- row 1 = play section, row 2 = bottom bar
	self.focusRows = { self.playSection, self.bottom }

	self.playTop = 0
	self.width = 0
	self.height = 0
	self.points = nil
	self.mesh = nil
	self.carcassCanvas = nil
	self.flowShader = nil
	self.texture = nil
	self.texOffset = 0
	self.fontBig = nil
	self.fontSmall = nil
	self.fontLabel = nil

	self:updateLabels()

	return self
end

function NavigationBar:updateLabels()
	local function applyLabel(item)
		if item.labelKey and item.labelSection then
			item.label = Localization.get(item.labelSection, item.labelKey)
		end
	end

	for _, item in ipairs(self.left) do
		applyLabel(item)
	end
	for _, item in ipairs(self.right) do
		applyLabel(item)
	end
	for _, item in ipairs(self.playSection) do
		applyLabel(item)
	end
end

function NavigationBar:update(dt)
	if not dt or dt <= 0 then
		return
	end

	-- keep global wobble module phase available (explicit module assignment)
	Wobble.update(dt)

	self.texOffset = (self.texOffset + dt * TEXSPEED) % 1
end

function NavigationBar:layout(width, height)
	self.width = width
	self.height = height
	local scale = math.min(width / 1920, height / 1080)
	-- PLAY section (1.6x smaller than previous). Use DejaVuSans so UA/PL glyphs render.
	self.fontBig = Resources.font(math.max(24, math.floor(70 * scale)))
	self.fontSmall = Resources.font(math.max(14, math.floor(35 * scale)))
	self.fontLabel = Resources.font(math.max(12, math.floor(18 * scale)))

	self.texture = Resources.image(TEXTURE_PATH)
	self.texture:setWrap("repeat", "repeat")

	self.points = buildPoints(width, height)
	self.mesh = buildMesh(self.points, LINE_THICKNESS, self.texture, TEXTURE_SCALE)

	-- Keep an MSAA canvas for smooth textured edges. It is refreshed in draw()
	-- because the texture scrolls.
	self.carcassCanvas = nil
	if self.mesh then
		local ok, canvas = pcall(love.graphics.newCanvas, width, height, { msaa = EDGE_MSAA })
		if not ok then
			canvas = love.graphics.newCanvas(width, height)
		end

		self.carcassCanvas = canvas
	end

	if not self.flowShader then
		local ok, shader = pcall(love.graphics.newShader, FLOW_SHADER)
		if ok then
			self.flowShader = shader
		end
	end

	-- section2 buttons
	local ax, ay = (width / 2) - 555, height
	local bx, by = (width / 2), height - 280
	local cx, cy = (width / 2) + 555, height

	-- Left section lays DIRECTLY on the left carcass bar (raised y-15).
	layoutFramesAlongLine(self.left, ax, ay, bx, by, 0, -15)

	-- Right section lays DIRECTLY on the right carcass bar (raised y-15).
	layoutFramesAlongLine(self.right, bx, by, cx, cy, 0, -15)

	-- Play buttons: GO in center (x = width/2), lowered slightly.
	-- Decreased spacing so PLAY section is tighter; keep MAP/MODE clear of frames.
	local go = self.playSection[2]
	local mapMode = self.playSection[1]
	local multiplayer = self.playSection[3]
	local playX = width / 2
	local bottomMargin = 8

	multiplayer.x = playX - multiplayer.width / 2
	multiplayer.y = height - multiplayer.height - bottomMargin

	go.x = playX - go.width / 2
	go.y = multiplayer.y - go.height - 2

	mapMode.x = playX - mapMode.width / 2
	mapMode.y = go.y - mapMode.height - 2

	self.playTop = mapMode.y
end

function NavigationBar:draw()
	local points = self.points
	if not points then
		return
	end

	-- section1 carcass
	-- invisible guideline (shape reference):
	-- love.graphics.setLineWidth(2)
	-- love.graphics.line(points)

	-- Animate texture offset ("flow"/fake movement) and refresh the smooth canvas.
	-- Frames are drawn into the same MSAA canvas for smooth edges (like the bar).
	if self.carcassCanvas and self.mesh then
		love.graphics.push("all")
		love.graphics.setCanvas(self.carcassCanvas)
		love.graphics.clear(0, 0, 0, 0)
		love.graphics.setBlendMode("alpha")
		love.graphics.setColor(1, 1, 1, 1)

		if self.flowShader then
			local offset = self.texOffset or 0
			self.flowShader:send("texOffset", offset)
			love.graphics.setShader(self.flowShader)
		end

		love.graphics.draw(self.mesh)
		love.graphics.setShader()

		-- section2 frame shapes + glow (smoothed by MSAA canvas)
		for _, frame in ipairs(self.left) do
			drawFrameButton(frame)
		end
		for _, frame in ipairs(self.right) do
			drawFrameButton(frame)
		end

		love.graphics.setCanvas()
		love.graphics.pop()
	end

	local carcass = self.carcassCanvas or self.mesh
	if carcass then
		love.graphics.setColor(1, 1, 1, 1)
		love.graphics.draw(carcass)
	end

	-- Fallback (no canvas): draw frames directly.
	if not self.carcassCanvas then
		for _, frame in ipairs(self.left) do
			drawFrameButton(frame)
		end
		for _, frame in ipairs(self.right) do
			drawFrameButton(frame)
		end
	end

	-- labels on top
	local labelFont = self.fontLabel or Resources.font(16)
	for _, frame in ipairs(self.left) do
		drawFrameLabel(frame, labelFont)
	end
	for _, frame in ipairs(self.right) do
		drawFrameLabel(frame, labelFont)
	end

	local fontBig = self.fontBig or Resources.font(70)
	local fontSmall = self.fontSmall or Resources.font(35)
	drawTextButton(self.playSection[1], fontSmall) -- MAP / MODE
	drawTextButton(self.playSection[2], fontBig) -- GO
	drawTextButton(self.playSection[3], fontSmall) -- MULTIPLAY

	love.graphics.setLineWidth(1)
	love.graphics.setColor(1, 1, 1, 1)
end

return NavigationBar

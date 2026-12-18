-- game/src/core/camera.lua
-- 2D camera: follow a point, clamp to room bounds, smooth progressive zoom.
-- World draws inside apply()/clear(); HUD draws after clear().
local Camera = {}
Camera.__index = Camera

local function clamp(value, minValue, maxValue)
	if maxValue < minValue then
		return minValue
	end

	if value < minValue then
		return minValue
	end

	if value > maxValue then
		return maxValue
	end

	return value
end

local function approach(current, target, maxDelta)
	if current < target then
		return math.min(current + maxDelta, target)
	elseif current > target then
		return math.max(current - maxDelta, target)
	end

	return target
end

function Camera.new(options)
	options = options or {}

	local self = setmetatable({}, Camera)
	self.x = options.x or 0
	self.y = options.y or 0

	self.scale = options.scale or 1
	self.targetScale = self.scale
	self.minScale = options.minScale or 0.5
	self.maxScale = options.maxScale or 2

	self.zoomSpeed = options.zoomSpeed or 0.4
	self.zoomRamp = options.zoomRamp or 1
	self.maxZoomStrength = options.maxZoomStrength or 2
	self.zoomDecay = options.zoomDecay or 5
	self.zoomSmoothing = options.zoomSmoothing or 12

	self.zoomStrength = 0
	self.zoomDirection = 0
	return self
end

function Camera:setScale(scale)
	self.scale = clamp(scale, self.minScale, self.maxScale)
	self.targetScale = self.scale
	self.zoomStrength = 0
	self.zoomDirection = 0
end

-- direction: +1 zoom in, -1 zoom out, 0 no key held.
-- Holding builds zoomStrength, so the longer the key is held, the faster zoom moves.
function Camera:updateZoom(dt, direction)
	dt = clamp(dt or 0, 0, 0.1)
	direction = direction or 0

	if direction == 0 then
		self.zoomStrength = approach(self.zoomStrength, 0, self.zoomDecay * dt)
		self.zoomDirection = 0
	else
		if self.zoomDirection ~= direction then
			self.zoomStrength = 0
		end

		self.zoomDirection = direction
		self.zoomStrength = math.min(
			self.maxZoomStrength,
			self.zoomStrength + self.zoomRamp * dt
		)

		local speed = self.zoomSpeed * (1 + self.zoomStrength)
		self.targetScale = clamp(
			self.targetScale + direction * speed * dt,
			self.minScale,
			self.maxScale
		)
	end

	local smoothing = 1 - math.exp(-self.zoomSmoothing * dt)
	self.scale = self.scale + (self.targetScale - self.scale) * smoothing

	if math.abs(self.targetScale - self.scale) < 0.0005 then
		self.scale = self.targetScale
	end
end

function Camera:follow(targetX, targetY, viewWidth, viewHeight, roomWidth, roomHeight)
	-- Center camera on target.
	self.x = targetX - (viewWidth / self.scale) / 2
	self.y = targetY - (viewHeight / self.scale) / 2

	local scaledViewWidth = viewWidth / self.scale
	local scaledViewHeight = viewHeight / self.scale

	-- Clamp so camera never shows outside the room.
	-- If room is smaller than the view, pin it to top-left.
	if roomWidth then
		self.x = clamp(self.x, 0, roomWidth - scaledViewWidth)
	end

	if roomHeight then
		self.y = clamp(self.y, 0, roomHeight - scaledViewHeight)
	end
end

function Camera:apply()
	love.graphics.push()
	love.graphics.scale(self.scale, self.scale)
	love.graphics.translate(-self.x, -self.y)
end

function Camera:clear()
	love.graphics.pop()
end

return Camera

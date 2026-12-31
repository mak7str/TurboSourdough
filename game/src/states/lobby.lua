local config = require("general")
local Credits = require("src.states.credits")
local Options = require("src.states.options")
local PlayOption = require("src.states.playoption")

local NavigationBar = require("src.ui.lobby.navigation_bar")
local ConfirmDialog = require("src.ui.lobby.confirm_dialog")

local Localization = require("src.core.localization")
local Settings = require("src.core.settings")
local Resources = require("src.core.resources")
local UIScale = require("src.core.ui_scale")
local UINavigation = require("src.core.ui_navigation")

local ControlBindings = require("src.gameplay.control_bindings")
local GameplaySession = require("src.gameplay.session")
local ZombieDebug = require("src.gameplay.zombie.debug")
local Camera = require("src.core.camera")
local ShapeGeometry = require("src.core.shape_geometry")

local FOCUS_GAMEPLAY = 1
local FOCUS_MENU = 2

local function heldZoomDirection()
	local direction = 0

	if love.keyboard.isDown("+", "=", "kp+") then
		direction = direction + 1
	end

	if love.keyboard.isDown("-", "_", "kp-") then
		direction = direction - 1
	end

	return direction
end

local function navigationHovered(navigationBar, x, y)
	for _, row in ipairs(navigationBar.focusRows) do
		for _, item in ipairs(row) do
			if item and item.contains and item:contains(x, y) then
				return true
			end
		end
	end

	return false
end

local function drawEntity(world, id, pos, size)
	local shapeData = world:has(id, "shape") and world:get(id, "shape") or {}
	local shapeType = shapeData.type or "rectangle"
	local direction = shapeData.direction or "right"
	local vertices = shapeData.vertices
	local hw = size.width / 2
	local hh = size.height / 2
	local cx = pos.x + hw
	local cy = pos.y + hh

	local color = shapeData.color
	if color then
		love.graphics.setColor(color[1] or 1, color[2] or 1, color[3] or 1, color[4] or 1)
	elseif world:has(id, "static") then
		love.graphics.setColor(0.35, 0.78, 0.42, 1)
	else
		love.graphics.setColor(0.95, 0.52, 0.14, 1)
	end

	if shapeType == "aabb" or shapeType == "rectangle" then
		love.graphics.rectangle("fill", pos.x, pos.y, size.width, size.height)
		return
	end

	if shapeType == "oval" then
		love.graphics.ellipse("fill", cx, cy, hw, hh)
		return
	end

	if shapeType == "circle" then
		local radius = shapeData.radius or hw
		local circleVertices = ShapeGeometry.vertices(radius * 2, radius * 2, shapeData.segments)

		love.graphics.push()
		love.graphics.translate(cx, cy)
		love.graphics.polygon("fill", unpack(circleVertices))
		love.graphics.pop()
		return
	end

	if shapeType == "slope" then
		love.graphics.push()
		love.graphics.translate(cx, cy)

		if direction == "left" then
			love.graphics.polygon("fill", -hw, -hh, -hw, hh, hw, hh)
		else
			love.graphics.polygon("fill", -hw, hh, hw, hh, hw, -hh)
		end

		love.graphics.pop()
		return
	end

	if shapeType == "polygon" then
		assert(vertices, "polygon shape needs vertices")
		love.graphics.push()
		love.graphics.translate(cx, cy)
		love.graphics.polygon("fill", unpack(vertices))
		love.graphics.pop()
		return
	end

	if shapeType == "edge" then
		assert(vertices, "edge shape needs vertices")
		love.graphics.setLineWidth(6)
		love.graphics.line(cx + vertices[1], cy + vertices[2], cx + vertices[3], cy + vertices[4])
		love.graphics.setLineWidth(1)
		return
	end

	error("unsupported render shape: " .. tostring(shapeType))
end

local Lobby = {}
Lobby.__index = Lobby

-- LÖVE 11 uses Lua 5.1 (global unpack); plain lua 5.4 uses table.unpack.
local unpack = table.unpack or unpack

function Lobby.new(settings)
	local self = setmetatable({}, Lobby)

	self.settings = settings

	self.gameplay = GameplaySession.new(nil, settings)
	self.world = self.gameplay.world
	self.playerId = self.gameplay.playerId
	self.level = self.gameplay.level

	self.camera = Camera.new({
		scale = 0.75,
		minScale = 0.2,
		maxScale = 3,
		zoomSpeed = 0.8,
		zoomRamp = 1,
		maxZoomStrength = 2,
		zoomDecay = 5,
		zoomSmoothing = 14,
	})

	self.selectedRow = 0
	self.selectedCol = 0
	self.keyboardNav = false
	self.focusIndex = FOCUS_GAMEPLAY
	self.navHover = false

	self.status = ""
	self.fadeTimer = 0

	self.playoption = nil
	self.exitDialog = nil
	self.optionsMenu = nil
	self.creditsMenu = nil

	self.background = { 0, 0, 0 } --Resources.image(config.lobby.backgroundImage)

	local callbacks = {
		profile = function()
			self:showStatus("common", "comingSoon")
		end,
		equipment = function()
			self:showStatus("common", "comingSoon")
		end,
		shop = function()
			self:showStatus("common", "comingSoon")
		end,
		multiplayer = function()
			self:showStatus("common", "comingSoon")
		end,
		play = function()
			self:showStatus("lobby", "gameplayUnavailable")
		end,
		playSetup = function()
			self:openPlaySetup()
		end,
		options = function()
			self:openOptions()
		end,
		credits = function()
			self:openCredits()
		end,
		exit = function()
			self:openExitConfirmation()
		end,
	}

	self.navigationBar = NavigationBar.new(settings, callbacks)

	self:layout()

	return self
end

function Lobby:enter()
	-- Returning from Options/Credits state may have changed scale/language.
	self:layout()
	self.navigationBar:updateLabels()
end

function Lobby:hasOverlay()
	return self.exitDialog ~= nil or self.optionsMenu ~= nil or self.playoption ~= nil or self.creditsMenu ~= nil
end

-- The switcher uses the same binding strings as the Controls tab, but is
-- handled here because raw key/joystick events arrive at the lobby first.
function Lobby:isJumpSwitchInput(input)
	return input ~= nil and self.settings.jumpSwitcher == input
end

function Lobby:handleJumpSwitch(input)
	if not self:isJumpSwitchInput(input) then
		return false
	end

	self.gameplay:toggleJumpMechanic()
	Settings.save(self.settings)
	return true
end

function Lobby:setFocus(index)
	if self.focusIndex == index then
		return
	end

	self.focusIndex = index
	self.gameplay:clearControls()

	if index == FOCUS_GAMEPLAY then
		UINavigation.rows.clearFocus(self, {
			rows = self.navigationBar.focusRows,
		})
	end
end

function Lobby:updateMouseFocus(x, y)
	local hovered = navigationHovered(self.navigationBar, x, y)

	if hovered == self.navHover then
		return
	end

	self.navHover = hovered
	self:setFocus(hovered and FOCUS_MENU or FOCUS_GAMEPLAY)
	self.keyboardNav = false
end

function Lobby:fixedUpdate(step)
	local gameplayActive = self.focusIndex == FOCUS_GAMEPLAY and not self:hasOverlay()
	self.gameplay:fixedUpdate(step, gameplayActive)

	if self.creditsMenu then
		self.creditsMenu:fixedUpdate(step)
	end
end

function Lobby:getCameraTarget()
	-- Camera follows the player centre. If there is no player, keep view centred.
	if
		self.playerId
		and self.world:exists(self.playerId)
		and self.world:has(self.playerId, "position")
		and self.world:has(self.playerId, "size")
	then
		local pos = self.world:get(self.playerId, "position")
		local size = self.world:get(self.playerId, "size")
		return pos.x + size.width / 2, pos.y + size.height / 2
	end

	return (self.level.width or self.width) / 2, (self.level.height or self.height) / 2
end

function Lobby:updateCamera()
	local targetX, targetY = self:getCameraTarget()
	self.camera:follow(targetX, targetY, self.width, self.height, self.level.width, self.level.height)
end

function Lobby:layout()
	local width, height = UIScale.size(self.settings)
	local scale = math.min(width / config.menu.designWidth, height / config.menu.designHeight)

	self.width = width
	self.height = height
	self.scale = scale
	self.statusFont = Resources.font(math.max(16, math.floor(24 * scale)))
	self.focusFont = Resources.font(math.max(12, math.floor(16 * scale)))

	self.navigationBar:layout(width, height)

	if self.playoption then
		self.playoption:layout()
	end

	if self.optionsMenu then
		self.optionsMenu:layout()
	end

	if self.creditsMenu then
		self.creditsMenu:layout()
	end

	if self.exitDialog then
		self.exitDialog:layout(width, height)
	end

	self:updateCamera()
end

function Lobby:showStatus(section, key)
	self.status = Localization.get(section, key)
	self.fadeTimer = 1.8
end

function Lobby:openPlaySetup()
	self.playoption = PlayOption.new(self.settings, {
		onClose = function()
			self.playoption = nil
		end,
		onStart = function()
			self.playoption = nil
			self:showStatus("lobby", "gameplayUnavailable")
		end,
	})
end

function Lobby:openOptions()
	self.gameplay:clearControls()
	self.optionsMenu = Options.new(self.settings, {
		asOverlay = true,
		onJumpMechanicChange = function(value)
			self.gameplay:setJumpMechanic(value)
		end,
		onClose = function()
			self.optionsMenu = nil
			self:layout()
			self.navigationBar:updateLabels()
		end,
	})
end

function Lobby:openCredits()
	self.gameplay:clearControls()
	self.creditsMenu = Credits.new(self.settings, {
		asOverlay = true,
		onClose = function()
			self.creditsMenu = nil
			self:layout()
		end,
	})
end

function Lobby:openExitConfirmation()
	if self.exitDialog then
		return
	end

	self.gameplay:clearControls()
	self.exitCameraScale = nil
	if
		self.playerId
		and self.world:exists(self.playerId)
		and self.world:has(self.playerId, "position")
		and self.world:has(self.playerId, "size")
	then
		self.exitCameraScale = self.camera.targetScale
		self.camera.targetScale = self.camera.maxScale
		self.camera.zoomStrength = 0
		self.camera.zoomDirection = 0
	end

	self.exitDialog = ConfirmDialog.new(Localization.get("lobby", "exitConfirmation"), function()
		love.event.quit()
	end, function()
		self:closeExitConfirmation()
	end)

	self.exitDialog:layout(self.width, self.height)
end

function Lobby:closeExitConfirmation()
	self.exitDialog = nil

	if self.exitCameraScale then
		self.camera.targetScale = self.exitCameraScale
		self.camera.zoomStrength = 0
		self.camera.zoomDirection = 0
	end

	self.exitCameraScale = nil
end

function Lobby:frameUpdate(frameDt)
	if self.fadeTimer > 0 then
		self.fadeTimer = self.fadeTimer - frameDt

		if self.fadeTimer <= 0 then
			self.status = ""
		end
	end

	self.camera:updateZoom(frameDt, self.exitDialog and 0 or heldZoomDirection())
	self:updateCamera()

	local rawX, rawY = love.mouse.getPosition()
	local mouseX, mouseY = UIScale.toLocal(rawX, rawY, self.settings)

	if self.exitDialog then
		self.exitDialog.keyboardNav = self.keyboardNav
		self.exitDialog:frameUpdate(frameDt, mouseX, mouseY)
		return
	end

	if self.optionsMenu then
		self.optionsMenu.keyboardNav = self.keyboardNav
		self.optionsMenu:frameUpdate(frameDt, mouseX, mouseY)
		return
	end

	if self.creditsMenu then
		self.creditsMenu.keyboardNav = self.keyboardNav
		self.creditsMenu:frameUpdate(frameDt, mouseX, mouseY)
		return
	end

	if self.playoption then
		self.playoption.keyboardNav = self.keyboardNav
		self.playoption:frameUpdate(frameDt, mouseX, mouseY)
		return
	end

	if love.mouse.isDown(1) and not navigationHovered(self.navigationBar, mouseX, mouseY) then
		local worldX = self.camera.x + mouseX / self.camera.scale
		local worldY = self.camera.y + mouseY / self.camera.scale
		self.gameplay:removeZombieAt(worldX, worldY)
	end

	self.navigationBar:updateLabels()
	self.navigationBar:update(frameDt)

	UINavigation.rows.updateHover(self, frameDt, mouseX, mouseY, {
		rows = self.navigationBar.focusRows,
	})
end

function Lobby:draw()
	local width = self.width
	local height = self.height

	-- Background should be set just black colour.
	love.graphics.setColor(0.4, 0.3, 0.6, 0.6)
	love.graphics.rectangle("fill", 0, 0, width, height)

	self.camera:apply()

	if config.ai.visible_sight or config.ai.debugVision or config.ai.debug then
		ZombieDebug.draw(self.world, self.gameplay.physics, config.ai, self.gameplay)
	end

	for id in self.world:query({ "position", "size" }) do
		local pos = self.world:get(id, "position")
		local size = self.world:get(id, "size")
		local posture = self.world:has(id, "posture") and self.world:get(id, "posture") or nil
		if posture then
			local visualHeight = posture.visualHeight or size.height
			local visualPos = { x = pos.x, y = pos.y + size.height - visualHeight }
			local visualSize = { width = size.width, height = visualHeight }
			drawEntity(self.world, id, visualPos, visualSize)
		else
			drawEntity(self.world, id, pos, size)
		end
	end

	love.graphics.setColor(1, 1, 1, 1)

	self.camera:clear()

	self.navigationBar:draw()

	local focusLabel = self.focusIndex == FOCUS_GAMEPLAY and "GAMEPLAY" or "MENU"
	if self.focusIndex == FOCUS_GAMEPLAY then
		love.graphics.setColor(0.95, 0.52, 0.14, 1)
	else
		love.graphics.setColor(0.35, 0.78, 0.42, 1)
	end
	love.graphics.setFont(self.focusFont)
	love.graphics.print("FOCUS: " .. focusLabel, 22 * self.scale, 22 * self.scale)
	love.graphics.setColor(1, 1, 1, 1)

	if self.world:has(self.playerId, "health") then
		local health = self.world:get(self.playerId, "health")
		local barX = 22 * self.scale
		local barY = 40 * self.scale
		local barWidth = 120 * self.scale
		local barHeight = 8 * self.scale
		local ratio = math.max(0, math.min(1, health.current / health.max))

		love.graphics.setColor(0.15, 0.15, 0.18, 0.8)
		love.graphics.rectangle("fill", barX, barY, barWidth, barHeight)
		love.graphics.setColor(0.85, 0.18, 0.18, 1)
		love.graphics.rectangle("fill", barX, barY, barWidth * ratio, barHeight)
		love.graphics.setColor(1, 1, 1, 1)
	end

	if self.world:has(self.playerId, "stamina") then
		local stamina = self.world:get(self.playerId, "stamina")
		local barX = 22 * self.scale
		local barY = 52 * self.scale
		local barWidth = 120 * self.scale
		local barHeight = 8 * self.scale
		local ratio = math.max(0, math.min(1, stamina.current / stamina.max))

		love.graphics.setColor(0.15, 0.15, 0.18, 0.8)
		love.graphics.rectangle("fill", barX, barY, barWidth, barHeight)
		love.graphics.setColor(0.95, 0.72, 0.18, 1)
		love.graphics.rectangle("fill", barX, barY, barWidth * ratio, barHeight)
		love.graphics.setColor(1, 1, 1, 1)
	end

	if self.status ~= "" and self.fadeTimer > 0 then
		local alpha = math.min(1, self.fadeTimer)
		local muted = config.ui.colors.muted

		love.graphics.setFont(self.statusFont)
		love.graphics.setColor(muted[1], muted[2], muted[3], alpha)

		love.graphics.printf(
			self.status,
			0,
			self.navigationBar.playTop - self.statusFont:getHeight() - 12 * self.scale - 140, -- raise coming-soon/status text above bar
			width,
			"center"
		)
	end

	if self.exitDialog then
		self.exitDialog:draw()
	elseif self.optionsMenu then
		self.optionsMenu:draw()
	elseif self.playoption then
		self.playoption:draw()
	elseif self.creditsMenu then
		self.creditsMenu:draw()
	end

	love.graphics.setColor(1, 1, 1, 1)
end

function Lobby:mousepressed(x, y, button)
	if button ~= 1 and button ~= 2 then
		return
	end
	if button == 2 and self:hasOverlay() then
		return
	end

	self.keyboardNav = false

	if self.exitDialog then
		self.exitDialog.keyboardNav = false
		self.exitDialog:mousepressed(x, y, button)
		return
	end

	if self.optionsMenu then
		self.optionsMenu.keyboardNav = false
		self.optionsMenu:mousepressed(x, y, button)
		return
	end

	if self.creditsMenu then
		self.creditsMenu.keyboardNav = false
		self.creditsMenu:mousepressed(x, y, button)
		return
	end

	if self.playoption then
		self.playoption.keyboardNav = false
		self.playoption:mousepressed(x, y, button)
		return
	end

	local navHit = navigationHovered(self.navigationBar, x, y)
	if button == 2 and navHit then
		return
	end
	self.navHover = navHit
	self:setFocus(navHit and FOCUS_MENU or FOCUS_GAMEPLAY)
	self.keyboardNav = false

	if not navHit then
		local worldX = self.camera.x + x / self.camera.scale
		local worldY = self.camera.y + y / self.camera.scale
		if button == 2 then
			self.gameplay:spawnZombie(worldX, worldY)
		else
			self.gameplay:removeZombieAt(worldX, worldY)
		end
		return
	end

	UINavigation.rows.mousepressed(self, x, y, {
		rows = self.navigationBar.focusRows,
		rememberColumns = true,
	})
end

function Lobby:mousemoved(x, y, dx, dy)
	self.keyboardNav = false

	if self:hasOverlay() then
		if self.optionsMenu then
			self.optionsMenu.keyboardNav = false
			self.optionsMenu:mousemoved(x, y, dx, dy)
		elseif self.creditsMenu then
			self.creditsMenu.keyboardNav = false
			self.creditsMenu:mousemoved(x, y, dx, dy)
		end
		return
	end

	self:updateMouseFocus(x, y)
end

function Lobby:mousereleased(x, y, button)
	if self.optionsMenu then
		self.optionsMenu:mousereleased(x, y, button)
	elseif self.creditsMenu then
		self.creditsMenu:mousereleased(x, y, button)
	end
end

function Lobby:keypressed(key)
	self.keyboardNav = true

	if self.exitDialog then
		self.exitDialog.keyboardNav = true
		self.exitDialog:keypressed(key)
		return
	end

	if self.optionsMenu then
		self.optionsMenu.keyboardNav = true
		self.optionsMenu:keypressed(key)
		return
	end

	if self.creditsMenu then
		self.creditsMenu.keyboardNav = true
		self.creditsMenu:keypressed(key)
		return
	end

	if self.playoption then
		self.playoption.keyboardNav = true
		self.playoption:keypressed(key)
		return
	end

	if key == "tab" then
		self:setFocus(self.focusIndex == FOCUS_MENU and FOCUS_GAMEPLAY or FOCUS_MENU)
		self.keyboardNav = true
		self.navHover = false
		return
	end

	if key == "escape" then
		self:openExitConfirmation()
		return
	end

	if self.focusIndex == FOCUS_MENU then
		UINavigation.rows.keypressed(self, key, {
			rows = self.navigationBar.focusRows,
			initialRow = 1,
			initialCol = 2,
			rememberColumns = true,
			fixedEntry = {
				[1] = 2, -- Entering PLAY section always focuses the primary PLAY button.
			},
			-- PLAY section (row 1): swap axes.
			-- Up/Down move inside PLAY (MAP/MODE <-> GO <-> MULTIPLAY).
			-- Left/Right escape PLAY section to the bottom bar.
			rowCrossRows = {
				[1] = "horizontal",
			},
			-- When escaping PLAY with Left/Right, land on the previously selected
			-- button in the matching bottom-bar side (left or right section).
			rowSideEntry = {
				[2] = {
					left = { min = 1, max = 3, default = 1 },
					right = { min = 4, max = 6, default = 4 },
				},
			},
			onEscape = function(state)
				state:openExitConfirmation()
			end,
		})
		return
	end

	if self.focusIndex == FOCUS_GAMEPLAY then
		if not self:handleJumpSwitch(ControlBindings.key(key)) then
			self.gameplay:keypressed(key)
		end
	end
end

function Lobby:keyreleased(key)
	if self.creditsMenu then
		self.creditsMenu:keyreleased(key)
		return
	end

	if not self:isJumpSwitchInput(ControlBindings.key(key)) then
		self.gameplay:keyreleased(key)
	end
end

function Lobby:joystickpressed(joystick, button)
	if self.optionsMenu then
		self.optionsMenu:joystickpressed(joystick, button)
	elseif not self:hasOverlay() then
		local input = ControlBindings.joystick(joystick, button)
		if not self:handleJumpSwitch(input) then
			self.gameplay:joystickpressed(joystick, button)
		end
	end
end

function Lobby:joystickreleased(joystick, button)
	if self.optionsMenu then
		return
	end

	local input = ControlBindings.joystick(joystick, button)
	if not self:isJumpSwitchInput(input) then
		self.gameplay:joystickreleased(joystick, button)
	end
end

function Lobby:joystickaxis(joystick, axis, value)
	if self.optionsMenu then
		self.optionsMenu:joystickaxis(joystick, axis, value)
	end
end

function Lobby:resize()
	self:layout()
end

return Lobby

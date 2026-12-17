local config = require("general")
local StateManager = require("src.core.state_manager")
local Credits = require("src.states.credits")
local Options = require("src.states.options")
local PlayOption = require("src.states.playoption")

local NavigationBar = require("src.ui.lobby.navigation_bar")
local ConfirmDialog = require("src.ui.lobby.confirm_dialog")

local Localization = require("src.core.localization")
local Resources = require("src.core.resources")
local UIScale = require("src.core.ui_scale")
local UINavigation = require("src.core.ui_navigation")

local World = require("src.ecs.world")
local Components = require("src.gameplay.components")
local Spawn = require("src.gameplay.spawn")
local Level = require("data.levels.home")

local Physics = require("src.gameplay.physics")
local Input = require("src.gameplay.systems.input")
local Movement = require("src.gameplay.systems.movement")
local Jump = require("src.gameplay.systems.jump")
local Stamina = require("src.gameplay.systems.stamina")

local FOCUS_GAMEPLAY = 1
local FOCUS_MENU = 2

local JUMP_KEYS = {
	space = true,
	up = true,
	w = true,
}

local function isJumpKey(key)
	return JUMP_KEYS[key] == true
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

local Lobby = {}
Lobby.__index = Lobby

function Lobby.new(settings)
	local self = setmetatable({}, Lobby)

	self.settings = settings

	self.world = World.new()
	Components.register(self.world)

	self.physics = Physics.new(self.world, Level)

	self.playerId = Spawn.player(self.world, Level.player, self.physics)
	self.platformIds = {}

	for _, placement in ipairs(Level.platforms) do
		self.platformIds[#self.platformIds + 1] = Spawn.platform(self.world, placement, self.physics)
	end

	self.selectedRow = 0
	self.selectedCol = 0
	self.keyboardNav = false
	self.focusIndex = FOCUS_GAMEPLAY
	self.navHover = false
	self.jumpDown = {}
	self.jumpPressedQueued = false
	self.jumpReleasedQueued = false

	self.status = ""
	self.fadeTimer = 0

	self.playoption = nil
	self.exitDialog = nil
	self.optionsMenu = nil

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
	return self.exitDialog ~= nil or self.optionsMenu ~= nil or self.playoption ~= nil
end

function Lobby:anyJumpKeyDown()
	for key in pairs(JUMP_KEYS) do
		if self.jumpDown[key] then
			return true
		end
	end

	return false
end

function Lobby:setFocus(index)
	if self.focusIndex == index then
		return
	end

	self.focusIndex = index
	self.jumpDown = {}
	self.jumpPressedQueued = false
	self.jumpReleasedQueued = false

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
	self.world.tick = self.world.tick + 1

	local gameplayActive = self.focusIndex == FOCUS_GAMEPLAY and not self:hasOverlay()

	-- One plain command per fixed step. Later this is what replay/net sends.
	local command = {
		tick = self.world.tick,
		left = gameplayActive and love.keyboard.isDown("a", "left") or false,
		right = gameplayActive and love.keyboard.isDown("d", "right") or false,
		sprintHeld = gameplayActive and love.keyboard.isDown("lshift", "rshift") or false,
		jumpPressed = gameplayActive and self.jumpPressedQueued or false,
		jumpHeld = gameplayActive and self:anyJumpKeyDown() or false,
		jumpReleased = gameplayActive and self.jumpReleasedQueued or false,
	}

	self.jumpPressedQueued = false
	self.jumpReleasedQueued = false

	local ctx = {
		physics = self.physics,
		maxFallSpeed = Level.maxFallSpeed,
	}

	Input.update(self.world, step, command)
	Movement.update(self.world, step, ctx)
	Stamina.update(self.world, step)
	Jump.update(self.world, step, ctx)
	self.physics:update(step, ctx.maxFallSpeed)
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

	if self.exitDialog then
		self.exitDialog:layout(width, height)
	end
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
	self.optionsMenu = Options.new(self.settings, {
		asOverlay = true,
		onClose = function()
			self.optionsMenu = nil
			self:layout()
			self.navigationBar:updateLabels()
		end,
	})
end

function Lobby:openCredits()
	StateManager.switch(Credits.new(self.settings, function()
		StateManager.switch(self)
	end))
end

function Lobby:openExitConfirmation()
	self.exitDialog = ConfirmDialog.new(Localization.get("lobby", "exitConfirmation"), function()
		love.event.quit()
	end, function()
		self.exitDialog = nil
	end)

	self.exitDialog:layout(self.width, self.height)
end

function Lobby:frameUpdate(frameDt)
	if self.fadeTimer > 0 then
		self.fadeTimer = self.fadeTimer - frameDt

		if self.fadeTimer <= 0 then
			self.status = ""
		end
	end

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

	if self.playoption then
		self.playoption.keyboardNav = self.keyboardNav
		self.playoption:frameUpdate(frameDt, mouseX, mouseY)
		return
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

	for id in self.world:query({ "position", "size" }) do
		local pos = self.world:get(id, "position")
		local size = self.world:get(id, "size")

		if self.world:has(id, "static") then
			love.graphics.setColor(0.35, 0.78, 0.42, 1)
		else
			love.graphics.setColor(0.95, 0.52, 0.14, 1)
		end

		if self.world:has(id, "slope") then
			local slope = self.world:get(id, "slope")
			local direction = slope.direction or "right"

			if direction == "left" then
				love.graphics.polygon("fill",
					pos.x, pos.y,
					pos.x, pos.y + size.height,
					pos.x + size.width, pos.y + size.height
				)
			else
				love.graphics.polygon("fill",
					pos.x, pos.y + size.height,
					pos.x + size.width, pos.y + size.height,
					pos.x + size.width, pos.y
				)
			end
		else
			love.graphics.rectangle("fill", pos.x, pos.y, size.width, size.height)
		end
	end

	love.graphics.setColor(1, 1, 1, 1)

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

	if self.world:has(self.playerId, "stamina") then
		local stamina = self.world:get(self.playerId, "stamina")
		local barX = 22 * self.scale
		local barY = 48 * self.scale
		local barWidth = 120 * self.scale
		local barHeight = 8 * self.scale
		local ratio = math.max(0, math.min(1, stamina.current / stamina.max))

		love.graphics.setColor(0.15, 0.15, 0.18, 0.8)
		love.graphics.rectangle("fill", barX, barY, barWidth, barHeight)
		love.graphics.setColor(0.95, 0.72, 0.18, 1)
		love.graphics.rectangle("fill", barX, barY, barWidth * ratio, barHeight)
		love.graphics.setColor(1, 1, 1, 1)
	end

	if self.world:has(self.playerId, "jumpState")
		and self.world:has(self.playerId, "movement")
	then
		local state = self.world:get(self.playerId, "jumpState")

		if state.charging then
			local movement = self.world:get(self.playerId, "movement")
			local chargeTime = math.max(0.0001, movement.jumpChargeTime or 0.4)
			local ratio = math.max(0, math.min(1, (state.charge or 0) / chargeTime))
			local barX = 22 * self.scale
			local barY = 60 * self.scale
			local barWidth = 120 * self.scale
			local barHeight = 8 * self.scale

			love.graphics.setColor(0.15, 0.15, 0.18, 0.8)
			love.graphics.rectangle("fill", barX, barY, barWidth, barHeight)
			love.graphics.setColor(0.25, 0.65, 1, 1)
			love.graphics.rectangle("fill", barX, barY, barWidth * ratio, barHeight)
			love.graphics.setColor(1, 1, 1, 1)
		end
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
	end

	love.graphics.setColor(1, 1, 1, 1)
end

function Lobby:mousepressed(x, y, button)
	if button ~= 1 then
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

	if self.playoption then
		self.playoption.keyboardNav = false
		self.playoption:mousepressed(x, y, button)
		return
	end

	local navHit = navigationHovered(self.navigationBar, x, y)
	self.navHover = navHit
	self:setFocus(navHit and FOCUS_MENU or FOCUS_GAMEPLAY)
	self.keyboardNav = false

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
		end
		return
	end

	self:updateMouseFocus(x, y)
end

function Lobby:mousereleased(x, y, button)
	if self.optionsMenu then
		self.optionsMenu:mousereleased(x, y, button)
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

	if isJumpKey(key) and self.focusIndex == FOCUS_GAMEPLAY then
		if not self.jumpDown[key] then
			self.jumpPressedQueued = true
		end
		self.jumpDown[key] = true
	end
end

function Lobby:keyreleased(key)
	if not isJumpKey(key) or not self.jumpDown[key] then
		return
	end

	self.jumpDown[key] = nil

	if not self:anyJumpKeyDown() then
		self.jumpReleasedQueued = true
	end
end

function Lobby:resize()
	self:layout()
end

return Lobby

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

local Lobby = {}
Lobby.__index = Lobby

function Lobby.new(settings)
	local self = setmetatable({}, Lobby)

	self.settings = settings

	self.selectedRow = 0
	self.selectedCol = 0
	self.keyboardNav = false

	self.status = ""
	self.fadeTimer = 0

	self.playoption = nil
	self.exitDialog = nil
	self.optionsMenu = nil

	self.background = Resources.image(config.lobby.backgroundImage)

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

function Lobby:layout()
	local width, height = UIScale.size(self.settings)
	local scale = math.min(width / config.menu.designWidth, height / config.menu.designHeight)

	self.width = width
	self.height = height
	self.scale = scale
	self.statusFont = Resources.font(math.max(14, math.floor(24 * scale)))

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

	UINavigation.rows.updateHover(self, frameDt, mouseX, mouseY, {
		rows = self.navigationBar.focusRows,
	})
end

function Lobby:draw()
	local width = self.width
	local height = self.height
	local image = self.background

	-- Available background texture, tinted down so the interface stays the
	-- focus. A future walkable lobby can replace this draw call without
	-- touching the navigation bar.
	local scale = math.max(width / image:getWidth(), height / image:getHeight())
	local drawWidth = image:getWidth() * scale
	local drawHeight = image:getHeight() * scale

	love.graphics.setColor(config.lobby.backgroundTint)
	love.graphics.draw(image, (width - drawWidth) / 2, (height - drawHeight) / 2, 0, scale, scale)

	love.graphics.setColor(0, 0, 0, config.lobby.backgroundShade)
	love.graphics.rectangle("fill", 0, 0, width, height)

	self.navigationBar:draw()

	if self.status ~= "" and self.fadeTimer > 0 then
		local alpha = math.min(1, self.fadeTimer)
		local muted = config.ui.colors.muted

		love.graphics.setFont(self.statusFont)
		love.graphics.setColor(muted[1], muted[2], muted[3], alpha)

		love.graphics.printf(
			self.status,
			0,
			self.navigationBar.playTop - self.statusFont:getHeight() - 12 * self.scale,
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

	UINavigation.rows.mousepressed(self, x, y, {
		rows = self.navigationBar.focusRows,
		rememberColumns = true,
	})
end

function Lobby:mousemoved(x, y, dx, dy)
	self.keyboardNav = false

	if self.optionsMenu then
		self.optionsMenu.keyboardNav = false
		self.optionsMenu:mousemoved(x, y, dx, dy)
	end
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

	UINavigation.rows.keypressed(self, key, {
		rows = self.navigationBar.focusRows,
		initialRow = 1,
		initialCol = 2,
		rememberColumns = true,
		fixedEntry = {
			[1] = 2, -- Entering PLAY section always focuses the primary PLAY button.
		},
		onEscape = function(state)
			state:openExitConfirmation()
		end,
	})
end

function Lobby:resize()
	self:layout()
end

return Lobby

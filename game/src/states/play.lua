local config = require("general")
local StateManager = require("src.core.state_manager")
local Survival = require("src.states.survival")
local Home = require("src.levels.home")
local Button = require("src.ui.button")
local Localization = require("src.core.localization")
local Resources = require("src.core.resources")
local UIScale = require("src.core.ui_scale")
local UINavigation = require("src.core.ui_navigation")

local GRID_COLUMNS = 2

local Play = {}
Play.__index = Play

function Play.new(settings, returnToMenu)
	-- WHERE YOU WERE WRONG:
	-- The old line was `function Play.new(...) end`.
	-- `require` still returned a valid Play table, but Play.new(...) returned
	-- NOTHING (= nil). menu.lua then did StateManager.switch(nil), and the
	-- crash appeared one file away at state_manager.lua:13 (`currentState.enter`).
	-- A constructor must hand the object back: `return self`.
	local self = setmetatable({}, Play)

	self.settings = settings
	self.returnToMenu = returnToMenu

	self.titleFont = Resources.font(config.menu.titleFontSize)
	self.buttonFont = Resources.font(config.menu.buttonFontSize)
	self.smallFont = Resources.font(config.menu.subtitleFontSize)

	-- DESIGN CHANGE:
	-- Multiplayer is a main-menu button now. This room is only the
	-- single-player hub, so its text lives in its own "playsingle" section.
	-- You started that section in Ukrainian; en/pl/test now match its shape.
	self.titleText = Localization.get("playsingle", "title")
	self.subtitleText = Localization.get("playsingle", "subtitle")

	-- SECTION 1: game modes. These keep the standard wide menu shape.
	self.modeButtons = {
		Button.new({
			label = "campaign",
			action = function()
				self:showComingSoon()
			end,
		}),
		Button.new({
			label = "survival",
			action = function()
				-- Keep the original "back to Menu" callback when returning
				-- here. Without it, ESC/BACK in this new Play would be nil.
				StateManager.switch(Survival.new(self.settings, function()
					StateManager.switch(Play.new(self.settings, self.returnToMenu))
				end))
			end,
		}),
	}

	-- SECTION 2: Home and Shop. These are destinations rather than game
	-- modes, so they get larger square buttons.
	self.roomButtons = {
		Button.new({
			label = "home",
			action = function()
				StateManager.switch(Home.new(self.settings, function()
					StateManager.switch(Play.new(self.settings, self.returnToMenu))
				end))
			end,
		}),
		Button.new({
			label = "shop",
			action = function()
				self:showComingSoon()
			end,
		}),
	}

	-- Combined list used by label updates and mouse clicks.
	self.hubButtons = {}
	for _, button in ipairs(self.modeButtons) do
		table.insert(self.hubButtons, button)
	end
	for _, button in ipairs(self.roomButtons) do
		table.insert(self.hubButtons, button)
	end

	-- BACK is a shared word, so it comes from the options section.
	self.backButton = Button.new({
		label = "back",
		width = 420,
		height = 48,
		action = function()
			self:returnToMenu()
		end,
	})

	-- All keyboard-focusable buttons, in navigation order.
	self.focusButtons = {}
	for _, button in ipairs(self.hubButtons) do
		table.insert(self.focusButtons, button)
	end
	table.insert(self.focusButtons, self.backButton)

	self.selected = 0 -- 0 = mouse is driving; an arrow starts keyboard focus.
	self.gridColumn = 1 -- where to return from Back with Up
	self.status = ""
	self.fadeTimer = 0

	self:layout()

	return self
end

function Play:showComingSoon()
	self.status = Localization.get("menu", "comingSoon")
	self.fadeTimer = 1.5
end

function Play:layout()
	local width, height = UIScale.size(self.settings)
	local menu = config.menu

	local gap = menu.buttonSpacing
	local modeWidth = math.min(menu.buttonWidth, (width - 120 - gap) / 2)

	local modeTotalWidth = (#self.modeButtons * modeWidth) + ((#self.modeButtons - 1) * gap)
	local modeStartX = (width - modeTotalWidth) / 2
	local modeY = height * 0.35

	for i, button in ipairs(self.modeButtons) do
		button.width = modeWidth
		button.height = menu.buttonHeight
		button.x = modeStartX + (i - 1) * (modeWidth + gap)
		button.y = modeY
	end

	-- Square destinations: noticeably larger than the mode buttons.
	local square = math.max(120, math.min(width * 0.11, height * 0.20, 220))
	local roomGap = gap * 1.5
	local roomTotalWidth = (#self.roomButtons * square) + ((#self.roomButtons - 1) * roomGap)
	local roomStartX = (width - roomTotalWidth) / 2
	local roomY = height * 0.53

	self.roomSectionY = roomY - self.smallFont:getHeight() - 10

	for i, button in ipairs(self.roomButtons) do
		button.width = square
		button.height = square
		button.x = roomStartX + (i - 1) * (square + roomGap)
		button.y = roomY
	end

	self.modeSectionY = modeY - self.smallFont:getHeight() - 10

	self.backButton.x = 40
	self.backButton.y = height - self.backButton.height - 35
end

-- COSMETICS ONLY. Hover and the status fade follow the monitor, not gamespeed.
-- Gameplay, when it arrives, still belongs in fixedUpdate(step).
function Play:frameUpdate(frameDt)
	if self.fadeTimer > 0 then
		self.fadeTimer = self.fadeTimer - frameDt
		if self.fadeTimer <= 0 then
			self.status = ""
		end
	end

	local rawX, rawY = love.mouse.getPosition()
	local mouseX, mouseY = UIScale.toLocal(rawX, rawY, self.settings)

	-- Translate from the original key every frame, so switching language
	-- while this room is open updates the labels.
	for _, button in ipairs(self.hubButtons) do
		button.label = Localization.get("playsingle", button.labelKey)
	end
	self.backButton.label = Localization.get("options", "back")

	self.modeSectionText = Localization.get("playsingle", "sectionModes")
	self.roomSectionText = Localization.get("playsingle", "sectionHome")

	UINavigation.grid.updateHover(self, frameDt, mouseX, mouseY, {
		items = self.focusButtons,
	})
end

function Play:draw()
	local width, height = UIScale.size(self.settings)

	love.graphics.clear(0.035, 0.035, 0.045)

	-- Same title position as Options. Main Menu is the only exception.
	love.graphics.setFont(self.titleFont)
	love.graphics.setColor(config.menu.textColor)
	love.graphics.printf(self.titleText, 0, height * 0.15, width, "center")

	love.graphics.setFont(self.smallFont)
	love.graphics.setColor(config.menu.mutedColor)
	love.graphics.printf(self.subtitleText, 0, height * 0.15 + self.titleFont:getHeight() + 8, width, "center")

	if self.status ~= "" and self.fadeTimer > 0 then
		local alpha = math.min(1, self.fadeTimer)
		local c = config.menu.mutedColor
		love.graphics.setColor(c[1], c[2], c[3], alpha * c[4])
		love.graphics.printf(self.status, 0, height * 0.28, width, "center")
	end

	love.graphics.setFont(self.smallFont)
	love.graphics.setColor(config.menu.mutedColor)
	love.graphics.printf(self.modeSectionText, 0, self.modeSectionY, width, "center")

	for _, button in ipairs(self.modeButtons) do
		button:draw(self.buttonFont)
	end

	love.graphics.setFont(self.smallFont)
	love.graphics.setColor(config.menu.mutedColor)
	love.graphics.printf(self.roomSectionText, 0, self.roomSectionY, width, "center")

	for _, button in ipairs(self.roomButtons) do
		button:draw(self.buttonFont)
	end

	self.backButton:draw(self.smallFont)

	love.graphics.setColor(1, 1, 1, 1)
end

function Play:mousepressed(x, y, button)
	if button ~= 1 then
		return
	end

	UINavigation.grid.clearFocus(self)
	UINavigation.grid.clickAll(self, x, y, self.focusButtons)
end

function Play:keypressed(key)
	-- Arrows move left/right inside a row (modes, then rooms), up/down
	-- between the two rows. Down from the rooms goes to Back; Up from
	-- Back returns to that column.
	UINavigation.grid.keypressed(self, key, {
		items = self.focusButtons,
		gridCount = #self.hubButtons,
		columns = GRID_COLUMNS,
		onEscape = function(state)
			state:returnToMenu()
		end,
	})
end

function Play:resize()
	self:layout()
end

return Play

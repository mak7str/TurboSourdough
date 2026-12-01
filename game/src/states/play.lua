local config = require("general")
local StateManager = require("src.core.state_manager")
local Survival = require("src.states.survival")
local Button = require("src.ui.button")
local Localization = require("src.core.localization")
local Resources = require("src.core.resources")
local UIScale = require("src.core.ui_scale")
local UINavigation = require("src.core.ui_navigation")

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

	-- CAMPAIGN and SURVIVAL are the gametype choices you already typed.
	-- SHOP and HOME are the other two doors. All four are placeholders:
	-- a click only shows a status message for now.
	self.hubButtons = {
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
		Button.new({
			label = "shop",
			action = function()
				self:showComingSoon()
			end,
		}),
		Button.new({
			label = "home",
			action = function()
				self:showComingSoon()
			end,
		}),
	}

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

	self.selected = 0 -- 0 = mouse is driving; down/up starts keyboard focus.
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

	-- Four hub buttons stack in the middle. BACK sits bottom-left,
	-- the same way Credits does.
	local totalHeight = (#self.hubButtons * menu.buttonHeight) + ((#self.hubButtons - 1) * menu.buttonSpacing)
	local startY = (height - totalHeight) / 2 + 55

	for i, button in ipairs(self.hubButtons) do
		button.x = (width - button.width) / 2
		button.y = startY + (i - 1) * (menu.buttonHeight + menu.buttonSpacing)
	end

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

	UINavigation.linear.updateHover(self, frameDt, mouseX, mouseY, {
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

	for _, button in ipairs(self.hubButtons) do
		button:draw(self.buttonFont)
	end
	self.backButton:draw(self.smallFont)

	love.graphics.setColor(1, 1, 1, 1)
end

function Play:mousepressed(x, y, button)
	if button ~= 1 then
		return
	end

	UINavigation.linear.clearFocus(self)
	UINavigation.linear.clickAll(self, x, y, self.focusButtons)
end

function Play:keypressed(key)
	UINavigation.linear.keypressed(self, key, {
		items = self.focusButtons,
		onEscape = function(state)
			state:returnToMenu()
		end,
	})
end

function Play:resize()
	self:layout()
end

return Play

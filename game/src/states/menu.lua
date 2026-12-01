local StateManager = require("src.core.state_manager")
local Options = require("src.states.options")
local Play = require("src.states.play")
local Credits = require("src.states.credits")

local Settings = require("src.core.settings")

local config = require("general")
local Button = require("src.ui.button")
local Localization = require("src.core.localization")
local Resources = require("src.core.resources")
local UIScale = require("src.core.ui_scale")
local UINavigation = require("src.core.ui_navigation")

local Menu = {}
Menu.__index = Menu

function Menu.new(settings)
	local self = setmetatable({}, Menu)
	self.settings = settings

	self.buttons = {}
	self.focusButtons = {}

	self.selected = 0

	self.status = ""
	self.fadeTimer = 0

	self.titleFont = Resources.font(config.menu.titleFontSize)
	self.buttonFont = Resources.font(config.menu.buttonFontSize)
	self.smallFont = Resources.font(config.menu.subtitleFontSize)

	self.flags = {}
	for _, language in ipairs(config.language.available) do
		self.flags[language] = Resources.image("assets/images/flags/" .. language .. "-flag.png")
	end

	self:createButtons()

	return self
end

function Menu:createButtons()
	self.buttons = {
		Button.new({
			label = "play",
			action = function()
				-- This line is correct. The nil came from Play.new, not here:
				-- play.lua's constructor must `return self`.
				StateManager.switch(Play.new(self.settings, function()
					StateManager.switch(Menu.new(self.settings))
				end))

				-- self.status = Localization.get("menu", "comingSoon")
				-- self.fadeTimer = 1.5
			end,
		}),
		Button.new({
			label = "multiplay",
			action = function()
				self.status = Localization.get("menu", "comingSoon")
				self.fadeTimer = 1.5
			end,
		}),
		Button.new({
			label = "options",
			action = function()
				StateManager.switch(Options.new(self.settings, function()
					StateManager.switch(Menu.new(self.settings))
				end))
			end,
		}),

		Button.new({
			label = "credits",
			action = function()
				--				self.status = Localization.get("menu", "comingSoon")
				-- self.fadeTimer = 1.5
				StateManager.switch(Credits.new(self.settings, function()
					StateManager.switch(Menu.new(self.settings))
				end))
			end,
		}),

		Button.new({
			label = "exit",
			action = function()
				love.event.quit()
			end,
		}),
	}

	-- Language flag button
	self.languageButton = Button.new({
		label = "",
		width = 190,
		height = 20,
		action = function()
			local available = config.language.available
			local currentLanguage = Localization.getLanguage()

			for i, language in ipairs(available) do
				if language == currentLanguage then
					local nextIndex = i % #available + 1
					Localization.setLanguage(available[nextIndex])
					break
				end
			end

			self.settings.language = Localization.getLanguage()
			Settings.save(self.settings)
			self.status = ""
		end,
	})

	-- All keyboard-focusable buttons, in navigation order
	self.focusButtons = {}

	for _, button in ipairs(self.buttons) do
		table.insert(self.focusButtons, button)
	end

	table.insert(self.focusButtons, self.languageButton)

	self:layout()
end

function Menu:layout()
	local width, height = UIScale.size(self.settings)
	local menu = config.menu

	local totalHeight = (#self.buttons * menu.buttonHeight) + ((#self.buttons - 1) * menu.buttonSpacing)

	local startY = (height - totalHeight) / 2

	for i, button in ipairs(self.buttons) do
		button.x = (width - button.width) / 2
		button.y = startY + (i - 1) * (menu.buttonHeight + menu.buttonSpacing)
	end

	self.languageButton.x = (width - self.languageButton.width) / 2
	self.languageButton.y = height - 105
end

-- COSMETICS ONLY: hover easing, labels and the short status fade.
-- This used to be fixedUpdate(step), which tied UI smoothing to gamespeed.
-- Real frameDt keeps menus responsive even when gamespeed changes.
function Menu:frameUpdate(frameDt)
	if self.fadeTimer > 0 then
		self.fadeTimer = self.fadeTimer - frameDt
		if self.fadeTimer <= 0 then
			self.status = ""
		end
	end

	local rawX, rawY = love.mouse.getPosition()
	local mouseX, mouseY = UIScale.toLocal(rawX, rawY, self.settings)

	-- Focus flags + hover easing live in the shared navigation module.
	UINavigation.linear.updateHover(self, frameDt, mouseX, mouseY, {
		items = self.focusButtons,
	})

	-- Always translate from the original key
	for _, button in ipairs(self.buttons) do
		button.label = Localization.get("menu", button.labelKey)
	end
end

function Menu:draw()
	local width, height = UIScale.size(self.settings)

	love.graphics.clear(0.035, 0.035, 0.045)

	-- Status
	if self.status ~= "" and self.fadeTimer > 0 then
		local alpha = math.min(1, self.fadeTimer)
		local c = config.menu.mutedColor

		love.graphics.setFont(self.smallFont)
		love.graphics.setColor(c[1], c[2], c[3], alpha * c[4])

		love.graphics.printf(self.status, 0, height - 65, width, "center")
	end

	-- Title
	love.graphics.setFont(self.titleFont)
	love.graphics.setColor(config.menu.textColor)

	love.graphics.printf(Localization.get("menu", "title"), 0, height * 0.14, width, "center")

	-- Subtitle
	love.graphics.setFont(self.smallFont)
	love.graphics.setColor(config.menu.mutedColor)

	love.graphics.printf(
		Localization.get("menu", "subtitle"),
		0,
		height * 0.14 + self.titleFont:getHeight() + 8,
		width,
		"center"
	)

	-- Main buttons
	for _, button in ipairs(self.buttons) do
		button:draw(self.buttonFont)
	end

	-- Language flag
	local flag = self.flags[Localization.getLanguage()]

	if flag then
		local maxSize = 64
		local scale = math.min(maxSize / flag:getWidth(), maxSize / flag:getHeight())

		local flagWidth = flag:getWidth() * scale
		local flagHeight = flag:getHeight() * scale

		local flagX = self.languageButton.x + (self.languageButton.width - flagWidth) / 2
		local flagY = self.languageButton.y + (self.languageButton.height - flagHeight) / 2

		-- Highlight when selected or hovered
		if self.languageButton.selected or self.languageButton.hover > 0 then
			local alpha = math.max(self.languageButton.selected and 1 or 0, self.languageButton.hover)

			love.graphics.setColor(0.8, 0.2, 1, alpha)
			love.graphics.rectangle("line", flagX - 4, flagY - 4, flagWidth + 8, flagHeight + 8, 4, 4)
		end

		-- Draw flag
		love.graphics.setColor(1, 1, 1, 1)
		love.graphics.draw(flag, flagX, flagY, 0, scale, scale)
	end

	-- Version
	love.graphics.printf(Localization.get("menu", "version"), 0, height - 40, width, "center")

	love.graphics.setColor(1, 1, 1, 1)
end

function Menu:mousepressed(x, y, button)
	if button ~= 1 then
		return
	end

	-- Mouse interaction clears keyboard focus.
	UINavigation.linear.clearFocus(self)

	if self.languageButton:click(x, y) then
		return
	end

	UINavigation.linear.clickAll(self, x, y, self.buttons)
end

function Menu:keypressed(key)
	UINavigation.linear.keypressed(self, key, {
		items = self.focusButtons,
		onEscape = function()
			love.event.quit()
		end,
	})
end

function Menu:resize()
	self:layout()
end

return Menu

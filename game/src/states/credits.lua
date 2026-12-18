local config = require("general")
local Button = require("src.ui.button")
local Localization = require("src.core.localization")
local Resources = require("src.core.resources")
local UIScale = require("src.core.ui_scale")
local UINavigation = require("src.core.ui_navigation")

local PURPLE = { 0.62, 0.22, 0.82, 1 }
local PURPLE_LIGHT = { 0.82, 0.55, 0.98, 1 }
local BACK_STYLE = {
	background = { 0.20, 0.07, 0.28, 1 },
	hover = { 0.38, 0.12, 0.52, 1 },
	selected = PURPLE,
	border = PURPLE,
	accent = PURPLE_LIGHT,
	pressed = { 0.12, 0.035, 0.19, 1 },
	text = { 1, 0.96, 1, 1 },
	mutedText = { 0.68, 0.58, 0.72, 1 },
	selectedAmount = 1,
	focusAlpha = 1,
}

local FOOTER_WIDTH = 500
local FOOTER_HEIGHT = 92
local FOOTER_SIDE_MARGIN = 0.02
local FOOTER_OVERLAY_BOTTOM_MARGIN = config.lobby.navBarHeight + config.lobby.overlayFooterGap - 60

local FOCUS_TEXT = 1
local FOCUS_BACK = 2

local Credits = {}
Credits.__index = Credits

local function countLines(text)
	local lines = 1
	for _ in text:gmatch("\n") do lines = lines + 1 end
	return lines
end

function Credits.new(settings, opts)
	local self = setmetatable({}, Credits)
	if type(opts) == "function" then opts = { onClose = opts } end
	opts = opts or {}

	self.settings = settings
	self.asOverlay = opts.asOverlay == true
	self.onClose = opts.onClose or opts.returnToMenu

	self.titleFont = Resources.font("DaxlinePro-ExtraBold.ttf", 72)
	self.bodyFont = Resources.font(config.menu.creditsFontSize + 4)
	self.titleHeight = self.titleFont:getHeight()
	self.baseScrollSpeed = config.menu.creditsScrollSpeed
	self.speedMultiplier = config.menu.creditsSpeedMultiplier
	self.maxSpeedFactor = config.menu.creditsMaxSpeedFactor
	self.scrollSpeed = self.baseScrollSpeed
	self.boostTime = 0
	self.enterHeld = false
	self.focusIndex = FOCUS_TEXT

	self.backButton = Button.new({
		label = "back",
		width = FOOTER_WIDTH,
		height = FOOTER_HEIGHT,
		shape = "ellipse",
		style = BACK_STYLE,
		action = function() self:close() end,
	})

	self:refreshText()
	self:layout()
	return self
end

function Credits:refreshText()
	self.titleText = Localization.get("credits", "title")
	self.creditsText = Localization.get("credits", "text")
	self.lineCount = countLines(self.creditsText)
	self.textHeight = self.bodyFont:getHeight() * self.lineCount
end

function Credits:layout()
	local width, height = UIScale.size(self.settings)
	if self.scrollY == nil then self.scrollY = height * 0.05 end
	self.prevScrollY = self.scrollY

	local footerWidth = math.min(FOOTER_WIDTH, width * 0.44)
	local footerHeight = math.min(FOOTER_HEIGHT, height * 0.18)
	self.backButton.width = footerWidth
	self.backButton.height = footerHeight
	self.backButton.x = width * FOOTER_SIDE_MARGIN

	local scale = math.min(width / config.menu.designWidth, height / config.menu.designHeight)
	local bottomMargin = self.asOverlay and FOOTER_OVERLAY_BOTTOM_MARGIN * scale or 5
	self.backButton.y = height - footerHeight - bottomMargin
end

function Credits:releaseBoost()
	self.enterHeld = false
	self.boostTime = 0
	self.scrollSpeed = self.baseScrollSpeed
end

function Credits:close()
	self:releaseBoost()
	if self.onClose then
		self.onClose()
	end
end

function Credits:fixedUpdate(step)
	local _, height = UIScale.size(self.settings)
	if self.enterHeld then
		self.boostTime = self.boostTime + step
		local factor = math.min(self.speedMultiplier ^ self.boostTime, self.maxSpeedFactor)
		self.scrollSpeed = self.baseScrollSpeed * factor
	else
		self:releaseBoost()
	end

	self.prevScrollY = self.scrollY
	self.scrollY = self.scrollY + self.scrollSpeed * step
	local blockHeight = self.titleHeight + config.menu.creditsTitleGap + self.textHeight
	if self.scrollY > height then
		self.scrollY = -blockHeight
		self.prevScrollY = self.scrollY
	end
end

function Credits:frameUpdate(frameDt, mouseX, mouseY)
	if mouseX == nil or mouseY == nil then
		local rawX, rawY = love.mouse.getPosition()
		mouseX, mouseY = UIScale.toLocal(rawX, rawY, self.settings)
	end

	self:refreshText()
	self.backButton.label = Localization.get("options", "back")
	UINavigation.linear.updateHover(self, frameDt, mouseX, mouseY, {
		items = { false, self.backButton },
		indexField = "focusIndex",
	})
end

function Credits:draw()
	local width, height = UIScale.size(self.settings)
	local colors = config.ui.colors

	if self.asOverlay then
		love.graphics.setColor(0, 0, 0, config.lobby.overlayAlpha)
		love.graphics.rectangle("fill", 0, 0, width, height)
	else
		love.graphics.clear(0.035, 0.035, 0.045)
	end

	local titleY = self.scrollY
	local textY = titleY + self.titleHeight + config.menu.creditsTitleGap

	love.graphics.setFont(self.titleFont)
	love.graphics.setColor(PURPLE_LIGHT)
	love.graphics.printf(self.titleText, 0, titleY, width, "center")

	love.graphics.setFont(self.bodyFont)
	love.graphics.setColor(colors.text)
	love.graphics.printf(self.creditsText, 0, textY, width, "center")

	self.backButton:draw(Resources.font(config.menu.buttonFontSize + 1))
	love.graphics.setColor(1, 1, 1, 1)
end

function Credits:mousepressed(x, y, button)
	if button == 1 and UINavigation.linear.clickAll(self, x, y, { self.backButton }) then
		self.focusIndex = FOCUS_BACK
		self:releaseBoost()
	end
end

function Credits:mousereleased() end

function Credits:mousemoved()
	self.keyboardNav = false
end

function Credits:resize()
	self:layout()
end

function Credits:keypressed(key)
	UINavigation.linear.keypressed(self, key, {
		items = { false, self.backButton },
		indexField = "focusIndex",
		onEscape = function(state) state:close() end,
		onMove = function(state) state:releaseBoost() end,
		onActivate = function(state, index, item)
			if index == FOCUS_TEXT then
				state.enterHeld = true
			else
				item:click(item.x + item.width / 2, item.y + item.height / 2)
			end
		end,
	})
end

function Credits:keyreleased(key)
	if key == "return" or key == "kpenter" or key == "space" then
		self:releaseBoost()
	end
end

function Credits:leave()
	self:releaseBoost()
end

return Credits

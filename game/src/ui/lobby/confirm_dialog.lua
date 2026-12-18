local config = require("general")
local Button = require("src.ui.button")
local Localization = require("src.core.localization")
local Resources = require("src.core.resources")
local UINavigation = require("src.core.ui_navigation")

local PANEL = { 0.11, 0.078, 0.082, 0.87 }
local PANEL_BORDER = { 0.34, 0.35, 0.36, 1 }
local TEXT = { 0.99, 0.89, 0.87, 1 }
local BUTTON_STYLE = {
	background = { 0.18, 0.125, 0.13, 0.99 },
	hover = { 0.53, 0.235, 0.24, 1 },
	selected = { 0.79, 0.30, 0.31, 1 },
	border = { 0.39, 0.40, 0.41, 1 },
	text = TEXT,
	mutedText = { 0.62, 0.63, 0.63, 1 },
	accent = { 0.92, 0.73, 0.73, 1 },
	pressed = { 0.20, 0.21, 0.22, 1 },
	selectedAmount = 0.7,
	focusAlpha = 0.85,
}

-- Confirmation modal used by the Lobby exit action.
local ConfirmDialog = {}
ConfirmDialog.__index = ConfirmDialog

function ConfirmDialog.new(message, onConfirm, onCancel)
	local self = setmetatable({}, ConfirmDialog)

	self.message = message
	self.onConfirm = onConfirm
	self.onCancel = onCancel
	self.confirmButton = Button.new({
		label = "",
		shape = "ellipse",
		style = BUTTON_STYLE,
		action = function()
			self:confirm()
		end,
	})
	self.cancelButton = Button.new({
		label = "",
		shape = "ellipse",
		style = BUTTON_STYLE,
		action = function()
			self:cancel()
		end,
	})

	self.focusButtons = { self.cancelButton, self.confirmButton }
	self.rows = { self.focusButtons }
	self.selectedRow = 1
	self.selectedCol = 1
	self.keyboardNav = false
	self.messageFont = Resources.font("DaxlinePro-ExtraBold.ttf", 36)
	self.buttonFont = Resources.font("DaxlinePro-ExtraBold.ttf", 24)

	return self
end

function ConfirmDialog:layout(width, height)
	local scale = math.min(width / config.menu.designWidth, height / config.menu.designHeight)
	self.width = width
	self.height = height

	local panelWidth = math.min(800 * scale, width * 0.52)
	local panelHeight = math.min(250 * scale, height * 0.48)
	local panelY = height - panelHeight * 1.1
	self.panel = {
		x = (width - panelWidth) / 2,
		y = panelY,
		width = panelWidth,
		height = panelHeight,
	}

	local buttonWidth = math.min(250 * scale, panelWidth * 0.32)
	local buttonHeight = math.min(76 * scale, panelHeight * 0.23)
	local gap = 34 * scale
	local startX = (width - buttonWidth * 2 - gap) / 2
	local buttonY = panelY + panelHeight * 0.60

	self.cancelButton.width = buttonWidth
	self.cancelButton.height = buttonHeight
	self.cancelButton.x = startX
	self.cancelButton.y = buttonY
	self.confirmButton.width = buttonWidth
	self.confirmButton.height = buttonHeight
	self.confirmButton.x = startX + buttonWidth + gap
	self.confirmButton.y = buttonY

	self.messageFont = Resources.font("DaxlinePro-ExtraBold.ttf", math.max(18, math.floor(34 * scale)))
	self.buttonFont = Resources.font("DaxlinePro-ExtraBold.ttf", math.max(14, math.floor(24 * scale)))
end

function ConfirmDialog:frameUpdate(frameDt, mouseX, mouseY)
	self.cancelButton.label = Localization.get("common", "cancel")
	self.confirmButton.label = Localization.get("common", "confirm")

	UINavigation.rows.updateHover(self, frameDt, mouseX, mouseY, {
		rows = self.rows,
	})
end

function ConfirmDialog:draw()
	local panel = self.panel
	love.graphics.setColor(0, 0, 0, config.lobby.overlayAlpha)
	love.graphics.rectangle("fill", 0, 0, self.width, self.height)

	love.graphics.setColor(PANEL)
	love.graphics.ellipse(
		"fill",
		panel.x + panel.width / 2,
		panel.y + panel.height / 2,
		panel.width / 2,
		panel.height / 2
	)
	love.graphics.setColor(PANEL_BORDER)
	love.graphics.setLineWidth(math.max(1, panel.height * 0.008))
	love.graphics.ellipse(
		"line",
		panel.x + panel.width / 2,
		panel.y + panel.height / 2,
		panel.width / 2,
		panel.height / 2
	)
	love.graphics.setLineWidth(1)

	love.graphics.setColor(TEXT)
	love.graphics.setFont(self.messageFont)
	love.graphics.printf(
		self.message,
		panel.x + panel.width * 0.18,
		panel.y + panel.height * 0.22,
		panel.width * 0.64,
		"center"
	)

	self.cancelButton:draw(self.buttonFont)
	self.confirmButton:draw(self.buttonFont)
	love.graphics.setColor(1, 1, 1, 1)
end

function ConfirmDialog:confirm()
	if self.onConfirm then
		self.onConfirm()
	end
end

function ConfirmDialog:cancel()
	if self.onCancel then
		self.onCancel()
	end
end

function ConfirmDialog:mousepressed(x, y, button)
	if button ~= 1 then
		return
	end
	UINavigation.rows.mousepressed(self, x, y, { rows = self.rows })
end

function ConfirmDialog:keypressed(key)
	UINavigation.rows.keypressed(self, key, {
		rows = self.rows,
		onEscape = function()
			self:cancel()
		end,
	})
end

return ConfirmDialog

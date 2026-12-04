local config = require("general")
local Button = require("src.ui.button")
local Localization = require("src.core.localization")
local Resources = require("src.core.resources")
local UINavigation = require("src.core.ui_navigation")

-- Small modal used by the lobby EXIT action. Cancel is the default focus so
-- a stray Enter cannot close the game.
local ConfirmDialog = {}
ConfirmDialog.__index = ConfirmDialog

function ConfirmDialog.new(message, onConfirm, onCancel)
	local self = setmetatable({}, ConfirmDialog)

	self.message = message
	self.onConfirm = onConfirm
	self.onCancel = onCancel

	self.confirmButton = Button.new({
		label = "",
		action = function()
			self:confirm()
		end,
		style = config.ui.button,
	})

	self.cancelButton = Button.new({
		label = "",
		action = function()
			self:cancel()
		end,
		style = config.ui.button,
	})

	self.focusButtons = { self.cancelButton, self.confirmButton }
	self.rows = { self.focusButtons }
	self.selectedRow = 1
	self.selectedCol = 1
	self.keyboardNav = false

	self.messageFont = Resources.font(config.menu.buttonFontSize)
	self.buttonFont = Resources.font(config.menu.subtitleFontSize)

	return self
end

function ConfirmDialog:layout(width, height)
	local scale = math.min(width / config.menu.designWidth, height / config.menu.designHeight)

	self.width = width
	self.height = height

	local panelWidth = math.min(640 * scale, width - 80 * scale)
	local panelHeight = 280 * scale

	self.panel = {
		x = (width - panelWidth) / 2,
		y = (height - panelHeight) / 2,
		width = panelWidth,
		height = panelHeight,
	}

	local buttonWidth = 180 * scale
	local buttonHeight = 54 * scale
	local gap = 20 * scale
	local totalWidth = buttonWidth * 2 + gap
	local startX = (width - totalWidth) / 2
	local buttonY = self.panel.y + self.panel.height - buttonHeight - 38 * scale

	self.cancelButton.width = buttonWidth
	self.cancelButton.height = buttonHeight
	self.cancelButton.x = startX
	self.cancelButton.y = buttonY

	self.confirmButton.width = buttonWidth
	self.confirmButton.height = buttonHeight
	self.confirmButton.x = startX + buttonWidth + gap
	self.confirmButton.y = buttonY

	self.messageFont = Resources.font(math.max(14, math.floor(28 * scale)))
	self.buttonFont = Resources.font(math.max(12, math.floor(18 * scale)))
end

function ConfirmDialog:frameUpdate(frameDt, mouseX, mouseY)
	self.cancelButton.label = Localization.get("common", "cancel")
	self.confirmButton.label = Localization.get("common", "confirm")

	UINavigation.rows.updateHover(self, frameDt, mouseX, mouseY, {
		rows = self.rows,
	})
end

function ConfirmDialog:draw()
	local colors = config.ui.colors
	local panel = self.panel

	love.graphics.setColor(0, 0, 0, config.lobby.overlayAlpha)
	love.graphics.rectangle("fill", 0, 0, self.width, self.height)

	love.graphics.setColor(colors.panel)
	love.graphics.rectangle("fill", panel.x, panel.y, panel.width, panel.height)

	love.graphics.setColor(colors.border)
	love.graphics.rectangle("line", panel.x, panel.y, panel.width, panel.height)

	love.graphics.setColor(colors.text)
	love.graphics.setFont(self.messageFont)
	love.graphics.printf(
		self.message,
		panel.x + 32,
		panel.y + 54,
		panel.width - 64,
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

	UINavigation.rows.mousepressed(self, x, y, {
		rows = self.rows,
	})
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

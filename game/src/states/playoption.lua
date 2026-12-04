local config = require("general")
local gameplay = require("data.gameplay")

local Button = require("src.ui.button")
local Localization = require("src.core.localization")
local Resources = require("src.core.resources")
local Settings = require("src.core.settings")
local UIScale = require("src.core.ui_scale")
local UINavigation = require("src.core.ui_navigation")

local MAP_SLOTS = 4

local PlayOption = {}
PlayOption.__index = PlayOption

local function availableByID(buttons, id)
	for _, button in ipairs(buttons) do
		if button.available and button.id == id then
			return button
		end
	end
end

local function firstAvailable(buttons)
	for _, button in ipairs(buttons) do
		if button.available then
			return button
		end
	end
end

local function drawLock(x, y, size, color)
	love.graphics.setColor(color)
	love.graphics.rectangle("line", x, y + size * 0.45, size, size * 0.55)
	love.graphics.line(
		x + size * 0.20,
		y + size * 0.45,
		x + size * 0.20,
		y + size * 0.22,
		x + size * 0.80,
		y + size * 0.22,
		x + size * 0.80,
		y + size * 0.45
	)
end

function PlayOption.new(settings, callbacks)
	local self = setmetatable({}, PlayOption)

	self.settings = settings
	self.callbacks = callbacks or {}

	self.modeButtons = {}
	self.mapButtons = {}
	self.modeFocus = {}
	self.mapFocus = {}

	self.selectedRow = 0
	self.selectedCol = 0
	self.keyboardNav = false

	self.titleFont = Resources.font(config.menu.titleFontSize)
	self.buttonFont = Resources.font(config.menu.buttonFontSize)
	self.smallFont = Resources.font(config.menu.subtitleFontSize)

	self:createModeButtons()
	self:createMapButtons()

	self.backButton = Button.new({
		label = "",
		action = function()
			self:close()
		end,
		style = config.ui.button,
	})

	self.startButton = Button.new({
		label = "",
		action = function()
			self:start()
		end,
		style = config.ui.button,
	})

	self.actionButtons = { self.backButton, self.startButton }
	self.rows = {}

	if #self.modeFocus > 0 then
		table.insert(self.rows, self.modeFocus)
	end

	if #self.mapFocus > 0 then
		table.insert(self.rows, self.mapFocus)
	end

	table.insert(self.rows, self.actionButtons)

	self:resolveSelections()
	self:layout()

	return self
end

function PlayOption:createModeButtons()
	for _, mode in ipairs(gameplay.modes) do
		local button = Button.new({
			label = "",
			style = config.ui.button,
			dimmed = not mode.available,
		})

		button.kind = "mode"
		button.id = mode.id
		button.labelKey = mode.labelKey
		button.available = mode.available == true
		button.locked = mode.locked == true

		if button.available then
			local modeID = mode.id
			button.action = function()
				self:selectMode(modeID)
			end
			table.insert(self.modeFocus, button)
		end

		table.insert(self.modeButtons, button)
	end
end

function PlayOption:createMapButtons()
	for _, map in ipairs(gameplay.maps) do
		local button = Button.new({
			label = "",
			style = config.ui.button,
			dimmed = not map.available,
		})

		button.kind = "map"
		button.id = map.id
		button.labelKey = map.labelKey
		button.descriptionKey = map.descriptionKey
		button.available = map.available == true
		button.locked = map.locked == true

		if map.preview then
			button.preview = Resources.image(map.preview)
		end

		if button.available then
			local mapID = map.id
			button.action = function()
				self:selectMap(mapID)
			end
			table.insert(self.mapFocus, button)
		end

		table.insert(self.mapButtons, button)
	end

	-- Empty slots keep the grid structure visible while real map definitions
	-- do not exist yet. They are labels, not invented maps.
	for _ = #self.mapButtons + 1, MAP_SLOTS do
		local button = Button.new({
			label = "",
			style = config.ui.button,
			dimmed = true,
		})

		button.kind = "map"
		button.placeholder = true
		button.available = false

		table.insert(self.mapButtons, button)
	end
end

function PlayOption:resolveSelections()
	local mode = availableByID(self.modeFocus, self.settings.play.gamemode)
		or availableByID(self.modeFocus, gameplay.defaultMode)
		or firstAvailable(self.modeFocus)

	local map = availableByID(self.mapFocus, self.settings.play.map)
		or availableByID(self.mapFocus, gameplay.defaultMap)
		or firstAvailable(self.mapFocus)

	if mode then
		self.settings.play.gamemode = mode.id
	end

	if map then
		self.settings.play.map = map.id
	end

	self:syncChoices()

	self.initialRow = 1
	self.initialCol = 1

	if #self.rows > 0 then
		for index, button in ipairs(self.rows[1]) do
			if button.chosen then
				self.initialCol = index
				break
			end
		end
	end
end

function PlayOption:syncChoices()
	for _, button in ipairs(self.modeButtons) do
		button.chosen = button.available and button.id == self.settings.play.gamemode
	end

	for _, button in ipairs(self.mapButtons) do
		button.chosen = button.available and button.id == self.settings.play.map
	end
end

function PlayOption:selectMode(id)
	if self.settings.play.gamemode == id then
		self:syncChoices()
		return
	end

	self.settings.play.gamemode = id
	self:syncChoices()
	Settings.save(self.settings)
end

function PlayOption:selectMap(id)
	if self.settings.play.map == id then
		self:syncChoices()
		return
	end

	self.settings.play.map = id
	self:syncChoices()
	Settings.save(self.settings)
end

function PlayOption:chooseItem(item)
	if not item or not item.available then
		return
	end

	if item.kind == "mode" then
		self:selectMode(item.id)
	elseif item.kind == "map" then
		self:selectMap(item.id)
	end
end

function PlayOption:close()
	Settings.save(self.settings)

	if self.callbacks.onClose then
		self.callbacks.onClose()
	end
end

function PlayOption:start()
	Settings.save(self.settings)

	if self.callbacks.onStart then
		self.callbacks.onStart(self.settings.play)
	end
end

function PlayOption:layout()
	local width, height = UIScale.size(self.settings)
	local scale = math.min(width / config.menu.designWidth, height / config.menu.designHeight)

	self.width = width
	self.height = height
	self.scale = scale

	local margin = 120 * scale
	local contentWidth = width - margin * 2

	local function font(size)
		return Resources.font(math.max(12, math.floor(size * scale)))
	end

	self.titleFont = font(44)
	self.sectionFont = font(22)
	self.buttonFont = font(20)
	self.smallFont = font(15)
	self.actionFont = font(20)

	self.titleY = 124 * scale
	self.modeLabelY = 166 * scale
	self.modeY = 202 * scale
	self.modeHeight = 76 * scale
	self.mapLabelY = 324 * scale
	self.mapY = 360 * scale
	self.mapGap = 18 * scale
	self.mapColumns = math.max(MAP_SLOTS, #self.mapButtons)
	self.mapWidth = (contentWidth - self.mapGap * (self.mapColumns - 1)) / self.mapColumns
	self.mapHeight = 250 * scale
	self.margin = margin

	local modeGap = 16 * scale
	local modeCount = #self.modeButtons
	local modeWidth = modeCount > 0 and math.min(240 * scale, (contentWidth - modeGap * (modeCount - 1)) / modeCount)
		or 0
	local modeTotalWidth = modeCount * modeWidth + math.max(0, modeCount - 1) * modeGap
	local modeStartX = (width - modeTotalWidth) / 2

	for index, button in ipairs(self.modeButtons) do
		button.width = modeWidth
		button.height = self.modeHeight
		button.x = modeStartX + (index - 1) * (modeWidth + modeGap)
		button.y = self.modeY
	end

	for index, button in ipairs(self.mapButtons) do
		button.width = self.mapWidth
		button.height = self.mapHeight
		button.x = margin + (index - 1) * (self.mapWidth + self.mapGap)
		button.y = self.mapY
	end

	local actionWidth = 260 * scale
	local actionHeight = 58 * scale
	-- Clear the lobby's bottom navigation bar; this interface is an overlay.
	local actionY = height - config.lobby.navBarHeight * scale - config.lobby.overlayFooterGap * scale - actionHeight

	self.backButton.width = actionWidth
	self.backButton.height = actionHeight
	self.backButton.x = margin
	self.backButton.y = actionY

	self.startButton.width = actionWidth
	self.startButton.height = actionHeight
	self.startButton.x = width - margin - actionWidth
	self.startButton.y = actionY

	self.statusY = actionY - 44 * scale
end

function PlayOption:frameUpdate(frameDt, mouseX, mouseY)
	self.titleText = Localization.get("play", "title")
	self.gameModeText = Localization.get("play", "gameMode")
	self.mapSelectionText = Localization.get("play", "mapSelection")
	self.backButton.label = Localization.get("play", "backToLobby")
	self.startButton.label = Localization.get("play", "startGame")
	self.lockedText = Localization.get("common", "locked")
	self.unavailableText = Localization.get("common", "unavailable")

	for _, button in ipairs(self.modeButtons) do
		button.label = Localization.get("play", button.labelKey)
	end

	for _, button in ipairs(self.mapButtons) do
		button.label = ""

		if not button.placeholder then
			button.mapName = Localization.get("play", button.labelKey)

			if button.descriptionKey then
				button.mapDescription = Localization.get("play", button.descriptionKey)
			end
		end
	end

	UINavigation.rows.updateHover(self, frameDt, mouseX, mouseY, {
		rows = self.rows,
	})
end

function PlayOption:draw()
	local colors = config.ui.colors
	local border = colors.border
	local scale = self.scale

	love.graphics.setColor(0, 0, 0, config.lobby.overlayAlpha)
	love.graphics.rectangle("fill", 0, 0, self.width, self.height)

	love.graphics.setColor(colors.text)
	love.graphics.setFont(self.titleFont)
	love.graphics.printf(self.titleText, 0, self.titleY, self.width, "center")

	love.graphics.setFont(self.sectionFont)
	love.graphics.printf(self.gameModeText, self.margin, self.modeLabelY, self.width - self.margin * 2, "left")

	love.graphics.setColor(border)
	love.graphics.line(
		self.margin,
		self.modeLabelY + self.sectionFont:getHeight() + 8 * scale,
		self.width - self.margin,
		self.modeLabelY + self.sectionFont:getHeight() + 8 * scale
	)

	for _, button in ipairs(self.modeButtons) do
		button:draw(self.buttonFont)

		if button.locked then
			drawLock(button.x + button.width - 22 * scale, button.y + 11 * scale, 11 * scale, colors.muted)

			if scale >= 0.7 then
				love.graphics.setColor(colors.muted)
				love.graphics.setFont(self.smallFont)
				love.graphics.printf(
					self.lockedText,
					button.x,
					button.y + button.height - self.smallFont:getHeight() - 7 * scale,
					button.width,
					"center"
				)
			end
		end
	end

	love.graphics.setColor(colors.text)
	love.graphics.setFont(self.sectionFont)
	love.graphics.printf(self.mapSelectionText, self.margin, self.mapLabelY, self.width - self.margin * 2, "left")

	love.graphics.setColor(border)
	love.graphics.line(
		self.margin,
		self.mapLabelY + self.sectionFont:getHeight() + 8 * scale,
		self.width - self.margin,
		self.mapLabelY + self.sectionFont:getHeight() + 8 * scale
	)

	for _, button in ipairs(self.mapButtons) do
		button:draw(self.buttonFont)

		if not button.placeholder then
			local inset = 8 * scale
			local previewX = button.x + inset
			local previewY = button.y + inset
			local previewWidth = button.width - inset * 2
			local previewHeight = button.height - 64 * scale

			love.graphics.setColor(0.025, 0.028, 0.030, 0.9)
			love.graphics.rectangle("fill", previewX, previewY, previewWidth, previewHeight)

			love.graphics.setColor(border)
			love.graphics.rectangle("line", previewX, previewY, previewWidth, previewHeight)

			if button.preview then
				local image = button.preview
				local fit = math.min(previewWidth / image:getWidth(), previewHeight / image:getHeight())
				local drawWidth = image:getWidth() * fit
				local drawHeight = image:getHeight() * fit

				love.graphics.setColor(1, 1, 1, 1)
				love.graphics.draw(
					image,
					previewX + (previewWidth - drawWidth) / 2,
					previewY + (previewHeight - drawHeight) / 2,
					0,
					fit,
					fit
				)
			else
				love.graphics.setColor(colors.muted)
				love.graphics.setFont(self.titleFont)
				love.graphics.printf(
					"?",
					previewX,
					previewY + (previewHeight - self.titleFont:getHeight()) / 2,
					previewWidth,
					"center"
				)
			end

			love.graphics.setColor(colors.text)
			love.graphics.setFont(self.buttonFont)
			love.graphics.printf(
				button.mapName or "",
				button.x + inset,
				button.y + button.height - 52 * scale,
				button.width - inset * 2,
				"center"
			)

			if button.locked then
				drawLock(button.x + button.width - 22 * scale, button.y + 18 * scale, 11 * scale, colors.muted)

				love.graphics.setColor(colors.muted)
				love.graphics.setFont(self.smallFont)
				love.graphics.printf(
					self.lockedText,
					button.x + inset,
					button.y + button.height - 30 * scale,
					button.width - inset * 2,
					"center"
				)
			elseif not button.available then
				love.graphics.setColor(colors.muted)
				love.graphics.setFont(self.smallFont)
				love.graphics.printf(
					self.unavailableText,
					button.x + inset,
					button.y + button.height - 30 * scale,
					button.width - inset * 2,
					"center"
				)
			elseif button.mapDescription then
				love.graphics.setColor(colors.muted)
				love.graphics.setFont(self.smallFont)
				love.graphics.printf(
					button.mapDescription,
					button.x + inset,
					button.y + button.height - 30 * scale,
					button.width - inset * 2,
					"center"
				)
			end
		else
			love.graphics.setColor(colors.muted)
			love.graphics.setFont(self.smallFont)
			love.graphics.printf(
				self.unavailableText,
				button.x,
				button.y + (button.height - self.smallFont:getHeight()) / 2,
				button.width,
				"center"
			)
		end
	end

	self.backButton:draw(self.actionFont)
	self.startButton:draw(self.actionFont)

	love.graphics.setColor(1, 1, 1, 1)
end

function PlayOption:mousepressed(x, y, button)
	if button ~= 1 then
		return
	end

	UINavigation.rows.mousepressed(self, x, y, {
		rows = self.rows,
	})
end

function PlayOption:keypressed(key)
	UINavigation.rows.keypressed(self, key, {
		rows = self.rows,
		initialRow = self.initialRow,
		initialCol = self.initialCol,
		onMove = function(state, _, _, item)
			state:chooseItem(item)
		end,
		onEscape = function(state)
			state:close()
		end,
	})
end

return PlayOption

local config = require("general")
local Button = require("src.ui.button")
local Selector = require("src.ui.selector")
local Slider = require("src.ui.slider")

local Localization = require("src.core.localization")
local Settings = require("src.core.settings")
local Resources = require("src.core.resources")
local UIScale = require("src.core.ui_scale")
local UINavigation = require("src.core.ui_navigation")
local ControlBindings = require("src.gameplay.control_bindings")

-- BUG FIX: the selector used { 0, 1, 2 } but LÖVE's adaptive VSync is -1.
-- Value 2 printed "ADAPTIVE" in the UI while the driver got an invalid mode.
local VSYNC_VALUES = { 0, 1, -1 }
local VSYNC_LABEL_KEYS = { "off", "on", "adaptive" }
local JUMP_MECHANICS = { "simple", "advanced" }
local COLORS = config.ui.colors

-- Footer button sizing and placement: adjust these values to reposition them.
local FOOTER_BUTTON_WIDTH = 500
local FOOTER_BUTTON_HEIGHT = 92
local FOOTER_BUTTON_SIDE_MARGIN = 0.02
local FOOTER_BUTTON_BOTTOM_MARGIN = 5
local FOOTER_OVERLAY_BOTTOM_MARGIN = config.lobby.navBarHeight + config.lobby.overlayFooterGap - 60

local TAB_STYLE = {
	background = { 0, 0, 0, 0 },
	hover = { 0.95, 0.52, 0.14, 0.16 },
	selected = COLORS.orange,
	border = COLORS.orange,
	accent = COLORS.orange,
	pressed = COLORS.red,
	text = COLORS.text,
	mutedText = COLORS.muted,
	selectedAmount = 1,
	selectedAlpha = 0.3,
	focusOnly = true,
	focusAlpha = 1,
}

local FOOTER_STYLE = {
	background = { 0.48, 0.10, 0.09, 1 },
	hover = { 0.72, 0.16, 0.13, 1 },
	selected = COLORS.red,
	border = COLORS.red,
	accent = { 1, 0.58, 0.50, 1 },
	pressed = { 0.55, 0.08, 0.07, 1 },
	text = { 1, 0.94, 0.90, 1 },
	mutedText = COLORS.muted,
	selectedAmount = 1,
	focusAlpha = 1,
}

local BACK_STYLE = {
	background = { 0.07, 0.20, 0.42, 1 },
	hover = { 0.12, 0.34, 0.68, 1 },
	selected = { 0.12, 0.34, 0.68, 1 },
	border = { 0.28, 0.52, 0.88, 1 },
	accent = { 0.42, 0.66, 1, 1 },
	pressed = { 0.05, 0.14, 0.32, 1 },
	text = { 0.94, 0.97, 1, 1 },
	mutedText = COLORS.muted,
	selectedAmount = 1,
}

local CONTROL_STYLE = {
	background = { 0, 0, 0, 0 },
	selected = { 0, 0, 0, 0 },
	border = { 0, 0, 0, 0 },
	accent = { 0, 0, 0, 0 },
	selectedText = COLORS.text,
	text = COLORS.text,
	track = COLORS.border,
	fill = COLORS.orange,
}

local function vsyncIndex(value)
	for i, candidate in ipairs(VSYNC_VALUES) do
		if candidate == value then
			return i
		end
	end

	-- Old settings.txt files can still contain the buggy value 2.
	return 2 -- treat as "on" instead of breaking the selector
end

local Options = {}
Options.__index = Options

local ControlRow = {}
ControlRow.__index = ControlRow

function ControlRow.new(options)
	return setmetatable(options, ControlRow)
end

function ControlRow:contains(x, y)
	return x >= self.x and x <= self.x + self.width and y >= self.y and y <= self.y + self.height
end

function ControlRow:keypressed() end

function ControlRow:mousepressed()
	self.beginCapture(self.action)
end

local function drawLabelledValue(row, font, rightText)
	love.graphics.setFont(font)
	love.graphics.setColor(COLORS.text)
	love.graphics.printf(
		row.label or Localization.get("options", row.labelKey),
		row.x + 24,
		row.y + (row.height - font:getHeight()) / 2,
		row.width * 0.48,
		"left"
	)
	love.graphics.printf(
		rightText,
		row.x + row.width * 0.52,
		row.y + (row.height - font:getHeight()) / 2,
		row.width * 0.45 - 24,
		"right"
	)
end

function ControlRow:draw(font)
	local rightText
	if self.isCapturing and self.isCapturing(self.action) then
		rightText = Localization.get("options", "pressInput")
	elseif self.valueText then
		rightText = self.valueText()
	else
		local values = ControlBindings.get(self.action)
		local formatted = {}
		for _, binding in ipairs(values) do
			formatted[#formatted + 1] = ControlBindings.format(binding)
		end
		rightText = #formatted > 0 and table.concat(formatted, "  /  ") or Localization.get("options", "noKey")
	end

	drawLabelledValue(self, font, rightText)
end

function Options.new(settings, opts)
	local self = setmetatable({}, Options)
	self.ready = false
	self.settings = settings

	-- Backward compatible:
	--   Options.new(settings, function() ... end)          -- old state usage
	--   Options.new(settings, { onClose=..., asOverlay=... }) -- overlay/context usage
	if type(opts) == "function" then
		opts = { onClose = opts }
	end
	opts = opts or {}

	self.onClose = opts.onClose
	self.onJumpMechanicChange = opts.onJumpMechanicChange
	self.asOverlay = opts.asOverlay == true

	-- ui_navigation.areas calls state:returnToMenu() on Escape.
	self.returnToMenu = function()
		self:close()
	end

	self.categories = { "preferences", "graphics", "audio", "controls" }
	self.categoryIndex = 1
	self.controlIndex = 1
	self.footerIndex = 1
	self.focusArea = "tabs"

	self.titleFont = Resources.font("DaxlinePro-ExtraBold.ttf", 72)
	self.buttonFont = Resources.font(config.menu.buttonFontSize + 4)
	self.smallFont = Resources.font(config.menu.subtitleFontSize + 4)
	self.footerFont = Resources.font(config.menu.buttonFontSize + 1)
	self.controlTitleFont = Resources.font("DaxlinePro-ExtraBold.ttf", 36)

	self:createControls()

	return self
end

-- CONTROLS

function Options:createControls()
	self.tabs = {}

	for _, category in ipairs(self.categories) do
		table.insert(
			self.tabs,
			Button.new({
				label = category,
				style = TAB_STYLE,
				action = function()
					UINavigation.areas.setCategory(self, category)
				end,
			})
		)
	end

	-- Preferences
	self.languageSelector = Selector.new({
		label = "",
		values = config.language.available,
		index = 1,
		width = 680,
		onChange = function(value)
			Localization.setLanguage(value)
			self.settings.language = value

			self.languageSelector.displayValue = Localization.get("options", "lang")
		end,
	})
	self.languageSelector.displayValue = Localization.get("options", "lang")
	self.fullscreenSelector = Selector.new({
		label = "",
		values = { false, true },
		index = self.settings.fullscreen and 2 or 1,
		width = 480,
		onChange = function(value)
			self:changeFullscreen(value)
		end,
	})
	local scaleValues = {}
	for value = 0, 100, 1 do
		table.insert(scaleValues, value)
	end
	self.menuScaleSlider = Slider.new({
		label = "",
		value = self.settings.menuScale,
		values = scaleValues,
		valueSuffix = "%",
		width = 580,
		height = 48,
		onChange = function(value)
			self.settings.menuScale = value

			if self.ready then
				self:layout()
			end
		end,
	})
	self.fpsCounterSelector = Selector.new({
		label = "",
		values = { false, true },
		index = self.settings.showFPS and 2 or 1,
		width = 580,
		onChange = function(value)
			self.settings.showFPS = value
		end,
	})

	self.fpsLimitSlider = Slider.new({
		label = "",
		value = self.settings.fpsLimit,
		values = { 5, 15, 24, 30, 60, 120, 144, 180, 240, 0 },
		valueSuffix = " FPS",
		width = 580,
		height = 48,
		onChange = function(value)
			self.settings.fpsLimit = value
		end,
	})

	-- Graphics
	self.resolutionSelector = Selector.new({
		label = "",
		values = config.window.resolutions,
		width = (config.menu.buttonWidth * 3) - 20,
		onChange = function(value)
			self:changeResolution(value)
		end,
	})

	self.vsyncSelector = Selector.new({
		label = "",
		values = VSYNC_VALUES,
		width = 680,
		onChange = function(value)
			self:changeVsync(value)
		end,
	})

	-- Audio
	self.masterSlider = Slider.new({
		label = "",
		value = self.settings.masterVolume,
		min = 0,
		max = 1,
		step = 0.05,
		width = 380,
		height = 64,
		onChange = function(value)
			self.settings.masterVolume = value
			love.audio.setVolume(value)
		end,
	})

	self.sfxSlider = Slider.new({
		label = "",
		value = self.settings.sfxVolume,
		min = 0,
		max = 1,
		step = 0.05,
		width = 380,
		onChange = function(value)
			self.settings.sfxVolume = value
		end,
	})

	self.musicSlider = Slider.new({
		label = "",
		value = self.settings.musicVolume,
		min = 0,
		max = 1,
		step = 0.05,
		width = 380,
		height = 64,
		onChange = function(value)
			self.settings.musicVolume = value
		end,
	})

	self.jumpMechanicSelector = Selector.new({
		label = "",
		values = JUMP_MECHANICS,
		index = 1,
		width = 680,
		onChange = function(value)
			self.settings.jumpMechanic = value
			Settings.save(self.settings)

			if self.onJumpMechanicChange then
				self.onJumpMechanicChange(value)
			end
		end,
	})

	-- Controls-tab rows show the label left and the value right. The shared
	-- Selector centres both, so give only this instance the row layout.
	self.jumpMechanicSelector.draw = function(selector, font)
		drawLabelledValue(
			selector,
			font,
			selector.displayValue or tostring(selector:getValue())
		)
	end

	for _, selector in ipairs({
		self.languageSelector,
		self.fullscreenSelector,
		self.fpsCounterSelector,
		self.resolutionSelector,
		self.vsyncSelector,
		self.jumpMechanicSelector,
	}) do
		selector.height = self.masterSlider.height
	end

	for _, control in ipairs({
		self.languageSelector,
		self.fullscreenSelector,
		self.menuScaleSlider,
		self.fpsCounterSelector,
		self.fpsLimitSlider,
		self.resolutionSelector,
		self.vsyncSelector,
		self.masterSlider,
		self.sfxSlider,
		self.musicSlider,
		self.jumpMechanicSelector,
	}) do
		control.style = CONTROL_STYLE
	end

	local controlActions = {
		{ action = "left", labelKey = "moveLeft" },
		{ action = "right", labelKey = "moveRight" },
		{ action = "jumpUp", labelKey = "jumpUp" },
		{ action = "jumpOff", labelKey = "jumpOff" },
		{ action = "posture", labelKey = "posture" },
		{ action = "sprint", labelKey = "sprint" },
	}
	self.controlRows = {}
	for _, definition in ipairs(controlActions) do
		self.controlRows[#self.controlRows + 1] = ControlRow.new({
			action = definition.action,
			labelKey = definition.labelKey,
			beginCapture = function(action)
				self:startBindingCapture(action)
			end,
			isCapturing = function(action)
				return self.listeningAction == action
			end,
		})
	end

	self.controlRows[#self.controlRows + 1] = ControlRow.new({
		action = "jumpSwitcher",
		labelKey = "jumpSwitcher",
		beginCapture = function(action)
			self:startBindingCapture(action)
		end,
		isCapturing = function(action)
			return self.listeningAction == action
		end,
		valueText = function()
			local binding = self.settings.jumpSwitcher
			return binding
				and ControlBindings.format(binding)
				or Localization.get("options", "noKey")
		end,
	})
	self.listeningAction = nil

	-- The selector and binding rows share one navigation/layout list.
	self.controlWidgets = { self.jumpMechanicSelector }
	for _, row in ipairs(self.controlRows) do
		self.controlWidgets[#self.controlWidgets + 1] = row
	end

	-- One list per category. The navigation module moves between these;
	-- Options only owns the widgets and what their changes mean.
	self.controlPages = {
		{
			self.languageSelector,
			self.fullscreenSelector,
			self.fpsCounterSelector,
			self.menuScaleSlider,
			self.fpsLimitSlider,
		},
		{
			self.resolutionSelector,
			self.vsyncSelector,
		},
		{
			self.masterSlider,
			self.sfxSlider,
			self.musicSlider,
		},
		self.controlWidgets,
	}

	-- Footer buttons
	self.backButton = Button.new({
		label = "back",
		width = 500,
		height = 92,
		shape = "ellipse",
		style = BACK_STYLE,
		action = function()
			self:close()
		end,
	})

	self.resetButton = Button.new({
		label = "reset",
		width = 500,
		height = 92,
		shape = "ellipse",
		style = FOOTER_STYLE,
		action = function()
			ControlBindings.resetDefaults()
			local defaults = Settings.reset(config)

			for key, value in pairs(defaults) do
				self.settings[key] = value
			end
			-- nil keys are absent from pairs(), so clear the optional switcher.
			self.settings.jumpSwitcher = defaults.jumpSwitcher
			-- Restore language
			Localization.setLanguage(self.settings.language)
			-- Update language selector display
			self.languageSelector.displayValue = Localization.get("options", "lang")
			-- Reset also clears any charge left by the previous mechanic.
			if self.onJumpMechanicChange then
				self.onJumpMechanicChange(self.settings.jumpMechanic)
			end
			-- Restore audio
			love.audio.setVolume(self.settings.masterVolume)

			-- Restore FPS limit
			--config.window.fpsLimit = self.settings.fpsLimit

			-- Restore window settings
			local success = love.window.setMode(self.settings.width, self.settings.height, {
				fullscreen = self.settings.fullscreen,
				vsync = self.settings.vsync,
				resizable = config.window.resizable,
			})

			if success then
				self:syncControls()
				-- setMode fires love.resize -> Options:resize -> layout().
				-- syncControls() also reaches layout() through the menuScale
				-- slider's onChange. Calling layout() here was redundant.
				self.ready = true
			else
				print("Could not restore default window settings.")
			end
		end,
	})
	self.footerButtons = {
		self.backButton,
		self.resetButton,
	}

	self:syncControls()
	self:layout()
	self.ready = true
end

function Options:startBindingCapture(action)
	self.listeningAction = action
end

function Options:finishBindingCapture(binding)
	local action = self.listeningAction
	if not action then
		return
	end

	if action == "jumpSwitcher" then
		self.settings.jumpSwitcher = binding
		Settings.save(self.settings)
	else
		ControlBindings.add(action, binding)
	end

	self.listeningAction = nil
end

function Options:clearBindingCapture()
	local action = self.listeningAction
	if not action then
		return
	end

	if action == "jumpSwitcher" then
		self.settings.jumpSwitcher = nil
		Settings.save(self.settings)
	else
		ControlBindings.clear(action)
	end

	self.listeningAction = nil
end

function Options:syncControls()
	local jumpMechanic = self.settings.jumpMechanic
	if jumpMechanic ~= "simple" and jumpMechanic ~= "advanced" then
		jumpMechanic = "advanced"
		self.settings.jumpMechanic = jumpMechanic
	end

	for i, mechanic in ipairs(JUMP_MECHANICS) do
		if mechanic == jumpMechanic then
			self.jumpMechanicSelector.index = i
			break
		end
	end

	for i, language in ipairs(self.languageSelector.values) do
		if language == self.settings.language then
			self.languageSelector.index = i
			break
		end
	end

	self.fullscreenSelector.index = self.settings.fullscreen and 2 or 1

	self.fpsCounterSelector.index = self.settings.showFPS and 2 or 1
	self.fpsLimitSlider:setValue(self.settings.fpsLimit)

	local currentResolution = self.settings.width .. "x" .. self.settings.height

	for i, resolution in ipairs(self.resolutionSelector.values) do
		if resolution == currentResolution then
			self.resolutionSelector.index = i
			break
		end
	end

	self.vsyncSelector.index = vsyncIndex(self.settings.vsync)

	-- BUG FIX: Reset updated self.settings but left these widgets showing the
	-- old positions. Every setting needs to be copied back into its control.
	self.menuScaleSlider:setValue(self.settings.menuScale)
	self.masterSlider:setValue(self.settings.masterVolume)
	self.sfxSlider:setValue(self.settings.sfxVolume)
	self.musicSlider:setValue(self.settings.musicVolume)
end

-- NAVIGATION
-- All focus movement, activation and hover rules live in UINavigation.areas.
function Options:keypressed(key)
	if self.listeningAction then
		if key == "backspace" then
			self:clearBindingCapture()
		elseif key == "escape" then
			self.listeningAction = nil
		else
			self:finishBindingCapture(ControlBindings.key(key))
		end
		return
	end

	if self.focusArea == "controls" and self.categoryIndex == #self.categories then
		local control = UINavigation.areas.getControls(self)[self.controlIndex]

		if key == "return" or key == "kpenter" or key == "enter" then
			if control and control.beginCapture then
				control.beginCapture(control.action)
			elseif control and control.keypressed then
				-- Other Options selectors change with Enter; keep that here.
				control:keypressed("right")
			end
			return
		elseif key == "space" then
			-- Space is a gameplay key, not the Controls-tab activation key.
			return
		end
	end

	UINavigation.areas.keypressed(self, key)
end

function Options:joystickpressed(joystick, button)
	if self.listeningAction then
		self:finishBindingCapture(ControlBindings.joystick(joystick, button))
	end
end

function Options:joystickaxis(joystick, axis, value)
	-- Jump switcher keeps the requested keyboard/button convention; axes are
	-- continuous and would toggle every frame while held.
	if self.listeningAction == "jumpSwitcher" then
		return
	end

	if self.listeningAction and math.abs(value) >= 0.7 then
		self:finishBindingCapture(ControlBindings.axis(joystick, axis, value))
	end
end

-- SETTINGS

function Options:changeFullscreen(value)
	local success = love.window.setMode(self.settings.width, self.settings.height, {
		fullscreen = value,
		vsync = self.settings.vsync,
		resizable = config.window.resizable,
	})

	if success then
		self.settings.fullscreen = value
		self:layout()
	else
		print("Could not apply fullscreen setting.")
		self:syncControls()
	end
end

function Options:changeResolution(value)
	local width, height = value:match("^(%d+)x(%d+)$")

	width = tonumber(width)
	height = tonumber(height)

	if not width or not height then
		return
	end

	local success = love.window.setMode(width, height, {
		fullscreen = self.settings.fullscreen,
		vsync = self.settings.vsync,
		resizable = config.window.resizable,
	})

	if success then
		self.settings.width = width
		self.settings.height = height
		self:layout()
	else
		print("Could not apply resolution: " .. value)
		self:syncControls()
	end
end

function Options:changeVsync(value)
	local success = love.window.setMode(self.settings.width, self.settings.height, {
		fullscreen = self.settings.fullscreen,
		vsync = value,
		resizable = config.window.resizable,
	})

	if success then
		self.settings.vsync = value
	else
		print("Could not apply VSync setting.")
		self:syncControls()
	end
end

function Options:close()
	self.listeningAction = nil
	Settings.save(self.settings)

	if self.onClose then
		self.onClose()
	end
end

function Options:leave()
	Settings.save(self.settings)
end

-- POSITIONING

function Options:layout()
	local width, height = UIScale.size(self.settings)
	local scale = math.min(width / config.menu.designWidth, height / config.menu.designHeight)

	local margin = width * 0.05
	local spacing = width * 0.016
	local tabWidth = (width - margin * 2 - spacing * (#self.tabs - 1)) / #self.tabs
	local tabHeight = self.masterSlider.height + 100
	local startX = margin

	for i, button in ipairs(self.tabs) do
		button.width = tabWidth
		button.height = tabHeight
		button.x = startX + (i - 1) * (tabWidth + spacing)
		button.y = height * 0.14
	end

	local controls = {
		self.languageSelector,
		self.fullscreenSelector,
		self.menuScaleSlider,
		self.fpsCounterSelector,
		self.fpsLimitSlider,
		self.resolutionSelector,
		self.vsyncSelector,
		self.masterSlider,
		self.sfxSlider,
		self.musicSlider,
		self.jumpMechanicSelector,
	}

	for _, control in ipairs(controls) do
		control.width = width * 0.9
		control.x = (width - control.width) / 2
	end

	self.languageSelector.y = height * 0.36
	self.fullscreenSelector.y = height * 0.45
	self.menuScaleSlider.y = height * 0.63
	self.fpsCounterSelector.y = height * 0.54
	self.fpsLimitSlider.y = height * 0.72

	self.resolutionSelector.y = height * 0.48
	self.vsyncSelector.y = height * 0.62

	self.masterSlider.y = height * 0.43
	self.sfxSlider.y = height * 0.55
	self.musicSlider.y = height * 0.67

	-- Footer buttons. As an overlay, keep them clear of the lobby's bottom bar.
	local footerWidth = math.min(FOOTER_BUTTON_WIDTH, width * 0.44)
	local footerHeight = math.min(FOOTER_BUTTON_HEIGHT, height * 0.18)
	self.backButton.width = footerWidth
	self.backButton.height = footerHeight
	self.resetButton.width = footerWidth
	self.resetButton.height = footerHeight
	local sideMargin = width * FOOTER_BUTTON_SIDE_MARGIN
	local bottomMargin = FOOTER_BUTTON_BOTTOM_MARGIN
	if self.asOverlay then
		bottomMargin = FOOTER_OVERLAY_BOTTOM_MARGIN * scale
	end
	local footerY = height - footerHeight - bottomMargin

	self.backButton.x = sideMargin
	self.backButton.y = footerY

	self.resetButton.x = width - footerWidth - sideMargin
	self.resetButton.y = footerY

	local controlWidth = width * 0.9
	local controlX = (width - controlWidth) / 2
	local firstControlY = height * 0.355
	local controlGap = math.max(2, 8 * scale)
	local availableHeight = math.max(0, footerY - firstControlY - 12 * scale)
	local rowHeight = math.max(1, math.min(
		self.masterSlider.height,
		(availableHeight - controlGap * (#self.controlWidgets - 1)) / #self.controlWidgets
	))
	local controlStep = rowHeight + controlGap
	self.controlRowFont = Resources.font(math.max(14, math.floor(math.min(config.menu.subtitleFontSize + 4, rowHeight * 0.52))))
	for i, control in ipairs(self.controlWidgets) do
		control.width = controlWidth
		control.height = rowHeight
		control.x = controlX
		control.y = firstControlY + (i - 1) * controlStep
	end
end

-- UPDATE

-- COSMETICS ONLY. This was fixedUpdate(step) before; hold-repeat and hover
-- are UI, so they must use real frameDt and ignore gamespeed.
function Options:frameUpdate(frameDt, mouseX, mouseY)
	if mouseX == nil or mouseY == nil then
		local rawX, rawY = love.mouse.getPosition()
		mouseX, mouseY = UIScale.toLocal(rawX, rawY, self.settings)
	end

	-- Focus flags + hover easing are shared with every other screen.
	UINavigation.areas.updateHover(self, frameDt, mouseX, mouseY)

	-- Scale slider
	self.menuScaleSlider.label = Localization.get("options", "menuScale")

	if self.settings.menuScale == 100 then
		self.menuScaleSlider.displayValue = Localization.get("common", "auto")
	elseif self.settings.menuScale == 0 then
		self.menuScaleSlider.displayValue = Localization.get("common", "off")
	else
		self.menuScaleSlider.displayValue = tostring(self.settings.menuScale) .. "%"
	end

	-- Localized labels
	for _, button in ipairs(self.tabs) do
		button.label = Localization.get("options", button.labelKey)
	end

	self.languageSelector.label = Localization.get("options", "language")
	self.fullscreenSelector.label = Localization.get("options", "fullscreen")
	self.fpsCounterSelector.label = Localization.get("options", "fpsCounter")
	self.fpsLimitSlider.label = Localization.get("options", "fpsLimit")

	self.resolutionSelector.label = Localization.get("options", "resolution")
	self.vsyncSelector.label = Localization.get("options", "vsync")

	self.masterSlider.label = Localization.get("options", "masterVolume")
	self.sfxSlider.label = Localization.get("options", "sfxVolume")
	self.musicSlider.label = Localization.get("options", "musicVolume")
	self.jumpMechanicSelector.label = Localization.get("options", "jumpMechanic")
	self.jumpMechanicSelector.displayValue = Localization.get(
		"options",
		self.settings.jumpMechanic == "simple" and "simple" or "advanced"
	)

	self.controlTitle = Localization.get("options", "movement")

	self.backButton.label = Localization.get("options", "back")
	self.resetButton.label = Localization.get("options", "reset")

	-- Localized selector values
	self.fullscreenSelector.displayValue =
		Localization.get("common", self.fullscreenSelector:getValue() and "on" or "off")

	self.fpsCounterSelector.displayValue =
		Localization.get("common", self.fpsCounterSelector:getValue() and "on" or "off")

	self.vsyncSelector.displayValue =
		Localization.get("common", VSYNC_LABEL_KEYS[vsyncIndex(self.vsyncSelector:getValue())])
end

-- DRAW

function Options:draw()
	local width, height = UIScale.size(self.settings)

	local colors = config.ui.colors

	if self.asOverlay then
		love.graphics.setColor(0, 0, 0, config.lobby.overlayAlpha)
		love.graphics.rectangle("fill", 0, 0, width, height)
	else
		love.graphics.clear(0.035, 0.035, 0.045)
	end

	love.graphics.setFont(self.titleFont)
	love.graphics.setColor(colors.text)

	love.graphics.printf(Localization.get("options", "title"), 0, height * 0.025, width, "center")

	for _, button in ipairs(self.tabs) do
		button:draw(self.buttonFont)
	end

	if self.categoryIndex == #self.categories then
		love.graphics.setFont(self.controlTitleFont)
		love.graphics.setColor(colors.text)
		love.graphics.printf(self.controlTitle, 0, height * 0.315, width, "center")
	end

	for _, control in ipairs(UINavigation.areas.getControls(self)) do
		if control.selected then
			local y = control.y
			local rowHeight = control.height
			if
				control == self.menuScaleSlider
				or control == self.fpsLimitSlider
				or control == self.masterSlider
				or control == self.sfxSlider
				or control == self.musicSlider
			then
				y = y - 8
				rowHeight = rowHeight + 16
			end
			love.graphics.setColor(COLORS.orange[1], COLORS.orange[2], COLORS.orange[3], 0.3)
			love.graphics.rectangle("fill", 0, y, width, rowHeight, 12, 12)
		end
	end

	for _, control in ipairs(UINavigation.areas.getControls(self)) do
		control:draw(self.categoryIndex == #self.categories and self.controlRowFont or self.smallFont)
	end

	self.backButton:draw(self.footerFont)
	self.resetButton:draw(self.footerFont)

	love.graphics.setColor(1, 1, 1, 1)
end

-- MOUSE

function Options:mousepressed(x, y, button)
	self.listeningAction = nil
	UINavigation.areas.mousepressed(self, x, y, button)
end

function Options:resize()
	self:layout()
end

function Options:mousemoved(x, y, dx, dy)
	UINavigation.areas.mousemoved(self, x)
end

function Options:mousereleased(x, y, button)
	if button ~= 1 then
		return
	end

	UINavigation.areas.mousereleased(self)
end

return Options

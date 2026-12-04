local config = require("general")
local Button = require("src.ui.button")
local Selector = require("src.ui.selector")
local Slider = require("src.ui.slider")

local Localization = require("src.core.localization")
local Settings = require("src.core.settings")
local Resources = require("src.core.resources")
local UIScale = require("src.core.ui_scale")
local UINavigation = require("src.core.ui_navigation")

-- BUG FIX: the selector used { 0, 1, 2 } but LÖVE's adaptive VSync is -1.
-- Value 2 printed "ADAPTIVE" in the UI while the driver got an invalid mode.
local VSYNC_VALUES = { 0, 1, -1 }
local VSYNC_LABEL_KEYS = { "off", "on", "adaptive" }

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
	self.asOverlay = opts.asOverlay == true

	-- ui_navigation.areas calls state:returnToMenu() on Escape.
	self.returnToMenu = function()
		self:close()
	end

	self.categories = { "preferences", "graphics", "audio" }
	self.categoryIndex = 1
	self.controlIndex = 1
	self.footerIndex = 1
	self.focusArea = "tabs"

	self.titleFont = Resources.font(config.menu.titleFontSize)
	self.buttonFont = Resources.font(config.menu.buttonFontSize)
	self.smallFont = Resources.font(config.menu.subtitleFontSize)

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
		height = 48,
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
		height = 48,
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
		height = 48,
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
		height = 48,
		onChange = function(value)
			self:changeResolution(value)
		end,
	})

	self.vsyncSelector = Selector.new({
		label = "",
		values = VSYNC_VALUES,
		width = 680,
		height = 48,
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
		onChange = function(value)
			self.settings.musicVolume = value
		end,
	})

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
	}

	-- Footer buttons
	self.backButton = Button.new({
		label = "back",
		width = 420,
		height = 48,
		action = function()
			self:close()
		end,
	})

	self.resetButton = Button.new({
		label = "reset",
		width = 420,
		height = 48,
		action = function()
			local defaults = Settings.reset(config)

			for key, value in pairs(defaults) do
				self.settings[key] = value
			end
			-- Restore language
			Localization.setLanguage(self.settings.language)
			-- Update language selector display
			self.languageSelector.displayValue = Localization.get("options", "lang")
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

function Options:syncControls()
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
	UINavigation.areas.keypressed(self, key)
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

	local tabWidth = 230
	local tabHeight = 152
	local spacing = 32

	local totalWidth = #self.tabs * tabWidth + (#self.tabs - 1) * spacing
	local startX = (width - totalWidth) / 2

	for i, button in ipairs(self.tabs) do
		button.width = tabWidth
		button.height = tabHeight
		button.x = startX + (i - 1) * (tabWidth + spacing)
		button.y = height * 0.15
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
	}

	for _, control in ipairs(controls) do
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
	local footerOffset = 35

	if self.asOverlay then
		local scale = math.min(width / config.menu.designWidth, height / config.menu.designHeight)
		footerOffset = config.lobby.navBarHeight * scale + config.lobby.overlayFooterGap * scale
	end

	self.backButton.x = 40
	self.backButton.y = height - self.backButton.height - footerOffset

	self.resetButton.x = width - self.resetButton.width - 40
	self.resetButton.y = height - self.resetButton.height - footerOffset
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

	local colors = config.menu

	if self.asOverlay then
		love.graphics.setColor(0, 0, 0, config.lobby.overlayAlpha)
		love.graphics.rectangle("fill", 0, 0, width, height)
	else
		love.graphics.clear(0.035, 0.035, 0.045)
	end

	love.graphics.setFont(self.titleFont)
	love.graphics.setColor(colors.textColor)

	love.graphics.printf(Localization.get("options", "title"), 0, height * 0.05, width, "center")

	for _, button in ipairs(self.tabs) do
		button:draw(self.buttonFont)
	end

	for _, control in ipairs(UINavigation.areas.getControls(self)) do
		control:draw(self.smallFont)
	end

	self.backButton:draw(self.smallFont)
	self.resetButton:draw(self.smallFont)

	love.graphics.setColor(1, 1, 1, 1)
end

-- MOUSE

function Options:mousepressed(x, y, button)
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

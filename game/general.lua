local config = {}

config.window = {
	--title = "Project Zero",
	width = 1280,
	height = 720,
	minWidth = 800,
	minHeight = 450,
	resizable = true,
	vsync = 1,
	fullscreen = true,
	fpsLimit = 144,
	showFPS = false,
	resolutions = {
		"800x600",
		"1024x768",
		"1280x720",
		"1366x768",
		"1600x900",
		"1920x1080",
	},
}

config.language = {
	default = "en",
	-- Everything language-related reads this one list:
	-- Menu flag button, Options selector and toggleLanguage().
	available = { "en", "ua", "pl", "test" },
}

config.controls = {
	-- Player movement bindings are defaults. User changes are stored separately
	-- in controls.txt and reset back to this table from the Options menu.
	movement = {
		left = { "key:a", "key:left" },
		right = { "key:d", "key:right" },
		jumpUp = { "key:space", "key:up" },
		jumpOff = { "key:down", "key:s" },
		posture = { "key:lctrl", "key:rctrl" },
		sprint = { "key:lshift", "key:rshift" },
	},
}

config.menu = {
	--title = "PROJECT ZERO",
	--subtitle = "IN PROGRESS",

	buttonWidth = 350,
	buttonHeight = 55,
	buttonSpacing = 30,

	buttonFontSize = 28,
	titleFontSize = 48,
	subtitleFontSize = 20,
	creditsFontSize = 24,
	creditsScrollSpeed = 45,
	-- Growth per second while Enter is held.
	-- 3 means 3x after 1s, 9x after 2s, 27x after 3s (exponential).
	creditsSpeedMultiplier = 3,
	-- Safety cap: 64x * 45 px/s = 2880 px/s, still readable between wraps.
	creditsMaxSpeedFactor = 64,
	creditsTitleGap = 36,

	buttonBackground = { 0.02, 0.02, 0.025, 1 },
	buttonHover = { 0.18, 0.02, 0.23, 1 },
	buttonBorder = { 0.30, 0.30, 0.34, 1 },

	textColor = { 0.92, 0.92, 0.95, 1 },
	mutedColor = { 0.48, 0.48, 0.55, 1 },

	hoverSpeed = 10,
	--scaling
	menuScale = 100,
	designWidth = 1920,
	designHeight = 1080,
}

config.play = {
	-- Sentinels used when no explicit game mode or map is selected.
	defaultMode = "random",
	defaultMap = "random",
}

-- Default jump mechanic; a nil switcher disables in-game switching.
config.jumpMechanic = "simple"
config.jumpSwitcher = nil

config.ui = {
	-- Shared interface colour language. Existing screens keep using
	-- config.menu colours; new industrial UI components read from here.
	colors = {
		cyan = { 0.20, 0.85, 0.90, 1 },
		orange = { 0.95, 0.52, 0.14, 1 },
		green = { 0.35, 0.78, 0.42, 1 },
		red = { 0.82, 0.25, 0.22, 1 },
		navy = { 0.12, 0.20, 0.38, 1 },
		text = { 0.90, 0.89, 0.84, 1 },
		muted = { 0.55, 0.56, 0.55, 1 },
		panel = { 0.055, 0.060, 0.065, 0.97 },
		panelAlt = { 0.075, 0.080, 0.085, 0.98 },
		border = { 0.22, 0.24, 0.24, 1 },
	},

	button = {
		background = { 0.050, 0.055, 0.060, 0.96 },
		hover = { 0.105, 0.130, 0.130, 0.98 },
		selected = { 0.080, 0.160, 0.170, 1 },
		border = { 0.22, 0.24, 0.24, 1 },
		text = { 0.90, 0.89, 0.84, 1 },
		mutedText = { 0.45, 0.46, 0.45, 1 },
		accent = { 0.20, 0.85, 0.90, 1 },
		pressed = { 0.95, 0.52, 0.14, 1 },
	},
}

config.lobby = {
	backgroundImage = "assets/textures/background/bricks.jpg",
	backgroundTint = { 0.24, 0.24, 0.22, 1 },
	backgroundShade = 0.45,
	overlayAlpha = 0.60,

	-- The bar uses the old 62 px button height reduced by 3 px.
	navButtonHeight = 59,
	-- Horizontal gap between bar buttons, also used above and below them.
	navButtonSpacing = 16,
	-- Bar height = button height + spacing above + spacing below.
	navBarHeight = 59 + 16 * 2,
	-- Shared clearance so overlay footers never sit on top of the lobby bar.
	overlayFooterGap = 24,
}

config.audio = {
	masterVolume = 1.0,
	sfxVolume = 0.8,
	musicVolume = 0.65,
}

-- AI debug overlays (TASK VI.1, Section II and Section IX).
-- visible_sight draws the actual raycast-clipped vision cone in white at 50% opacity.
-- debug adds collision, ground, navigation, trajectory and state diagnostics.
config.ai = {
	visible_sight = true,
	debugVision = false,
	debug = false,
}

config.game = {
	-- 120 simulation ticks/second is cheap and, with draw(alpha), looks
	-- smooth even on a 300 Hz monitor. 1/420 was so small that a slow frame
	-- could not fit enough steps into maxSteps, so time was thrown away.
	fixedStep = 1 / 120,
	-- maxFrameDt / fixedStep = 0.25 / (1/120) = 30.
	-- Cover the whole clamp so 5 FPS still advances in real time.
	maxSteps = 30,
	-- Ignore time lost to alt-tabs/stalls beyond this.
	maxFrameDt = 0.25,
	-- Global game speed. 1 = normal, 0.5 = half, 2 = double.
	-- Applied once in main.lua with Clock.setGamespeed().
	gamespeed = 1,
}
return config

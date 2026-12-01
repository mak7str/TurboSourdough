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

config.audio = {
	masterVolume = 1.0,
	sfxVolume = 0.8,
	musicVolume = 0.65,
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

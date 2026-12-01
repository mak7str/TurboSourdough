local Settings = {}

local saveFile = "settings.txt"

-- Read saved settings from disk.
function Settings.load(config)
	local settings = {
		language = config.language.default,

		width = config.window.width,
		height = config.window.height,
		fullscreen = config.window.fullscreen,
		vsync = config.window.vsync,

		fpsLimit = config.window.fpsLimit,
		showFPS = config.window.showFPS,
		menuScale = config.menu.menuScale,

		masterVolume = config.audio.masterVolume,
		sfxVolume = config.audio.sfxVolume,
		musicVolume = config.audio.musicVolume,
	}

	local contents = love.filesystem.read(saveFile)

	if not contents then
		print("No settings.txt. Using defaults.")
		return settings
	end

	print("Settings.txt found!")

	for line in contents:gmatch("[^\r\n]+") do
		local key, value = line:match("^(%w+)=(.+)$")

		if key == "language" then
			settings.language = value
		elseif key == "resolution" then
			local width, height = value:match("^(%d+)x(%d+)$")

			if width and height then
				settings.width = tonumber(width)
				settings.height = tonumber(height)
			end
		elseif key == "fullscreen" then
			settings.fullscreen = (value == "yes")
		elseif key == "vsync" then
			settings.vsync = tonumber(value) or settings.vsync
		elseif key == "fpsLimit" then
			settings.fpsLimit = tonumber(value) or settings.fpsLimit
		elseif key == "showFPS" then
			settings.showFPS = (value == "yes")
		elseif key == "menuScale" then
			local number = tonumber(value)
			if number and number >= 0 and number <= 100 then
				settings.menuScale = math.floor(number)
			end
		elseif key == "masterVolume" then
			settings.masterVolume = tonumber(value) or settings.masterVolume
		elseif key == "sfxVolume" then
			settings.sfxVolume = tonumber(value) or settings.sfxVolume
		elseif key == "musicVolume" then
			settings.musicVolume = tonumber(value) or settings.musicVolume
		end
	end

	return settings
end

-- Write settings to disk.
function Settings.save(settings)
	local contents = string.format(
		"language=%s\nresolution=%dx%d\nfullscreen=%s\nvsync=%d\nfpsLimit=%d\nshowFPS=%s\nmenuScale=%d\nmasterVolume=%.2f\nsfxVolume=%.2f\nmusicVolume=%.2f",
		settings.language,
		settings.width,
		settings.height,
		settings.fullscreen and "yes" or "no",
		settings.vsync,
		settings.fpsLimit,
		settings.showFPS and "yes" or "no",
		settings.menuScale,
		settings.masterVolume,
		settings.sfxVolume,
		settings.musicVolume
	)

	return love.filesystem.write(saveFile, contents)
end
--
-- Restore all settings to their default values.
function Settings.reset(config)
	local defaults = {
		language = config.language.default,

		width = config.window.width,
		height = config.window.height,
		fullscreen = config.window.fullscreen,
		vsync = config.window.vsync,

		fpsLimit = config.window.fpsLimit,
		showFPS = config.window.showFPS,
		menuScale = config.menu.menuScale,

		masterVolume = config.audio.masterVolume,
		sfxVolume = config.audio.sfxVolume,
		musicVolume = config.audio.musicVolume,
	}

	-- BUG FIX: this save was commented out, so Reset only changed the values
	-- in memory. The next launch loaded the old settings again.
	Settings.save(defaults)

	return defaults
end
return Settings

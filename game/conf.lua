local config = require("general")

function love.conf(t)
	t.identity = "TURBO_SOURDOUGH"

	t.window.title = config.window.title
	t.window.width = config.window.width
	t.window.height = config.window.height

	t.window.minwidth = config.window.minWidth
	t.window.minheight = config.window.minHeight

	t.window.resizable = config.window.resizable
	t.window.vsync = config.window.vsync
	t.window.fullscreen = config.window.fullscreen

	t.console = true
end

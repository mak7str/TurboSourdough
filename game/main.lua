local config = require("general")
local Settings = require("src.core.settings")
local Localization = require("src.core.localization")
local Resources = require("src.core.resources")

local StateManager = require("src.core.state_manager")
local Clock = require("src.core.clock")
local UIScale = require("src.core.ui_scale")
local Lobby = require("src.states.lobby")

local settings
local fpsFont

function love.load()
	settings = Settings.load(config)

	print("LANGUAGE:", settings.language)
	print("RESOLUTION:", settings.width, "x", settings.height)
	print("FULLSCREEN:", settings.fullscreen)
	print("VSYNC:", settings.vsync)
	print("FPS LIMIT:", settings.fpsLimit)

	-- Apply saved window settings.
	local success = love.window.setMode(settings.width, settings.height, {
		fullscreen = settings.fullscreen,
		vsync = settings.vsync,
		resizable = config.window.resizable,
	})

	if not success then
		print("Could not apply saved window settings.")
	end

	love.graphics.setDefaultFilter("linear", "linear")

	local font = Resources.font(24)
	love.graphics.setFont(font)
	fpsFont = Resources.font(18)

	Localization.setLanguage(settings.language)

	-- Game speed is one variable from general.lua. Clock multiplies real dt
	-- by it before producing fixed steps, so travel time stays FPS-independent
	-- at any speed.
	Clock.setGamespeed(config.game.gamespeed)

	StateManager.switch(Lobby.new(settings))
end

function love.update(frameDt)
	-- SIMULATION: Clock may call this 0, 1 or many times per rendered frame,
	-- but every call receives exactly the same step. No monitor dependency.
	Clock.update(frameDt, function(step)
		StateManager.fixedUpdate(step)
	end)

	-- COSMETICS: hover, labels, UI easing. Runs once per frame with the real
	-- frame time, so it feels smooth at 144 FPS without touching gameplay.
	StateManager.frameUpdate(frameDt, Clock.alpha)
end

function love.draw()
	love.graphics.push()
	UIScale.apply(settings)
	-- Pass alpha into draw() so entities can render between their last two
	-- simulated positions instead of snapping to the newest one.
	StateManager.draw(Clock.alpha)
	love.graphics.pop()

	-- FPS counter stays outside the transform, so it remains readable.
	if settings and settings.showFPS then
		love.graphics.setFont(fpsFont)
		love.graphics.setColor(0.7, 0.7, 0.7, 1)
		love.graphics.print("FPS: " .. love.timer.getFPS(), 5, 5)
		love.graphics.setColor(1, 1, 1, 1)
	end
end

local function toLocalMouse(x, y)
	return UIScale.toLocal(x, y, settings)
end

function love.mousepressed(x, y, button)
	local ux, uy = toLocalMouse(x, y)
	StateManager.mousepressed(ux, uy, button)
end

function love.mousemoved(x, y, dx, dy)
	local ux, uy = toLocalMouse(x, y)
	StateManager.mousemoved(ux, uy, dx, dy)
end

function love.mousereleased(x, y, button)
	local ux, uy = toLocalMouse(x, y)
	StateManager.mousereleased(ux, uy, button)
end

function love.keypressed(key)
	StateManager.keypressed(key)
end

function love.keyreleased(key)
	StateManager.keyreleased(key)
end

function love.joystickpressed(joystick, button)
	StateManager.joystickpressed(joystick, button)
end

function love.joystickreleased(joystick, button)
	StateManager.joystickreleased(joystick, button)
end

function love.joystickaxis(joystick, axis, value)
	StateManager.joystickaxis(joystick, axis, value)
end

function love.resize(width, height)
	StateManager.resize(width, height)
end

-- CUSTOM FRAME LIMITER
function love.run()
	if love.load then
		love.load(love.arg.parseGameArguments(arg), arg)
	end

	if love.timer then
		love.timer.step()
	end

	local frameDt = 0

	return function()
		-- Measure the entire frame, including drawing.
		local frameStart = love.timer.getTime()

		-- Process events.
		if love.event then
			love.event.pump()

			for name, a, b, c, d, e, f in love.event.poll() do
				if name == "quit" then
					if not love.quit or not love.quit() then
						return a or 0
					end
				end

				love.handlers[name](a, b, c, d, e, f)
			end
		end

		-- Calculate elapsed time.
		if love.timer then
			frameDt = love.timer.step()
		end

		-- Update game logic.
		if love.update then
			love.update(frameDt)
		end

		-- Draw and present the frame.
		if love.graphics and love.graphics.isActive() then
			love.graphics.origin()
			love.graphics.clear(love.graphics.getBackgroundColor())

			if love.draw then
				love.draw()
			end

			love.graphics.present()
		end

		-- Apply the custom FPS limit only when VSync is not pacing us.
		-- With VSync on, present() already waits for the monitor. Sleeping as
		-- well means we routinely miss the refresh deadline -> visible stutter.
		-- vsync == 0 is the only case where this manual limiter is needed.
		if love.timer and settings and settings.fpsLimit > 0 and settings.vsync == 0 then
			local targetFrameTime = 1 / settings.fpsLimit
			local elapsed = love.timer.getTime() - frameStart
			local remaining = targetFrameTime - elapsed

			if remaining > 0 then
				love.timer.sleep(remaining)
			end
		end
	end
end

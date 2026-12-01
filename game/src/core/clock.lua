local config = require("general")

-- Fixed-step clock with render interpolation.
--
-- The idea famous games use:
--   1. Simulation advances in identical, small steps (Clock.step).
--   2. Rendering runs at whatever FPS the monitor allows.
--   3. Alpha tells the renderer how far between two simulation steps it is.
--
-- This gives stable physics/collisions AND smooth visuals at any refresh rate.
-- Clock.setGamespeed(0.5) changes game speed without touching gameplay code,
-- because gameplay only ever sees the constant Clock.step.
local Clock = {}

Clock.step = config.game.fixedStep
Clock.maxSteps = config.game.maxSteps
Clock.maxFrameDt = config.game.maxFrameDt
Clock.gamespeed = 1
Clock.accumulator = 0
Clock.alpha = 0

function Clock.setGamespeed(gamespeed)
	Clock.gamespeed = gamespeed or 1
end

function Clock.reset()
	Clock.accumulator = 0
	Clock.alpha = 0
end

function Clock.update(frameDt, callback)
	-- A stalled frame (alt-tab, shader compile) must not inject seconds of
	-- simulation time, so we ignore anything beyond maxFrameDt.
	frameDt = math.min(frameDt, Clock.maxFrameDt)

	-- accumulator = leftover time too small to make a whole step yet.
	-- gamespeed is the slow-motion / fast-forward knob.
	Clock.accumulator = Clock.accumulator + frameDt * Clock.gamespeed

	local steps = 0

	-- Spend whole steps only. Anything left over is carried to the next frame.
	-- maxSteps bounds catch-up so one hitch cannot cause a "spiral of death".
	while Clock.accumulator >= Clock.step and steps < Clock.maxSteps do
		callback(Clock.step)
		Clock.accumulator = Clock.accumulator - Clock.step
		steps = steps + 1
	end

	-- Only discard leftover time if it still exceeds one whole step.
	-- If the cap happened to consume exactly the accumulated time, keep the
	-- tiny remainder instead of silently slowing the game down.
	if steps == Clock.maxSteps and Clock.accumulator >= Clock.step then
		Clock.accumulator = 0
	end

	-- alpha = 0 -> draw the previous state; alpha = 1 -> draw the current one.
	-- In between, draw() lerps, which is what removes visible stepping.
	Clock.alpha = Clock.accumulator / Clock.step

	return steps, Clock.alpha
end

return Clock

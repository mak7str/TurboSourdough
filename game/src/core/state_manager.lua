local StateManager = {}

local currentState

function StateManager.switch(state)
	-- Guard for the mistake in play.lua: a constructor that forgets
	-- `return self` passes nil here. Without this check the error appeared
	-- later at `currentState.enter`, which hid the real cause.
	if not state then
		error("StateManager.switch: got nil. Check that <State>.new(...) returns self.", 2)
	end

	if currentState and currentState.leave then
		currentState:leave()
	end

	currentState = state
	collectgarbage("collect")

	if currentState.enter then
		currentState:enter()
	end
end

-- Three hooks, three jobs:
--   fixedUpdate(step) -> gameplay: collisions, movement, timers, net ticks
--   frameUpdate(dt)   -> cosmetics: hover, labels, easing, particles
--   draw(alpha)       -> render between the last two fixedUpdate positions
-- A state only needs to define the hooks it actually uses.
function StateManager.fixedUpdate(step)
	if currentState and currentState.fixedUpdate then
		currentState:fixedUpdate(step)
	end
end

-- Cosmetic hook. Receives real frame dt and the interpolation alpha.
function StateManager.frameUpdate(frameDt, alpha)
	if currentState and currentState.frameUpdate then
		currentState:frameUpdate(frameDt, alpha)
	end
end

function StateManager.draw(alpha)
	if currentState and currentState.draw then
		currentState:draw(alpha)
	end
end

function StateManager.mousepressed(x, y, button)
	if currentState then
		-- Real mouse input ends keyboard-nav mode. UINavigation uses this
		-- to keep mouse hover off while arrows are driving the UI.
		currentState.keyboardNav = false
	end

	if currentState and currentState.mousepressed then
		currentState:mousepressed(x, y, button)
	end
end

function StateManager.mousemoved(x, y, dx, dy)
	if currentState then
		currentState.keyboardNav = false
	end

	if currentState and currentState.mousemoved then
		currentState:mousemoved(x, y, dx, dy)
	end
end

function StateManager.mousereleased(x, y, button)
	if currentState then
		currentState.keyboardNav = false
	end

	if currentState and currentState.mousereleased then
		currentState:mousereleased(x, y, button)
	end
end
function StateManager.keypressed(key)
	if currentState and currentState.keypressed then
		currentState:keypressed(key)
	end
end

function StateManager.keyreleased(key)
	if currentState and currentState.keyreleased then
		currentState:keyreleased(key)
	end
end

function StateManager.joystickpressed(joystick, button)
	if currentState and currentState.joystickpressed then
		currentState:joystickpressed(joystick, button)
	end
end

function StateManager.joystickreleased(joystick, button)
	if currentState and currentState.joystickreleased then
		currentState:joystickreleased(joystick, button)
	end
end

function StateManager.joystickaxis(joystick, axis, value)
	if currentState and currentState.joystickaxis then
		currentState:joystickaxis(joystick, axis, value)
	end
end

function StateManager.resize(width, height)
	if currentState and currentState.resize then
		currentState:resize(width, height)
	end
end

return StateManager

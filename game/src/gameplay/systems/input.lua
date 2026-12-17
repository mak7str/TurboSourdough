-- game/src/gameplay/systems/input.lua
-- Copies a plain input snapshot into every player's intent component.
local Input = {}

function Input.update(world, dt, input)
	input = input or {}

	for id in world:query({ "playerControl", "intent" }) do
		local intent = world:get(id, "intent")

		intent.moveX = (input.right and 1 or 0) - (input.left and 1 or 0)
		intent.sprintHeld = input.sprintHeld == true
		intent.jumpPressed = input.jumpPressed == true
		intent.jumpHeld = input.jumpHeld == true
		intent.jumpReleased = input.jumpReleased == true
	end
end

return Input

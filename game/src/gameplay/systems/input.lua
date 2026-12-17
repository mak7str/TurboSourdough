local Input = {}

function Input.update(world, dt, input)
	for id in world:query({ "playerControl", "movement", "velocity" }) do
		local movement = world:get(id, "movement")
		local velocity = world:get(id, "velocity")

		local direction = 0

		if input.left then
			direction = direction - 1
		end

		if input.right then
			direction = direction + 1
		end

		velocity.x = direction * movement.speed
	end
end

return Input

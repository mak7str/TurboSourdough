local Jump = {}

function Jump.update(world, dt, input)
	if not input.jump then
		return
	end

	for id in world:query({ "playerControl", "movement", "velocity", "collider" }) do
		local movement = world:get(id, "movement")
		local velocity = world:get(id, "velocity")
		local body = world:get(id, "collider")

		if body.grounded then
			velocity.y = -movement.jump
			body.grounded = false
		end
	end
end

return Jump

local Movement = {}

function Movement.update(world, dt)
	for id in world:query({ "position", "velocity", "movement" }) do
		local pos = world:get(id, "position")
		local vel = world:get(id, "velocity")

		pos.x = pos.x + vel.x * dt
		pos.y = pos.y + vel.y * dt
	end
end

return Movement

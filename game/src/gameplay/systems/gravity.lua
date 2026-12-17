local Gravity = {}

function Gravity.update(world, dt, ctx)
	for id in world:query({ "position", "velocity" }, { "static" }) do
		local vel = world:get(id, "velocity")
		vel.y = vel.y + ctx.gravity * dt
	end
end

return Gravity

local Collider = {}

function Collider.update(world, dt)
	for id in world:query({ "position", "size", "velocity", "collider" }, { "static" }) do
		local pos = world:get(id, "position")
		local size = world:get(id, "size")
		local vel = world:get(id, "velocity")
		local body = world:get(id, "collider")

		body.grounded = false

		for other in world:query({ "position", "size", "static" }) do
			local opos = world:get(other, "position")
			local osize = world:get(other, "size")

			local horizontallyOverlapping = pos.x < opos.x + osize.width and pos.x + size.width > opos.x

			if horizontallyOverlapping and vel.y >= 0 then
				local bottom = pos.y + size.height
				local previousBottom = bottom - vel.y * dt

				if previousBottom <= opos.y and bottom >= opos.y then
					pos.y = opos.y - size.height
					vel.y = 0
					body.grounded = true
				end
			end
		end
	end
end

return Collider

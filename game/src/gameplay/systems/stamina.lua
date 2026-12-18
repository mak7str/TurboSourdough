-- Sprint drains stamina; stationary entities recover faster after the delay.
local Stamina = {}

function Stamina.update(world, dt)
	for id in world:query({ "stamina", "intent", "jumpState", "posture", "velocity" }) do
		local stamina = world:get(id, "stamina")
		local intent = world:get(id, "intent")
		local state = world:get(id, "jumpState")
		local posture = world:get(id, "posture")
		local velocity = world:get(id, "velocity")

		local speedSquared = velocity.x * velocity.x + velocity.y * velocity.y
		local idleThreshold = stamina.idleSpeedThreshold or 8
		local moving = speedSquared > idleThreshold * idleThreshold
		local sprinting = moving
			and intent.sprintHeld
			and intent.moveX ~= 0
			and stamina.current > 0
			and state.charging ~= true

		if state.charging then
			-- Charging is an active action and does not regenerate stamina.
			stamina.regenTimer = stamina.delay
		elseif sprinting then
			local drain = stamina.sprintBaseDrain
				+ stamina.sprintSpeedDrain * math.abs(velocity.x)
			local postureMultiplier = posture.current == "lay" and posture.layStaminaMultiplier
				or posture.current == "duck" and posture.duckStaminaMultiplier
				or 1

			stamina.current = math.max(0, stamina.current - drain * postureMultiplier * dt)
			stamina.regenTimer = stamina.delay
		elseif (stamina.regenTimer or 0) > 0 then
			stamina.regenTimer = math.max(0, stamina.regenTimer - dt)
		else
			local postureMultiplier = posture.current == "lay" and posture.layRegenMultiplier or 1
			local idleMultiplier = moving and 1 or (stamina.idleRegenMultiplier or 1.2)
			stamina.current = math.min(
				stamina.max,
				stamina.current + stamina.regen * postureMultiplier * idleMultiplier * dt
			)
		end
	end
end

return Stamina

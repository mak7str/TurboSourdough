-- game/src/gameplay/systems/stamina.lua
-- Sprint drains stamina: a constant part while sprinting, plus an extra part
-- that grows with actual speed. Everything else regenerates after a delay.
local Stamina = {}

function Stamina.update(world, dt)
	for id in world:query({
		"stamina",
		"intent",
		"jumpState",
		"velocity",
	}) do
		local stamina = world:get(id, "stamina")
		local intent = world:get(id, "intent")
		local state = world:get(id, "jumpState")
		local vel = world:get(id, "velocity")

		local sprinting = intent.sprintHeld
			and intent.moveX ~= 0
			and stamina.current > 0
			and state.charging ~= true

		if state.charging then
			-- Charging is an action too: no free stamina while winding up.
			stamina.regenTimer = stamina.delay
		elseif sprinting then
			local speed = math.abs(vel.x)
			local drain = stamina.sprintBaseDrain
				+ stamina.sprintSpeedDrain * speed

			stamina.current = math.max(0, stamina.current - drain * dt)
			stamina.regenTimer = stamina.delay
		elseif (stamina.regenTimer or 0) > 0 then
			stamina.regenTimer = math.max(0, stamina.regenTimer - dt)
		else
			stamina.current = math.min(stamina.max, stamina.current + stamina.regen * dt)
		end
	end
end

return Stamina

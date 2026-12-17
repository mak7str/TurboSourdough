-- game/src/gameplay/systems/jump.lua
-- Release-to-jump charge system.
-- Press starts a charge, holding builds it, releasing launches.
-- Charge decides jump power; stamina decides how much of that power is paid for.
local Jump = {}

local function clamp01(value)
	if value < 0 then
		return 0
	elseif value > 1 then
		return 1
	end

	return value
end

function Jump.update(world, dt, ctx)
	for id in world:query({
		"playerControl",
		"movement",
		"stamina",
		"intent",
		"velocity",
		"body",
		"jumpState",
	}) do
		local movement = world:get(id, "movement")
		local stamina = world:get(id, "stamina")
		local intent = world:get(id, "intent")
		local vel = world:get(id, "velocity")
		local state = world:get(id, "jumpState")

		local grounded = ctx.physics:isGrounded(id)

		if grounded then
			state.coyote = movement.coyoteTime
		else
			state.coyote = math.max(0, (state.coyote or 0) - dt)
		end

		if intent.jumpPressed then
			state.pressBuffer = movement.jumpBufferTime
		else
			state.pressBuffer = math.max(0, (state.pressBuffer or 0) - dt)
		end

		if not state.charging
			and (state.pressBuffer or 0) > 0
			and (grounded or (state.coyote or 0) > 0)
		then
			state.charging = true
			state.charge = 0
			state.pressBuffer = 0
		end

		if state.charging then
			local canCharge = grounded or (state.coyote or 0) > 0

			if intent.jumpHeld and canCharge then
				local chargeTime = math.max(0.0001, movement.jumpChargeTime or 0.4)
				state.charge = math.min(chargeTime, (state.charge or 0) + dt)
			elseif intent.jumpReleased then
				local chargeTime = math.max(0.0001, movement.jumpChargeTime or 0.4)
				local ratio = clamp01((state.charge or 0) / chargeTime)

				local minCost = movement.jumpMinCost or 0
				local maxCost = movement.jumpMaxCost or minCost
				local cost = minCost + ratio * (maxCost - minCost)
				local affordable = stamina.current >= cost

				-- Full charge is paid for in full. If it cannot be afforded,
				-- the jump falls back to the cheap minimum hop.
				local power = affordable and ratio or 0
				local spent = affordable and cost or math.min(stamina.current, minCost)
				stamina.current = math.max(0, stamina.current - spent)

				local minSpeed = movement.jumpMinSpeed or 0
				local maxSpeed = movement.jumpMaxSpeed or minSpeed
				local jumpSpeed = minSpeed + power * (maxSpeed - minSpeed)
				stamina.regenTimer = stamina.delay

				vel.y = -jumpSpeed
				ctx.physics:setVelocity(id, vel.x, vel.y)

				state.charging = false
				state.charge = 0
				state.pressBuffer = 0
				state.coyote = 0
			else
				-- Lost the ledge before release. No jump.
				state.charging = false
				state.charge = 0
			end
		end
	end
end

return Jump

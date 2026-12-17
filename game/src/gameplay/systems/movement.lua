-- game/src/gameplay/systems/movement.lua
-- Smooth horizontal acceleration. Shift raises the target speed to sprint
-- speed while stamina is available. Box2D still owns the real velocity.
local Movement = {}

local function approach(current, target, maxDelta)
	if current < target then
		return math.min(current + maxDelta, target)
	elseif current > target then
		return math.max(current - maxDelta, target)
	end

	return target
end

function Movement.update(world, dt, ctx)
	for id in world:query({
		"playerControl",
		"movement",
		"intent",
		"stamina",
		"jumpState",
		"velocity",
		"body",
	}) do
		local movement = world:get(id, "movement")
		local intent = world:get(id, "intent")
		local stamina = world:get(id, "stamina")
		local state = world:get(id, "jumpState")
		local vel = world:get(id, "velocity")
		local grounded = ctx.physics:isGrounded(id)

		local sprinting = intent.sprintHeld
			and intent.moveX ~= 0
			and stamina.current > 0
			and state.charging ~= true

		local multiplier = sprinting and (movement.sprintMultiplier or 2) or 1
		local target = intent.moveX * movement.maxSpeed * multiplier
		local rate

		if target == 0 then
			rate = grounded and movement.deceleration or movement.airAcceleration
		else
			rate = grounded and movement.acceleration or movement.airAcceleration
		end

		vel.x = approach(vel.x, target, rate * dt)
		ctx.physics:setVelocity(id, vel.x, vel.y)
	end
end

return Movement

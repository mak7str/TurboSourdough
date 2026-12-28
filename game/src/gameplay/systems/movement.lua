-- One acceleration controller drives flat ground, slopes, and air.
-- Slope behaviour lives in src/gameplay/slope.lua.
local Slope = require("src.gameplay.slope")

local Movement = {}

function Movement.update(world, dt, ctx)
	for id in world:query({
		"playerControl",
		"effectiveMovement",
		"intent",
		"stamina",
		"jumpState",
		"posture",
		"velocity",
		"body",
	}) do
		local movement = world:get(id, "effectiveMovement")
		local intent = world:get(id, "intent")
		local stamina = world:get(id, "stamina")
		local jumpState = world:get(id, "jumpState")
		local posture = world:get(id, "posture")
		local velocity = world:get(id, "velocity")
		local grounded = ctx.physics:isSurfaceGrounded(id)
		local tuning = movement.slopes or movement

		local sprinting = intent.sprintHeld
			and intent.moveX ~= 0
			and not stamina.sprintExhausted
			and stamina.current > 0
			and jumpState.ascending ~= true
		local sprint = sprinting and (movement.sprintMultiplier or 2) or 1
		local speedMultiplier = posture.current == "lay" and posture.laySpeedMultiplier
			or posture.current == "duck" and posture.duckSpeedMultiplier or 1
		local targetSpeed = intent.moveX * movement.maxSpeed * sprint * speedMultiplier

		-- Air movement is horizontal. Ground movement follows the contact tangent.
		local axisX, axisY, onSlope = 1, 0, false
		if grounded then
			axisX, axisY, onSlope = ctx.physics:getSurfaceAxis(id)
		end

		if onSlope then
			targetSpeed = Slope.targetSpeed(targetSpeed, axisY, tuning)
		end

		local currentSpeed = velocity.x * axisX + velocity.y * axisY
		local reversing = targetSpeed ~= 0 and currentSpeed ~= 0 and targetSpeed * currentSpeed < 0
		local braking = targetSpeed == 0 or reversing

		local limit
		if grounded then
			limit = braking and movement.deceleration or movement.acceleration
		else
			limit = braking
				and (movement.airDeceleration or movement.airAcceleration)
				or movement.airAcceleration
		end

		local gravityAlong = grounded and ctx.physics:getGravityY(id) * axisY or 0
		local acceleration = Slope.acceleration(currentSpeed, targetSpeed, tuning, {
			onSlope = onSlope,
			tangentY = axisY,
			gravityAlong = gravityAlong,
			limit = limit,
		})

		local force = acceleration * ctx.physics:getMass(id)
		ctx.physics:applyForce(id, axisX * force, axisY * force)
	end
end

return Movement

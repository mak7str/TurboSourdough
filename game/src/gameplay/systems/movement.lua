-- One acceleration controller drives flat ground, slopes, and air.
local Movement = {}

local function slopeTargetSpeed(target, tangentY, movement)
	local grade = math.abs(tangentY)
	if target * tangentY > 0 then
		return target * (1 + math.max(0, movement.slopeDownhillBonus or 0) * grade)
	end

	return target * math.max(0, 1 - math.max(0, movement.slopeUphillPenalty or 0) * grade)
end

local function clamp(value, limit)
	return math.max(-limit, math.min(limit, value))
end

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

		local sprinting = intent.sprintHeld
			and intent.moveX ~= 0
			and stamina.current > 0
			and jumpState.charging ~= true
		local sprint = sprinting and (movement.sprintMultiplier or 2) or 1
		local speedMultiplier = posture.current == "lay" and posture.laySpeedMultiplier
			or posture.current == "duck" and posture.duckSpeedMultiplier or 1
		local targetSpeed = intent.moveX * movement.maxSpeed * sprint * speedMultiplier

		-- Air movement is horizontal. Ground movement follows the contact tangent.
		local axisX, axisY = 1, 0
		local onSlope = false
		if grounded then
			local nx, ny = ctx.physics:getGroundNormal(id)
			if nx and ny then
				local tangentX, tangentY = -ny, nx
				if math.abs(tangentY) > 0.05 then
					axisX, axisY = tangentX, tangentY
					onSlope = true
				end
			end
		end

		if onSlope then
			targetSpeed = slopeTargetSpeed(targetSpeed, axisY, movement)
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

		if onSlope then
			limit = math.min(limit, movement.slopeAcceleration or limit)
		end

		local gravityAlong = grounded and ctx.physics:getGravityY(id) * axisY or 0
		local acceleration = (targetSpeed - currentSpeed) * (movement.slopeResponse or 24)
			- gravityAlong
		acceleration = clamp(acceleration, limit)

		local force = acceleration * ctx.physics:getMass(id)
		ctx.physics:applyForce(id, axisX * force, axisY * force)
	end
end

return Movement

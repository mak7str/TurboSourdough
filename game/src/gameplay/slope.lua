-- Pure slope mechanics. No ECS, no LÖVE: tuning in, acceleration out.
-- Tuning lives in data.movement.slopes and is referenced, never copied.
local Slope = {}

local function clamp(value, limit)
	return math.max(-limit, math.min(limit, value))
end

-- Shape the requested speed along the surface, then cap downhill flow.
function Slope.targetSpeed(target, tangentY, tuning)
	if target == 0 or not tangentY or math.abs(tangentY) < 0.001 then
		return target
	end

	local grade = math.abs(tangentY)
	if target * tangentY > 0 then
		local boosted = target * (1 + (tuning.slopeDownhillBonus or 0) * grade)
		local cap = math.abs(target) * (tuning.slopeSpeedLimitFactor or 1)
		local magnitude = math.min(math.abs(boosted), cap)
		return target > 0 and magnitude or -magnitude
	end

	return target * math.max(0, 1 - (tuning.slopeUphillPenalty or 0) * grade)
end

-- Acceleration along the movement axis. ctx = { onSlope, tangentY,
-- gravityAlong, limit }.
function Slope.acceleration(current, target, tuning, ctx)
	local response = tuning.slopeResponse or 9
	local limit = ctx.limit or math.huge
	local acceleration = (target - current) * response

	if not ctx.onSlope then
		return clamp(acceleration, limit)
	end

	local tangentY = ctx.tangentY or 0
	local grade = math.abs(tangentY)
	local gravityAlong = ctx.gravityAlong or 0
	local holdAngle = tuning.slopeHoldAngle or 45
	local holdDeceleration = tuning.slopeHoldDeceleration or 3200

	-- Gentle slope without input: cancel gravity and hold. Steep slope:
	-- gravity stays in place so slipping remains visible.
	if target == 0 and grade <= math.sin(math.rad(holdAngle)) then
		return clamp(-current * response - gravityAlong, math.min(limit, holdDeceleration))
	end

	if target ~= 0 then
		acceleration = acceleration - gravityAlong
	end

	-- Downhill overspeed: brake faster than the plain response allows.
	local signedSpeed = current * tangentY
	local signedTarget = target * tangentY
	if signedSpeed > signedTarget then
		local overspeed = signedSpeed - signedTarget
		local brake = math.min(
			tuning.slopeOverspeedBrake or 3000,
			overspeed * (tuning.slopeOverspeedResponse or 20)
		)
		local brakeAcceleration = -tangentY * brake
		if tangentY > 0 then
			acceleration = math.min(acceleration, brakeAcceleration)
		else
			acceleration = math.max(acceleration, brakeAcceleration)
		end
	end

	return clamp(acceleration, limit)
end

return Slope

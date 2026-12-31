-- Zombie locomotion (TASK VI.1, Sections I, III, V).
-- Executes the navigation plan using the existing physics and slope primitives.
-- Owns the movement state machine and reports physical results back to AI.
local Slope = require("src.gameplay.slope")

local Locomotion = {}

Locomotion.STATES = {
	IDLE = "IDLE",
	WALKING = "WALKING",
	RUNNING = "RUNNING",
	CROUCHING = "CROUCHING",
	PREPARING_JUMP = "PREPARING_JUMP",
	JUMPING = "JUMPING",
	FALLING = "FALLING",
	LANDING = "LANDING",
	STUCK = "STUCK",
}

local ST = Locomotion.STATES

function Locomotion.init(ai, x, y)
	ai.motion = {
		state = ST.IDLE,
		stateTime = 0,
		groundMemory = 0,
		grounded = false,
		canGround = false,
		wasGrounded = false,
		jumpArmed = true,
		prepTimer = 0,
		pendingJump = false,
		landingTimer = 0,
		stuckTimer = 0,
		stuckEvent = false,
		landed = false,
		jumpLaunched = false,
		dropHold = 0,
		postureReady = true,
		progressTimer = 0,
		progressAnchorX = x or 0,
		progressAnchorY = y or 0,
		lastJumpTick = 0,
		lastLandingTick = 0,
	}
	return ai.motion
end

local function setState(motion, state)
	if motion.state ~= state then
		motion.state = state
		motion.stateTime = 0
	end
end

local function postureSpeedMultiplier(posture)
	if not posture then return 1 end
	if posture.current == "lay" then
		return posture.laySpeedMultiplier or 0.5
	elseif posture.current == "duck" then
		return posture.duckSpeedMultiplier or 0.7
	end
	return 1
end

-- Applies horizontal force along the current ground surface tangent (or flat
-- air axis). Slope mechanics stay in src/gameplay/slope.lua.
local function drive(actor, dt, tuning, grounded, targetSpeedOverride)
	local physics = actor.physics
	local movement = actor.movement
	local plan = actor.plan
	local slopes = movement.slopes or {}
	local speed = (movement.maxSpeed or 140)
		* (plan.speedMode == "run" and (tuning.chaseMultiplier or 2.4) or (tuning.wanderSpeedFactor or 0.45))
		* (actor.speedFactor or 1)
		* postureSpeedMultiplier(actor.posture)

	local target = targetSpeedOverride or (plan.wait or plan.moveDir == 0 and 0 or plan.moveDir * speed)
	local axisX, axisY, onSlope = 1, 0, false
	if grounded then
		axisX, axisY, onSlope = physics:getSurfaceAxis(actor.id)
	end
	if onSlope then
		target = Slope.targetSpeed(target, axisY, slopes)
	end

	local current = actor.velocity.x * axisX + actor.velocity.y * axisY
	local reversing = target ~= 0 and current ~= 0 and target * current < 0
	local braking = target == 0 or reversing
	local limit
	if grounded then
		limit = braking and (movement.deceleration or movement.acceleration or 2000)
			or (movement.acceleration or 2000)
	else
		limit = braking
			and (movement.airDeceleration or movement.deceleration or 1800)
			or (movement.airAcceleration or movement.acceleration or 1200)
	end

	local acceleration = Slope.acceleration(current, target, slopes, {
		onSlope = onSlope,
		tangentY = axisY,
		gravityAlong = grounded and physics:getGravityY(actor.id) * axisY or 0,
		limit = limit,
	})
	local force = acceleration * physics:getMass(actor.id)
	physics:applyForce(actor.id, axisX * force, axisY * force)
end

-- Reuses the existing one-way platform drop mechanism for navigation requests.
local function startDrop(world, physics, actor, motion)
	local body = actor.body
	body.dropFixtures = {}
	for fixture in pairs(body.groundFixtures or {}) do
		local platformId = fixture:getUserData()
		if type(platformId) == "number"
			and world:has(platformId, "body")
			and world:get(platformId, "body").oneWay
		then
			body.dropFixtures[fixture] = platformId
		end
	end
	if next(body.dropFixtures) then
		body.oneWayDrop = true
		motion.dropHold = actor.ai.dropHoldTime or 0.30
	else
		body.dropFixtures = nil
	end
end

local function updateDrop(world, dt, actor, motion)
	local body = actor.body
	if motion.dropHold > 0 then
		motion.dropHold = motion.dropHold - dt
		if motion.dropHold <= 0 then
			body.oneWayDrop = false
			body.dropFixtures = nil
		end
	else
		body.oneWayDrop = false
		body.dropFixtures = nil
	end
end

function Locomotion.update(world, dt, ctx, actor)
	local ai = actor.ai
	local motion = ai.motion or Locomotion.init(ai, actor.x, actor.y)
	local tuning = ai
	local physics = actor.physics
	local plan = actor.plan
	local posture = actor.posture
	local grounded = physics:isSurfaceGrounded(actor.id)

	-- One-shot reports from the previous fixed step are consumed by navigation.
	motion.landed = false
	motion.jumpLaunched = false
	motion.stuckEvent = false
	motion.wasGrounded = grounded

	-- Brief ground memory prevents state and slope oscillation across Box2D
	-- fixture seams where no floor contact is reported for a tick or two.
	if grounded then
		motion.groundMemory = tuning.groundGrace or 0.06
	else
		motion.groundMemory = math.max(0, motion.groundMemory - dt)
	end
	local canGround = grounded or motion.groundMemory > 0

	if actor.intent then
		actor.intent.postureRequest = plan.postureRequest
	end

	local postureReady = not posture or (
		posture.current == "stand"
		and posture.transitioning ~= true
		and math.abs((posture.currentHeight or posture.standHeight or 128) - (posture.standHeight or 128)) < 0.01
	)
	motion.postureReady = postureReady
	motion.grounded = grounded
	motion.canGround = canGround

	-- One-shot jump request: accepted only while grounded, armed, standing and
	-- with no jump already in progress.
	if plan.jump then
		plan.jump = false
		if canGround and motion.jumpArmed and postureReady
			and motion.state ~= ST.PREPARING_JUMP
			and motion.state ~= ST.JUMPING
			and motion.state ~= ST.FALLING
			and motion.state ~= ST.LANDING
			and motion.state ~= ST.STUCK
		then
			setState(motion, ST.PREPARING_JUMP)
			motion.prepTimer = tuning.jumpPrepTime or 0.017
			motion.pendingJump = true
		end
	end

	if motion.state == ST.PREPARING_JUMP then
		motion.prepTimer = motion.prepTimer - dt
		if not canGround then
			motion.pendingJump = false
			setState(motion, ST.FALLING)
		elseif motion.pendingJump and motion.prepTimer <= 0 and postureReady then
			physics:setVelocity(actor.id, actor.velocity.x, -(tuning.jumpSpeed or 1600))
			motion.jumpArmed = false
			motion.pendingJump = false
			motion.jumpLaunched = true
			motion.lastJumpTick = world.tick
			motion.jumpOriginX = actor.x
			motion.jumpOriginY = actor.y
			setState(motion, ST.JUMPING)
			grounded = false
			canGround = false
			motion.canGround = false
		end
	end

	if plan.drop then
		plan.drop = false
		if canGround and grounded then
			startDrop(world, physics, actor, motion)
			motion.jumpArmed = false
		end
	end
	updateDrop(world, dt, actor, motion)

	local activeMove = canGround and not plan.wait and plan.moveDir ~= 0
		and motion.state ~= ST.PREPARING_JUMP
		and motion.state ~= ST.STUCK
	drive(actor, dt, tuning, grounded and motion.state ~= ST.JUMPING,
		motion.state == ST.STUCK and 0 or nil)

	motion.stateTime = motion.stateTime + dt
	if motion.state == ST.PREPARING_JUMP then
		-- Hold until launch or loss of ground.
	elseif not canGround then
		if motion.state == ST.JUMPING and actor.velocity.y >= 0 then
			setState(motion, ST.FALLING)
		elseif motion.state ~= ST.JUMPING and motion.state ~= ST.FALLING then
			setState(motion, ST.FALLING)
		end
	elseif motion.state == ST.JUMPING or motion.state == ST.FALLING then
		-- Landing is confirmed through real collision contact, not memory.
		if grounded then
			setState(motion, ST.LANDING)
			motion.landingTimer = tuning.landingTime or 0.10
			motion.landed = true
			motion.lastLandingTick = world.tick
			motion.dropHold = 0
		end
	elseif motion.state == ST.LANDING then
		motion.landingTimer = motion.landingTimer - dt
		if motion.landingTimer <= 0 then
			motion.jumpArmed = true
		else
			motion.progressTimer = 0
			motion.progressAnchorX, motion.progressAnchorY = actor.x, actor.y
			return motion.state
		end
	elseif motion.state == ST.STUCK then
		motion.stuckTimer = math.max(0, motion.stuckTimer - dt)
		if motion.stuckTimer > 0 then
			return motion.state
		end
	end

	-- Genuine movement failure detection (Section VIII): only with an active
	-- intention, on the ground, outside jump/fall/landing and posture changes.
	local settleState = motion.state == ST.IDLE
		or motion.state == ST.WALKING
		or motion.state == ST.RUNNING
		or motion.state == ST.CROUCHING
	if settleState then
		local postureTransitioning = posture and posture.transitioning == true
		if activeMove and not postureTransitioning then
			motion.progressTimer = motion.progressTimer + dt
			local moved = math.hypot(
				actor.x - motion.progressAnchorX,
				actor.y - motion.progressAnchorY
			)
			if moved >= (tuning.stuckMinProgress or 8) then
				motion.progressTimer = 0
				motion.progressAnchorX, motion.progressAnchorY = actor.x, actor.y
			elseif motion.progressTimer >= (tuning.stuckTime or 0.35) then
				setState(motion, ST.STUCK)
				motion.stuckTimer = tuning.stuckRecoverTime or 0.40
				motion.stuckEvent = true
				motion.progressTimer = 0
				return motion.state
			end
		else
			motion.progressTimer = 0
			motion.progressAnchorX, motion.progressAnchorY = actor.x, actor.y
		end
	end

	if canGround and motion.state ~= ST.PREPARING_JUMP
		and motion.state ~= ST.LANDING and motion.state ~= ST.STUCK
	then
		if plan.wait or plan.moveDir == 0 then
			setState(motion, ST.IDLE)
		elseif posture and posture.current ~= "stand" then
			setState(motion, ST.CROUCHING)
		elseif plan.speedMode == "run" then
			setState(motion, ST.RUNNING)
		else
			setState(motion, ST.WALKING)
		end
	end

	return motion.state
end

return Locomotion

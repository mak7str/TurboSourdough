-- Zombie decision-making (TASK VI.1, Sections II and VI).
-- Owns directional detection, alert state, target selection and the intent
-- handed to navigation. Does not execute movement or touch physics bodies.
local Vision = require("src.gameplay.zombie.vision")

local Decision = {}

local function centre(world, id)
	local pos = world:get(id, "position")
	local size = world:get(id, "size")
	return pos.x + size.width / 2, pos.y + size.height / 2
end

function Decision.update(world, dt, ctx, actor)
	local ai = actor.ai
	local tuning = ai
	local physics = actor.physics
	local playerId = ctx.playerId
	local hasPlayer = playerId
		and world:exists(playerId)
		and world:has(playerId, "position")
		and world:has(playerId, "size")

	local x, y = centre(world, actor.id)
	actor.x, actor.y = x, y

	local playerVel = hasPlayer and world:has(playerId, "velocity")
		and world:get(playerId, "velocity") or nil
	local playerGrounded = hasPlayer and physics:isSurfaceGrounded(playerId)
	actor.playerGrounded = playerGrounded
	actor.playerVel = playerVel

	local px, py = hasPlayer and centre(world, playerId) or x, y
	local dx, dy = px - x, py - y
	actor.dx, actor.dy = dx, dy

	local vision = hasPlayer
		and Vision.check(physics, world, actor.id, playerId, ai)
		or { detected = false, inCone = false, occluded = false, distance = math.huge }
	ai.visionInCone = vision.detected
	ai.visionOccluded = vision.occluded

	local radius = ai.sightRadius or 1000
	local distance = vision.distance
	local chase = false
	if hasPlayer then
		if ai.alert then
			-- Alert persists while the player stays inside sightRadius, even if
			-- the player moves behind the zombie or out of the vision cone.
			chase = distance <= radius
			if not chase then ai.alert = false end
		elseif vision.detected then
			ai.alert = true
			chase = true
		end
	end
	ai.alert = chase

	local direction = ai.direction or -1
	if chase then
		direction = dx >= 0 and 1 or -1
	else
		ai.wanderTimer = (ai.wanderTimer or 0) - dt
		if ai.wanderTimer <= 0 then
			ai.wanderTimer = (ai.wanderTurnTime or 2.0) * (0.6 + math.random() * 0.8)
			if math.random() < 0.35 then
				direction = -direction
			end
		end
	end

	ai.reactTimer = math.max(0, (ai.reactTimer or 0) - dt)
	local plan = {
		moveDir = direction,
		speedMode = chase and "run" or "walk",
		jump = false,
		drop = false,
		postureRequest = nil,
		wait = false,
		action = chase and "pursue" or "wander",
		targetX = chase and px or nil,
		targetY = chase and py or nil,
		navTargetX = nil,
		navTargetY = nil,
		react = false,
	}

	-- Independent reaction to a nearby player jumping over/past this zombie:
	-- one roll per player jump, variable delay, chance of ignoring.
	if ai.prevPlayerGrounded == nil then
		ai.prevPlayerGrounded = playerGrounded
	end
	local canReact = ai.motion and ai.motion.jumpArmed and ai.motion.state ~= "STUCK"
	local playerJumpNow = canReact and playerVel ~= nil
		and ai.prevPlayerGrounded and not playerGrounded
		and playerVel.y < -(ai.reactMinJumpSpeed or 200)
		and playerVel.x * -dx >= -40
	ai.prevPlayerGrounded = playerGrounded
	if playerJumpNow and ai.lastPlayerJumpTick ~= world.tick and ai.reactTimer <= 0 then
		ai.lastPlayerJumpTick = world.tick
		if math.abs(dx) <= (ai.reactRangeX or 150)
			and math.abs(dy) <= (ai.reactRangeY or 170)
			and math.random() < (ai.reactChance or 0.45)
		then
			local rMin = ai.reactDelayMin or 0.06
			local rMax = math.max(rMin, ai.reactDelayMax or 0.28)
			ai.reactDelay = rMin + math.random() * (rMax - rMin)
			ai.reactPending = true
		end
	end

	if ai.reactPending then
		ai.reactDelay = (ai.reactDelay or 0) - dt
		if not chase or not playerGrounded
			or math.abs(dx) > (ai.reactRangeX or 150)
			or math.abs(dy) > (ai.reactRangeY or 170) * 1.5
			or not (ai.motion and ai.motion.jumpArmed)
		then
			ai.reactPending = false
		elseif ai.reactDelay <= 0 then
			ai.reactPending = false
			plan.jump = true
			plan.react = true
			ai.reactTimer = ai.reactCooldown or 0.90
		end
	end

	ai.plan = plan
	ai.chasing = chase
	ai.decision = {
		alert = chase,
		direction = direction,
		targetX = plan.targetX,
		targetY = plan.targetY,
		visionDetected = vision.detected,
		visionInCone = vision.inCone,
		visionOccluded = vision.occluded,
		react = plan.react,
	}
	return plan
end

return Decision

-- Zombie steering: wander, turn at ledges/blockers, chase with jumps.
-- Movement uses the same slope mechanics as the player.
local Slope = require("src.gameplay.slope")

local ZombieAI = {}

local function postureSpeedMultiplier(posture)
	if not posture then return 1 end
	if posture.current == "lay" then
		return posture.laySpeedMultiplier or 0.5
	elseif posture.current == "duck" then
		return posture.duckSpeedMultiplier or 0.7
	end
	return 1
end

local function centre(world, id)
	local pos = world:get(id, "position")
	local size = world:get(id, "size")
	return pos.x + size.width / 2, pos.y + size.height / 2
end

-- Tallest posture that fits at the current position: normal > crawl > lay.
local function fittingPosture(physics, id, posture)
	if physics:canResizeBodyHeight(id, posture.standHeight or 128) then
		return "stand"
	elseif physics:canResizeBodyHeight(id, posture.duckHeight or 64) then
		return "duck"
	elseif physics:canResizeBodyHeight(id, posture.layHeight or 32) then
		return "lay"
	end
	return "stand"
end

function ZombieAI.update(world, dt, ctx)
	local physics = ctx.physics
	local playerId = ctx.playerId
	local hasPlayer = playerId
		and world:exists(playerId)
		and world:has(playerId, "position")
		and world:has(playerId, "size")

	for id in world:query({ "zombieAI", "body", "movement", "velocity", "position", "size" }) do
		local ai = world:get(id, "zombieAI")
		local body = world:get(id, "body")
		local movement = world:get(id, "movement")
		local velocity = world:get(id, "velocity")
		local posture = world:get(id, "posture")
		local intent = world:get(id, "intent")
		local x, y = centre(world, id)

		ai.turnCooldown = math.max(0, (ai.turnCooldown or 0) - dt)
		ai.jumpCooldown = math.max(0, (ai.jumpCooldown or 0) - dt)
		ai.backoff = math.max(0, (ai.backoff or 0) - dt)

		local chasing = false
		local direction = ai.direction or -1
		local dx, dy = 0, 0
		if hasPlayer then
			local px, py = centre(world, playerId)
			dx, dy = px - x, py - y
			if dx * dx + dy * dy <= (ai.sightRadius or 400) ^ 2 then
				chasing = true
				direction = dx >= 0 and 1 or -1
			end
		end

		if ai.backoff > 0 then
			direction = ai.backoffDirection or -direction
		end

		local speed = (movement.maxSpeed or 140)
			* (ai.speedFactor or 1)
			* (chasing and (ai.chaseMultiplier or 2) or 1)
			* postureSpeedMultiplier(posture)

		local grounded = physics:isSurfaceGrounded(id)
		local onOneWay = grounded and physics:onOneWayGround(id)
		-- The player must be clearly below the platform, not merely crouched
		-- beside the zombie, before relaxing the one-way contact.
		local playerBelowNear = hasPlayer and onOneWay and not ai.dropping
			and dy > (ai.dropMinDy or 64)
			and dy <= (ai.dropRangeY or 320)
			and math.abs(dx) <= (ai.dropRangeX or 96)

		local function clearDrop()
			ai.dropping = false
			ai.dropHold = 0
			body.oneWayDrop = false
			body.dropFixtures = nil
		end

		-- Keep the one-way contact relaxed long enough to clear the platform's
		-- oneWayMargin, then restore collisions for any platform below.
		if ai.dropping then
			ai.dropHold = (ai.dropHold or 0) - dt
			if ai.dropHold <= 0 then
				clearDrop()
			end
		end

		local noGround = not physics:hasGroundAhead(
			id, direction, ai.edgeProbe or 18, ai.groundProbe or 24
		)
		local blocked = physics:hasBlockerAhead(
			id, direction, ai.obstacleProbe or 12, 16, 24,
			hasPlayer and playerId or nil
		)

		-- A ram against another zombie or the player stops horizontal motion
		-- without any fixture in the forward probe. Detect it from the result.
		local intended = direction * speed
		if math.abs(intended) > 20 and math.abs(velocity.x) < math.abs(intended) * 0.25 then
			ai.stuck = (ai.stuck or 0) + dt
		else
			ai.stuck = 0
		end

		-- Posture priority: normal (stand) > crawl (duck) > lay. A low posture
		-- is only requested when a solid non-AABB wall ahead blocks a standing
		-- zombie from reaching the nearby player; otherwise take the tallest
		-- posture that fits at the current position.
		local waitingLow = false
		if posture and intent then
			local distSq = hasPlayer and (dx * dx + dy * dy) or math.huge
			local playerNear = distSq <= (ai.postureRange or 400) ^ 2
			local needJump = chasing and grounded and noGround
			local lowGap = chasing and playerNear and grounded
				and not ai.dropping and blocked and not needJump
			local reach = ai.obstacleProbe or 12
			local duckFits = lowGap
				and not physics:hasHeadroomAhead(id, direction, reach, posture.duckHeight or 64)
			local layFits = lowGap
				and not physics:hasHeadroomAhead(id, direction, reach, posture.layHeight or 32)
			local wallBlocksStanding = lowGap
				and physics:hasHeadroomAhead(id, direction, reach, posture.standHeight or 128)

			if wallBlocksStanding and (duckFits or layFits) then
				waitingLow = true
				intent.postureRequest = duckFits and "duck" or "lay"
			else
				intent.postureRequest = fittingPosture(physics, id, posture)
			end
		end

		local canStand = not posture or posture.current == "stand"
		local mayJump = canStand and not waitingLow
		local vy = velocity.y
		if waitingLow then
			-- Solid low wall ahead: crawl/lay under it, never jump.
		elseif mayJump and chasing and (blocked or noGround) and grounded and ai.jumpCooldown <= 0 then
			vy = -(ai.jumpSpeed or 850)
			ai.jumpCooldown = ai.jumpDelay or 0.7
			clearDrop() -- jumped away from the AABB platform
		elseif chasing and blocked and ai.backoff <= 0
			and (not grounded or ai.jumpCooldown > 0) then
			ai.backoffDirection = -direction
			ai.backoff = ai.backoffTime or 0.35
			direction = ai.backoffDirection
		elseif not chasing and (blocked or noGround) and ai.turnCooldown <= 0 then
			direction = -direction
			ai.turnCooldown = ai.turnDelay or 0.25
		end

		if not waitingLow and ai.stuck >= (ai.stuckTime or 0.18) then
			if mayJump and chasing and grounded and ai.jumpCooldown <= 0 then
				vy = -(ai.jumpSpeed or 850)
				ai.jumpCooldown = ai.jumpDelay or 0.7
				clearDrop()
			else
				direction = -direction
				ai.backoffDirection = direction
				ai.backoff = ai.backoffTime or 0.35
				ai.turnCooldown = ai.turnDelay or 0.25
			end
			ai.stuck = 0
		end

		-- Relax one-way AABB contact immediately when the player is clearly
		-- below nearby, so zombies follow through rather than waiting at the edge.
		if playerBelowNear and not ai.dropping then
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
			body.oneWayDrop = true
			ai.dropping = true
			ai.dropHold = ai.dropHoldTime or 0.3
		end

		ai.direction = direction
		ai.chasing = chasing

		local axisX, axisY, onSlope = 1, 0, false
		if grounded then
			axisX, axisY, onSlope = physics:getSurfaceAxis(id)
		end

		local tuning = movement.slopes or {}
		local target = direction * speed
		if onSlope then
			target = Slope.targetSpeed(target, axisY, tuning)
		end
		local current = velocity.x * axisX + velocity.y * axisY
		local acceleration = Slope.acceleration(current, target, tuning, {
			onSlope = onSlope,
			tangentY = axisY,
			gravityAlong = grounded and physics:getGravityY(id) * axisY or 0,
			limit = movement.deceleration or movement.acceleration or 2000,
		})

		if vy ~= velocity.y then
			physics:setVelocity(id, velocity.x, vy)
		end
		local force = acceleration * physics:getMass(id)
		physics:applyForce(id, axisX * force, axisY * force)
	end
end

return ZombieAI

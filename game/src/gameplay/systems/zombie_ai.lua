-- Zombie steering: wander, turn at ledges/blockers, chase with jumps.
-- Movement uses the same slope mechanics as the player.
local Slope = require("src.gameplay.slope")

local ZombieAI = {}

local function centre(world, id)
	local pos = world:get(id, "position")
	local size = world:get(id, "size")
	return pos.x + size.width / 2, pos.y + size.height / 2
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
		local movement = world:get(id, "movement")
		local velocity = world:get(id, "velocity")
		local x, y = centre(world, id)

		ai.turnCooldown = math.max(0, (ai.turnCooldown or 0) - dt)
		ai.jumpCooldown = math.max(0, (ai.jumpCooldown or 0) - dt)
		ai.backoff = math.max(0, (ai.backoff or 0) - dt)

		local chasing = false
		local direction = ai.direction or -1
		if hasPlayer then
			local px, py = centre(world, playerId)
			local dx, dy = px - x, py - y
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

		local grounded = physics:isSurfaceGrounded(id)
		local noGround = not physics:hasGroundAhead(
			id, direction, ai.edgeProbe or 18, ai.groundProbe or 24
		)
		local blocked = physics:hasBlockerAhead(
			id, direction, ai.obstacleProbe or 12, 16, 24,
			hasPlayer and playerId or nil
		)

		local vy = velocity.y
		if chasing and (blocked or noGround) and grounded and ai.jumpCooldown <= 0 then
			vy = -(ai.jumpSpeed or 850)
			ai.jumpCooldown = ai.jumpDelay or 0.7
		elseif chasing and blocked and ai.backoff <= 0
			and (not grounded or ai.jumpCooldown > 0) then
			ai.backoffDirection = -direction
			ai.backoff = ai.backoffTime or 0.35
			direction = ai.backoffDirection
		elseif not chasing and (blocked or noGround) and ai.turnCooldown <= 0 then
			direction = -direction
			ai.turnCooldown = ai.turnDelay or 0.25
		end

		-- A ram against another zombie or the player stops horizontal motion
		-- without any fixture in the forward probe. Detect it from the result.
		local intended = direction * speed
		if math.abs(intended) > 20 and math.abs(velocity.x) < math.abs(intended) * 0.25 then
			ai.stuck = (ai.stuck or 0) + dt
		else
			ai.stuck = 0
		end

		if ai.stuck >= (ai.stuckTime or 0.18) then
			if chasing and grounded and ai.jumpCooldown <= 0 then
				vy = -(ai.jumpSpeed or 850)
				ai.jumpCooldown = ai.jumpDelay or 0.7
			else
				direction = -direction
				ai.backoffDirection = direction
				ai.backoff = ai.backoffTime or 0.35
				ai.turnCooldown = ai.turnDelay or 0.25
			end
			ai.stuck = 0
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

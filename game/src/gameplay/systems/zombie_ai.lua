-- Zombie steering: directional vision, route-guided chase jumps, light-safe
-- one-way drops, minimal obstacle jumping, occasional player-jump reactions,
-- and wall-driven crawl/lay. Movement uses the same slope mechanics as the player.
local Slope = require("src.gameplay.slope")
local Vision = require("src.gameplay.zombie.vision")

local ZombieAI = {}

-- Upward velocity for a chase jump that climbs `rise` px, capped by
-- chaseJumpMaxDistance. Returns nil when the climb exceeds the limit so the
-- zombie stops jumping at unreachable heights instead of oscillating.
local function chaseJumpVelocity(physics, id, ai, rise)
	local maxRise = ai.chaseJumpMaxDistance or 600
	if rise > maxRise then
		return nil
	end
	local gravity = math.max(1, physics:getGravityY(id) or 4200)
	local base = ai.jumpSpeed or 850
	local cap = math.sqrt(2 * gravity * maxRise)
	local needed = math.sqrt(2 * gravity * math.max(0, rise))
	return -math.max(base, math.min(needed, cap))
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

-- Is there a static landing surface below the current platform within
-- `maxFall` of the zombie's feet? Uses only the existing static box probe.
local function hasLandingBelow(world, physics, id, maxFall, step)
	local body = world:get(id, "body")
	local cx = body.object:getX()
	local feetY = body.object:getY() + body.height / 2
	local startY = feetY
	for fixture in pairs(body.groundFixtures or {}) do
		local platformId = fixture:getUserData()
		if type(platformId) == "number" and world:has(platformId, "body") then
			local platform = world:get(platformId, "body")
			local bottom = platform.object:getY() + platform.height / 2 + 8
			if bottom > startY then startY = bottom end
		end
	end
	local probeStep = step or 32
	local halfW = body.width / 2 - 2
	local y = startY
	while y - feetY <= maxFall do
		if physics:hasStaticInBox(cx - halfW, y, cx + halfW, y + probeStep, id) then
			return true
		end
		y = y + probeStep
	end
	return false
end

function ZombieAI.update(world, dt, ctx)
	local physics = ctx.physics
	local playerId = ctx.playerId
	local hasPlayer = playerId
		and world:exists(playerId)
		and world:has(playerId, "position")
		and world:has(playerId, "size")
	local playerVel = hasPlayer and world:has(playerId, "velocity")
		and world:get(playerId, "velocity") or nil
	local playerGrounded = hasPlayer and physics:isSurfaceGrounded(playerId)
	local playerFeetY = hasPlayer and world:get(playerId, "position").y + world:get(playerId, "size").height
		or nil
	local playerX, playerY
	if hasPlayer then playerX, playerY = centre(world, playerId) end
	local graph = ctx.zombieNav and ctx.zombieNav.graph
	-- Snapshot the flock before steering so each zombie sees the same neighbor
	-- positions during this tick (the physics step runs after this system).
	local neighbors, grid = {}, {}
	local cellSize, searchRadius = 256, 200
	for otherId in world:query({ "zombieAI", "body", "position", "size" }) do
		local otherBody = world:get(otherId, "body")
		local otherAI = world:get(otherId, "zombieAI")
		searchRadius = math.max(searchRadius, otherAI.alertRadius or 300)
		local ox, oy = centre(world, otherId)
		local other = {
			id = otherId, x = ox, y = oy,
			halfWidth = otherBody.width / 2,
			halfHeight = otherBody.height / 2,
		}
		neighbors[#neighbors + 1] = other
		local gx, gy = math.floor(ox / cellSize), math.floor(oy / cellSize)
		local key = gx .. ":" .. gy
		local bucket = grid[key]
		if not bucket then bucket = {}; grid[key] = bucket end
		bucket[#bucket + 1] = other
	end
	local function nearbyAt(x, y, radius)
		local result = {}
		local minX, maxX = math.floor((x - radius) / cellSize), math.floor((x + radius) / cellSize)
		local minY, maxY = math.floor((y - radius) / cellSize), math.floor((y + radius) / cellSize)
		for gx = minX, maxX do
			for gy = minY, maxY do
				local bucket = grid[gx .. ":" .. gy]
				if bucket then
					for _, other in ipairs(bucket) do result[#result + 1] = other end
				end
			end
		end
		return result
	end
	local nearby = {}
	for _, other in ipairs(neighbors) do
		nearby[other.id] = nearbyAt(other.x, other.y, searchRadius)
	end
	local propagatedAlert, visionResults = {}, {}
	if hasPlayer then
		local queue = {}
		for _, other in ipairs(neighbors) do
			local otherAI = world:get(other.id, "zombieAI")
			local vision
			if not otherAI.alert then
				otherAI.visionCheckTimer = (otherAI.visionCheckTimer or 0) - dt
				if not otherAI.cachedVision or otherAI.visionCheckTimer <= 0 then
					otherAI.cachedVision = Vision.check(physics, world, other.id, playerId, otherAI)
					otherAI.visionCheckTimer = 0.1
				end
				vision = otherAI.cachedVision
			else
				vision = { detected = false }
			end
			visionResults[other.id] = vision
			local dx, dy = playerX - other.x, playerY - other.y
			if vision.detected or (otherAI.alert
				and math.sqrt(dx * dx + dy * dy) <= (otherAI.sightRadius or 1000))
			then
				propagatedAlert[other.id] = true
				queue[#queue + 1] = other
			end
		end
		-- Alert spreads through nearby zombies, including multi-zombie chains.
		local cursor = 1
		while cursor <= #queue do
			local source = queue[cursor]
			cursor = cursor + 1
			local sourceAI = world:get(source.id, "zombieAI")
			local radius = sourceAI.alertRadius or 300
			for _, other in ipairs(nearby[source.id]) do
				if not propagatedAlert[other.id] then
					local dx, dy = other.x - source.x, other.y - source.y
					if dx * dx + dy * dy <= radius * radius then
						propagatedAlert[other.id] = true
						queue[#queue + 1] = other
					end
				end
			end
		end
	end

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
		ai.wallCooldown = math.max(0, (ai.wallCooldown or 0) - dt)
		ai.reactTimer = math.max(0, (ai.reactTimer or 0) - dt)

		-- Vision checks run only while unalerted. Once chasing, sightRadius is
		-- the sole distance limit for maintaining the chase; exceeding it ends
		-- the chase without re-checking the cone or line of sight.
		local wasChasing = ai.alert == true or propagatedAlert[id] == true
		local chasing = false
		local direction = ai.direction or -1
		local px, py = 0, 0
		local dx, dy = 0, 0
		if hasPlayer then
			px, py = centre(world, playerId)
			dx, dy = px - x, py - y
			if propagatedAlert[id] then
				chasing = true
				ai.visionDetected = nil
			elseif wasChasing then
				chasing = math.sqrt(dx * dx + dy * dy) <= (ai.sightRadius or 1000)
				ai.visionDetected = nil
			else
				local vision = visionResults[id] or Vision.check(physics, world, id, playerId, ai)
				ai.visionDetected = vision.detected
				ai.visionInCone = vision.inCone
				ai.visionOccluded = vision.occluded
				chasing = vision.detected
			end
			if chasing then
				direction = dx >= 0 and 1 or -1
			end
		end
		local playerAbove = chasing and dy < -60
		ai.alert = chasing
		ai.chasing = chasing
		if not chasing then
			ai.route = nil
			ai.fromNode = nil
			ai.targetNode = nil
			ai.routeTimer = 0
		end

		local speed = (movement.maxSpeed or 140)
			* (ai.speedFactor or 1)
			* (chasing and (ai.chaseMultiplier or 2) or 1)
			* postureSpeedMultiplier(posture)

		local grounded = physics:isSurfaceGrounded(id)
		local onOneWay = grounded and physics:onOneWayGround(id)
		local onSlope = false
		if grounded then
			_, _, onSlope = physics:getSurfaceAxis(id)
		end
		local feetY = body.object:getY() + body.height / 2

		-- Follow the surface graph toward the player's level instead of
		-- repeatedly jumping at whatever vertical offset exists right now.
		local conn, fromNode, targetNode
		if graph and chasing then
			ai.routeTimer = (ai.routeTimer or 0) - dt
			if ai.routeTimer <= 0 or not ai.targetNode then
				ai.routeTimer = ai.routeRefreshTime or 0.20
				fromNode = graph:nodeForGround(physics, id)
				targetNode = graph:nearestNode(px, py, 420)
				ai.fromNode = fromNode
				ai.targetNode = targetNode
				ai.route = graph:route(fromNode, targetNode)
			else
				fromNode = ai.fromNode or graph:nodeForGround(physics, id)
				targetNode = ai.targetNode
			end
			if ai.route and #ai.route > 0 then
				conn = ai.route[1]
				if conn.kind ~= "drop" then
					direction = conn.targetX >= x and 1 or -1
				end
			end
		end

		-- A missing route or a climb beyond the configured jump height is an
		-- unreachable pursuit. Give route refreshes time to find an alternative,
		-- then back away briefly before letting alert expire.
		local maxRise = ai.chaseJumpMaxDistance or 600
		-- An empty route is valid when both actors share the same surface.
		local routeMissing = graph and chasing and ai.route == nil
		local postureBlockedAbove = playerAbove and posture
			and posture.current ~= "stand"
			and not physics:canResizeBodyHeight(id, posture.standHeight or 128)
		local unreachable = chasing and (dy < -maxRise or routeMissing
			or postureBlockedAbove
			or (playerAbove and (ai.failedAboveJumps or 0) >= (ai.maxFailedAboveJumps or 1)))
		if unreachable then
			ai.unreachableTimer = (ai.unreachableTimer or 0) + dt
		else
			ai.unreachableTimer = 0
			ai.fallbackTimer = nil
		end
		if chasing and (ai.unreachableTimer or 0) >= (ai.unreachableTimeout or 2.5) then
			ai.fallbackTimer = (ai.fallbackTimer or (ai.fallbackDuration or 0.8)) - dt
			if ai.fallbackTimer > 0 then
				direction = dx >= 0 and -1 or 1
			else
				chasing = false
				ai.alert = false
				ai.chasing = false
				ai.unreachableTimer = 0
				ai.fallbackTimer = nil
				ai.route = nil
				ai.fromNode = nil
				ai.targetNode = nil
				ai.routeTimer = 0
			end
		end

		if ai.backoff > 0 then
			direction = ai.backoffDirection or -direction
		end

		-- The player must be settled on a lower level, not merely passing
		-- below airborne, before considering a one-way drop.
		local playerBelowNear = hasPlayer and onOneWay and not ai.dropping
			and dy > (ai.dropMinDy or 64)
			and dy <= (ai.dropRangeY or 320)
			and math.abs(dx) <= (ai.dropRangeX or 96)
			and playerGrounded
			and playerVel ~= nil
			and math.abs(playerVel.y) < (ai.dropSettleSpeed or 80)

		local function clearDrop()
			ai.dropping = false
			ai.dropHold = 0
			ai.dropConfirm = 0
			ai.dropDelay = nil
			body.oneWayDrop = false
			body.dropFixtures = nil
		end

		-- Short confirmation + small independent delay so the group does not
		-- drop through in perfect sync.
		if playerBelowNear then
			ai.dropConfirm = (ai.dropConfirm or 0) + dt
			if ai.dropConfirm >= (ai.dropConfirmTime or 0.08) then
				if not ai.dropDelay then
					local dMin = ai.dropDelayMin or 0.05
					local dMax = math.max(dMin, ai.dropDelayMax or 0.15)
					ai.dropDelay = dMin + math.random() * (dMax - dMin)
				else
					ai.dropDelay = ai.dropDelay - dt
				end
			end
		else
			ai.dropConfirm = 0
			ai.dropDelay = nil
		end

		-- Keep the one-way contact relaxed long enough to clear oneWayMargin,
		-- then restore collisions for any platform below.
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
			hasPlayer and playerId or nil, true
		)
		-- Start obstacle jumps a little before the body reaches the wall. Keep
		-- the normal close probe above for existing blocked/stuck behaviour.
		local wallAhead = chasing and grounded and not onSlope and physics:hasBlockerAhead(
			id, direction, ai.wallSensorProbe or 36, 16, 24,
			hasPlayer and playerId or nil, true
		)
		local lowObstacleAhead = false
		if wallAhead and posture and not playerAbove then
			local sensorReach = ai.wallSensorProbe or 36
			local standBlockedAhead = physics:hasHeadroomAhead(
				id, direction, sensorReach, posture.standHeight or 128
			)
			local duckFitsAhead = standBlockedAhead
				and not physics:hasHeadroomAhead(
					id, direction, sensorReach, posture.duckHeight or 64
				)
			local layFitsAhead = standBlockedAhead
				and not physics:hasHeadroomAhead(
					id, direction, sensorReach, posture.layHeight or 32
				)
			lowObstacleAhead = standBlockedAhead and (duckFitsAhead or layFitsAhead)
			if lowObstacleAhead then wallAhead = false end
		end

		-- A jump against a flat wall that made no horizontal progress marks
		-- that obstacle as unclearable for a short time instead of retrying.
		if ai.blockedJump and grounded and not ai.wasGrounded then
			if (blocked or wallAhead) and not onSlope
				and math.abs(x - (ai.blockedJumpX or x)) < (ai.wallProgress or 16)
			then
				ai.wallCooldown = ai.wallFailTime or 1.5
				if playerAbove then
					ai.failedAboveJumps = (ai.failedAboveJumps or 0) + 1
				end
			end
			ai.blockedJump = false
		end
		if not playerAbove then ai.failedAboveJumps = 0 end
		ai.wasGrounded = grounded

		-- A ram against another zombie or the player stops horizontal motion
		-- without any fixture in the forward probe. Detect it from the result.
		local intended = direction * speed
		local zombieAhead = false
		for _, other in ipairs(nearby[id]) do
			if other.id ~= id then
				local dxOther = other.x - x
				if dxOther * direction > 0
					and dxOther * dxOther < (body.width / 2 + other.halfWidth + 32) ^ 2
					and math.abs(y - other.y) < body.height / 2 + other.halfHeight
				then
					zombieAhead = true
					break
				end
			end
		end
		if not zombieAhead and math.abs(intended) > 20 and math.abs(velocity.x) < math.abs(intended) * 0.25 then
			ai.stuck = (ai.stuck or 0) + dt
		else
			ai.stuck = 0
		end

		-- Posture priority: normal (stand) > crawl (duck) > lay. Duck/lay only
		-- while a solid low ceiling ahead blocks standing; stand up once past.
		local waitingLow = false
		if posture and intent then
			if playerAbove then
				if physics:canResizeBodyHeight(id, posture.standHeight or 128) then
					intent.postureRequest = "stand"
				else
					intent.postureRequest = nil
				end
			else
				local needJump = chasing and grounded and noGround
				local reach = ai.obstacleProbe or 12
				local standBlocked = chasing and grounded and not ai.dropping and not needJump
					and physics:hasHeadroomAhead(id, direction, reach, posture.standHeight or 128)
				local duckFits = standBlocked
					and not physics:hasHeadroomAhead(id, direction, reach, posture.duckHeight or 64)
				local layFits = standBlocked
					and not physics:hasHeadroomAhead(id, direction, reach, posture.layHeight or 32)

				if standBlocked and (duckFits or layFits) then
					waitingLow = true
					intent.postureRequest = duckFits and "duck" or "lay"
				else
					intent.postureRequest = fittingPosture(physics, id, posture)
				end
			end
		end

		local canStand = not posture or posture.current == "stand"
		local mayJump = canStand and (playerAbove or (not waitingLow and not lowObstacleAhead))

		-- A nearby player's takeoff can prompt one independent zombie reaction.
		-- This observes motion only; zombie launch physics and tuning stay local.
		local playerJumpNow = mayJump and chasing and playerVel ~= nil
			and ai.prevPlayerGrounded == true and not playerGrounded
			and playerVel.y < -(ai.reactMinJumpSpeed or 200)
			and playerVel.x * -dx >= -40
		ai.prevPlayerGrounded = playerGrounded
		local reactTrigger = false
		if playerJumpNow and ai.lastPlayerJumpTick ~= world.tick and ai.reactTimer <= 0 then
			ai.lastPlayerJumpTick = world.tick
			if math.abs(dx) <= (ai.reactRangeX or 140)
				and math.abs(dy) <= (ai.reactRangeY or 160)
				and math.random() < (ai.reactChance or 0.10)
			then
				reactTrigger = grounded
				if reactTrigger then direction = dx >= 0 and 1 or -1 end
			end
		end

		local vy = velocity.y
		local jumped = false
		if waitingLow then
			-- Solid low wall ahead: crawl/lay under it, never jump.
		elseif reactTrigger then
			vy = -(ai.jumpSpeed or 850)
			ai.reactTimer = ai.reactCooldown or 0.8
			jumped = true
			clearDrop()
		elseif mayJump and chasing and grounded
			and ai.jumpCooldown <= 0 and ai.wallCooldown <= 0
		then
			local jumpVY
			if conn and conn.kind == "jump" then
				-- Walk to the launch edge of the current surface before
				-- committing to the route's jump.
				local from = fromNode or (graph and graph:nodeForGround(physics, id))
				local launchX = from and (direction > 0 and from.right or from.left) or x
				if noGround or math.abs(x - launchX) <= (ai.edgeProbe or 16) + 28 then
					jumpVY = chaseJumpVelocity(physics, id, ai, feetY - conn.targetY)
				end
			elseif (blocked or wallAhead or noGround) and playerFeetY then
				-- Local obstacle or gap while on the player's surface: jump
				-- only when the player's level is within the chase jump limit.
				jumpVY = chaseJumpVelocity(physics, id, ai, feetY - playerFeetY)
			end
			if jumpVY then
				vy = jumpVY
				ai.jumpCooldown = ai.jumpDelay or 0.7
				if (blocked or wallAhead) and not noGround and not onSlope then
					ai.blockedJump = true
					ai.blockedJumpX = x
				end
				jumped = true
				clearDrop()
				if conn and conn.kind == "jump" then
					ai.route = nil
					ai.routeTimer = 0
				end
			end
		elseif chasing and blocked and grounded and ai.backoff <= 0
			and (ai.jumpCooldown > 0 or ai.wallCooldown > 0) then
			ai.backoffDirection = -direction
			ai.backoff = ai.backoffTime or 0.35
			direction = ai.backoffDirection
		elseif not chasing and (blocked or noGround) and ai.turnCooldown <= 0 then
			direction = -direction
			ai.turnCooldown = ai.turnDelay or 0.25
		end

		if not waitingLow and ai.stuck >= (ai.stuckTime or 0.18) then
			local stuckTargetY = conn and conn.targetY or (not playerAbove and playerFeetY or nil)
			local stuckJumpVY = stuckTargetY
				and chaseJumpVelocity(physics, id, ai, feetY - stuckTargetY)
			if mayJump and chasing and grounded and stuckJumpVY
				and ai.jumpCooldown <= 0 and ai.wallCooldown <= 0
			then
				vy = stuckJumpVY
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

		-- Final re-check right before disabling collision: player still settled
		-- below and a reachable landing surface exists.
		if playerBelowNear and ai.dropDelay and ai.dropDelay <= 0
			and not jumped and hasLandingBelow(
				world, physics, id, ai.maxSafeFall or 400, ai.landingProbeStep
			)
		then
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
				ai.dropping = true
				ai.dropHold = ai.dropHoldTime or 0.3
			else
				body.dropFixtures = nil
			end
			ai.dropConfirm = 0
			ai.dropDelay = nil
		end

		ai.direction = direction
		ai.chasing = chasing

		local axisX, axisY, onSlopeAxis = 1, 0, false
		if grounded then
			axisX, axisY, onSlopeAxis = physics:getSurfaceAxis(id)
		end

		local tuning = movement.slopes or {}
		local target = direction * speed
		-- Slow down when moving toward another zombie on the same vertical
		-- band. Keep the chosen direction unchanged so separation never feeds
		-- into obstacle or stuck handling (and therefore cannot cause a jump).
		local speedScale = 1
		local halfWidth = body.width / 2
		local halfHeight = body.height / 2
		for _, other in ipairs(nearby[id]) do
			if other.id ~= id and math.abs(y - other.y) < halfHeight + other.halfHeight then
				local dxOther = x - other.x
				local distance = math.abs(dxOther)
				local clearance = halfWidth + other.halfWidth
				local approach = dxOther * direction < 0
				if approach and distance < clearance + 96 then
					local scale = math.max(0, math.min(1, (distance - clearance) / 96))
					speedScale = math.min(speedScale, scale)
				end
			end
		end
		target = target * speedScale
		if onSlopeAxis then
			target = Slope.targetSpeed(target, axisY, tuning)
		end
		local current = velocity.x * axisX + velocity.y * axisY
		local acceleration = Slope.acceleration(current, target, tuning, {
			onSlope = onSlopeAxis,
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

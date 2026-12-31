-- Zombie navigation (TASK VI.1, Sections IV, V, VI, VII, VIII).
-- Evaluates platforms, edges, obstacles, posture clearance and jump/drop
-- feasibility, then selects one deliberate action at a time. Produces a
-- movement plan; locomotion executes it through the existing physics systems.
local Navigation = {}

local function clamp(value, lo, hi)
	return math.max(lo, math.min(hi, value))
end

-- Is there a static landing surface below the current platform within maxFall?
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
	local probeStep = step or 24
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

local function initNav(ai, x)
	ai.nav = {
		action = "approach",
		actionTime = 0,
		wallCooldown = 0,
		wallJumpX = nil,
		wallJumpPending = false,
		backoff = 0,
		backoffDir = 1,
		postureTimer = 0,
		postureAnchorX = x,
		stuckCooldown = 0,
		dropConfirm = 0,
		dropDelay = nil,
		routeTimer = 0,
		route = nil,
		targetNode = nil,
		conn = nil,
		jumpTargetX = nil,
		jumpTargetY = nil,
		jumpReason = nil,
		blocked = false,
		noGround = false,
		standBlocked = false,
		stuck = false,
	}
	return ai.nav
end

-- Static jump envelope from the existing jump speed, gravity and chase speed.
local function jumpEnvelope(actor, physics, targetX, targetY, launchX)
	local ai = actor.ai
	local gravity = math.max(1, physics:getGravityY(actor.id) or 4200)
	local jumpSpeed = ai.jumpSpeed or 1600
	local maxHeight = jumpSpeed * jumpSpeed / (2 * gravity) * (ai.jumpHeightFactor or 0.85)
	local move = actor.movement or {}
	local speed = (move.maxSpeed or 140)
		* (ai.chaseMultiplier or 2.4)
		* (ai.speedFactor or 1)
	local rise = actor.y - targetY -- positive means target is higher
	if rise > maxHeight then
		return false, "tooHigh"
	end
	local remaining = math.sqrt(math.max(0, jumpSpeed * jumpSpeed - 2 * gravity * math.max(0, rise)))
	local flight = (jumpSpeed + remaining) / gravity
	local reach = math.abs((launchX or actor.x) - targetX)
	local maxReach = speed * flight * (ai.jumpReachFactor or 0.80) + (actor.body.width or 64)
	if reach > maxReach then
		return false, "tooFar"
	end
	return true, "ok"
end

local function jumpClear(physics, actor, targetX, targetY, launchX)
	local posture = actor.posture
	local standHeight = posture and posture.standHeight or 128
	if physics:hasHeadroom(actor.id, standHeight + 6) then
		return false
	end
	local x, y = launchX or actor.x, actor.y
	local headY = y - standHeight * 0.65
	local hit = physics:rayCastStatic(x, headY, targetX, targetY - standHeight * 0.65, true)
	if hit and hit.fraction < 0.90 then
		return false
	end
	return true
end

local function setAction(nav, action)
	if nav.action ~= action then
		nav.action = action
		nav.actionTime = 0
	end
end

function Navigation.update(world, dt, ctx, actor)
	local ai = actor.ai
	local physics = actor.physics
	local plan = actor.plan
	local nav = ai.nav or initNav(ai, actor.x)
	ai.nav = nav
	local graph = ctx.zombieNav and ctx.zombieNav.graph
	local motion = ai.motion
	local posture = actor.posture
	local tuning = ai

	nav.actionTime = nav.actionTime + dt
	nav.wallCooldown = math.max(0, nav.wallCooldown - dt)
	nav.backoff = math.max(0, nav.backoff - dt)
	nav.stuckCooldown = math.max(0, nav.stuckCooldown - dt)
	nav.routeTimer = nav.routeTimer - dt

	local grounded = physics:isSurfaceGrounded(actor.id)
	local onOneWay = grounded and physics:onOneWayGround(actor.id)
	local canGround = motion and motion.canGround or grounded
	local jumpArmed = motion and motion.jumpArmed and motion.state ~= "STUCK"
	local postureReady = not posture or (
		posture.current == "stand"
		and posture.transitioning ~= true
		and math.abs((posture.currentHeight or posture.standHeight or 128) - (posture.standHeight or 128)) < 0.01
	)
	local currentPosture = posture and posture.current or "stand"
	local standHeight = posture and posture.standHeight or 128
	local duckHeight = posture and posture.duckHeight or 64
	local layHeight = posture and posture.layHeight or 32
	local chase = ai.alert == true
	local direction = plan.moveDir
	local edgeProbe = tuning.edgeProbe or 16
	local groundProbe = tuning.groundProbe or 30
	local obstacleProbe = tuning.obstacleProbe or 14

	local noGround = canGround and not physics:hasGroundAhead(
		actor.id, direction, edgeProbe, groundProbe
	)
	local blocked = canGround and physics:hasBlockerAhead(
		actor.id, direction, obstacleProbe, 16, 24,
		chase and ctx.playerId or nil
	)
	local standBlocked = canGround and physics:hasHeadroomAhead(
		actor.id, direction, obstacleProbe, standHeight
	)
	local duckBlocked = canGround and physics:hasHeadroomAhead(
		actor.id, direction, obstacleProbe, duckHeight
	)
	local layBlocked = canGround and physics:hasHeadroomAhead(
		actor.id, direction, obstacleProbe, layHeight
	)

	nav.noGround = noGround
	nav.blocked = blocked
	nav.standBlocked = standBlocked

	-- A jump that landed against a flat wall without horizontal progress marks
	-- that obstacle as unclearable instead of retrying it forever.
	local landed = motion and motion.landed == true
	if motion then motion.landed = false end
	if nav.wallJumpPending and landed then
		local progress = math.abs(actor.x - (nav.wallJumpX or actor.x))
		if progress < (tuning.wallProgress or 14) and blocked then
			nav.wallCooldown = tuning.wallFailTime or 1.2
		end
		nav.wallJumpPending = false
	end

	-- Locomotion reports a genuine movement failure; stop the current action
	-- and re-evaluate the obstacle or route (Section VIII).
	if motion and motion.stuckEvent then
		nav.stuckCooldown = tuning.stuckRecoverTime or 0.40
		nav.wallCooldown = math.max(nav.wallCooldown, 0.25)
		nav.route = nil
		nav.backoff = tuning.backoffTime or 0.35
		nav.backoffDir = -direction
		nav.stuck = true
	else
		nav.stuck = motion and motion.state == "STUCK" or false
	end

	-- Route selection from the lightweight platform graph. When no route to the
	-- player's platform exists, stop instead of chasing impossible coordinates.
	local conn
	if graph and chase and plan.targetX ~= nil then
		if nav.routeTimer <= 0 or not nav.targetNode then
			nav.routeTimer = tuning.routeRefreshTime or 0.20
			local fromNode = graph:nodeForGround(physics, actor.id)
			local targetNode = graph:nearestNode(plan.targetX, plan.targetY, 420)
			nav.targetNode = targetNode
			nav.route = graph:route(fromNode, targetNode)
		end
		if nav.route and #nav.route > 0 then
			conn = nav.route[1]
			plan.navTargetX = conn.targetX
			plan.navTargetY = conn.targetY
			if conn.kind ~= "drop" then
				direction = conn.targetX >= actor.x and 1 or -1
			end
		elseif plan.navTargetX == nil then
			plan.navTargetX = plan.targetX
			plan.navTargetY = plan.targetY
		end
	else
		nav.route = nil
		nav.targetNode = nil
	end
	nav.conn = conn

	-- Clear nav target when unalerted or route disappears.
	if not chase or conn == nil then
		plan.navTargetX = chase and plan.targetX or nil
		plan.navTargetY = chase and plan.targetY or nil
	end

	-- One deliberate action at a time, in priority order.
	plan.postureRequest = nil
	plan.jump = plan.jump == true
	plan.drop = false
	plan.wait = false
	nav.jumpTargetX, nav.jumpTargetY, nav.jumpReason = nil, nil, nil

	-- 1. Stuck recovery: stop the failed intention and let the posture/route
	-- evaluation choose a different one once recovery finishes.
	if nav.stuckCooldown > 0 then
		plan.moveDir = 0
		plan.wait = true
		plan.speedMode = "walk"
		setAction(nav, "stuck")
		ai.direction = direction
		return
	end

	-- 2. Safe posture restoration: lay -> duck -> stand, only when headroom
	-- exists both here and ahead. Never stand under overhead geometry.
	if currentPosture ~= "stand" then
		if currentPosture == "lay" then
			if not physics:hasHeadroom(actor.id, duckHeight)
				or not physics:canResizeBodyHeight(actor.id, duckHeight)
			then
				plan.postureRequest = "duck"
				plan.wait = true
				setAction(nav, "restore")
				ai.direction = direction
				return
			end
		end
		local canStandHere = not physics:hasHeadroom(actor.id, standHeight)
			and physics:canResizeBodyHeight(actor.id, standHeight)
		if canStandHere and not standBlocked then
			plan.postureRequest = currentPosture == "lay" and "duck" or "stand"
			plan.wait = true
			setAction(nav, "restore")
			nav.postureTimer = 0
			nav.postureAnchorX = actor.x
			ai.direction = direction
			return
		end
		-- Still under a low ceiling: keep the low posture and advance.
		plan.postureRequest = currentPosture
		plan.speedMode = "walk"
		setAction(nav, "posture")
	end

	-- 3. Obstacle posture escalation: stand blocked -> duck -> lay -> stop.
	-- Each step must confirm progress before escalating further.
	if chase and canGround and not plan.react and standBlocked and not noGround
		and nav.wallCooldown <= 0
	then
		local wanted = not duckBlocked and "duck"
			or (not layBlocked and "lay" or nil)
		if wanted then
			if currentPosture ~= wanted then
				plan.postureRequest = wanted
				nav.postureTimer = 0
				nav.postureAnchorX = actor.x
			else
				nav.postureTimer = nav.postureTimer + dt
				if nav.postureTimer >= (tuning.postureProgressTime or 0.30)
					and math.abs(actor.x - nav.postureAnchorX) < (tuning.postureMinProgress or 6)
				then
					if wanted == "duck" and not layBlocked then
						plan.postureRequest = "lay"
						nav.postureTimer = 0
						nav.postureAnchorX = actor.x
					else
						-- Neither posture passes: stop pushing and reconsider.
						nav.wallCooldown = tuning.wallFailTime or 1.2
						nav.backoff = tuning.backoffTime or 0.35
						nav.backoffDir = -direction
						plan.wait = true
						plan.moveDir = 0
						setAction(nav, "blocked")
						ai.direction = direction
						return
					end
				end
			end
			plan.speedMode = "walk"
			setAction(nav, "posture")
			ai.direction = direction
			return
		end
	end

	-- 4. Player-confirmed one-way drop: settled player below, safe landing,
	-- short confirmation and independent per-zombie delay.
	if chase and onOneWay and motion and motion.state ~= "PREPARING_JUMP" then
		local dy, dx = actor.dy, actor.dx
		local playerSettled = actor.playerGrounded and actor.playerVel ~= nil
			and math.abs(actor.playerVel.y) < (tuning.dropSettleSpeed or 80)
		local playerBelowNear = dy > (tuning.dropMinDy or 60)
			and dy <= (tuning.dropRangeY or 340)
			and math.abs(dx) <= (tuning.dropRangeX or 110)
			and playerSettled
		if playerBelowNear then
			nav.dropConfirm = nav.dropConfirm + dt
			if nav.dropConfirm >= (tuning.dropConfirmTime or 0.10) then
				if not nav.dropDelay then
					local dMin = tuning.dropDelayMin or 0.04
					local dMax = math.max(dMin, tuning.dropDelayMax or 0.18)
					nav.dropDelay = dMin + math.random() * (dMax - dMin)
				else
					nav.dropDelay = nav.dropDelay - dt
				end
			end
		else
			nav.dropConfirm = 0
			nav.dropDelay = nil
		end
		if nav.dropDelay and nav.dropDelay <= 0
			and hasLandingBelow(world, physics, actor.id, tuning.maxSafeFall or 420)
		then
			plan.drop = true
			nav.dropConfirm = 0
			nav.dropDelay = nil
			setAction(nav, "drop")
		end
	else
		nav.dropConfirm = 0
		nav.dropDelay = nil
	end

	-- 5. Jump decisions. Only one jump request, only while grounded, armed and
	-- standing; locomotion owns launch, airborne states and landing recovery.
	if canGround and jumpArmed and postureReady and not plan.drop
		and nav.wallCooldown <= 0
	then
		if plan.react then
			-- Independent reaction to a nearby player jump (decision-owned).
			if not jumpClear(physics, actor, actor.x + direction * 120, actor.y - 100) then
				plan.jump = false
				plan.react = false
			end
		elseif not chase and (noGround or blocked) and not plan.jump then
			-- Unalerted wandering turns at ledges and blockers, never jumps.
			direction = -direction
		elseif chase and (noGround or blocked or (conn and conn.kind == "jump")) then
			local jumpTargetX, jumpTargetY, reason, launchX
			if conn and conn.kind == "jump" then
				jumpTargetX, jumpTargetY, reason = conn.targetX, conn.targetY, "route"
				if not noGround then
					-- Approach the launch edge before committing to a route jump.
					local fromNode = graph and graph:nodeForGround(physics, actor.id) or nil
					if fromNode then
						local edgeX = direction > 0 and fromNode.right or fromNode.left
						if math.abs(actor.x - edgeX) > (edgeProbe + 28) then
							reason = nil
						else
							launchX = edgeX
						end
					end
				end
			elseif noGround then
				jumpTargetX = actor.x + direction * 190
				jumpTargetY = actor.y - 40
				if physics:hasGroundAhead(actor.id, direction, 80, 420) then
					jumpTargetY = actor.y + 60
				end
				reason = "gap"
			else
				jumpTargetX = actor.x + direction * 110
				jumpTargetY = actor.y - 90
				reason = "wall"
			end
			if reason then
				local feasible = jumpEnvelope(actor, physics, jumpTargetX, jumpTargetY, launchX)
				if feasible and jumpClear(physics, actor, jumpTargetX, jumpTargetY, launchX) then
					plan.jump = true
					nav.jumpTargetX, nav.jumpTargetY, nav.jumpReason = jumpTargetX, jumpTargetY, reason
					if reason == "wall" then
						nav.wallJumpX = actor.x
						nav.wallJumpPending = true
					end
					setAction(nav, "jump")
				elseif reason == "gap" or reason == "route" then
					-- No feasible jump across this gap: stop at the edge and
					-- re-evaluate the route instead of attempting it repeatedly.
					plan.wait = true
					plan.moveDir = 0
					nav.wallCooldown = 0.40
					setAction(nav, "edge")
				elseif reason == "wall" then
					nav.wallCooldown = tuning.wallFailTime or 1.2
					nav.backoff = tuning.backoffTime or 0.35
					nav.backoffDir = -direction
				end
			end
		end
	end

	-- 6. Backoff / unreachable target: stop pushing against an unclearable
	-- obstacle; briefly retreat and let route evaluation try an alternative.
	if nav.backoff > 0 and not blocked then
		nav.backoff = 0
	end
	if nav.backoff > 0 then
		direction = nav.backoffDir
		plan.speedMode = "walk"
		setAction(nav, "backoff")
	elseif chase and conn == nil and not plan.jump and not plan.drop
		and not noGround and not blocked
	then
		-- No graph route to the player's surface: approach only if on the same
		-- surface; otherwise wait and re-evaluate periodically.
		local fromNode = graph and graph:nodeForGround(physics, actor.id) or nil
		if nav.targetNode and fromNode ~= nav.targetNode then
			plan.wait = true
			plan.moveDir = 0
			setAction(nav, "unreachable")
		end
	end

	if not chase then
		plan.speedMode = "walk"
		if not plan.jump then
			setAction(nav, "wander")
		end
	end

	plan.moveDir = direction
	ai.direction = direction
	return plan
end

return Navigation

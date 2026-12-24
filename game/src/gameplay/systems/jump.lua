-- game/src/gameplay/systems/jump.lua
-- One jump system with two selectable paths:
--   simple   - instant full jump, repeatable while held after landing
--   advanced - press for a heavy upward impulse; holding softens gravity so
--              the rise continues while upward speed decays with height;
--              releasing or running out of stamina cuts the rise and falls.
-- Both paths share the coyote/buffer/wall/collision rules and stamina tuning.
local Jump = {}

local function clamp01(value)
	if value < 0 then
		return 0
	elseif value > 1 then
		return 1
	end

	return value
end

local function costBounds(movement)
	local minCost = math.max(0, movement.jumpMinCost or 5)
	return minCost, math.max(minCost, movement.jumpMaxCost or minCost)
end

local function clearJumpState(state)
	state.ascending = false
	state.ascendTime = 0
	state.pressBuffer = 0
	state.wallJump = false
	state.wallNormalX = nil
end

local function stopAscent(id, state, movement, vel, ctx, cutUpward)
	state.ascending = false
	state.ascendTime = 0
	state.wallJump = false
	state.wallNormalX = nil

	if cutUpward and vel.y < 0 then
		-- Damp rather than zero: residual upward speed bleeds off under full
		-- gravity for a natural, smooth turn into the fall.
		local keep = clamp01(movement.jumpReleaseCut or 0.5)
		vel.y = vel.y * keep
		ctx.physics:setVelocity(id, vel.x, vel.y)
	end
end

-- Simple (instant) path: full launch cost buys full jump speed immediately.
local function launch(id, state, movement, stamina, vel, ctx)
	local minCost, maxCost = costBounds(movement)

	-- A wall jump needs the minimum stamina cost before any launch or spend.
	if state.wallJump and math.max(0, stamina.current) < minCost then
		clearJumpState(state)
		return
	end

	local spent = math.min(math.max(0, stamina.current), maxCost)

	-- Spending less than jumpMinCost still yields the baseline hop, so
	-- jumpMinSpeed stays reachable even with depleted stamina.
	local costRatio = maxCost > minCost and (spent - minCost) / (maxCost - minCost) or 0
	costRatio = clamp01(costRatio)
	stamina.current = math.max(0, stamina.current - spent)

	local minSpeed = movement.jumpMinSpeed or 0
	local maxSpeed = movement.jumpMaxSpeed or minSpeed
	local jumpSpeed = minSpeed + costRatio * (maxSpeed - minSpeed)
	stamina.regenTimer = stamina.delay
	vel.y = -jumpSpeed

	if state.wallJump then
		if state.wallNormalX then
			-- Same cost ratio that drives jump height now drives wall push.
			vel.x = state.wallNormalX * (movement.wallJumpSpeed or 460) * costRatio
		end
		state.wallJumpUsed = true
	end

	ctx.physics:setVelocity(id, vel.x, vel.y)
	state.jumpConsumed = true
	state.leftGroundAfterJump = false
	state.coyote = 0
	clearJumpState(state)
end

local function normalise(mechanic)
	return mechanic == "simple" and "simple" or "advanced"
end

-- Shared ascent cleanup for UI changes and in-game switching. No separate
-- mechanic flag is stored; callers mutate settings.jumpMechanic directly.
function Jump.clearAscent(world)
	if not world then return end

	for id in world:query({ "jumpState" }) do
		local state = world:get(id, "jumpState")
		if state.ascending then clearJumpState(state) end
	end
end

function Jump.setMechanic(world, settings, mechanic)
	mechanic = normalise(mechanic)

	if type(settings) == "table" then
		settings.jumpMechanic = mechanic
	end

	Jump.clearAscent(world)
	return mechanic
end

function Jump.toggleMechanic(world, settings)
	local current = type(settings) == "table"
		and normalise(settings.jumpMechanic)
		or "advanced"

	return Jump.setMechanic(world, settings, current == "simple" and "advanced" or "simple")
end

-- Advanced launch: heavy upward impulse paid for by the minimum stamina cost.
local function startJump(id, state, movement, stamina, vel, ctx, useWallJump, wallNormalX)
	local minCost = select(1, costBounds(movement))
	local launchSpeed = movement.jumpLaunchSpeed or movement.jumpMinSpeed or 0
	local canAfford = math.max(0, stamina.current) >= minCost

	-- A wall jump needs the minimum stamina cost before any launch or spend.
	if useWallJump and not canAfford then
		clearJumpState(state)
		return
	end

	-- Depleted ground stamina still gives the smaller zero-stamina hop.
	local launch = canAfford and launchSpeed or (movement.jumpMinSpeed or 0)
	local spent = canAfford and minCost or math.min(math.max(0, stamina.current), minCost)
	stamina.current = math.max(0, stamina.current - spent)
	stamina.regenTimer = stamina.delay

	state.jumpConsumed = true
	state.leftGroundAfterJump = false
	state.coyote = 0
	state.pressBuffer = 0
	state.wallJump = useWallJump
	state.wallNormalX = useWallJump and wallNormalX or nil

	vel.y = -launch
	if useWallJump and wallNormalX then
		vel.x = wallNormalX * (movement.wallJumpSpeed or 460)
		state.wallJumpUsed = true
	end
	ctx.physics:setVelocity(id, vel.x, vel.y)

	-- With no stamina left there is no hold assist, just the ballistic hop.
	if stamina.current > 0 then
		state.ascending = true
		state.ascendTime = 0
	else
		clearJumpState(state)
	end
end

-- Gravity stays in charge of the arc: the hold assist is always weaker than
-- gravity, so upward speed decays as height grows. Stamina is spent in
-- proportion to height gained; release or exhaustion cuts the rise.
local function advanceAscent(id, state, movement, stamina, vel, ctx, intent, dt, surfaceGrounded)
	if not intent.jumpHeld or intent.jumpReleased then
		stopAscent(id, state, movement, vel, ctx, true)
		return
	end

	local holdTime = math.max(0.0001, movement.jumpHoldTime or 0.55)
	if (state.ascendTime or 0) >= holdTime then
		-- Maximum hold reached; let the remaining arc finish naturally.
		stopAscent(id, state, movement, vel, ctx, false)
		return
	end

	-- A landed contact ends this jump's hold assist so a held button can restart.
	if surfaceGrounded and (state.ascendTime or 0) > 0.05 then
		stopAscent(id, state, movement, vel, ctx, false)
		return
	end

	local minCost, maxCost = costBounds(movement)
	local liftBudget = maxCost - minCost
	local launchSpeed = movement.jumpLaunchSpeed or movement.jumpMinSpeed or 0
	local gravity = math.max(0, ctx.physics:getGravityY(id) or 0)
	-- Always leave most of gravity in control, even on low-gravity levels.
	local holdAccel = math.min(movement.jumpHoldAcceleration or 600, gravity * 0.75)
	local netDecel = math.max(0.0001, gravity - holdAccel)
	local apexTime = math.min(holdTime, launchSpeed / netDecel)
	local expectedHeight = launchSpeed * apexTime - 0.5 * netDecel * apexTime * apexTime
	local costPerHeight = liftBudget / math.max(1, expectedHeight)

	local gainedHeight = math.max(0, -vel.y) * dt
	local cost = gainedHeight * costPerHeight
	if math.max(0, stamina.current) < cost then
		-- Stamina ran out before max height: stop gaining height and fall.
		stamina.current = 0
		stamina.regenTimer = stamina.delay
		stopAscent(id, state, movement, vel, ctx, true)
		return
	end

	stamina.current = stamina.current - cost
	stamina.regenTimer = stamina.delay
	state.ascendTime = (state.ascendTime or 0) + dt

	local mass = ctx.physics:getMass(id)
	ctx.physics:applyForce(id, 0, -mass * holdAccel)
end

function Jump.update(world, dt, ctx)
	local mechanic = normalise(ctx and ctx.jumpMechanic)

	for id in world:query({
		"playerControl",
		"effectiveMovement",
		"stamina",
		"intent",
		"velocity",
		"body",
		"jumpState",
		"posture",
	}) do
		local movement = world:get(id, "effectiveMovement")
		local stamina = world:get(id, "stamina")
		local intent = world:get(id, "intent")
		local vel = world:get(id, "velocity")
		local state = world:get(id, "jumpState")
		local posture = world:get(id, "posture")
		local postureReady = posture.current == "stand"
			and posture.transitioning ~= true
			and math.abs((posture.currentHeight or posture.standHeight) - posture.standHeight) < 0.01

		local surfaceGrounded = ctx.physics:isSurfaceGrounded(id)
		local touching = ctx.physics:isGrounded(id)

		-- One wall jump per wall touch. Landing or leaving resets it.
		-- Faceted/spiky contacts can alternate between floor and wall normals.
		-- Only re-arm a wall jump after being fully detached for a short time.
		if touching then
			state.wallJumpDetachTime = 0
		else
			state.wallJumpDetachTime = (state.wallJumpDetachTime or 0) + dt
			if state.wallJumpDetachTime >= 0.08 then
				state.wallJumpUsed = false
			end
		end

		-- Re-arm after leaving a floor/slope and landing again. Track floor contact
		-- separately from wall contact so a wall beside the player cannot keep a
		-- landed jump consumed.
		if state.jumpConsumed then
			if not surfaceGrounded then
				state.leftGroundAfterJump = true
			elseif state.leftGroundAfterJump then
				state.jumpConsumed = false
				state.leftGroundAfterJump = false
				state.jumpDetachTime = 0
				state.wallJumpUsed = false
			end
		else
			state.leftGroundAfterJump = false
			state.jumpDetachTime = 0
		end

		-- Coyote time comes only from real floors/slopes, never walls, and a
		-- used jump cannot refresh it from a lingering contact.
		if surfaceGrounded and state.jumpConsumed ~= true then
			state.coyote = movement.coyoteTime
		else
			state.coyote = math.max(0, (state.coyote or 0) - dt)
		end

		if intent.jumpPressed then
			state.pressBuffer = movement.jumpBufferTime
		else
			state.pressBuffer = math.max(0, (state.pressBuffer or 0) - dt)
		end

		-- Postures and collider transitions cannot buffer or launch jumps.
		if not postureReady then
			clearJumpState(state)
			state.coyote = 0
		end

		local wallNormalX = touching and ctx.physics:getWallNormalX(id) or nil
		local mayWallJump = wallNormalX ~= nil and state.wallJumpUsed ~= true
		local canGroundJump = state.jumpConsumed ~= true
			and (surfaceGrounded or (state.coyote or 0) > 0)
		local canJump = postureReady and (canGroundJump or mayWallJump)
		-- Standing next to a wall still uses the normal ground jump.
		local useWallJump = mayWallJump and not canGroundJump

		if mechanic == "simple" then
			-- Instant full jump. Holding repeats it after each landing; there is
			-- no hold-to-lift phase and no double-tap gesture.
			local requested = intent.jumpPressed
				or intent.jumpHeld
				or (state.pressBuffer or 0) > 0

			if requested and canJump then
				state.wallJump = useWallJump
				state.wallNormalX = useWallJump and wallNormalX or nil
				launch(id, state, movement, stamina, vel, ctx)
			end
		elseif mechanic == "advanced" then
			if not state.ascending then
				local jumpRequested = intent.jumpHeld or (state.pressBuffer or 0) > 0
				if jumpRequested and canJump then
					startJump(id, state, movement, stamina, vel, ctx, useWallJump, wallNormalX)
				end
			end

			if state.ascending then
				advanceAscent(
					id, state, movement, stamina, vel, ctx, intent, dt, surfaceGrounded
				)
			end
		end
	end
end

return Jump

-- game/src/gameplay/systems/jump.lua
-- Two jump mechanics sharing coyote/buffer/wall/landing rules and a stamina gate:
--   simple   - instant jump whose peak and full cost match a max advanced jump
--   advanced - heavy launch for jumpMinCost; holding softens gravity for extra
--              height paid per unit of rise, release or exhaustion cuts it.
local Jump = {}

local function clamp01(value)
	return math.max(0, math.min(1, value))
end

local function costBounds(movement)
	local minCost = math.max(0, movement.jumpMinCost or 10)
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
		-- Damp instead of zeroing so full gravity turns the rise into a fall.
		vel.y = vel.y * clamp01(movement.jumpReleaseCut or 0.5)
		ctx.physics:setVelocity(id, vel.x, vel.y)
	end
end

-- Hold-assist profile shared by the ascent cost model and the simple peak.
local function ascentProfile(movement, gravity)
	local holdTime = math.max(0.0001, movement.jumpHoldTime or 0.55)
	local launchSpeed = movement.jumpLaunchSpeed or movement.jumpMinSpeed or 0
	local holdAccel = math.min(movement.jumpHoldAcceleration or 600, gravity * 0.75)
	local netDecel = math.max(0.0001, gravity - holdAccel)
	local apexTime = math.min(holdTime, launchSpeed / netDecel)
	local holdHeight = launchSpeed * apexTime - 0.5 * netDecel * apexTime * apexTime
	return holdTime, launchSpeed, holdAccel, netDecel, apexTime, holdHeight
end

-- Peak height of a full-cost, full-hold advanced jump.
local function maxAdvancedHeight(movement, gravity)
	local _, launchSpeed, _, netDecel, apexTime, holdHeight = ascentProfile(movement, gravity)
	local remainingSpeed = math.max(0, launchSpeed - netDecel * apexTime)
	return holdHeight + remainingSpeed * remainingSpeed / (2 * gravity)
end

-- Simple launch: cost buys height above the jumpMinSpeed baseline.
local function launch(id, state, movement, stamina, vel, ctx, wallFixture)
	local minCost, maxCost = costBounds(movement)
	local spent = math.min(stamina.current, maxCost)
	local costRatio = clamp01(maxCost > minCost and (spent - minCost) / (maxCost - minCost) or 0)
	stamina.current = stamina.current - spent
	stamina.regenTimer = stamina.delay

	local gravity = ctx.physics:getGravityY(id) or 0
	local minSpeed = movement.jumpMinSpeed or 0
	local jumpSpeed
	if gravity > 0 then
		local minHeight = minSpeed * minSpeed / (2 * gravity)
		local height = minHeight
			+ costRatio * math.max(0, maxAdvancedHeight(movement, gravity) - minHeight)
		jumpSpeed = math.sqrt(2 * gravity * height)
	else
		jumpSpeed = minSpeed + costRatio * ((movement.jumpLaunchSpeed or minSpeed) - minSpeed)
	end
	vel.y = -jumpSpeed

	if state.wallJump then
		if state.wallNormalX then
			vel.x = state.wallNormalX * (movement.wallJumpSpeed or 460) * costRatio
		end
		state.wallJumpUsed = true
		state.lastWallFixture = wallFixture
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

-- Clears an active hold when switching mechanics.
function Jump.clearAscent(world)
	if not world then return end

	for id in world:query({ "jumpState" }) do
		local state = world:get(id, "jumpState")
		if state.ascending then clearJumpState(state) end
	end
end

function Jump.setMechanic(world, settings, mechanic)
	mechanic = normalise(mechanic)
	if type(settings) == "table" then settings.jumpMechanic = mechanic end
	Jump.clearAscent(world)
	return mechanic
end

function Jump.toggleMechanic(world, settings)
	local current = type(settings) == "table" and normalise(settings.jumpMechanic) or "advanced"
	return Jump.setMechanic(world, settings, current == "simple" and "advanced" or "simple")
end

-- Advanced launch: heavy impulse paid for by jumpMinCost.
local function startJump(id, state, movement, stamina, vel, ctx, useWallJump, wallNormalX, wallFixture)
	local minCost = select(1, costBounds(movement))
	stamina.current = stamina.current - minCost
	stamina.regenTimer = stamina.delay

	state.jumpConsumed = true
	state.leftGroundAfterJump = false
	state.coyote = 0
	state.pressBuffer = 0
	state.wallJump = useWallJump
	state.wallNormalX = useWallJump and wallNormalX or nil

	vel.y = -(movement.jumpLaunchSpeed or movement.jumpMinSpeed or 0)
	if useWallJump and wallNormalX then
		vel.x = wallNormalX * (movement.wallJumpSpeed or 460)
		state.wallJumpUsed = true
		state.lastWallFixture = wallFixture
	end
	ctx.physics:setVelocity(id, vel.x, vel.y)

	if stamina.current > 0 then
		state.ascending = true
		state.ascendTime = 0
	else
		clearJumpState(state)
	end
end

-- Hold assist is weaker than gravity, so rise decays with height while
-- stamina is charged per unit of height gained.
local function advanceAscent(id, state, movement, stamina, vel, ctx, intent, dt, surfaceGrounded)
	if not intent.jumpHeld or intent.jumpReleased then
		stopAscent(id, state, movement, vel, ctx, true)
		return
	end

	local gravity = math.max(0, ctx.physics:getGravityY(id) or 0)
	local holdTime, _, holdAccel, _, _, expectedHeight = ascentProfile(movement, gravity)
	if (state.ascendTime or 0) >= holdTime then
		stopAscent(id, state, movement, vel, ctx, false)
		return
	end

	-- Landing ends the hold so a held key can start the next jump.
	if surfaceGrounded and (state.ascendTime or 0) > 0.05 then
		stopAscent(id, state, movement, vel, ctx, false)
		return
	end

	local minCost, maxCost = costBounds(movement)
	local cost = math.max(0, -vel.y) * dt * (maxCost - minCost) / math.max(1, expectedHeight)
	if stamina.current < cost then
		stamina.current = 0
		stamina.regenTimer = stamina.delay
		stopAscent(id, state, movement, vel, ctx, true)
		return
	end

	stamina.current = stamina.current - cost
	stamina.regenTimer = stamina.delay
	state.ascendTime = (state.ascendTime or 0) + dt
	ctx.physics:applyForce(id, 0, -ctx.physics:getMass(id) * holdAccel)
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
		local wallNormalX, wallFixture = ctx.physics:getWallContact(id)

		-- One wall jump per wall touch, re-armed after a brief detach.
		if wallNormalX then
			state.wallJumpDetachTime = 0
		else
			state.wallJumpDetachTime = (state.wallJumpDetachTime or 0) + dt
			if state.wallJumpDetachTime >= 0.08 then
				state.wallJumpUsed = false
			end
		end

		-- Re-arm floor jumps only after leaving a floor/slope and landing again.
		if state.jumpConsumed then
			if not surfaceGrounded then
				state.leftGroundAfterJump = true
			elseif state.leftGroundAfterJump then
				state.jumpConsumed = false
				state.leftGroundAfterJump = false
				state.wallJumpUsed = false
				state.lastWallFixture = nil
			end
		else
			state.leftGroundAfterJump = false
		end

		-- Coyote time comes from floors/slopes only, never walls.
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

		local minCost = select(1, costBounds(movement))
		-- A wall jump blocks further jumps off that same wall until landing;
		-- another wall can be jumped from while holding jump for parkour.
		local mayWallJump = wallNormalX ~= nil
			and wallFixture ~= state.lastWallFixture
			and state.wallJumpUsed ~= true
		local canGroundJump = state.jumpConsumed ~= true
			and (surfaceGrounded or (state.coyote or 0) > 0)
		local canJump = postureReady and stamina.current >= minCost
			and (canGroundJump or mayWallJump)
		-- Ground jumps take priority when standing next to a wall.
		local useWallJump = mayWallJump and not canGroundJump

		if mechanic == "simple" then
			-- Instant jump; holding repeats it after landing while stamina allows.
			local requested = intent.jumpPressed
				or intent.jumpHeld
				or (state.pressBuffer or 0) > 0

			if requested and canJump then
				state.wallJump = useWallJump
				state.wallNormalX = useWallJump and wallNormalX or nil
				launch(id, state, movement, stamina, vel, ctx, wallFixture)
			end
		elseif mechanic == "advanced" then
			if not state.ascending then
				local jumpRequested = intent.jumpHeld or (state.pressBuffer or 0) > 0
				if jumpRequested and canJump then
					startJump(id, state, movement, stamina, vel, ctx, useWallJump, wallNormalX, wallFixture)
				end
			end

			if state.ascending then
				advanceAscent(id, state, movement, stamina, vel, ctx, intent, dt, surfaceGrounded)
			end
		end
	end
end

return Jump

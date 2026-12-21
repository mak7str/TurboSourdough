-- game/src/gameplay/systems/jump.lua
-- One jump system with two selectable paths:
--   simple   - press/hold launches at full charge and repeats after landing
--   advanced - hold to charge, release to launch, full charge launches itself
-- Both paths use the same launch(), stamina cost, wall/coyote/buffer rules.
-- Wall jumps scale with the jump's stamina cost ratio and need jumpMinCost.
local Jump = {}

local function clamp01(value)
	if value < 0 then
		return 0
	elseif value > 1 then
		return 1
	end

	return value
end

local function clearJumpState(state)
	state.charging = false
	state.charge = 0
	state.pressBuffer = 0
	state.wallJump = false
	state.wallNormalX = nil
end

local function launch(id, state, movement, stamina, vel, ctx, chargeRatio)
	-- The minimum-charge guard belongs to the advanced release path. Simple
	-- passes an explicit full ratio and is never blocked by this check.
	local explicitRatio = chargeRatio ~= nil
	local ratio = clamp01(explicitRatio and chargeRatio or 0)
	if not explicitRatio then
		local chargeTime = math.max(0.0001, movement.jumpChargeTime or 0.4)
		ratio = clamp01((state.charge or 0) / chargeTime)

		if (state.charge or 0) < (movement.jumpMinCharge or 0) then
			clearJumpState(state)
			return
		end
	end

	local minCost = math.max(0, movement.jumpMinCost or 5)
	local maxCost = math.max(minCost, movement.jumpMaxCost or minCost)

	-- A wall jump needs the minimum stamina cost before any launch or spend.
	if state.wallJump and math.max(0, stamina.current) < minCost then
		clearJumpState(state)
		return
	end

	local requestedCost = minCost + ratio * (maxCost - minCost)
	local spent = math.min(math.max(0, stamina.current), requestedCost)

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

-- Shared charge cleanup for UI changes and in-game switching. No separate
-- mechanic flag is stored; callers mutate settings.jumpMechanic directly.
function Jump.clearCharging(world)
	if not world then return end

	for id in world:query({ "jumpState" }) do
		local state = world:get(id, "jumpState")
		if state.charging then clearJumpState(state) end
	end
end

function Jump.setMechanic(world, settings, mechanic)
	mechanic = normalise(mechanic)

	if type(settings) == "table" then
		settings.jumpMechanic = mechanic
	end

	Jump.clearCharging(world)
	return mechanic
end

function Jump.toggleMechanic(world, settings)
	local current = type(settings) == "table"
		and normalise(settings.jumpMechanic)
		or "advanced"

	return Jump.setMechanic(world, settings, current == "simple" and "advanced" or "simple")
end

local function startCharge(state, useWallJump, wallNormalX)
	state.charging = true
	state.charge = 0
	state.pressBuffer = 0
	state.wallJump = useWallJump
	state.wallNormalX = useWallJump and wallNormalX or nil
end

local function advanceCharge(
	id, state, movement, stamina, vel, ctx, intent, dt,
	surfaceGrounded, coyote, mayWallJump
)
	local chargeHeld = surfaceGrounded or (coyote or 0) > 0 or mayWallJump

	if intent.jumpHeld and chargeHeld then
		local chargeTime = math.max(0.0001, movement.jumpChargeTime or 0.4)
		state.charge = math.min(chargeTime, (state.charge or 0) + dt)
		if state.charge >= chargeTime then
			-- Holding jump reaches full charge and launches automatically.
			launch(id, state, movement, stamina, vel, ctx)
		end
	elseif intent.jumpReleased then
		launch(id, state, movement, stamina, vel, ctx)
	else
		-- Lost ground, coyote time, and wall contact before launch.
		clearJumpState(state)
	end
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

		-- Postures and collider transitions cannot buffer or charge jumps.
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
			-- no charge phase and no double-tap gesture.
			local requested = intent.jumpPressed
				or intent.jumpHeld
				or (state.pressBuffer or 0) > 0

			if requested and canJump then
				state.wallJump = useWallJump
				state.wallNormalX = useWallJump and wallNormalX or nil
				launch(id, state, movement, stamina, vel, ctx, 1)
			end
		elseif mechanic == "advanced" then
			local jumpRequested = intent.jumpHeld or (state.pressBuffer or 0) > 0
			if not state.charging and jumpRequested and canJump then
				startCharge(state, useWallJump, wallNormalX)
			end

			if state.charging then
				advanceCharge(
					id, state, movement, stamina, vel, ctx, intent, dt,
					surfaceGrounded, state.coyote, mayWallJump
				)
			end
		end
	end
end

return Jump

-- game/src/gameplay/systems/jump.lua
-- Hold-to-charge jump: early release launches at the chosen charge; full charge
-- launches automatically so a held input can jump again after landing.
-- Floors reset the jump; walls allow one jump until you leave or land again.
local Jump = {}

local function clamp01(value)
	if value < 0 then
		return 0
	elseif value > 1 then
		return 1
	end

	return value
end

local function launch(id, state, movement, stamina, vel, ctx)
	local chargeTime = math.max(0.0001, movement.jumpChargeTime or 0.4)
	local chargeRatio = clamp01((state.charge or 0) / chargeTime)
	if (state.charge or 0) < (movement.jumpMinCharge or 0) then
		state.charging = false
		state.charge = 0
		state.pressBuffer = 0
		state.wallJump = false
		state.wallNormalX = nil
		return
	end

	local maxCost = math.max(0, movement.jumpMaxCost or 0)
	local requestedCost = chargeRatio * maxCost
	local spent = math.min(math.max(0, stamina.current), requestedCost)
	local power = maxCost > 0 and spent / maxCost or 0
	stamina.current = math.max(0, stamina.current - spent)

	local minSpeed = movement.jumpMinSpeed or 0
	local maxSpeed = movement.jumpMaxSpeed or minSpeed
	local jumpSpeed = minSpeed + power * (maxSpeed - minSpeed)
	stamina.regenTimer = stamina.delay
	vel.y = -jumpSpeed

	if state.wallJump then
		if state.wallNormalX then
			vel.x = state.wallNormalX * (movement.wallJumpSpeed or 460)
		end
		state.wallJumpUsed = true
	end

	ctx.physics:setVelocity(id, vel.x, vel.y)
	state.jumpConsumed = true
	state.leftGroundAfterJump = false
	state.charging = false
	state.charge = 0
	state.pressBuffer = 0
	state.coyote = 0
	state.wallJump = false
	state.wallNormalX = nil
end

function Jump.update(world, dt, ctx)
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
			state.charging = false
			state.charge = 0
			state.pressBuffer = 0
			state.wallJump = false
			state.coyote = 0
		end

		local wallNormalX = touching and ctx.physics:getWallNormalX(id) or nil
		local mayWallJump = wallNormalX ~= nil and state.wallJumpUsed ~= true
		local canGroundJump = state.jumpConsumed ~= true
			and (surfaceGrounded or (state.coyote or 0) > 0)
		local canJump = postureReady and (canGroundJump or mayWallJump)

		local jumpRequested = intent.jumpHeld or (state.pressBuffer or 0) > 0
		if not state.charging and jumpRequested and canJump then
			state.charging = true
			state.charge = 0
			state.pressBuffer = 0
			state.wallJump = mayWallJump
			state.wallNormalX = mayWallJump and wallNormalX or nil
		end

		if state.charging then
			local chargeHeld = surfaceGrounded
				or (state.coyote or 0) > 0
				or mayWallJump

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
				state.charging = false
				state.charge = 0
				state.wallJump = false
				state.wallNormalX = nil
			end
		end
	end
end

return Jump

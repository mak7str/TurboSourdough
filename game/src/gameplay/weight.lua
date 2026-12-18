-- Weight tuning is computed when weight or level physics changes, never per tick.
local Weight = {}

Weight.BASE_WEIGHT = 70.0

local function safeWeight(personalWeight)
	local weight = tonumber(personalWeight) or Weight.BASE_WEIGHT
	return math.max(0.1, weight / Weight.BASE_WEIGHT)
end

local function copyMovement(baseMovement)
	local result = {}
	for key, value in pairs(baseMovement or {}) do
		result[key] = value
	end
	return result
end

function Weight.computeEffectiveMovement(baseMovement, levelGravity, freeFallSpeed, personalWeight)
	local w = safeWeight(personalWeight)
	local effective = copyMovement(baseMovement)

	local function scaleDown(key, exponent)
		if effective[key] ~= nil then
			effective[key] = effective[key] / (w ^ exponent)
		end
	end

	scaleDown("maxSpeed", 0.5)
	scaleDown("acceleration", 0.8)
	scaleDown("deceleration", 0.8)
	scaleDown("airAcceleration", 0.90)
	scaleDown("airDeceleration", 0.70)
	scaleDown("wallJumpSpeed", 0.55)

	if effective.jumpMaxCost ~= nil then
		effective.jumpMaxCost = effective.jumpMaxCost * (w ^ 0.6)
	end

	-- Keep world gravity separate from movement tuning. Weight changes terminal
	-- speed, not the level's Newtonian gravity.
	local effectivePhysics = {
		levelGravity = levelGravity or 0,
		freeFallSpeed = (freeFallSpeed or 0) * (w ^ 0.35),
	}

	return effective, effectivePhysics
end

function Weight.refreshEntity(world, id, levelPhysics)
	local baseMovement = world:get(id, "movement")
	local weight = world:get(id, "weight")
	local effectiveMovement, effectivePhysics = Weight.computeEffectiveMovement(
		baseMovement,
		levelPhysics.levelGravity,
		levelPhysics.freeFallSpeed,
		weight.kilograms or weight.personalWeight
	)

	world:add(id, "effectiveMovement", effectiveMovement)
	world:add(id, "effectivePhysics", effectivePhysics)
	return effectiveMovement, effectivePhysics
end

function Weight.refreshWorld(world, levelPhysics)
	for id in world:query({ "movement", "weight" }) do
		Weight.refreshEntity(world, id, levelPhysics)
	end
end

function Weight.refreshLevelPhysics(world, physics, levelPhysics)
	-- Call after changing levelGravity or freeFallSpeed; this updates both the
	-- shared physics world and every entity's cached effective values.
	physics:setLevelGravity(levelPhysics.levelGravity)
	Weight.refreshWorld(world, levelPhysics)
end

function Weight.setPersonalWeight(world, id, personalWeight, levelPhysics)
	local weight = world:get(id, "weight")
	weight.kilograms = tonumber(personalWeight) or Weight.BASE_WEIGHT
	weight.unit = "kg"
	return Weight.refreshEntity(world, id, levelPhysics)
end

function Weight.groundLoad(personalWeight, levelGravity)
	return personalWeight * levelGravity
end

function Weight.knockbackDeltaV(impulse, personalWeight)
	local effectiveWeight = Weight.BASE_WEIGHT * safeWeight(personalWeight)
	return impulse / effectiveWeight
end

function Weight.impactMomentum(personalWeight, impactVy)
	return personalWeight * impactVy
end

return Weight

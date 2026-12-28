-- Builds runtime ECS entities from authored definitions and level placements.
local Definitions = require("data.entities")

local Spawn = {}
local placementFields = { id = true, entity = true, physics = true }

local function copy(value)
	if type(value) ~= "table" then return value end
	local result = {}
	for key, item in pairs(value) do result[key] = copy(item) end
	return result
end

local function merge(base, override)
	local result = copy(base or {})
	for key, value in pairs(override or {}) do
		if type(value) == "table" and type(result[key]) == "table" then
			result[key] = merge(result[key], value)
		else
			result[key] = copy(value)
		end
	end
	return result
end

function Spawn.entity(world, definitionId, placement, physics)
	local definition = assert(Definitions[definitionId], "unknown entity definition: " .. tostring(definitionId))
	placement = placement or {}
	assert(type(placement.id) == "string" and placement.id ~= "", "entity placement requires a stable id")

	local id = world:create()
	world:add(id, "content", { id = placement.id, definitionId = definitionId })
	local overrides = {}
	for name, value in pairs(placement) do
		if not placementFields[name] then overrides[name] = value end
	end
	for name, defaults in pairs(definition.components or {}) do
		world:add(id, name, merge(defaults, overrides[name]))
		overrides[name] = nil
	end
	for name, value in pairs(overrides) do world:add(id, name, copy(value)) end

	-- Mutable state belongs to this runtime instance, never the shared definition.
	local health = world:get(id, "health")
	if health then health.current = health.max end

	local ai = world:get(id, "zombieAI")
	if ai then
		-- Stable per-placement variation: same id always gets the same speed.
		local key = placement.id or tostring(id)
		local seed = 17
		for i = 1, #key do
			seed = (seed * 131 + key:byte(i)) % 2147483647
		end
		for _ = 1, 2 do
			seed = (seed * 48271) % 2147483647
		end
		local spread = ai.speedVariance or 0.18
		ai.speedFactor = 1 + (((seed % 101) / 100) * 2 - 1) * spread
	end

	if world:has(id, "playerControl") then
		world:add(id, "velocity", { x = 0, y = 0 })
		world:add(id, "intent", {
			moveX = 0, sprintHeld = false, jumpPressed = false,
			jumpHeld = false, jumpReleased = false,
		})
		world:add(id, "jumpState", {})
		local stamina = world:get(id, "stamina")
		if stamina then
			stamina.current = stamina.max
			stamina.sprintExhausted = false
		end
	end

	local posture = world:get(id, "posture")
	if posture then
		posture.current = "stand"
		posture.targetHeight = posture.standHeight
		posture.currentHeight = posture.standHeight
		posture.visualHeight = posture.standHeight
		posture.layTimer = 0
		posture.pendingStand = false
	end

	if physics then
		local options = merge(definition.physics, placement.physics)
		physics:createBody(id, options)
	end
	return id
end

return Spawn

-- game/src/gameplay/spawn.lua
-- Turns DATA presets + placements into real ECS entities.
local Entities = require("data.entities")

local Spawn = {}

local function copy(value)
	if type(value) ~= "table" then
		return value
	end

	local result = {}
	for key, item in pairs(value) do
		result[key] = copy(item)
	end
	return result
end

function Spawn.entity(world, preset, overrides, physics)
	local id = world:create()
	overrides = overrides or {}

	-- Physics options describe the body, not an ECS component. Keep them out
	-- of the component loop but pass them to the physics bridge later.
	local physicsOptions = overrides.physics
	overrides = copy(overrides)
	overrides.physics = nil

	for name, defaults in pairs(preset) do
		local data = copy(defaults)

		for key, value in pairs(overrides[name] or {}) do
			data[key] = value
		end

		world:add(id, name, data)
	end

	for name, values in pairs(overrides) do
		if not preset[name] then
			world:add(id, name, copy(values))
		end
	end

	if physics then
		physics:createBody(id, physicsOptions or {})
	end

	return id
end

function Spawn.player(world, placement, physics)
	return Spawn.entity(world, Entities.player, placement, physics)
end

function Spawn.platform(world, placement, physics)
	return Spawn.entity(world, Entities.platform, placement, physics)
end

return Spawn

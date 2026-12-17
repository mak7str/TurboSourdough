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

function Spawn.entity(world, preset, overrides)
	local id = world:create()
	overrides = overrides or {}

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

	return id
end

function Spawn.player(world, placement)
	return Spawn.entity(world, Entities.player, placement)
end
function Spawn.platform(world, placement)
	return Spawn.entity(world, Entities.platform, placement)
end

return Spawn

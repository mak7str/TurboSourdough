-- Runs systems in registration order. ECS knows only the update callbacks;
-- gameplay owns which systems to register and in what order.
local SystemRunner = {}
SystemRunner.__index = SystemRunner

function SystemRunner.new()
	return setmetatable({ entries = {}, names = {} }, SystemRunner)
end

function SystemRunner:register(name, update)
	assert(type(name) == "string" and name ~= "", "system name must be a non-empty string")
	assert(type(update) == "function", "system update must be a function")
	assert(not self.names[name], "system '" .. name .. "' is already registered")

	self.names[name] = true
	self.entries[#self.entries + 1] = { name = name, update = update }
	return self
end

function SystemRunner:update(world, dt, context)
	for _, entry in ipairs(self.entries) do
		entry.update(world, dt, context or {})
	end
end

return SystemRunner

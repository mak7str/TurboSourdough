local World = {}
World.__index = World

function World.new()
	local self = setmetatable({}, World)
	self.nextID = 1
	-- Identifies each fixed simulation step. Commands will carry this number.
	self.tick = 0
	self.alive = {}
	self.stores = {}
	return self
end
function World:create()
	local id = self.nextID
	self.nextID = self.nextID + 1
	self.alive[id] = true
	return id
end

function World:exists(id)
	return self.alive[id] == true
end

function World:registerComponent(name)
	assert(
		type(name) == "string" and name ~= "",
		"Ім'я компонента не повинно бути пустодзвоном"
	)
	self.stores[name] = self.stores[name] or {}
end

function World:add(id, name, value)
	assert(self:exists(id), "сутності не існує")
	assert(self.stores[name], "component '" .. tostring(name) .. "' не зареєстрований")
	assert(type(value) == "table", "компонет повинени бути в таблиці")

	self.stores[name][id] = value
	return value
end

function World:get(id, name)
	assert(self:exists(id), "сутності не існує")
	assert(self.stores[name], "component '" .. tostring(name) .. "' не зареєстрований")

	return self.stores[name][id]
end

function World:has(id, name)
	assert(self.stores[name], "component '" .. tostring(name) .. "' не зареєстрований")

	return self.stores[name][id] ~= nil
end

function World:remove(id, name)
	assert(self:exists(id), "сутності не існує")
	assert(self.stores[name], "component '" .. tostring(name) .. "' не зареєстрований")

	local value = self.stores[name][id]
	self.stores[name][id] = nil

	return value
end

function World:destroy(id)
	if not self:exists(id) then
		return
	end

	for _, store in pairs(self.stores) do
		store[id] = nil
	end

	self.alive[id] = nil
end

function World:query(required, excluded)
	assert(
		type(required) == "table" and #required > 0,
		"запиту треба бодай один компонент"
	)
	excluded = excluded or {}

	for _, name in ipairs(required) do
		assert(self.stores[name], "component '" .. tostring(name) .. "' не зареєстрований")
	end
	for _, name in ipairs(excluded) do
		assert(self.stores[name], "component '" .. tostring(name) .. "' не зареєстрований")
	end

	local primary = self.stores[required[1]]
	local id = nil

	-- Do not add/remove/destroy components while this iterator is running.
	return function()
		while true do
			id = next(primary, id)
			if id == nil then
				return nil
			end

			local matches = true

			for i = 2, #required do
				if self.stores[required[i]][id] == nil then
					matches = false
					break
				end
			end

			if matches then
				for _, name in ipairs(excluded) do
					if self.stores[name][id] ~= nil then
						matches = false
						break
					end
				end
			end

			if matches then
				return id
			end
		end
	end
end

return World

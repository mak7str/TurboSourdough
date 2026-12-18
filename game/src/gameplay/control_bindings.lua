-- Shared, persistent player bindings used by the Controls menu and gameplay.
local config = require("general")
local Bindings = {}

local ACTIONS = { "left", "right", "jumpUp", "jumpOff", "posture", "sprint" }
local DEFAULTS = config.controls.movement

local current = {}
local loaded = false

local function copyBindings(source)
	local copy = {}
	for _, action in ipairs(ACTIONS) do
		copy[action] = {}
		for i, binding in ipairs(source[action] or {}) do
			copy[action][i] = binding
		end
	end
	return copy
end

local function sourcePath()
	local source = love.filesystem.getSource()
	if source and source:match("%.love$") then
		return nil
	end
	return source and (source .. "/controls.txt") or "controls.txt"
end

local function readFile()
	local path = sourcePath()
	if path then
		local file = io.open(path, "r")
		if file then
			local contents = file:read("*a")
			file:close()
			return contents
		end
	end
	return love.filesystem.read("controls.txt")
end

local function writeFile(contents)
	local path = sourcePath()
	if path then
		local file = io.open(path, "w")
		if file then
			file:write(contents)
			file:close()
			return true
		end
	end
	return love.filesystem.write("controls.txt", contents)
end

local function validBinding(binding)
	return type(binding) == "string"
		and (binding:match("^key:[^|]+$") or binding:match("^joy:[^|]+$") or binding:match("^axis:[^|]+$")) ~= nil
end

local function parse(contents)
	local result = copyBindings(DEFAULTS)
	local found = {}
	for line in (contents or ""):gmatch("[^\r\n]+") do
		local action, value = line:match("^([%w]+)=(.*)$")
		if action and DEFAULTS[action] then
			result[action] = {}
			found[action] = true
			for binding in value:gmatch("[^|]+") do
				if validBinding(binding) then
					local keyCount, joystickCount = 0, 0
					for _, existing in ipairs(result[action]) do
						if existing:match("^key:") then keyCount = keyCount + 1 else joystickCount = joystickCount + 1 end
					end
					if binding:match("^key:") and keyCount < 2 then
						result[action][#result[action] + 1] = binding
					elseif not binding:match("^key:") and joystickCount < 1 then
						result[action][#result[action] + 1] = binding
					end
				end
			end
		end
	end
	for _, action in ipairs(ACTIONS) do
		if not found[action] then result[action] = copyBindings(DEFAULTS)[action] end
	end
	return result
end

function Bindings.load()
	if loaded then return current end
	current = parse(readFile())
	loaded = true
	return current
end

function Bindings.get(action)
	Bindings.load()
	return current[action] or {}
end

function Bindings.set(action, values)
	Bindings.load()
	if not DEFAULTS[action] then return false end
	current[action] = {}
	local keyCount, joystickCount = 0, 0
	for _, binding in ipairs(values or {}) do
		if validBinding(binding) then
			if binding:match("^key:") and keyCount < 2 then
				current[action][#current[action] + 1] = binding
				keyCount = keyCount + 1
			elseif not binding:match("^key:") and joystickCount < 1 then
				current[action][#current[action] + 1] = binding
				joystickCount = joystickCount + 1
			end
		end
	end
	return Bindings.save()
end

function Bindings.add(action, binding)
	if not DEFAULTS[action] or not validBinding(binding) then return false end
	local keys, joystick = {}, nil
	for _, existing in ipairs(Bindings.get(action)) do
		if existing:match("^key:") then
			if existing ~= binding then keys[#keys + 1] = existing end
		elseif existing ~= binding then
			joystick = existing
		end
	end
	if binding:match("^key:") then
		if #keys < 2 then
			keys[#keys + 1] = binding
		else
			keys[2] = binding
		end
	else
		joystick = binding
	end
	local values = keys
	if joystick then values[#values + 1] = joystick end
	return Bindings.set(action, values)
end

function Bindings.clear(action)
	return Bindings.set(action, {})
end

function Bindings.resetDefaults()
	current = copyBindings(DEFAULTS)
	loaded = true
	return Bindings.save()
end

function Bindings.save()
	Bindings.load()
	local lines = { "# Player controls. Up to two keyboard keys and one joystick input per action." }
	for _, action in ipairs(ACTIONS) do
		lines[#lines + 1] = action .. "=" .. table.concat(current[action] or {}, "|")
	end
	return writeFile(table.concat(lines, "\n") .. "\n")
end

function Bindings.key(key)
	return "key:" .. key
end

function Bindings.joystick(joystick, button)
	return "joy:" .. joystick:getGUID() .. ":" .. tostring(button)
end

function Bindings.axis(joystick, axis, sign)
	return "axis:" .. joystick:getGUID() .. ":" .. tostring(axis) .. ":" .. (sign < 0 and "-" or "+")
end

function Bindings.format(binding)
	local key = binding:match("^key:(.+)$")
	if key then
		local names = { lctrl = "LEFT CTRL", rctrl = "RIGHT CTRL", lshift = "LEFT SHIFT", rshift = "RIGHT SHIFT", space = "SPACE", up = "UP", down = "DOWN", left = "LEFT", right = "RIGHT" }
		return names[key] or key:upper()
	end
	local guid, button = binding:match("^joy:(.-):([^:]+)$")
	if guid then return "JOY " .. guid:sub(1, 6):upper() .. " / " .. button:upper() end
	local axisGuid, axis, sign = binding:match("^axis:(.-):([^:]+):([%+%-])$")
	if axisGuid then return "JOY " .. axisGuid:sub(1, 6):upper() .. " / AXIS " .. axis .. sign end
	return binding
end

function Bindings.actions()
	return ACTIONS
end

return Bindings

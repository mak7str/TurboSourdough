-- Converts configurable keyboard/joystick bindings into gameplay commands.
local Bindings = require("src.gameplay.control_bindings")
local Controls = {}
Controls.__index = Controls

local DOUBLE_TAP_WINDOW = 0.28
local ACTIONS = Bindings.actions()

function Controls.new()
	Bindings.load()
	return setmetatable({
		downInputs = {},
		actionDown = {},
		jumpPressed = false,
		jumpReleased = false,
		dropPressed = false,
		posturePressed = false,
		sampledActionDown = {},
		sprintTapWindow = {},
		sprintDirection = {},
	}, Controls)
end

function Controls:matches(action, input)
	for _, binding in ipairs(Bindings.get(action)) do
		if binding == input then return true end
	end
	return false
end

function Controls:sourceDown(input, down)
	if down then
		if self.downInputs[input] then return end
		self.downInputs[input] = true
	else
		if not self.downInputs[input] then return end
		self.downInputs[input] = nil
	end

	for _, action in ipairs(ACTIONS) do
		if self:matches(action, input) then
			local sources = self.actionDown[action]
			if not sources then
				sources = {}
				self.actionDown[action] = sources
			end
			local wasDown = next(sources) ~= nil
			if down then sources[input] = true else sources[input] = nil end
			local isDown = next(sources) ~= nil

			if down and not wasDown then
				if action == "left" or action == "right" then
					if (self.sprintTapWindow[action] or 0) > 0 then
						self.sprintDirection[action] = true
						self.sprintTapWindow[action] = nil
					else
						self.sprintTapWindow[action] = DOUBLE_TAP_WINDOW
					end
				elseif action == "jumpUp" then
					self.jumpPressed = true
				elseif action == "jumpOff" then
					self.dropPressed = true
				elseif action == "posture" then
					self.posturePressed = true
				end
			elseif not down and not isDown then
				if action == "jumpUp" and not self:isActionDown(action) then
					self.jumpReleased = true
				end
			end
		end
	end
end

function Controls:keypressed(key)
	self:sourceDown(Bindings.key(key), true)
end

function Controls:keyreleased(key)
	self:sourceDown(Bindings.key(key), false)
end

function Controls:joystickpressed(joystick, button)
	self:sourceDown(Bindings.joystick(joystick, button), true)
end

function Controls:joystickreleased(joystick, button)
	self:sourceDown(Bindings.joystick(joystick, button), false)
end

local function bindingDown(binding, eventDown)
	if eventDown[binding] then return true end
	if binding:match("^key:") then return false end

	local guid, button = binding:match("^joy:(.-):([^:]+)$")
	local axisGuid, axis, sign = binding:match("^axis:(.-):([^:]+):([%+%-])$")
	if not guid and not axisGuid then return false end

	for _, joystick in ipairs(love.joystick.getJoysticks()) do
		if joystick:getGUID() == (guid or axisGuid) then
			if guid then
				return joystick:isDown(tonumber(button) or button)
			end
			local value = joystick:getAxis(tonumber(axis) or axis)
			return sign == "+" and value > 0.5 or sign == "-" and value < -0.5
		end
	end
	return false
end

function Controls:isActionDown(action)
	for _, binding in ipairs(Bindings.get(action)) do
		if bindingDown(binding, self.downInputs) then return true end
	end
	return false
end

function Controls:clear()
	self.downInputs = {}
	self.actionDown = {}
	self.jumpPressed = false
	self.jumpReleased = false
	self.dropPressed = false
	self.posturePressed = false
	self.sampledActionDown = {}
	self.sprintTapWindow = {}
	self.sprintDirection = {}
end

function Controls:read(gameplayActive, dt)
	local active = gameplayActive == true
	for action, remaining in pairs(self.sprintTapWindow) do
		remaining = remaining - (dt or 0)
		self.sprintTapWindow[action] = remaining > 0 and remaining or nil
	end

	local left = active and self:isActionDown("left") or false
	local right = active and self:isActionDown("right") or false
	if not left then self.sprintDirection.left = false end
	if not right then self.sprintDirection.right = false end
	local jumpHeld = active and self:isActionDown("jumpUp") or false
	local dropHeld = active and self:isActionDown("jumpOff") or false
	local postureHeld = active and self:isActionDown("posture") or false
	local sprintKeyHeld = active and self:isActionDown("sprint") or false
	if jumpHeld and not self.sampledActionDown.jumpUp then self.jumpPressed = true end
	if not jumpHeld and self.sampledActionDown.jumpUp then self.jumpReleased = true end
	if dropHeld and not self.sampledActionDown.jumpOff then self.dropPressed = true end
	if postureHeld and not self.sampledActionDown.posture then self.posturePressed = true end
	self.sampledActionDown = {
		jumpUp = jumpHeld,
		jumpOff = dropHeld,
		posture = postureHeld,
	}

	local command = {
		left = left,
		right = right,
		sprintHeld = active and (sprintKeyHeld
			or (left and self.sprintDirection.left)
			or (right and self.sprintDirection.right)) or false,
		dropHeld = dropHeld,
		dropPressed = active and self.dropPressed or false,
		postureHeld = postureHeld,
		posturePressed = active and self.posturePressed or false,
		standPressed = active and self.jumpPressed or false,
		jumpPressed = active and not dropHeld and self.jumpPressed or false,
		jumpHeld = jumpHeld and not dropHeld,
		jumpReleased = active and not dropHeld and self.jumpReleased or false,
	}
	self.jumpPressed = false
	self.jumpReleased = false
	self.dropPressed = false
	self.posturePressed = false
	return command
end

return Controls

-- Keyboard adapter for gameplay commands. Lobby owns focus; this module owns
-- player steering keys and one-shot input edges.
local Controls = {}
Controls.__index = Controls

local jumpKeys = { space = true, up = true, w = true }
local standKeys = { up = true, w = true }
local downKeys = { down = true, s = true }
local directionKeys = {
	a = "left", left = "left",
	d = "right", right = "right",
}
local DOUBLE_TAP_WINDOW = 0.28

function Controls.new()
	return setmetatable({
		jumpDown = {},
		jumpPressed = false,
		jumpReleased = false,
		posturePressed = false,
		standPressed = false,
		downKeys = {},
		dropPressed = false,
		directionKeysDown = {},
		sprintTapWindow = {},
		sprintDirection = {},
	}, Controls)
end

function Controls:keypressed(key)
	local direction = directionKeys[key]
	if direction and not self.directionKeysDown[key] then
		self.directionKeysDown[key] = true
		if (self.sprintTapWindow[direction] or 0) > 0 then
			self.sprintDirection[direction] = true
			self.sprintTapWindow[direction] = nil
		else
			self.sprintTapWindow[direction] = DOUBLE_TAP_WINDOW
		end
	end
	if downKeys[key] and not self.downKeys[key] then
		self.downKeys[key] = true
		self.dropPressed = true
	end
	if jumpKeys[key] and not self.jumpDown[key] then
		self.jumpDown[key] = true
		self.jumpPressed = true
	end
	if standKeys[key] then
		self.standPressed = true
	end
	if key == "lctrl" or key == "rctrl" then
		if not self.ctrlDown then
			self.posturePressed = true
			self.ctrlDown = true
		end
	end
end

function Controls:keyreleased(key)
	self.directionKeysDown[key] = nil
	if downKeys[key] and self.downKeys[key] then
		self.downKeys[key] = nil
	end
	if key == "lctrl" or key == "rctrl" then
		if love.keyboard.isDown("lctrl", "rctrl") then
			return
		end
		self.ctrlDown = false
	end
	if jumpKeys[key] and self.jumpDown[key] then
		self.jumpDown[key] = nil
		if not next(self.jumpDown) then
			self.jumpReleased = true
		end
	end
end

function Controls:clear()
	self.jumpDown = {}
	self.jumpPressed = false
	self.jumpReleased = false
	self.posturePressed = false
	self.standPressed = false
	self.downKeys = {}
	self.dropPressed = false
	self.directionKeysDown = {}
	self.sprintTapWindow = {}
	self.sprintDirection = {}
	self.ctrlDown = love.keyboard.isDown("lctrl", "rctrl")
end

function Controls:read(gameplayActive, dt)
	local active = gameplayActive == true
	local jumpHeld = active and next(self.jumpDown) ~= nil or false
	local downHeld = active and next(self.downKeys) ~= nil or false
	for direction, remaining in pairs(self.sprintTapWindow) do
		remaining = remaining - (dt or 0)
		self.sprintTapWindow[direction] = remaining > 0 and remaining or nil
	end
	local leftDown = active and love.keyboard.isDown("a", "left") or false
	local rightDown = active and love.keyboard.isDown("d", "right") or false
	if not leftDown then self.sprintDirection.left = false end
	if not rightDown then self.sprintDirection.right = false end
	local dropHeld = downHeld and self.jumpDown.space == true
	local command = {
		left = leftDown,
		right = rightDown,
		sprintHeld = active and (love.keyboard.isDown("lshift", "rshift")
			or (leftDown and self.sprintDirection.left)
			or (rightDown and self.sprintDirection.right)) or false,
		dropHeld = dropHeld,
		dropPressed = active and self.dropPressed or false,
		postureHeld = active and love.keyboard.isDown("lctrl", "rctrl") or false,
		posturePressed = active and self.posturePressed or false,
		standPressed = active and self.standPressed or false,
		jumpPressed = active and not dropHeld and self.jumpPressed or false,
		jumpHeld = jumpHeld and not dropHeld,
		jumpReleased = active and not dropHeld and self.jumpReleased or false,
	}
	self.jumpPressed = false
	self.jumpReleased = false
	self.posturePressed = false
	self.standPressed = false
	self.dropPressed = false
	return command
end

return Controls

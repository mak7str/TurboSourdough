local Localization = require("src.core.localization")
local Slider = {}
Slider.__index = Slider

function Slider.new(options)
	local self = setmetatable({}, Slider)

	self.label = options.label
	self.value = options.value or 0
	self.min = options.min or 0
	self.max = options.max or 1
	self.step = options.step or 0.05

	-- Optional discrete values, e.g. { 15, 24, 30, 60, 120, 144 }
	self.values = options.values
	self.valueSuffix = options.valueSuffix or "%"

	self.onChange = options.onChange
	self.style = options.style

	self.x = 0
	self.y = 0
	self.width = options.width or 380
	self.height = options.height or 48

	self.selected = false
	self.dragging = false

	self.holdDir = nil
	self.holdTimer = 0

	-- Find the closest allowed value when using discrete mode.
	if self.values then
		self:setValue(self.value)
	end

	return self
end

function Slider:setValue(value)
	if self.values then
		local closestValue = self.values[1]
		local closestDistance = math.abs(value - closestValue)

		for _, allowedValue in ipairs(self.values) do
			local distance = math.abs(value - allowedValue)

			if distance < closestDistance then
				closestValue = allowedValue
				closestDistance = distance
			end
		end

		self.value = closestValue
	else
		self.value = math.max(self.min, math.min(self.max, value))
	end

	if self.onChange then
		self.onChange(self.value)
	end
end

function Slider:moveDiscrete(direction)
	if not self.values then
		return
	end

	local currentIndex = 1

	for i, value in ipairs(self.values) do
		if value == self.value then
			currentIndex = i
			break
		end
	end

	local nextIndex = math.max(1, math.min(#self.values, currentIndex + direction))
	self:setValue(self.values[nextIndex])
end

function Slider:contains(x, y)
	return x >= self.x and x <= self.x + self.width and y >= self.y and y <= self.y + self.height
end

function Slider:keypressed(key)
	local direction

	if key == "left" then
		direction = -1
	elseif key == "right" then
		direction = 1
	else
		return
	end

	if self.values then
		self:moveDiscrete(direction)
	else
		self:setValue(self.value + direction * self.step)
	end

	self.holdDir = direction
	self.holdTimer = 0.08
end

function Slider:update(dt)
	if not self.holdDir then
		return
	end

	local key = (self.holdDir == -1) and "left" or "right"

	if not love.keyboard.isDown(key) then
		self.holdDir = nil
		return
	end

	self.holdTimer = self.holdTimer - dt

	if self.holdTimer <= 0 then
		if self.values then
			self:moveDiscrete(self.holdDir)
		else
			self:setValue(self.value + self.holdDir * self.step)
		end

		self.holdTimer = 0.08
	end
end

function Slider:mousepressed(x, y)
	if self:contains(x, y) then
		self.dragging = true
		self:mousemoved(x)
		return true
	end

	return false
end

function Slider:mousemoved(x)
	if not self.dragging then
		return
	end

	local percentage = (x - self.x) / self.width
	percentage = math.max(0, math.min(1, percentage))

	if self.values then
		local index = math.floor(percentage * (#self.values - 1) + 0.5) + 1
		self:setValue(self.values[index])
	else
		local value = self.min + percentage * (self.max - self.min)
		self:setValue(value)
	end
end

function Slider:mousereleased()
	self.dragging = false
end

function Slider:draw(font)
	love.graphics.setFont(font)
	local style = self.style
	local background = style and style.background or { 0.02, 0.02, 0.025, 1 }
	local border = self.selected and style and style.accent or style and style.border or { 0.30, 0.30, 0.34, 1 }
	local text = style and style.text or { 0.92, 0.92, 0.95, 1 }
	local track = style and style.track or { 0.20, 0.20, 0.23, 1 }
	local fill = style and style.fill or { 0.80, 0.00, 1.00, 1 }

	-- Keep the whole setting row visibly selected, without the old black frame.
	love.graphics.setColor(background)
	love.graphics.rectangle("fill", self.x - 12, self.y - 8, self.width + 24, self.height + 16)

	love.graphics.setColor(border)
	love.graphics.rectangle("line", self.x - 12, self.y - 8, self.width + 24, self.height + 16)

	-- Label
	love.graphics.setColor(text)
	love.graphics.print(self.label, self.x, self.y)

	-- Value display
	local displayValue = self.displayValue

	if not displayValue then
		displayValue = tostring(math.floor(self.value * 100 + 0.5)) .. "%"

		if self.values then
			if self.value == 0 then
				displayValue = Localization.get("common", "off")
			else
				displayValue = tostring(self.value) .. self.valueSuffix
			end
		end
	end
	love.graphics.printf(displayValue, self.x, self.y, self.width, "right")

	-- Slider track
	local barY = self.y + 30
	local barHeight = 8
	local percentage

	if self.values then
		local index = 1

		for i, value in ipairs(self.values) do
			if value == self.value then
				index = i
				break
			end
		end

		-- One value has no range to divide by. Show an empty track, not NaN.
		percentage = (#self.values > 1) and ((index - 1) / (#self.values - 1)) or 0
	else
		-- min == max would divide by zero too. Same empty-track result.
		percentage = (self.max > self.min) and ((self.value - self.min) / (self.max - self.min)) or 0
	end

	love.graphics.setColor(track)
	love.graphics.rectangle("fill", self.x, barY, self.width, barHeight, 4, 4)

	-- Filled portion
	local fillWidth = self.width * percentage

	if fillWidth > 4 then
		love.graphics.setColor(fill)
		love.graphics.rectangle("fill", self.x, barY, fillWidth, barHeight, 4, 4)
	elseif fillWidth > 0 then
		love.graphics.setColor(fill)
		love.graphics.rectangle("fill", self.x, barY, fillWidth, barHeight)
	end

	love.graphics.setColor(1, 1, 1, 1)
end
return Slider

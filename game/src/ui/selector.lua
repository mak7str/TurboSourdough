-- Кніпка обирання
local Selector = {}
Selector.__index = Selector

function Selector.new(options)
	local self = setmetatable({}, Selector)

	self.label = options.label
	self.values = options.values
	self.index = options.index or 1
	self.onChange = options.onChange
	self.style = options.style

	self.x = 0
	self.y = 0
	self.width = options.width or 380
	self.height = options.height or 48

	self.selected = false
	self.hover = 0

	return self
end

function Selector:getValue()
	return self.values[self.index]
end

function Selector:change(direction)
	local count = #self.values

	self.index = (self.index - 1 + direction) % count + 1

	if self.onChange then
		self.onChange(self:getValue(), self.index)
	end
end

function Selector:contains(x, y)
	return x >= self.x and x <= self.x + self.width and y >= self.y and y <= self.y + self.height
end

function Selector:keypressed(key)
	if key == "left" then
		self:change(-1)
	elseif key == "right" then
		self:change(1)
	end
end

function Selector:draw(font)
	local style = self.style
	local color = style and (self.selected and style.selected or style.background)
		or (self.selected and { 0.18, 0.02, 0.23, 1 } or { 0.02, 0.02, 0.025, 1 })
	local border = style and (self.selected and style.accent or style.border)
		or { 0.30, 0.30, 0.34, 1 }
	local text = style and (self.selected and style.selectedText or style.text)
		or { 0.92, 0.92, 0.95, 1 }

	love.graphics.setColor(color)
	love.graphics.rectangle("fill", self.x, self.y, self.width, self.height, 8, 8)

	love.graphics.setColor(border)
	love.graphics.rectangle("line", self.x, self.y, self.width, self.height, 8, 8)

	love.graphics.setFont(font)
	love.graphics.setColor(text)

	love.graphics.printf(
		self.label .. ":  " .. tostring(self.displayValue or self:getValue()),
		self.x + 10,
		self.y + (self.height - font:getHeight()) / 2,
		self.width - 20,
		"center"
	)
end

return Selector

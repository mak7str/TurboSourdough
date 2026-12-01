local config = require("general")

local Button = {}
Button.__index = Button

function Button.new(options)
	local self = setmetatable({}, Button)

	self.labelKey = options.label
	self.label = options.label
	self.action = options.action

	self.x = 0
	self.y = 0

	self.width = options.width or config.menu.buttonWidth
	self.height = options.height or config.menu.buttonHeight

	self.hover = 0
	self.selected = false
	self.focused = false

	return self
end

function Button:contains(x, y)
	return x >= self.x and x <= self.x + self.width and y >= self.y and y <= self.y + self.height
end

-- mouseActive == false means keyboard navigation is driving. The pointer
-- must not add its full hover then; normal keyboard selection still uses 0.45.
function Button:update(dt, mouseX, mouseY, mouseActive)
	local target = 0
	local mouseHover = mouseActive ~= false and self:contains(mouseX, mouseY)

	if mouseHover then
		target = 1
	elseif self.selected or self.focused then
		target = 0.45
	end

	self.hover = self.hover + (target - self.hover) * math.min(dt * config.menu.hoverSpeed, 1)
end

function Button:draw(font)
	local bg = config.menu.buttonBackground
	local hover = config.menu.buttonHover
	local border = config.menu.buttonBorder

	local t = self.hover

	local function mix(a, b)
		return a + (b - a) * t
	end

	love.graphics.setColor(mix(bg[1], hover[1]), mix(bg[2], hover[2]), mix(bg[3], hover[3]), 1)

	love.graphics.rectangle("fill", self.x, self.y, self.width, self.height)

	love.graphics.setColor(border[1] + t * 0.3, border[2], border[3] + t * 0.3, 1)

	love.graphics.rectangle("line", self.x, self.y, self.width, self.height)

	love.graphics.setFont(font)
	love.graphics.setColor(config.menu.textColor)

	love.graphics.printf(self.label, self.x, self.y + (self.height - font:getHeight()) / 2, self.width, "center")
end

function Button:click(x, y)
	if self:contains(x, y) and self.action then
		self.action()
		return true
	end

	return false
end

return Button

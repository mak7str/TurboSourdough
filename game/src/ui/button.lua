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
	self.chosen = false
	self.dimmed = options.dimmed or false
	self.style = options.style
	self.shape = options.shape or "rectangle"
	-- Optional subtitle rendered right under the label inside the button.
	self.subtitle = options.subtitle
	self.subtitleFont = options.subtitleFont
	self.activateTimer = 0

	return self
end

function Button:contains(x, y)
	return x >= self.x and x <= self.x + self.width and y >= self.y and y <= self.y + self.height
end

-- mouseActive == false means keyboard navigation is driving. The pointer
-- must not add its full hover then; normal keyboard selection still uses 0.45.
function Button:update(dt, mouseX, mouseY, mouseActive)
	if self.activateTimer > 0 then
		self.activateTimer = math.max(0, self.activateTimer - dt)
	end

	local target = 0
	local mouseHover = mouseActive ~= false and self:contains(mouseX, mouseY)

	if mouseHover then
		target = 1
	elseif self.selected or self.focused then
		target = 0.45
	end

	self.hover = self.hover + (target - self.hover) * math.min(dt * config.menu.hoverSpeed, 1)
end

-- Optional industrial style. Buttons created without style keep the original
-- purple menu look, so existing Options / Credits screens are untouched.
function Button:drawStyled(font)
	local style = self.style
	local t = self.hover
	local active = self.activateTimer > 0
	local focused = self.selected or self.focused

	local function drawShape(mode)
		if self.shape == "ellipse" then
			love.graphics.ellipse(mode, self.x + self.width / 2, self.y + self.height / 2, self.width / 2, self.height / 2)
		else
			love.graphics.rectangle(mode, self.x, self.y, self.width, self.height)
		end
	end

	local function mix(a, b, amount)
		return a + (b - a) * amount
	end

	local bg = style.background
	local hover = style.hover
	local fill = {
		mix(bg[1], hover[1], t),
		mix(bg[2], hover[2], t),
		mix(bg[3], hover[3], t),
		bg[4],
	}

	if (focused or self.chosen) and not active then
		local selected = style.selected

		local amount = style.selectedAmount or 0.65
		fill[1] = mix(fill[1], selected[1], amount)
		fill[2] = mix(fill[2], selected[2], amount)
		fill[3] = mix(fill[3], selected[3], amount)
		fill[4] = style.selectedAlpha or fill[4]
	end

	if active then
		local pressed = style.pressed

		fill[1] = mix(fill[1], pressed[1], 0.45)
		fill[2] = mix(fill[2], pressed[2], 0.45)
		fill[3] = mix(fill[3], pressed[3], 0.45)
	end

	if self.dimmed then
		fill[1] = fill[1] * 0.62
		fill[2] = fill[2] * 0.62
		fill[3] = fill[3] * 0.62
	end

	love.graphics.setColor(fill[1], fill[2], fill[3], fill[4])
	drawShape("fill")

	local border = style.border

	if active then
		border = style.pressed
	elseif focused or self.chosen then
		border = style.accent
	elseif t > 0.01 then
		border = {
			mix(border[1], style.accent[1], t * 0.45),
			mix(border[2], style.accent[2], t * 0.45),
			mix(border[3], style.accent[3], t * 0.45),
			1,
		}
	end

	if self.dimmed then
		border = { border[1] * 0.62, border[2] * 0.62, border[3] * 0.62, 1 }
	end

	love.graphics.setColor(border[1], border[2], border[3], 1)
	drawShape("line")

	if self.chosen and not self.dimmed then
		love.graphics.setColor(style.accent)
		love.graphics.rectangle("fill", self.x, self.y, self.width, math.max(2, self.height * 0.035))
	end

	if focused and (not style.focusOnly or self.focused) then
		local accent = style.accent
		local inset = math.max(2, self.height * 0.06)

		love.graphics.setColor(accent[1], accent[2], accent[3], style.focusAlpha or 0.55)
		if self.shape == "ellipse" then
			love.graphics.ellipse(
				"line",
				self.x + self.width / 2,
				self.y + self.height / 2,
				math.max(1, self.width / 2 - inset),
				math.max(1, self.height / 2 - inset)
			)
		else
			love.graphics.rectangle(
				"line",
				self.x + inset,
				self.y + inset,
				self.width - inset * 2,
				self.height - inset * 2
			)
		end
	end

	local textColor = self.dimmed and style.mutedText or style.text

	love.graphics.setColor(textColor[1], textColor[2], textColor[3], textColor[4])

	local subtitle = self.subtitle

	if subtitle and subtitle ~= "" then
		-- Title and subtitle stacked together, centered in the button.
		local subtitleFont = self.subtitleFont or font
		local titleHeight = font:getHeight()
		local subtitleHeight = subtitleFont:getHeight()
		local gap = math.max(1, math.floor(titleHeight * 0.12))
		local totalHeight = titleHeight + gap + subtitleHeight
		local top = self.y + (self.height - totalHeight) / 2

		love.graphics.setFont(font)
		love.graphics.printf(self.label, self.x + 8, top, self.width - 16, "center")

		local subtitleColor = style.mutedText or textColor

		love.graphics.setFont(subtitleFont)
		love.graphics.setColor(subtitleColor[1], subtitleColor[2], subtitleColor[3], subtitleColor[4] or 1)
		love.graphics.printf(subtitle, self.x + 8, top + titleHeight + gap, self.width - 16, "center")
	else
		love.graphics.setFont(font)
		love.graphics.printf(
			self.label,
			self.x + 8,
			self.y + (self.height - font:getHeight()) / 2,
			self.width - 16,
			"center"
		)
	end
end

function Button:draw(font)
	if self.style then
		self:drawStyled(font)
		return
	end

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
		self.activateTimer = 0.18
		self.action()
		return true
	end

	return false
end

return Button

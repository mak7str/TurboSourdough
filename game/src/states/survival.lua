local config = require("general")
local Button = require("src.ui.button")
local Localization = require("src.core.localization")
local Resources = require("src.core.resources")
local UIScale = require("src.core.ui_scale")
local UINavigation = require("src.core.ui_navigation")

local GRID_COLUMNS = 3
local GRID_ROWS = 2
local LEVEL_COUNT = GRID_COLUMNS * GRID_ROWS

local function gridMetrics(width, height)
	-- Leave room under the grid for "Coming soon" + the bottom title.
	local top = height * 0.12
	local bottom = height * 0.86
	local gapX = width * 0.03
	local gapY = height * 0.05

	-- Limit by BOTH axes so the squares grow without leaving the canvas.
	local square = math.min(
		(bottom - top - gapY) / GRID_ROWS,
		(width - (GRID_COLUMNS - 1) * gapX) / GRID_COLUMNS
	)

	return math.max(80, square), gapX, gapY, top
end

local Survival = {}
Survival.__index = Survival

function Survival.new(settings, returnToPlay)
	-- A constructor must hand the object back. Forgetting `return self`
	-- makes StateManager.switch(nil) fail one file away from the real bug.
	local self = setmetatable({}, Survival)

	self.settings = settings
	self.returnToPlay = returnToPlay

	self.titleFont = Resources.font(config.menu.titleFontSize)
	self.smallFont = Resources.font(config.menu.subtitleFontSize)
	self.statusFont = Resources.font(20)
	self.titleText = Localization.get("playsingle", "survival")

	self.status = ""
	self.fadeTimer = 0

	local width, height = UIScale.size(settings)
	local square = gridMetrics(width, height)

	-- Six square buttons. Their text is drawn ABOVE the square, so the
	-- Button's own inside label stays empty.
	self.levelButtons = {}

	for i = 1, LEVEL_COUNT do
		local button = Button.new({
			label = "",
			width = square,
			height = square,
			action = function()
				self:showComingSoon()
			end,
		})

		-- Keep the original key so frameUpdate() can translate it later.
		button.labelKey = "lvl" .. i
		table.insert(self.levelButtons, button)
	end

	self.backButton = Button.new({
		label = "back",
		width = 420,
		height = 48,
		action = function()
			self:returnToPlay()
		end,
	})

	-- Grid buttons first, tail button (Back) last. UINavigation uses this
	-- order for arrows and Enter.
	self.focusButtons = {}
	for _, button in ipairs(self.levelButtons) do
		table.insert(self.focusButtons, button)
	end
	table.insert(self.focusButtons, self.backButton)

	self.selected = 0 -- 0 = mouse is driving; an arrow starts keyboard focus.
	self.gridColumn = 1 -- where to return from Back with Up

	self:layout()

	return self
end

function Survival:showComingSoon()
	self.status = Localization.get("menu", "comingSoon")
	self.fadeTimer = 1.5
end

function Survival:layout()
	local width, height = UIScale.size(self.settings)
	local square, gapX, gapY, startY = gridMetrics(width, height)

	local totalWidth = GRID_COLUMNS * square + (GRID_COLUMNS - 1) * gapX
	local startX = (width - totalWidth) / 2

	for i, button in ipairs(self.levelButtons) do
		local column = (i - 1) % GRID_COLUMNS + 1
		local row = math.floor((i - 1) / GRID_COLUMNS) + 1

		button.width = square
		button.height = square
		button.x = startX + (column - 1) * (square + gapX)
		button.y = startY + (row - 1) * (square + gapY)
	end

	self.backButton.x = 40
	self.backButton.y = height - self.backButton.height - 35
end

function Survival:frameUpdate(frameDt)
	-- Status fade is cosmetic, so it uses real frameDt, not game time.
	if self.fadeTimer > 0 then
		self.fadeTimer = self.fadeTimer - frameDt

		if self.fadeTimer <= 0 then
			self.status = ""
		end
	end

	local rawX, rawY = love.mouse.getPosition()
	local mouseX, mouseY = UIScale.toLocal(rawX, rawY, self.settings)

	-- Missing "survival" section simply prints the raw key: (lvl1), (lvl2)...
	for _, button in ipairs(self.levelButtons) do
		button.label = "(" .. Localization.get("survival", button.labelKey) .. ")"
	end

	self.backButton.label = Localization.get("options", "back")

	-- Hover + focus flags live in the shared module.
	UINavigation.grid.updateHover(self, frameDt, mouseX, mouseY, {
		items = self.focusButtons,
	})
end

function Survival:draw()
	local width, height = UIScale.size(self.settings)

	love.graphics.clear(0.035, 0.035, 0.045)

	-- Title sits on the same level as Back, centered horizontally.
	local titleY = self.backButton.y + (self.backButton.height - self.titleFont:getHeight()) / 2
	local statusY = titleY - self.statusFont:getHeight() - 8

	if self.status ~= "" and self.fadeTimer > 0 then
		local alpha = math.min(1, self.fadeTimer)
		local c = config.menu.mutedColor

		love.graphics.setFont(self.statusFont)
		love.graphics.setColor(c[1], c[2], c[3], alpha * c[4])
		love.graphics.printf(self.status, 0, statusY, width, "center")
	end

	love.graphics.setFont(self.titleFont)
	love.graphics.setColor(config.menu.textColor)
	love.graphics.printf(self.titleText, 0, titleY, width, "center")

	for _, button in ipairs(self.levelButtons) do
		-- Label above the square, not inside it.
		love.graphics.setFont(self.smallFont)
		love.graphics.setColor(config.menu.textColor)
		love.graphics.printf(
			button.label,
			button.x,
			button.y - self.smallFont:getHeight() - 8,
			button.width,
			"center"
		)

		button:draw(self.smallFont)
	end

	self.backButton:draw(self.smallFont)

	love.graphics.setColor(1, 1, 1, 1)
end

function Survival:mousepressed(x, y, button)
	if button ~= 1 then
		return
	end

	UINavigation.grid.clearFocus(self)
	UINavigation.grid.clickAll(self, x, y, self.focusButtons)
end

function Survival:keypressed(key)
	-- Arrows move left/right inside a row, up/down between rows.
	-- Down from the last row goes to Back; Up from Back returns to that column.
	UINavigation.grid.keypressed(self, key, {
		items = self.focusButtons,
		gridCount = #self.levelButtons,
		columns = GRID_COLUMNS,
		onEscape = function(state)
			state:returnToPlay()
		end,
	})
end

function Survival:resize()
	self:layout()
end

return Survival

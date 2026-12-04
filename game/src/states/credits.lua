local config = require("general")
local Button = require("src.ui.button")
local Localization = require("src.core.localization")
local Resources = require("src.core.resources")
local UIScale = require("src.core.ui_scale")
local UINavigation = require("src.core.ui_navigation")

-- Localization.get(section, key) takes a SECTION and a KEY, not a language.
-- Correct:  Localization.get("credits", "text")
-- Wrong:    Localization.get("credits", "ua")  -- "ua" is a language, not a key.
-- The actual text now lives in data/languages.lua under credits = { title, text }.

-- Count real lines so the portal knows how tall the block is. A translated
-- string may have a different number of lines than the English one.
local function countLines(text)
	local lines = 1

	for _ in text:gmatch("\n") do
		lines = lines + 1
	end

	return lines
end

-- Two focus slots. The text slot is first, so the room opens focused on text.
local FOCUS_TEXT = 1
local FOCUS_BACK = 2

local Credits = {}
Credits.__index = Credits

function Credits.new(settings, returnToMenu)
	local self = setmetatable({}, Credits)

	self.settings = settings
	self.returnToMenu = returnToMenu

	-- Pull both strings from the active language (set in love.load).
	self.titleText = Localization.get("credits", "title")
	self.creditsText = Localization.get("credits", "text")
	self.lineCount = countLines(self.creditsText)

	-- Resources.font(size) caches by size. Size 24 is also used by main.lua,
	-- so this returns the SAME Font object instead of uploading a new one.
	self.titleFont = Resources.font(config.menu.titleFontSize)
	self.bodyFont = Resources.font(config.menu.creditsFontSize)
	self.titleHeight = self.titleFont:getHeight()
	self.textHeight = self.bodyFont:getHeight() * self.lineCount

	self.baseScrollSpeed = config.menu.creditsScrollSpeed
	self.speedMultiplier = config.menu.creditsSpeedMultiplier
	self.maxSpeedFactor = config.menu.creditsMaxSpeedFactor
	self.scrollSpeed = self.baseScrollSpeed
	self.boostTime = 0 -- 0 = normal speed until Enter is held
	self.enterHeld = false

	self.backButton = Button.new({
		label = "back",
		width = 420,
		height = 48,
		action = function()
			self:returnToMenu()
		end,
	})

	-- Text focus is invisible on purpose: only the back button highlights.
	self.focusIndex = FOCUS_TEXT

	self:layout()

	return self
end

function Credits:layout()
	-- UIScale gives the virtual canvas size, NOT the real window size.
	-- Mixing the two is what makes mouse/UI drift when menuScale changes.
	local width, height = UIScale.size(self.settings)

	-- Only set the starting position once. A resize must not yank the text
	-- back to the top while it is scrolling.
	if self.scrollY == nil then
		self.scrollY = height * 0.05
	end

	-- prevScrollY is the interpolation partner used by draw(alpha).
	-- Reset it here so a resize does not create a fake one-frame slide.
	self.prevScrollY = self.scrollY

	self.backButton.x = 40
	self.backButton.y = height - self.backButton.height - 35
end

function Credits:releaseBoost()
	self.enterHeld = false
	self.boostTime = 0
	self.scrollSpeed = self.baseScrollSpeed
end

function Credits:fixedUpdate(step)
	local _, height = UIScale.size(self.settings)

	-- EXPONENTIAL BOOST
	-- factor = 3 ^ seconds_held -> 3x, 9x, 27x...
	-- Time is accumulated in fixed steps, so the ramp is identical at
	-- 60 FPS and 144 FPS. The cap stops absurd speeds / skipped wraps.
	if self.enterHeld then
		self.boostTime = self.boostTime + step

		local factor = self.speedMultiplier ^ self.boostTime
		if factor > self.maxSpeedFactor then
			factor = self.maxSpeedFactor
		end

		self.scrollSpeed = self.baseScrollSpeed * factor
	else
		self:releaseBoost()
	end

	-- SIMULATION half of the move: remember where we were, then advance.
	self.prevScrollY = self.scrollY
	self.scrollY = self.scrollY + self.scrollSpeed * step

	local blockHeight = self.titleHeight + config.menu.creditsTitleGap + self.textHeight

	-- PORTAL / SINK RULE
	-- Wait until the TOP of the block is below the screen (scrollY > height).
	-- Only then has the whole block fully sunk out of view. We place it just
	-- above the screen so it re-enters from the top like a loop.
	-- The old check (scrollY + blockHeight > height) fired while the text was
	-- still visible, which looked like a teleport instead of a portal.
	if self.scrollY > height then
		self.scrollY = -blockHeight
		self.prevScrollY = self.scrollY -- no interpolation across the jump
	end
end

-- COSMETIC half: runs once per rendered frame at full refresh rate.
-- Mouse hover and labels do not need fixed steps, so they go here.
function Credits:frameUpdate(frameDt)
	local rawX, rawY = love.mouse.getPosition()
	local mouseX, mouseY = UIScale.toLocal(rawX, rawY, self.settings)

	-- Keep labels live when the language changes while this room is open.
	self.backButton.label = Localization.get("options", "back")

	-- Slot 1 is the invisible text focus, so it is a false dummy here.
	-- Slot 2 is the only real widget. The module skips the dummy.
	UINavigation.linear.updateHover(self, frameDt, mouseX, mouseY, {
		items = { false, self.backButton },
		indexField = "focusIndex",
	})
end

function Credits:draw(alpha)
	alpha = alpha or 1
	local width = UIScale.size(self.settings)

	love.graphics.clear(0.035, 0.035, 0.045)

	-- RENDER half: alpha (0..1) is how far we are between the previous and
	-- current simulation positions. This is what makes 60 Hz simulation look
	-- smooth on a 144 Hz monitor without making gameplay frame-rate dependent.
	local scrollY = self.prevScrollY + (self.scrollY - self.prevScrollY) * alpha
	local titleY = scrollY
	local textY = titleY + self.titleHeight + config.menu.creditsTitleGap

	love.graphics.setFont(self.titleFont)
	love.graphics.setColor(config.menu.textColor)
	love.graphics.printf(self.titleText, 0, titleY, width, "center")

	-- One cached font for the body text AND the back button label.
	love.graphics.setFont(self.bodyFont)
	local muted = config.menu.mutedColor
	love.graphics.setColor(muted[1], muted[2], muted[3], muted[4])
	love.graphics.printf(self.creditsText, 0, textY, width, "center")

	self.backButton:draw(self.bodyFont)

	love.graphics.setColor(1, 1, 1, 1)
end

function Credits:mousepressed(x, y, button)
	if button ~= 1 then
		return
	end

	if UINavigation.linear.clickAll(self, x, y, { self.backButton }) then
		self.focusIndex = FOCUS_BACK
		self:releaseBoost()
	end
end

function Credits:resize()
	self:layout()
end

function Credits:keypressed(key)
	-- Two focus slots: text (1) and back (2). Navigation mechanics are shared;
	-- only the meaning of Enter is special here.
	UINavigation.linear.keypressed(self, key, {
		items = { false, self.backButton },
		indexField = "focusIndex",
		onMove = function(state)
			state:releaseBoost()
		end,
		onActivate = function(state, index, item)
			if index == FOCUS_TEXT then
				-- Only a FLAG is set here. The ramp happens in fixedUpdate(),
				-- and keyreleased() clears it again.
				state.enterHeld = true
			else
				item:click(item.x + item.width / 2, item.y + item.height / 2)
			end
		end,
		onEscape = function(state)
			state:releaseBoost()
			state:returnToMenu()
		end,
	})
end

function Credits:keyreleased(key)
	-- LÖVE fires keypressed repeatedly while a key is held (OS key repeat).
	-- Tracking keyreleased is what makes "hold to boost, release to reset"
	-- reliable instead of one bump per repeat event.
	if key == "return" or key == "kpenter" or key == "space" then
		self:releaseBoost()
	end
end

function Credits:leave()
	self:releaseBoost()
end

return Credits

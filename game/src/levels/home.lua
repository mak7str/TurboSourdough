local config = require("general")
local Localization = require("src.core.localization")
local Resources = require("src.core.resources")
local UIScale = require("src.core.ui_scale")

-- Temporary placeholder state. When the playable scene runtime exists,
-- Home should become level data loaded by the generic game state.
local Home = {}
Home.__index = Home

function Home.new(settings, returnToPlay)
	local self = setmetatable({}, Home)

	self.settings = settings
	self.returnToPlay = returnToPlay
	self.titleFont = Resources.font(config.menu.titleFontSize)
	self.smallFont = Resources.font(config.menu.subtitleFontSize)

	return self
end

function Home:frameUpdate()
	self.titleText = Localization.get("playsingle", "home")
	self.hintText = "ESC - " .. Localization.get("options", "back")
end

function Home:draw()
	local width, height = UIScale.size(self.settings)

	love.graphics.clear(0.38, 0.44, 0.52)

	love.graphics.setFont(self.titleFont)
	love.graphics.setColor(config.menu.textColor)
	love.graphics.printf(self.titleText, 0, height * 0.42, width, "center")

	love.graphics.setFont(self.smallFont)
	love.graphics.setColor(config.menu.mutedColor)
	love.graphics.printf(self.hintText, 0, height * 0.42 + self.titleFont:getHeight() + 16, width, "center")

	love.graphics.setColor(1, 1, 1, 1)
end

function Home:keypressed(key)
	if key == "escape" then
		self.returnToPlay()
	end
end

function Home:resize()
end

return Home

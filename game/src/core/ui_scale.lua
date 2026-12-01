local config = require("general")

local UIScale = {}

local function virtualSize(settings, winW, winH)
	local value = settings.menuScale

	-- 0 = pixel-identical to the old behaviour.
	if value == 0 then
		return winW, winH
	end

	-- 100 = AUTO: fixed 16:9 reference canvas.
	-- 1..99: smaller virtual canvas when > 50, bigger when < 50.
	local multiplier
	if value == 100 then
		multiplier = 1
	else
		multiplier = 0.5 + value / 100
	end

	return config.menu.designWidth / multiplier, config.menu.designHeight / multiplier
end

function UIScale.viewport(settings)
	local winW, winH = love.graphics.getDimensions()
	local vw, vh = virtualSize(settings, winW, winH)

	local scale = math.min(winW / vw, winH / vh)
	local offsetX = (winW - vw * scale) / 2
	local offsetY = (winH - vh * scale) / 2

	return scale, offsetX, offsetY, vw, vh
end

function UIScale.apply(settings)
	local scale, offsetX, offsetY = UIScale.viewport(settings)

	love.graphics.translate(offsetX, offsetY)
	love.graphics.scale(scale)
end

function UIScale.toLocal(x, y, settings)
	local scale, offsetX, offsetY = UIScale.viewport(settings)

	return (x - offsetX) / scale, (y - offsetY) / scale
end

function UIScale.size(settings)
	local _, _, _, vw, vh = UIScale.viewport(settings)
	return vw, vh
end

return UIScale

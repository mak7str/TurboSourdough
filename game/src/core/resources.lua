local Resources = {}
local fonts = {}
local images = {}

local DEFAULT_FONT = "DejaVuSans"

local function fontPath(name)
	if type(name) ~= "string" or name == "" then
		name = DEFAULT_FONT
	end

	if name:match("%.ttf$") then
		if name:match("^assets/") then
			return name
		end
		if name:match("^game/assets/") then
			return name:gsub("^game/", "")
		end
		return "assets/fonts/" .. name
	end

	return "assets/fonts/" .. name .. ".ttf"
end

function Resources.font(name, size)
	-- Backwards compatible:
	--   Resources.font(size)              -> DejaVuSans.ttf at size
	--   Resources.font(name, size)        -> assets/fonts/name.ttf at size
	--   Resources.font("Name.ttf", size)  -> assets/fonts/Name.ttf at size
	if type(name) == "number" then
		size = name
		name = DEFAULT_FONT
	end

	name = name or DEFAULT_FONT
	size = size or 12

	local path = fontPath(name)
	local key = path .. ":" .. size

	fonts[key] = fonts[key] or love.graphics.newFont(path, size)

	return fonts[key]
end

function Resources.image(path)
	images[path] = images[path] or love.graphics.newImage(path)
	return images[path]
end

return Resources


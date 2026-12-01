local Resources = {}
local fonts = {}
local images = {}

function Resources.font(size)
	fonts[size] = fonts[size] or love.graphics.newFont("assets/fonts/DejaVuSans.ttf", size)
	return fonts[size]
end

function Resources.image(path)
	images[path] = images[path] or love.graphics.newImage(path)
	return images[path]
end

return Resources

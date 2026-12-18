-- game/src/core/shape_geometry.lua
-- Shared convex vertices for oval/circle shapes. Both physics and drawing use
-- this so collisions and visuals stay in sync.
local ShapeGeometry = {}

local function vertexCount(segments)
	local count = math.floor(segments or 8)
	if count < 6 then
		return 6
	elseif count > 8 then
		return 8
	end

	return count
end

function ShapeGeometry.vertices(width, height, segments)
	local count = vertexCount(segments)
	local phase = math.pi / count -- flat top and bottom for 8 vertices
	local hw = width / 2
	local hh = height / 2
	local vertices = {}

	for i = 0, count - 1 do
		local angle = phase + (math.pi * 2 * i) / count
		vertices[#vertices + 1] = math.cos(angle) * hw
		vertices[#vertices + 1] = math.sin(angle) * hh
	end

	return vertices
end

return ShapeGeometry

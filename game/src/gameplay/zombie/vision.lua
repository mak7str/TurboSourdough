-- Directional vision prototype for reactive AI (TASK VI.1, Section II).
-- Reads static geometry through physics queries; never touches movement or ECS.
-- The same rays define both detection and the debug cone, so the drawn area is
-- the actual detection area.
local Vision = {}

local function eyePosition(world, id)
	local pos = world:get(id, "position")
	local size = world:get(id, "size")
	return pos.x + size.width / 2, pos.y + size.height / 4
end

local function targetCentre(world, id)
	local pos = world:get(id, "position")
	local size = world:get(id, "size")
	return pos.x + size.width / 2, pos.y + size.height / 2
end

local function cast(physics, x, y, toX, toY, ai)
	if ai.visionOcclusion == false then
		return nil
	end
	return physics:rayCastStatic(x, y, toX, toY, not ai.visionBlockOneWay)
end

-- Flat vertex list for love.graphics.polygon("fill", ...): origin followed by
-- cone/visibility boundary points. Rays stop at the first static obstruction.
function Vision.polygon(physics, world, id, ai)
	local x, y = eyePosition(world, id)
	local direction = ai.direction or -1
	local radius = ai.visionRange or ai.sightRadius or 1000
	local halfAngle = math.rad(ai.visionHalfAngle or 60)
	local samples = math.max(2, math.floor(ai.visionSamples or 16))
	local base = direction >= 0 and 0 or math.pi

	local polygon = { x, y }
	for i = 0, samples do
		local angle = base - halfAngle + (2 * halfAngle * i) / samples
		local endX = x + math.cos(angle) * radius
		local endY = y + math.sin(angle) * radius
		local hit = cast(physics, x, y, endX, endY, ai)
		if hit then
			endX, endY = hit.x, hit.y
		end
		polygon[#polygon + 1] = endX
		polygon[#polygon + 1] = endY
	end
	return polygon
end

-- Is the player inside the directional cone and unobstructed?
function Vision.check(physics, world, id, playerId, ai)
	local x, y = eyePosition(world, id)
	local px, py = targetCentre(world, playerId)
	local direction = ai.direction or -1
	local radius = ai.visionRange or ai.sightRadius or 1000
	local halfAngle = math.rad(ai.visionHalfAngle or 60)

	local dx, dy = px - x, py - y
	local distance = math.sqrt(dx * dx + dy * dy)
	local result = {
		detected = false,
		inCone = false,
		occluded = false,
		distance = distance,
		angle = math.atan2(dy, dx * direction),
	}
	if distance > radius or distance < 0.0001 then
		return result
	end
	result.inCone = math.abs(result.angle) <= halfAngle
	if not result.inCone then
		return result
	end

	-- Centre plus two shoulder rays avoid missing the player behind a thin edge.
	local offsets = { 0, -16, 16 }
	for _, offset in ipairs(offsets) do
		local toY = py + offset
		local hit = cast(physics, x, y, px, toY, ai)
		if not hit or hit.fraction >= 0.98 then
			result.detected = true
			break
		end
		result.occluded = true
	end
	return result
end

return Vision

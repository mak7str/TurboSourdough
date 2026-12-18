-- game/src/gameplay/systems/drop.lua
-- Holds down to relax one-way AABB collision for the player.
local Drop = {}

function Drop.update(world, dt, ctx)
	for id in world:query({ "playerControl", "intent", "body" }) do
		local intent = world:get(id, "intent")
		local body = world:get(id, "body")

		if intent.dropPressed then
			body.dropFixtures = {}
			for fixture in pairs(body.groundFixtures or {}) do
				local platformId = fixture:getUserData()
				if type(platformId) == "number" and world:has(platformId, "body") then
					local platform = world:get(platformId, "body")
					if platform.oneWay then
						body.dropFixtures[fixture] = platformId
					end
				end
			end
		end

		local playerBottom = body.object:getY() + body.height / 2
		for fixture, platformId in pairs(body.dropFixtures or {}) do
			if not world:exists(platformId) or not world:has(platformId, "body") then
				body.dropFixtures[fixture] = nil
			else
				local platform = world:get(platformId, "body")
				local platformBottom = platform.object:getY() + platform.height / 2
				if playerBottom > platformBottom + (ctx.level.oneWayMargin or 8) then
					body.dropFixtures[fixture] = nil
				end
			end
		end
		if body.dropFixtures and next(body.dropFixtures) == nil then
			body.dropFixtures = nil
		end

		body.oneWayDrop = intent.dropHeld == true or body.dropFixtures ~= nil
	end
end

return Drop

-- game/src/gameplay/systems/wrap.lua
-- Room wrap: leave through one edge, re-enter from the opposite edge.
-- Velocity is preserved so the movement direction stays continuous.
local Wrap = {}

function Wrap.update(world, dt, ctx)
	local level = ctx.level or {}
	local roomWidth = level.width
	local roomHeight = level.height

	if not roomWidth or not roomHeight then
		return
	end

	for id in world:query({ "playerControl", "body", "position", "size" }) do
		local pos = world:get(id, "position")
		local size = world:get(id, "size")
		local hw = size.width / 2
		local hh = size.height / 2
		local x = pos.x + hw
		local y = pos.y + hh
		local changed = false

		-- Falling left reappears just outside the right wall, moving left into view.
		if pos.x + size.width < 0 then
			x = roomWidth + hw
			changed = true
		elseif pos.x > roomWidth then
			x = -hw
			changed = true
		end

		-- Falling down reappears above the room, still moving downward.
		if pos.y > roomHeight then
			y = -hh
			changed = true
		elseif pos.y + size.height < 0 then
			y = roomHeight + hh
			changed = true
		end

		if changed then
			ctx.physics:setPosition(id, x, y)
		end
	end
end

return Wrap

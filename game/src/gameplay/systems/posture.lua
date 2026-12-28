-- Changes collider height and applies posture-specific gameplay rules.
-- Driven by player keys or by AI posture requests through intent.postureRequest.
local Posture = {}

local heights = {
	stand = "standHeight",
	duck = "duckHeight",
	lay = "layHeight",
}

local function setPosture(world, id, posture, physics)
	local data = world:get(id, "posture")
	local size = world:get(id, "size")
	local targetHeight = data[heights[posture]] or size.height
	if not physics:canResizeBodyHeight(id, targetHeight) then
		return false
	end

	if size.height ~= targetHeight then
		physics:setBodyHeight(id, targetHeight)
	end
	data.current = posture
	data.layTimer = 0
	data.pendingStand = false
	data.targetHeight = targetHeight
	data.currentHeight = targetHeight
	return true
end

function Posture.update(world, dt, ctx)
	for id in world:query({ "posture", "size", "body", "intent" }) do
		local data = world:get(id, "posture")
		local intent = world:get(id, "intent")
		local wasPosture = data.current

		-- AI/controller-driven target posture (e.g. zombie crawl or lay).
		if intent.postureRequest then
			if intent.postureRequest ~= data.current then
				setPosture(world, id, intent.postureRequest, ctx.physics)
			end
		elseif intent.standPressed and data.current ~= "stand" then
			setPosture(world, id, "stand", ctx.physics)
		elseif intent.posturePressed then
			if data.current == "stand" then
				setPosture(world, id, "duck", ctx.physics)
			elseif data.current == "duck" then
				data.layTimer = 0
				data.pendingStand = true
			else
				setPosture(world, id, "duck", ctx.physics)
			end
		end

		if data.current == "duck" and intent.postureHeld then
			data.layTimer = (data.layTimer or 0) + dt
			if data.layTimer >= (data.layHoldTime or 0.5) then
				setPosture(world, id, "lay", ctx.physics)
			end
		elseif data.current == "duck" then
			if not intent.postureHeld and data.pendingStand then
				setPosture(world, id, "stand", ctx.physics)
				data.pendingStand = false
			end
		end

		-- Animate the visible mask smoothly. The physical collider is refreshed
		-- immediately by setPosture after a safe clearance check.
		local targetHeight = data.targetHeight or data[heights[data.current]] or data.currentHeight
		local visualHeight = data.visualHeight or world:get(id, "size").height
		local delta = targetHeight - visualHeight
		local maxStep = math.max(1, (data.transitionSpeed or 480) * dt)
		if math.abs(delta) <= maxStep then
			visualHeight = targetHeight
		else
			visualHeight = visualHeight + (delta > 0 and maxStep or -maxStep)
		end
		data.visualHeight = visualHeight

		local size = world:get(id, "size")
		data.currentHeight = size.height
		data.transitioning = math.abs(targetHeight - visualHeight) > 0.01
			or math.abs(targetHeight - size.height) > 0.01

		-- Jump keys stand the player first; do not turn that same press into a jump.
		if world:has(id, "playerControl")
			and (data.current ~= "stand" or (intent.standPressed and wasPosture ~= "stand"))
		then
			intent.jumpPressed = false
			intent.jumpHeld = false
			intent.jumpReleased = false
		end
	end
end

return Posture

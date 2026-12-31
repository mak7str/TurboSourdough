-- Simple platform navigation graph (TASK VI.1, Section VII).
-- Static walkable surfaces are nodes; walk, jump and drop edges carry the
-- movement constraints computed from the existing movement and gravity tuning.
-- Built once per level from physics surface geometry; no pathfinding framework.
local Graph = {}
Graph.__index = Graph

local function clamp(value, lo, hi)
	return math.max(lo, math.min(hi, value))
end

local function surfaceY(node, x)
	if not node.slope then
		return node.y1
	end
	local span = node.x2 - node.x1
	if math.abs(span) < 0.001 then
		return node.y1
	end
	local t = clamp((x - node.x1) / span, 0, 1)
	return node.y1 + (node.y2 - node.y1) * t
end

local function distanceToNode(node, x, y)
	local closestX = clamp(x, node.left, node.right)
	local dx = x - closestX
	local dy = y - surfaceY(node, closestX)
	return math.sqrt(dx * dx + dy * dy)
end

function Graph.new(world, physics, tuning, movement)
	local self = setmetatable({
		world = world,
		physics = physics,
		nodes = {},
		byId = {},
		connections = {},
		tuning = tuning or {},
		movement = movement or {},
		gravity = physics.level.levelGravity or 4200,
	}, Graph)

	for id in world:query({ "body", "static" }) do
		local span = physics:getSurfaceSpan(id)
		if span then
			local node = {
				id = id,
				x1 = span.x1, y1 = span.y1, x2 = span.x2, y2 = span.y2,
				left = span.left, right = span.right,
				top = span.top, bottom = span.bottom,
				slope = span.slope,
				oneWay = span.oneWay,
			}
			self.nodes[#self.nodes + 1] = node
			self.byId[id] = node
			self.connections[id] = {}
		end
	end

	self:build()
	return self
end

function Graph.surfaceY(node, x)
	return surfaceY(node, x)
end

-- Landing X inside `node` when approaching from `fromX`.
function Graph.landingX(node, fromX)
	local inset = math.min(28, (node.right - node.left) * 0.25)
	return clamp(fromX, node.left + inset, node.right - inset)
end

function Graph:nearestNode(x, y, maxDistance)
	local best, bestDist
	for _, node in ipairs(self.nodes) do
		local dist = distanceToNode(node, x, y)
		if (not best or dist < bestDist) and (not maxDistance or dist <= maxDistance) then
			best, bestDist = node, dist
		end
	end
	return best, bestDist
end

function Graph:nodeForGround(physics, id)
	local data = self.world:get(id, "body")
	local best, bestY
	for fixture in pairs(data.groundFixtures or {}) do
		local platformId = fixture:getUserData()
		local node = type(platformId) == "number" and self.byId[platformId] or nil
		if node and (not best or node.top < bestY) then
			best, bestY = node, node.top
		end
	end
	if best then return best end

	local x, y = data.object:getX(), data.object:getY() + data.height / 2
	return self:nearestNode(x, y, 48)
end

function Graph:addConnection(from, to, kind, targetX)
	local edges = self.connections[from.id]
	for _, existing in ipairs(edges) do
		if existing.to == to.id then return end
	end
	local landing = targetX or Graph.landingX(to, (from.left + from.right) / 2)
	edges[#edges + 1] = {
		from = from.id,
		to = to.id,
		kind = kind,
		launchX = clamp(landing, from.left, from.right),
		targetX = landing,
		targetY = surfaceY(to, landing),
		dy = surfaceY(to, landing) - surfaceY(from, landing),
	}
end

-- Reject a corridor blocked by a solid platform or ceiling. One-way platforms
-- are ignored because actors can jump up through them; ignoreIds holds the two
-- connected platforms so their own edges are not mistaken for blockers.
function Graph:corridorClear(x1, y1, x2, y2, height, ignoreIds)
	if self.physics:hasStaticInBox(x1 - 18, y1 - height, x1 + 18, y1 - 10, nil, true) then
		return false
	end
	if self.physics:hasStaticInBox(x2 - 18, y2 - height, x2 + 18, y2 - 10, nil, true) then
		return false
	end
	local dir = x2 >= x1 and 1 or -1
	local inset = math.min(6, math.abs(x2 - x1) * 0.2)
	local originX = x1 + dir * inset
	local endX = x2 - dir * inset
	for i = 1, 5 do
		local dy = height * (i / 5)
		local originY, endY = y1 - dy, y2 - dy
		local startX, startY = originX, originY
		while true do
			local hit = self.physics:rayCastStatic(startX, startY, endX, endY, true)
			if not hit or hit.fraction >= 0.96 then break end
			if not (ignoreIds and ignoreIds[hit.owner]) then return false end
			-- Step past the connected surface and keep checking the corridor.
			local t = hit.fraction + 0.02
			if t >= 0.96 then break end
			startX = originX + (endX - originX) * t
			startY = originY + (endY - originY) * t
		end
	end
	return true
end

-- A drop must not pass through a solid platform between the two surfaces.
function Graph:dropClear(conn)
	local from, to = self.byId[conn.from], self.byId[conn.to]
	if not from or not to then return false end
	local x = conn.targetX
	local y1 = surfaceY(from, clamp(x, from.left, from.right)) + 12
	local y2 = surfaceY(to, x) - 12
	if y2 <= y1 then return true end
	local hit = self.physics:rayCastStatic(x, y1, x, y2, true)
	return not hit or hit.owner == conn.from or hit.owner == conn.to
end

-- Runtime re-check of a single edge, so dynamically spawned solids also stop
-- a zombie from committing to a formerly valid route.
function Graph:connectionClear(conn)
	if not conn then return false end
	if conn.kind == "drop" then return self:dropClear(conn) end
	local from, to = self.byId[conn.from], self.byId[conn.to]
	if not from or not to then return false end
	local x1 = conn.launchX or clamp((from.left + from.right) / 2, from.left, from.right)
	local x2 = conn.targetX
	return self:corridorClear(x1, surfaceY(from, x1), x2, surfaceY(to, x2),
		self.standHeight or 128, { [conn.from] = true, [conn.to] = true })
end

function Graph:build()
	local tuning = self.tuning
	local movement = self.movement
	local gravity = math.max(1, self.gravity)
	local jumpSpeed = tuning.jumpSpeed or 1600
	local maxHeight = tuning.chaseJumpMaxDistance
		or ((jumpSpeed * jumpSpeed / (2 * gravity)) * (tuning.jumpHeightFactor or 0.85))
	if tuning.chaseJumpMaxDistance then
		-- Chase jumps are scaled to the configured vertical limit.
		jumpSpeed = math.sqrt(2 * gravity * maxHeight)
	end
	local chaseSpeed = (movement.maxSpeed or 140) * (tuning.chaseMultiplier or 2.4)
	local maxSafeFall = tuning.maxSafeFall or 420
	local dropMinDy = tuning.dropMinDy or 60

	for _, a in ipairs(self.nodes) do
		for _, b in ipairs(self.nodes) do
			if a ~= b then
				local gap = math.max(0, a.left - b.right, b.left - a.right)
				local rise = b.top - a.top
				local centralX = clamp((a.left + a.right + b.left + b.right) / 4, b.left, b.right)
				-- Positive when b's surface is higher on screen than a's.
				local climb = surfaceY(a, clamp(centralX, a.left, a.right)) - surfaceY(b, centralX)
				local drop = -climb

				if gap <= 18 and math.abs(rise) <= 24 then
					local landing = Graph.landingX(b, (a.left + a.right) / 2)
					if self:connectionClear({
						from = a.id, to = b.id, kind = "walk",
						launchX = clamp(landing, a.left, a.right), targetX = landing,
					}) then
						self:addConnection(a, b, "walk", landing)
					end
				elseif climb > 0 and climb <= maxHeight then
					-- Time available above the target height on the ascending arc.
					local remaining = math.sqrt(math.max(0, jumpSpeed * jumpSpeed - 2 * gravity * climb))
					local flight = (jumpSpeed + remaining) / gravity
					local reach = chaseSpeed * flight * (tuning.jumpReachFactor or 0.80)
					if gap <= reach and gap > 0 then
						local landing = Graph.landingX(b,
							b.left > a.right and b.left + 24 or b.right - 24)
						if self:connectionClear({
							from = a.id, to = b.id, kind = "jump",
							launchX = clamp(landing, a.left, a.right), targetX = landing,
						}) then
							self:addConnection(a, b, "jump", landing)
						end
					end
				elseif drop >= dropMinDy and drop <= maxSafeFall
					and gap <= (tuning.dropRangeX or 110) * 0.5
				then
					local landing = Graph.landingX(b, (a.left + a.right) / 2)
					if self:dropClear({ from = a.id, to = b.id, kind = "drop", targetX = landing }) then
						self:addConnection(a, b, "drop", landing)
					end
				elseif drop > 0 and drop <= maxSafeFall then
					-- Jump across a gap onto a lower surface within safe fall distance.
					local flight = (jumpSpeed + math.sqrt(jumpSpeed * jumpSpeed + 2 * gravity * drop)) / gravity
					local reach = chaseSpeed * flight * (tuning.jumpReachFactor or 0.80)
					if gap <= reach and gap > 0 then
						local landing = Graph.landingX(b,
							b.left > a.right and b.left + 24 or b.right - 24)
						if self:connectionClear({
							from = a.id, to = b.id, kind = "jump",
							launchX = clamp(landing, a.left, a.right), targetX = landing,
						}) then
							self:addConnection(a, b, "jump", landing)
						end
					end
				end
			end
		end
	end
end

-- Shortest sequence of connections from node `from` to node `to`.
function Graph:route(from, to)
	if not from or not to then return nil end
	if from.id == to.id then return {} end

	local queue = { { node = from, path = {} } }
	local visited = { [from.id] = true }
	local head = 1
	while head <= #queue do
		local current = queue[head]
		head = head + 1
		for _, edge in ipairs(self.connections[current.node.id] or {}) do
			if visited[edge.to] ~= true then
				local path = {}
				for i = 1, #current.path do path[i] = current.path[i] end
				path[#path + 1] = edge
				if edge.to == to.id then
					return path
				end
				visited[edge.to] = true
				queue[#queue + 1] = { node = self.byId[edge.to], path = path }
			end
		end
	end
	return nil
end

return Graph

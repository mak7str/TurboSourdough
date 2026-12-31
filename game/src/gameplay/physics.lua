-- game/src/gameplay/physics.lua
-- The only place allowed to call love.physics. ECS stays the gameplay state;
-- Box2D solves contacts and complex shapes.
local ShapeGeometry = require("src.core.shape_geometry")

local Physics = {}
Physics.__index = Physics

-- LÖVE 11 uses Lua 5.1 (global unpack); plain lua 5.4 uses table.unpack.
local unpack = table.unpack or unpack

local function rectangleVertices(width, height)
	local hw, hh = width / 2, height / 2
	return { -hw, -hh, hw, -hh, hw, hh, -hw, hh }
end

local function entityShapeVertices(world, id, width, height)
	local shape = world:has(id, "shape") and world:get(id, "shape") or {}
	local kind = shape.type or "rectangle"
	if kind == "aabb" or kind == "rectangle" then
		return rectangleVertices(width, height)
	elseif kind == "slope" then
		local hw, hh = width / 2, height / 2
		if shape.direction == "left" then
			return { -hw, -hh, -hw, hh, hw, hh }
		end
		return { -hw, hh, hw, hh, hw, -hh }
	elseif kind == "oval" then
		return ShapeGeometry.vertices(width, height, shape.segments)
	elseif kind == "circle" then
		local radius = shape.radius or width / 2
		return ShapeGeometry.vertices(radius * 2, radius * 2, shape.segments)
	elseif kind == "polygon" then
		return shape.vertices
	elseif kind == "edge" and shape.vertices then
		local x1, y1, x2, y2 = unpack(shape.vertices)
		local dx, dy = x2 - x1, y2 - y1
		local length = math.max(0.001, math.sqrt(dx * dx + dy * dy))
		local nx, ny = -dy / length, dx / length
		local halfThickness = 2
		return {
			x1 + nx * halfThickness, y1 + ny * halfThickness,
			x2 + nx * halfThickness, y2 + ny * halfThickness,
			x2 - nx * halfThickness, y2 - ny * halfThickness,
			x1 - nx * halfThickness, y1 - ny * halfThickness,
		}
	end
	return rectangleVertices(width, height)
end

local function worldVertices(body, localVertices)
	local result = {}
	for i = 1, #localVertices, 2 do
		result[i], result[i + 1] = body:getWorldPoint(localVertices[i], localVertices[i + 1])
	end
	return result
end

local function polygonsOverlap(a, b, clearance)
	local function separatedOnEdges(source)
		for i = 1, #source, 2 do
			local nextIndex = i + 2
			if nextIndex > #source then nextIndex = 1 end
			local dx = source[nextIndex] - source[i]
			local dy = source[nextIndex + 1] - source[i + 1]
			local axisLength = math.max(0.001, math.sqrt(dx * dx + dy * dy))
			local axisX, axisY = -dy / axisLength, dx / axisLength
			local minA, maxA = math.huge, -math.huge
			local minB, maxB = math.huge, -math.huge
			for j = 1, #a, 2 do
				local projection = a[j] * axisX + a[j + 1] * axisY
				minA, maxA = math.min(minA, projection), math.max(maxA, projection)
			end
			for j = 1, #b, 2 do
				local projection = b[j] * axisX + b[j + 1] * axisY
				minB, maxB = math.min(minB, projection), math.max(maxB, projection)
			end
			if math.min(maxA, maxB) - math.max(minA, minB) <= clearance then
				return true
			end
		end
		return false
	end

	return not separatedOnEdges(a) and not separatedOnEdges(b)
end

local function createShape(world, id, options, width, height)
	local data = world:has(id, "shape") and world:get(id, "shape") or {}
	local shapeType = options.shape or data.type or "rectangle"
	local offsetX = options.offsetX or 0
	local offsetY = options.offsetY or 0
	local vertices = options.vertices or data.vertices
	local direction = options.direction or data.direction or "right"

	-- AABB geometry is a plain rectangle; one-way behaviour is handled in
	-- preSolve using the body's oneWay flag.
	if shapeType == "aabb" then
		shapeType = "rectangle"
	end

	-- A slope is a solid right triangle inside position/size.
	-- direction="right" rises left to right; "left" rises right to left.
	if shapeType == "slope" then
		local hw = width / 2
		local hh = height / 2

		if direction == "left" then
			return love.physics.newPolygonShape(-hw, -hh, -hw, hh, hw, hh)
		end

		return love.physics.newPolygonShape(-hw, hh, hw, hh, hw, -hh)
	end

	-- The 5-argument rectangle form is (offsetX, offsetY, width, height).
	-- Offsets are relative to the body centre. The body centre is placed at
	-- ECS top-left + half size, so a zero offset draws where the rect draws.
	if shapeType == "rectangle" then
		return love.physics.newRectangleShape(offsetX, offsetY, width, height)
	end
	--ff
	-- Box2D has no ellipse/circle-with-flat-top primitive. An octagon gives a
	-- stable flat landing edge while still reading as a round platform.
	if shapeType == "oval" then
		vertices = ShapeGeometry.vertices(width, height, data.segments or options.segments)
		return love.physics.newPolygonShape(unpack(vertices))
	end

	if shapeType == "circle" then
		local radius = options.radius or data.radius or width / 2
		vertices = ShapeGeometry.vertices(radius * 2, radius * 2, data.segments or options.segments)
		return love.physics.newPolygonShape(unpack(vertices))
	end

	if shapeType == "polygon" then
		assert(vertices, "polygon physics shape needs vertices")
		return love.physics.newPolygonShape(unpack(vertices))
	end

	if shapeType == "edge" then
		assert(vertices, "edge physics shape needs vertices")
		return love.physics.newEdgeShape(unpack(vertices))
	end

	error("unsupported physics shape: " .. tostring(shapeType))
end

function Physics.new(world, level)
	local self = setmetatable({}, Physics)

	self.world = world
	self.level = level or {}
	self.physicsWorld = love.physics.newWorld(0, self.level.levelGravity or 0, true)
	self.velocityIterations = self.level.velocityIterations or 8
	self.positionIterations = self.level.positionIterations or 3

	self.physicsWorld:setCallbacks(function(a, b, contact)
		self:onContact(a, b, contact, 1)
	end, function(a, b, contact)
		self:onContact(a, b, contact, -1)
	end, function(a, b, contact)
		self:preSolve(a, b, contact)
	end)

	return self
end

function Physics:isGroundPair(playerId, otherId)
	if playerId == otherId then
		return false
	end

	if not self.world:exists(playerId) or not self.world:exists(otherId) then
		return false
	end

	return self.world:has(playerId, "body")
		and (
			self.world:has(playerId, "playerControl")
			or self.world:has(playerId, "zombieAI")
		)
		and self.world:has(otherId, "body")
		and self.world:has(otherId, "static")
end

function Physics:findPlayerStaticPair(fixtureA, fixtureB)
	local idA = fixtureA:getUserData()
	local idB = fixtureB:getUserData()

	if type(idA) ~= "number" or type(idB) ~= "number" then
		return
	end

	if self:isGroundPair(idA, idB) then
		return idA, idB, true
	elseif self:isGroundPair(idB, idA) then
		return idB, idA, false
	end
end

function Physics:addStaticContact(playerId, otherFixture, contact, isPlayerA)
	local data = self.world:get(playerId, "body")
	data.touchFixtures = data.touchFixtures or {}
	data.groundFixtures = data.groundFixtures or {}

	-- Contact normal goes from fixtureA to fixtureB. Flip it when needed so
	-- it always points from the static surface toward the player.
	local nx, ny = contact:getNormal()
	if isPlayerA then
		nx, ny = -nx, -ny
	end

	-- Every enabled static contact counts for jumping, including side walls.
	local wasTouching = data.touchFixtures[otherFixture] ~= nil
	local wasGrounded = data.groundFixtures[otherFixture] ~= nil
	if not wasTouching then
		data.touchContacts = (data.touchContacts or 0) + 1
	end
	data.touchFixtures[otherFixture] = { x = nx, y = ny }

	-- Only upward-facing normals count as floor/slope for movement.
	if ny <= -0.5 then
		data.groundFixtures[otherFixture] = { x = nx, y = ny }
		if not wasGrounded then
			data.groundContacts = (data.groundContacts or 0) + 1
		end
	elseif wasGrounded then
		data.groundFixtures[otherFixture] = nil
		data.groundContacts = math.max(0, (data.groundContacts or 0) - 1)
	end
end

function Physics:removeStaticContact(playerId, otherFixture)
	local data = self.world:get(playerId, "body")
	data.touchFixtures = data.touchFixtures or {}
	data.groundFixtures = data.groundFixtures or {}

	if not data.touchFixtures[otherFixture] then
		return
	end

	data.touchFixtures[otherFixture] = nil
	data.touchContacts = math.max(0, (data.touchContacts or 0) - 1)

	if data.groundFixtures[otherFixture] then
		data.groundFixtures[otherFixture] = nil
		data.groundContacts = math.max(0, (data.groundContacts or 0) - 1)
	end
end

function Physics:onContact(fixtureA, fixtureB, contact, delta)
	local playerId, _, isPlayerA = self:findPlayerStaticPair(fixtureA, fixtureB)
	if not playerId then
		return
	end

	local otherFixture = isPlayerA and fixtureB or fixtureA

	if delta > 0 then
		self:addStaticContact(playerId, otherFixture, contact, isPlayerA)
	else
		self:removeStaticContact(playerId, otherFixture)
	end
end

-- AABB = one-way platform. Collision is off while the player is below the
-- top edge, and turns back on once the player is safely above it.
function Physics:preSolve(fixtureA, fixtureB, contact)
	local playerId, staticId, isPlayerA = self:findPlayerStaticPair(fixtureA, fixtureB)
	if not playerId then
		return
	end

	local otherFixture = isPlayerA and fixtureB or fixtureA
	local staticData = self.world:get(staticId, "body")
	if not staticData.oneWay then
		-- Refresh the manifold normal on ordinary slopes and solid platforms too.
		self:addStaticContact(playerId, otherFixture, contact, isPlayerA)
		return
	end

	local playerData = self.world:get(playerId, "body")
	local platformTop = staticData.object:getY() - staticData.height / 2
	local playerBottom = playerData.object:getY() + playerData.height / 2
	local margin = self.level.oneWayMargin or 8
	local _, playerVY = playerData.object:getLinearVelocity()

	-- Falling from above is the only valid way onto a one-way platform.
	-- Holding down/s relaxes the contact so the player can drop through.
	local droppingThisPlatform = playerData.oneWayDrop
		and (not playerData.dropFixtures or playerData.dropFixtures[otherFixture])
	local canLand = not droppingThisPlatform and playerVY >= -1 and playerBottom <= platformTop + margin

	if canLand then
		contact:setEnabled(true)
		self:addStaticContact(playerId, otherFixture, contact, isPlayerA)
	else
		contact:setEnabled(false)
		self:removeStaticContact(playerId, otherFixture)
	end
end

function Physics:createBody(id, options)
	options = options or {}

	local pos = self.world:get(id, "position")
	local size = self.world:get(id, "size")
	local isStatic = self.world:has(id, "static")
	local bodyType = options.bodyType or (isStatic and "static" or "dynamic")
	local gravityScale = options.gravityScale or 1
	local width = options.width or size.width
	local height = options.height or size.height
	local shapeData = self.world:has(id, "shape") and self.world:get(id, "shape") or {}
	local declaredShape = options.shape or shapeData.type or "rectangle"

	-- Box2D bodies own their centre; ECS position stays top-left for drawing.
	local body = love.physics.newBody(self.physicsWorld, pos.x + width / 2, pos.y + height / 2, bodyType)
	body:setUserData(id)

	if bodyType == "dynamic" then
		body:setFixedRotation(options.fixedRotation ~= false)
		body:setSleepingAllowed(false)
		body:setLinearDamping(options.linearDamping or 0)
		body:setGravityScale(gravityScale)
	end

	local shape = createShape(self.world, id, options, width, height)
	local fixture = love.physics.newFixture(body, shape)
	fixture:setFriction(options.friction or (isStatic and 0.4 or 0))
	fixture:setRestitution(options.restitution or 0)
	fixture:setUserData(id)
	-- Zombies steer around one another instead of physically blocking each
	-- other. Category 2 is reserved for zombies; mask it out while retaining
	-- collisions with the player and level geometry (default category 1).
	if self.world:has(id, "zombieAI") then
		fixture:setCategory(2)
		fixture:setMask(2)
	end

	self.world:add(id, "body", {
		object = body,
		fixture = fixture,
		width = width,
		height = height,
		touchContacts = 0,
		touchFixtures = {},
		groundContacts = 0,
		groundFixtures = {},
		touching = false,
		grounded = false,
		oneWay = declaredShape == "aabb",
		oneWayDrop = false,
		gravityScale = gravityScale,
	})
end

-- Remove the Box2D resource before the owning ECS entity is destroyed.
-- Call outside Physics:update while the Box2D world is unlocked.
function Physics:destroyBody(id)
	if not self.world:has(id, "body") then
		return false
	end

	local data = self.world:get(id, "body")
	data.object:destroy()
	self.world:remove(id, "body")
	return true
end

-- Resize a player's collider around its feet so shrinking never lifts it off
-- the floor. Rebuild only the fixture; keep body velocity and tuning intact.
function Physics:setBodyHeight(id, height)
	local data = self.world:get(id, "body")
	local size = self.world:get(id, "size")
	if not data or not size or data.height == height then
		return
	end

	local body = data.object
	local oldHeight = data.height
	local bottom = body:getY() + oldHeight / 2
	local x = body:getX()
	local vx, vy = body:getLinearVelocity()
	local oldFixture = data.fixture
	local friction = oldFixture:getFriction()
	local restitution = oldFixture:getRestitution()
	local density = oldFixture:getDensity()
	local shape = createShape(self.world, id, {}, data.width, height)

	oldFixture:destroy()
	local fixture = love.physics.newFixture(body, shape, density)
	fixture:setFriction(friction)
	fixture:setRestitution(restitution)
	fixture:setUserData(id)
	body:setPosition(x, bottom - height / 2)
	body:setLinearVelocity(vx, vy)

	size.height = height
	data.height = height
	data.fixture = fixture
	-- Contacts belong to the old shape. Let Box2D rebuild them for the new one.
	data.touchContacts = 0
	data.touchFixtures = {}
	data.groundContacts = 0
	data.groundFixtures = {}
	data.touching = false
	data.grounded = false
end

-- A smaller collider can always fit inside the old one. Before expanding,
-- SAT-check the proposed shape (plus a small head-clearance margin) against
-- each static collider so the player cannot stand up inside geometry.
function Physics:canResizeBodyHeight(id, height)
	local player = self.world:get(id, "body")
	if height <= player.height then return true end

	local body = player.object
	local candidateHeight = height + 4
	local candidateCenterX = body:getX()
	local candidateCenterY = body:getY() + (player.height - candidateHeight) / 2
	local angle = body:getAngle()
	local cosAngle, sinAngle = math.cos(angle), math.sin(angle)
	local candidate = entityShapeVertices(self.world, id, player.width, candidateHeight)
	for i = 1, #candidate, 2 do
		local x, y = candidate[i], candidate[i + 1]
		candidate[i] = candidateCenterX + x * cosAngle - y * sinAngle
		candidate[i + 1] = candidateCenterY + x * sinAngle + y * cosAngle
	end

	for otherId in self.world:query({ "body", "static" }) do
		if otherId ~= id then
			local obstacle = self.world:get(otherId, "body")
			-- AABB platforms are one-way: the player can pass through their
			-- underside, so they must not prevent a posture collider from growing.
			if not obstacle.oneWay then
				local vertices = entityShapeVertices(self.world, otherId, obstacle.width, obstacle.height)
				vertices = worldVertices(obstacle.object, vertices)
				if polygonsOverlap(candidate, vertices, 0.5) then
					return false
				end
			end
		end
	end

	return true
end

function Physics:sync()
	for id in self.world:query({ "position", "body" }) do
		local data = self.world:get(id, "body")
		local pos = self.world:get(id, "position")

		pos.x = data.object:getX() - data.width / 2
		pos.y = data.object:getY() - data.height / 2
		data.touching = (data.touchContacts or 0) > 0
		data.grounded = (data.groundContacts or 0) > 0

		if self.world:has(id, "velocity") then
			local vel = self.world:get(id, "velocity")
			vel.x, vel.y = data.object:getLinearVelocity()
		end
	end
end

-- Teleport by body centre; ECS top-left position is updated in the same call.
function Physics:setPosition(id, x, y)
	local data = self.world:get(id, "body")
	data.object:setTransform(x, y, 0)

	if self.world:has(id, "position") then
		local pos = self.world:get(id, "position")
		pos.x = x - data.width / 2
		pos.y = y - data.height / 2
	end
end

function Physics:setVelocity(id, x, y)
	local data = self.world:get(id, "body")
	data.object:setLinearVelocity(x, y)

	if self.world:has(id, "velocity") then
		local vel = self.world:get(id, "velocity")
		vel.x = x
		vel.y = y
	end
end

-- Primitive for simple AI: any static fixture inside an axis-aligned box.
-- One-way AABB platforms can be ignored because nothing blocks from below.
function Physics:hasStaticInBox(left, top, right, bottom, ignoreId, ignoreOneWay)
	local found = false
	self.physicsWorld:queryBoundingBox(left, top, right, bottom, function(fixture)
		local owner = fixture:getUserData()
		if owner ~= ignoreId and self.world:exists(owner) and self.world:has(owner, "static") then
			if not ignoreOneWay or not self.world:get(owner, "body").oneWay then
				found = true
			end
		end
		return true -- keep iterating; LÖVE stops on a falsy callback result
	end)
	return found
end

-- Does a solid ceiling above the body prevent it from occupying `height`?
-- Used to confirm that standing up is physically safe (including one-way
-- ceilings, which are visually solid even though collision is one-sided).
function Physics:hasHeadroom(id, height, ignoreOneWay)
	local data = self.world:get(id, "body")
	local cx, feetY = data.object:getX(), data.object:getY() + data.height / 2
	local halfW = data.width / 2 - 2
	-- Bodies settle a few pixels into the floor; inset the bottom enough that
	-- the supporting floor is never mistaken for a ceiling.
	return self:hasStaticInBox(cx - halfW, feetY - height, cx + halfW, feetY - 10, id, ignoreOneWay)
end

-- Does a solid ceiling just ahead block a collider of `height` standing on the
-- ground? Used to decide whether ducking/laying can actually get past a wall.
-- One-way platforms count as ceilings unless explicitly ignored.
function Physics:hasHeadroomAhead(id, direction, reach, height, ignoreOneWay)
	local data = self.world:get(id, "body")
	local x, y = data.object:getX(), data.object:getY()
	local feetY = y + data.height / 2
	local halfW = data.width / 2
	local front = x + direction * (halfW + (reach or 12))
	local left = math.min(x + direction * (halfW - 2), front + direction * 6)
	local right = math.max(x + direction * (halfW - 2), front + direction * 6)
	-- Same floor inset as hasHeadroom: resting bodies sink a few pixels.
	return self:hasStaticInBox(left, feetY - height, right, feetY - 10, id, ignoreOneWay)
end

-- Read-only ray against static geometry. Returns the nearest hit as
-- { fraction, x, y, owner } or nil. One-way platforms are ignored by default;
-- pass ignoreOneWay = false to let them block.
function Physics:rayCastStatic(fromX, fromY, toX, toY, ignoreOneWay)
	local hit
	self.physicsWorld:rayCast(fromX, fromY, toX, toY, function(fixture, x, y, _, _, fraction)
		local owner = fixture:getUserData()
		if type(owner) == "number" and self.world:exists(owner)
			and self.world:has(owner, "static")
		then
			if not ignoreOneWay or not self.world:get(owner, "body").oneWay then
				if not hit or fraction < hit.fraction then
					hit = { fraction = fraction, x = x, y = y, owner = owner }
				end
				return fraction -- clip the ray, keep looking for closer hits
			end
		end
		return -1 -- ignore non-static / one-way fixtures and keep casting
	end)
	return hit
end

-- Uppermost walkable surface edge of a static body in world coordinates.
-- Returns { x1, y1, x2, y2, left, right, top, bottom, slope, oneWay, id }
-- so navigation can treat flat platforms and ramps uniformly.
function Physics:getSurfaceSpan(id)
	local body = self.world:has(id, "body") and self.world:get(id, "body") or nil
	if not body then return nil end
	local vertices = entityShapeVertices(self.world, id, body.width, body.height)
	local world = worldVertices(body.object, vertices)
	local best
	for i = 1, #world, 2 do
		local nextIndex = i + 2
		if nextIndex > #world then nextIndex = 1 end
		local x1, y1 = world[i], world[i + 1]
		local x2, y2 = world[nextIndex], world[nextIndex + 1]
		local dx, dy = x2 - x1, y2 - y1
		local length = math.sqrt(dx * dx + dy * dy)
		if length > 1 then
			local nx, ny = -dy / length, dx / length
			if ny > 0 then nx, ny = -nx, -ny end
			local avgY = (y1 + y2) / 2
			if ny <= -0.5 and (
				not best
				or avgY < best.avgY - 0.5
				or (math.abs(avgY - best.avgY) <= 0.5 and length > best.length)
			) then
				best = {
					id = id,
					x1 = x1, y1 = y1, x2 = x2, y2 = y2,
					left = math.min(x1, x2), right = math.max(x1, x2),
					top = math.min(y1, y2), bottom = math.max(y1, y2),
					slope = math.abs(y2 - y1) > 1,
					oneWay = body.oneWay == true,
					avgY = avgY,
					length = length,
				}
			end
		end
	end
	return best
end

-- Is there ground just ahead of this entity's feet? Used to turn at ledges.
-- Looks slightly upward too so uphill slopes count as walkable ground.
function Physics:hasGroundAhead(id, direction, ahead, depth)
	local data = self.world:get(id, "body")
	local probeX = data.object:getX() + direction * (data.width / 2 + (ahead or 12))
	local feetY = data.object:getY() + data.height / 2
	return self:hasStaticInBox(probeX - 4, feetY - 24, probeX + 4, feetY + (depth or 20), id)
end

-- Anything solid at body height in front of an actor: walls, other zombies,
-- or the one-way platforms. The player is ignored so zombies can chase it.
function Physics:hasBlockerAhead(id, direction, reach, topInset, bottomInset, playerId, ignoreZombies)
	local data = self.world:get(id, "body")
	local x, y = data.object:getX(), data.object:getY()
	local halfW = data.width / 2
	local probeX = x + direction * (halfW + (reach or 12))
	local left = direction > 0 and x + halfW - 2 or probeX - 6
	local right = direction > 0 and probeX + 6 or x - halfW + 2
	local top = y - data.height / 2 + (topInset or 16)
	local bottom = y + data.height / 2 - (bottomInset or 24)
	local blocked = false

	self.physicsWorld:queryBoundingBox(left, top, right, bottom, function(fixture)
		local owner = fixture:getUserData()
		if
			owner ~= id and owner ~= playerId and self.world:exists(owner)
			and (
				self.world:has(owner, "static")
				or (not ignoreZombies and self.world:has(owner, "zombieAI"))
			)
			-- Uphill slopes are walkable ground, not walls to jump at.
			and not (self.world:has(owner, "shape") and self.world:get(owner, "shape").type == "slope")
		then
			blocked = true
		end
		return true -- keep iterating; LÖVE stops on a falsy callback result
	end)

	return blocked
end

-- Unit movement axis along the current ground surface. Flat ground is (1, 0).
-- Deriving the tangent is a contact primitive; slope steering stays in gameplay.
function Physics:getSurfaceAxis(id)
	local nx, ny = self:getGroundNormal(id)
	if nx and ny then
		local tangentX, tangentY = -ny, nx
		if math.abs(tangentY) > 0.05 then
			return tangentX, tangentY, true
		end
	end
	return 1, 0, false
end

function Physics:getGroundNormal(id)
	local data = self.world:get(id, "body")
	local nx, ny, count = 0, 0, 0

	for _, normal in pairs(data.groundFixtures or {}) do
		nx = nx + normal.x
		ny = ny + normal.y
		count = count + 1
	end

	if count == 0 then
		return nil
	end

	local length = math.sqrt(nx * nx + ny * ny)
	if length < 0.0001 then
		return nil
	end

	return nx / length, ny / length
end

-- Average normal across every static contact, including walls.
function Physics:getTouchNormal(id)
	local data = self.world:get(id, "body")
	local nx, ny, count = 0, 0, 0

	for _, normal in pairs(data.touchFixtures or {}) do
		nx = nx + normal.x
		ny = ny + normal.y
		count = count + 1
	end

	if count == 0 then
		return nil
	end

	local length = math.sqrt(nx * nx + ny * ny)
	if length < 0.0001 then
		return nil
	end

	return nx / length, ny / length
end

-- Return the horizontal outward normal and fixture of a side contact. Keeping
-- this separate from the average contact normal lets wall jumps work at corners
-- where floor and wall contacts coexist; the fixture identifies the wall.
function Physics:getWallContact(id)
	local data = self.world:get(id, "body")
	local wallNormalX, wallFixture
	for fixture, normal in pairs(data.touchFixtures or {}) do
		-- Sloped floors have a horizontal normal component too. Only treat a
		-- near-horizontal contact normal as a wall so ramps keep vertical jumps.
		if math.abs(normal.x) >= 0.9
			and math.abs(normal.y) <= 0.45
			and (not wallNormalX or math.abs(normal.x) > math.abs(wallNormalX))
		then
			wallNormalX = normal.x
			wallFixture = fixture
		end
	end
	if not wallNormalX then return nil end
	return wallNormalX > 0 and 1 or -1, wallFixture
end

function Physics:getWallNormalX(id)
	return select(1, self:getWallContact(id))
end

function Physics:applyForce(id, x, y)
	local data = self.world:get(id, "body")
	data.object:applyForce(x, y)
end

function Physics:getMass(id)
	local data = self.world:get(id, "body")
	return data.object:getMass()
end

function Physics:getGravityY(id)
	local data = self.world:get(id, "body")
	return (self.level.levelGravity or 0) * (data.gravityScale or 1)
end

function Physics:setLevelGravity(levelGravity)
	self.level.levelGravity = levelGravity or 0
	self.physicsWorld:setGravity(0, self.level.levelGravity)
end

-- Any static contact: used by jump, so walls and slopes all allow a jump.
function Physics:isGrounded(id)
	local data = self.world:get(id, "body")
	return data.touching == true
end

-- Upward-facing contacts only: used by movement so side walls do not act
-- like slopes.
function Physics:isSurfaceGrounded(id)
	local data = self.world:get(id, "body")
	return data.grounded == true
end

-- Is the entity standing on a one-way (AABB) platform?
function Physics:onOneWayGround(id)
	local data = self.world:get(id, "body")
	for fixture in pairs(data.groundFixtures or {}) do
		local platformId = fixture:getUserData()
		if type(platformId) == "number" and self.world:has(platformId, "body") then
			if self.world:get(platformId, "body").oneWay then
				return true
			end
		end
	end
	return false
end

function Physics:setGravityScale(id, scale)
	local data = self.world:get(id, "body")

	if data.gravityScale == scale then
		return
	end

	data.object:setGravityScale(scale)
	data.gravityScale = scale
end

function Physics:update(dt)
	self.physicsWorld:update(dt, self.velocityIterations, self.positionIterations)

	for id in self.world:query({ "velocity", "body" }) do
		if self.world:has(id, "effectivePhysics") then
			local vel = self.world:get(id, "velocity")
			local freeFallSpeed = self.world:get(id, "effectivePhysics").freeFallSpeed
			if freeFallSpeed and vel.y > freeFallSpeed then
				self:setVelocity(id, vel.x, freeFallSpeed)
			end
		end
	end

	self:sync()
end

return Physics

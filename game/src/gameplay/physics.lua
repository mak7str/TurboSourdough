-- game/src/gameplay/physics.lua
-- The only place allowed to call love.physics. ECS stays the gameplay state;
-- Box2D solves contacts and complex shapes.
local Physics = {}
Physics.__index = Physics

local function createShape(world, id, options, width, height)
	local shapeType = options.shape or "rectangle"
	local offsetX = options.offsetX or 0
	local offsetY = options.offsetY or 0

	local slope
	if world:has(id, "slope") then
		slope = world:get(id, "slope")
		shapeType = "slope"
	end

	-- A slope is a solid right triangle inside position/size.
	-- direction="right" rises left to right; "left" rises right to left.
	if shapeType == "slope" then
		local hw = width / 2
		local hh = height / 2
		local direction = (slope and slope.direction) or options.direction or "right"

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

	if shapeType == "circle" then
		return love.physics.newCircleShape(options.radius or width / 2, offsetX, offsetY)
	end

	if shapeType == "polygon" then
		assert(options.vertices, "polygon physics shape needs vertices")
		return love.physics.newPolygonShape(table.unpack(options.vertices))
	end

	if shapeType == "edge" then
		assert(options.vertices, "edge physics shape needs vertices")
		return love.physics.newEdgeShape(table.unpack(options.vertices))
	end

	error("unsupported physics shape: " .. tostring(shapeType))
end

function Physics.new(world, level)
	local self = setmetatable({}, Physics)

	self.world = world
	self.level = level or {}
	self.physicsWorld = love.physics.newWorld(0, self.level.gravity or 0, true)
	self.velocityIterations = self.level.velocityIterations or 8
	self.positionIterations = self.level.positionIterations or 3

	self.physicsWorld:setCallbacks(
		function(a, b, contact)
			self:onContact(a, b, contact, 1)
		end,
		function(a, b, contact)
			self:onContact(a, b, contact, -1)
		end
	)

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
		and self.world:has(playerId, "playerControl")
		and self.world:has(otherId, "body")
		and self.world:has(otherId, "static")
end

function Physics:onContact(fixtureA, fixtureB, contact, delta)
	local idA = fixtureA:getUserData()
	local idB = fixtureB:getUserData()

	if type(idA) ~= "number" or type(idB) ~= "number" then
		return
	end

	local playerId
	local isPlayerA

	if self:isGroundPair(idA, idB) then
		playerId = idA
		isPlayerA = true
	elseif self:isGroundPair(idB, idA) then
		playerId = idB
		isPlayerA = false
	end

	if not playerId then
		return
	end

	if delta > 0 and contact then
		-- Contact normal goes from fixtureA to fixtureB. Standing on a surface
		-- means the normal points downward away from the player.
		local _, ny = contact:getNormal()

		if isPlayerA then
			if ny < 0.5 then
				return
			end
		elseif ny > -0.5 then
			return
		end
	end

	local data = self.world:get(playerId, "body")
	data.groundFixtures = data.groundFixtures or {}

	local otherFixture = isPlayerA and fixtureB or fixtureA

	if delta > 0 then
		if data.groundFixtures[otherFixture] then
			return
		end

		data.groundFixtures[otherFixture] = true
		data.groundContacts = (data.groundContacts or 0) + 1
	else
		if not data.groundFixtures[otherFixture] then
			return
		end

		data.groundFixtures[otherFixture] = nil
		data.groundContacts = math.max(0, (data.groundContacts or 0) - 1)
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

	-- Box2D bodies own their centre; ECS position stays top-left for drawing.
	local body = love.physics.newBody(
		self.physicsWorld,
		pos.x + width / 2,
		pos.y + height / 2,
		bodyType
	)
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

	self.world:add(id, "body", {
		object = body,
		fixture = fixture,
		width = width,
		height = height,
		groundContacts = 0,
		groundFixtures = {},
		grounded = false,
		gravityScale = gravityScale,
	})
end

function Physics:sync()
	for id in self.world:query({ "position", "body" }) do
		local data = self.world:get(id, "body")
		local pos = self.world:get(id, "position")

		pos.x = data.object:getX() - data.width / 2
		pos.y = data.object:getY() - data.height / 2
		data.grounded = (data.groundContacts or 0) > 0

		if self.world:has(id, "velocity") then
			local vel = self.world:get(id, "velocity")
			vel.x, vel.y = data.object:getLinearVelocity()
		end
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

function Physics:isGrounded(id)
	local data = self.world:get(id, "body")
	return data.grounded == true
end

function Physics:setGravityScale(id, scale)
	local data = self.world:get(id, "body")

	if data.gravityScale == scale then
		return
	end

	data.object:setGravityScale(scale)
	data.gravityScale = scale
end

function Physics:update(dt, maxFallSpeed)
	self.physicsWorld:update(dt, self.velocityIterations, self.positionIterations)

	if maxFallSpeed then
		for id in self.world:query({ "velocity", "body" }) do
			local vel = self.world:get(id, "velocity")
			if vel.y > maxFallSpeed then
				self:setVelocity(id, vel.x, maxFallSpeed)
			end
		end
	end

	self:sync()
end

return Physics

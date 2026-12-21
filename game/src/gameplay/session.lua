-- Gameplay composition root: creates the ECS world and registers the fixed
-- update pipeline. Lobby owns UI/focus and calls this session.
local config = require("general")
local World = require("src.ecs.world")
local SystemRunner = require("src.ecs.system_runner")
local Components = require("src.gameplay.components")
local Spawn = require("src.gameplay.spawn")
local DefaultLevel = require("data.levels.home")

local Physics = require("src.gameplay.physics")
local Weight = require("src.gameplay.weight")
local Controls = require("src.gameplay.controls")
local Input = require("src.gameplay.systems.input")
local Posture = require("src.gameplay.systems.posture")
local Drop = require("src.gameplay.systems.drop")
local Movement = require("src.gameplay.systems.movement")
local Stamina = require("src.gameplay.systems.stamina")
local Jump = require("src.gameplay.systems.jump")
local ZombieAI = require("src.gameplay.systems.zombie_ai")
local Wrap = require("src.gameplay.systems.wrap")

local Session = {}
Session.__index = Session

local function makeSystems(physics)
	local systems = SystemRunner.new()
	systems:register("input", function(world, dt, context)
		Input.update(world, dt, context)
	end)
	systems:register("posture", Posture.update)
	systems:register("drop", Drop.update)
	systems:register("movement", Movement.update)
	systems:register("stamina", Stamina.update)
	systems:register("jump", Jump.update)
	systems:register("zombieAI", ZombieAI.update)
	systems:register("physics", function(_, dt)
		physics:update(dt)
	end)
	systems:register("wrap", Wrap.update)
	return systems
end

function Session.new(level, settings)
	local self = setmetatable({}, Session)
	self.level = level or DefaultLevel
	self.settings = settings
	self.world = World.new()
	Components.register(self.world)
	self.physics = Physics.new(self.world, self.level)
	self.controls = Controls.new()
	self.systems = makeSystems(self.physics)

	self.playerId = Spawn.entity(self.world, self.level.player.entity, self.level.player, self.physics)
	Weight.refreshEntity(self.world, self.playerId, self.level)
	self.platformIds = {}
	for _, placement in ipairs(self.level.platforms or {}) do
		self.platformIds[#self.platformIds + 1] = Spawn.entity(
			self.world,
			placement.entity or self.level.platformEntity,
			placement,
			self.physics
		)
	end

	self.zombieIds = {}
	for _, placement in ipairs(self.level.zombies or {}) do
		self.zombieIds[#self.zombieIds + 1] = Spawn.entity(
			self.world,
			placement.entity or self.level.zombieEntity or "entity.zombie.base",
			placement,
			self.physics
		)
	end

	return self
end

function Session:fixedUpdate(dt, gameplayActive)
	self.world.tick = self.world.tick + 1
	local command = self.controls:read(gameplayActive, dt)
	command.tick = self.world.tick

	self.systems:update(self.world, dt, {
		command = command,
		physics = self.physics,
		level = self.level,
		playerId = self.playerId,
		jumpMechanic = self.settings and self.settings.jumpMechanic or config.jumpMechanic,
	})
end

function Session:clearControls()
	self.controls:clear()
end

function Session:setJumpMechanic(mechanic)
	return Jump.setMechanic(self.world, self.settings, mechanic)
end

function Session:toggleJumpMechanic()
	return Jump.toggleMechanic(self.world, self.settings)
end

function Session:clearJumpCharge()
	Jump.clearCharging(self.world)
end

function Session:keypressed(key)
	self.controls:keypressed(key)
end

function Session:keyreleased(key)
	self.controls:keyreleased(key)
end

function Session:joystickpressed(joystick, button)
	self.controls:joystickpressed(joystick, button)
end

function Session:joystickreleased(joystick, button)
	self.controls:joystickreleased(joystick, button)
end

function Session:destroyEntity(id)
	if not self.world:exists(id) then
		return false
	end

	self.physics:destroyBody(id)
	self.world:destroy(id)
	return true
end

return Session

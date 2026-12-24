-- All authored entity definitions in one place. Stable ids are the keys.
-- Runtime instance state is initialized by gameplay.spawn.
local Slopes = require("data.movement.slopes")

return {
	["entity.player.base"] = {
		components = {
			size = { width = 64, height = 128 },
			shape = { type = "oval", segments = 8 },
			weight = { kilograms = 70, unit = "kg" },
			movement = {
				maxSpeed = 800,
				sprintMultiplier = 2,
				acceleration = 2800,
				deceleration = 4200,
				airAcceleration = 1100,
				airDeceleration = 2200,
				-- One shared slope tune; no per-entity copies.
				slopes = Slopes,
				-- Advanced: heavy initial impulse, then a brief hold assist weaker
				-- than gravity so upward speed decays as height is gained.
				jumpLaunchSpeed = 1900,
				jumpHoldAcceleration = 800,
				jumpHoldTime = 0.55,
				-- Keep half the upward speed on release/exhaustion so gravity
				-- decelerates smoothly instead of stopping the rise abruptly.
				jumpReleaseCut = 0.5,
				wallJumpSpeed = 460,
				-- Keep the zero-stamina hop visible; stamina adds height above this baseline.
				jumpMinSpeed = 420,
				jumpMaxSpeed = 1450,
				jumpMinCost = 5,
				jumpMaxCost = 40,
				coyoteTime = 0.1,
				jumpBufferTime = 0.12,
			},
			stamina = {
				max = 100,
				sprintBaseDrain = 5,
				sprintSpeedDrain = 0.05,
				regen = 33,
				stationaryRegen = 39.6,
				delay = 0.1,
			},
			health = { current = 100, max = 100 },
			playerControl = {},
			posture = {
				standHeight = 128,
				duckHeight = 64,
				layHeight = 32,
				duckSpeedMultiplier = 0.4,
				laySpeedMultiplier = 0.1,
				duckStaminaMultiplier = 2,
				layStaminaMultiplier = 3,
				layRegenMultiplier = 0.5,
				layHoldTime = 0.5,
				transitionSpeed = 480,
			},
		},
		physics = { fixedRotation = true, friction = 0 },
	},
	["entity.platform.base"] = {
		components = {
			size = { width = 300, height = 24 },
			shape = { type = "aabb" },
			static = {},
		},
		physics = { friction = 0.5 },
	},
	["entity.zombie.base"] = {
		components = {
			size = { width = 64, height = 128 },
			shape = { type = "oval", segments = 8, color = { 0.85, 0.16, 0.16, 1 } },
			velocity = { x = 0, y = 0 },
			movement = {
				maxSpeed = 140,
				acceleration = 1800,
				deceleration = 2400,
				-- Same slope mechanics as the player, same single tune.
				slopes = Slopes,
			},
			health = { current = 100, max = 100 },
			zombieAI = {
				direction = -1,
				sightRadius = 400,
				chaseMultiplier = 2,
				speedVariance = 0.18,
				edgeProbe = 18,
				groundProbe = 24,
				obstacleProbe = 12,
				jumpSpeed = 850,
				jumpDelay = 0.7,
				turnDelay = 0.25,
				backoffTime = 0.35,
				stuckTime = 0.18,
			},
		},
		physics = { fixedRotation = true, friction = 0 },
	},
}

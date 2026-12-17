-- game/data/entities.lua
-- Templates only. Runtime copies these into ECS components.
return {
	player = {
		position = { x = 240, y = 180 },
		size = { width = 64, height = 128 },
		velocity = { x = 0, y = 0 },
		movement = {
			maxSpeed = 400,
			sprintMultiplier = 2,
			acceleration = 1400,
			deceleration = 1800,
			airAcceleration = 700,
			jumpChargeTime = 0.4,
			jumpMinSpeed = 200,
			jumpMaxSpeed = 1100,
			jumpMinCost = 12,
			jumpMaxCost = 48,
			coyoteTime = 0.1,
			jumpBufferTime = 0.12,
		},
		stamina = {
			current = 100,
			max = 100,
			sprintBaseDrain = 6,
			sprintSpeedDrain = 0.05,
			regen = 28,
			delay = 0.35,
		},
		intent = {
			moveX = 0,
			sprintHeld = false,
			jumpPressed = false,
			jumpHeld = false,
			jumpReleased = false,
		},
		jumpState = {},
		playerControl = {},
	},

	platform = {
		size = { width = 300, height = 24 },
		static = {},
	},
}

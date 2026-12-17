-- game/data/levels/home.lua
-- Room rules and starting positions. No behaviour.
return {
	gravity = 1800,
	maxFallSpeed = 900,

	player = {
		position = { x = 240, y = 180 },
		physics = {
			shape = "rectangle",
			fixedRotation = true,
			friction = 0,
		},
	},

	platforms = {
		{
			position = { x = 120, y = 720 },
			size = { width = 1650, height = 48 },
			physics = { shape = "rectangle", friction = 0.4 },
		},
		-- Ramp from the floor up to the first platform.
		-- A slope object uses its size as the triangle bounding box.
		{
			position = { x = 320, y = 420 },
			size = { width = 500, height = 300 },
			slope = { direction = "right" },
			physics = { shape = "slope", friction = 0.4 },
		},
		{
			position = { x = 820, y = 420 },
			size = { width = 300, height = 32 },
			physics = { shape = "rectangle", friction = 0.4 },
		},
		{
			position = { x = 870, y = 250 },
			size = { width = 460, height = 24 },
			physics = { shape = "rectangle", friction = 0.2 },
		},
		{
			position = { x = 1470, y = 450 },
			size = { width = 120, height = 424 },
			physics = { shape = "rectangle", friction = 0.8 },
		},
	},
}

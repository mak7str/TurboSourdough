-- Traversal course for testing running, jumping, posture changes, and slopes.
-- The player starts at the centre, with a route branching in both directions.
return {
	id = "level.home.traversal",
	platformEntity = "entity.platform.base",
	zombieEntity = "entity.zombie.base",
	-- World physics are level-wide and independent of entity tuning.
	pixelsPerMeter = 64,
	levelGravity = 4200,
	freeFallSpeed = 10000,
	oneWayMargin = 8,

	-- Room bounds used by camera clamp and wrap.
	width = 16000,
	height = 5000,

	-- Player body is centred over the central starting platform.
	player = {
		id = "home.player",
		entity = "entity.player.base",
		position = { x = 7968, y = 1372 },
	},

	-- Test zombies: one close for chasing, two further out for wandering.
	zombies = {
		{
			id = "home.zombie.01",
			position = { x = 8040, y = 1372 },
		},
		{
			id = "home.zombie.02",
			position = { x = 7660, y = 1372 },
		},
		{
			id = "home.zombie.03",
			position = { x = 8520, y = 1502 },
		},
	},

	platforms = {
		-- Central spawn deck.
		{
			id = "home.platform.spawn_deck",
			position = { x = 7600, y = 1500 },
			size = { width = 8000, height = 28 },
		},

		-- Right route: short hops into an uphill ramp, then a low tunnel.
		{
			id = "home.platform.right_01",
			position = { x = 8500, y = 1630 },
			size = { width = 300, height = 24 },
		},
		{
			id = "home.platform.right_02",
			position = { x = 8950, y = 1510 },
			size = { width = 280, height = 24 },
		},
		{
			id = "home.platform.right_03",
			position = { x = 9360, y = 1460 },
			size = { width = 260, height = 100 },
			shape = { type = "oval", segments = 8 },
			physics = { friction = 0.6 },
		},
		{
			id = "home.platform.right_04",
			position = { x = 9750, y = 1390 },
			size = { width = 380, height = 20 },
		},
		{
			id = "home.platform.right_05",
			position = { x = 10180, y = 1290 },
			size = { width = 720, height = 360 },
			shape = { type = "slope", direction = "right" },
		},
		{
			id = "home.platform.right_06",
			position = { x = 10950, y = 1290 },
			size = { width = 450, height = 24 },
		},
		-- The 82 px clearance requires ducking or laying to pass through.
		{
			id = "home.platform.right_07",
			position = { x = 11500, y = 1450 },
			size = { width = 800, height = 24 },
		},
		{
			id = "home.platform.right_08",
			position = { x = 11500, y = 1356 },
			size = { width = 800, height = 12 },
		},
		{
			id = "home.platform.right_09",
			position = { x = 12400, y = 1540 },
			size = { width = 380, height = 24 },
		},
		{
			id = "home.platform.right_10",
			position = { x = 12900, y = 1400 },
			size = { width = 900, height = 450 },
			shape = { type = "slope", direction = "left" },
		},
		{
			id = "home.platform.right_11",
			position = { x = 13900, y = 1850 },
			size = { width = 650, height = 28 },
		},

		-- Left route: mixed solid shapes, narrow ledges, and a downhill ramp.
		{
			id = "home.platform.left_01",
			position = { x = 7200, y = 1630 },
			size = { width = 300, height = 24 },
		},
		{
			id = "home.platform.left_02",
			position = { x = 6770, y = 1510 },
			size = { width = 280, height = 24 },
		},
		{
			id = "home.platform.left_03",
			position = { x = 6380, y = 1460 },
			size = { width = 260, height = 100 },
			shape = { type = "circle", segments = 8 },
			physics = { friction = 0.6 },
		},
		{
			id = "home.platform.left_04",
			position = { x = 5980, y = 1390 },
			size = { width = 340, height = 20 },
		},
		{
			id = "home.platform.left_05",
			position = { x = 5160, y = 1290 },
			size = { width = 720, height = 360 },
			shape = { type = "slope", direction = "left" },
		},
		{
			id = "home.platform.left_06",
			position = { x = 4640, y = 1290 },
			size = { width = 460, height = 24 },
		},
		{
			id = "home.platform.left_07",
			position = { x = 4200, y = 1430 },
			size = { width = 260, height = 120 },
			shape = {
				type = "polygon",
				vertices = { -100, 50, -65, -55, 65, -55, 100, 50 },
			},
			physics = { friction = 0.6 },
		},
		{
			id = "home.platform.left_08",
			position = { x = 3780, y = 1560 },
			size = { width = 320, height = 24 },
		},
		{
			id = "home.platform.left_09",
			position = { x = 3300, y = 1450 },
			size = { width = 300, height = 24 },
		},
		{
			id = "home.platform.left_10",
			position = { x = 2820, y = 1560 },
			size = { width = 320, height = 24 },
		},
		{
			id = "home.platform.left_11",
			position = { x = 2320, y = 1680 },
			size = { width = 340, height = 24 },
		},
		{
			id = "home.platform.left_12",
			position = { x = 1770, y = 1580 },
			size = { width = 400, height = 24 },
		},
		{
			id = "home.platform.left_13",
			position = { x = 1260, y = 1710 },
			size = { width = 360, height = 24 },
		},
		{
			id = "home.platform.left_14",
			position = { x = 700, y = 1600 },
			size = { width = 400, height = 24 },
		},
		{
			id = "home.platform.left_15",
			position = { x = 180, y = 1770 },
			size = { width = 380, height = 28 },
		},

		-- Lower route for drop-through and falling control experiments.
		{
			id = "home.platform.lower_01",
			position = { x = 6100, y = 2500 },
			size = { width = 520, height = 20 },
		},
		{
			id = "home.platform.lower_02",
			position = { x = 6790, y = 2660 },
			size = { width = 420, height = 20 },
		},
		{
			id = "home.platform.lower_03",
			position = { x = 7360, y = 2500 },
			size = { width = 520, height = 20 },
		},
		{
			id = "home.platform.lower_04",
			position = { x = 8050, y = 2660 },
			size = { width = 420, height = 20 },
		},
		{
			id = "home.platform.lower_05",
			position = { x = 8610, y = 2500 },
			size = { width = 520, height = 20 },
		},
		-- 1. AABB: plain unrotated box.
		{
			id = "home.platform.test_01",
			position = { x = 10, y = 1260 },
			size = { width = 360, height = 12 },
		},
		{
			id = "home.platform.test_02",
			position = { x = 50, y = 1550 },
			size = { width = 660, height = 22 },
		},

		-- ss2. Slope: bottom-right touches the AABB top, rises to the right.
		{
			id = "home.platform.test_03",
			position = { x = 1440, y = 2020 },
			size = { width = 2200, height = 1433 },
			shape = { type = "slope", direction = "right" },
			physics = { friction = 0.4 },
		},
		{
			id = "home.platform.test_04",
			position = { x = 4040, y = 2020 },
			size = { width = 2600, height = 1433 },
			shape = { type = "slope", direction = "left" },
			physics = { friction = 0.6 },
		},

		-- 3. Circle: flat-topped octagon for stable landings.
		{
			id = "home.platform.test_05",
			position = { x = 800, y = 480 },
			size = { width = 400, height = 450 },
			shape = { type = "circle", segments = 4 },
		},

		-- 4. Polygon: trapezoid.
		{
			id = "home.platform.test_06",
			position = { x = 480, y = 820 },
			size = { width = 480, height = 160 },
			shape = {
				type = "polygon",
				vertices = { -140, 40, 140, 440, 40, -80, -97, -80 },
			},
			physics = { friction = 0.6 },
		},

		-- 5. Edge: one-sided line, solid from above.
		{
			id = "home.platform.test_07",
			position = { x = 420, y = 40 },
			size = { width = 200, height = 86 },
			shape = { type = "edge", vertices = { -150, 0, 150, 0 } },
			physics = { friction = 0.6 },
		},

		-- 6. Oval: flat-topped oval collider, elliptical drawing.
		{
			id = "home.platform.test_08",
			position = { x = 1800, y = 420 },
			size = { width = 940, height = 320 },
			shape = { type = "oval", segments = 13 },
			physics = { friction = 0.6 },
		},
		-- 7..
		{
			id = "home.platform.test_09",
			position = { x = 3720, y = 3400 },
			size = { width = 3940, height = 74 },
			shape = { type = "rectangle", segments = 1 },
			physics = { friction = 0.2 },
		},
		{
			id = "home.platform.test_10",
			position = { x = 7220, y = 3225 },
			size = { width = 300, height = 74 },
			shape = { type = "rectangle", segments = 1 },
			physics = { friction = 0.2 },
		},
		{
			id = "home.platform.test_11",
			position = { x = 7520, y = 3280 },
			size = { width = 300, height = 70 },
			shape = { type = "rectangle", segments = 1 },
			physics = { friction = 0.2 },
		},
	},
}

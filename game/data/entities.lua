-- All authored entity definitions in one place. Stable ids are the keys.
-- Runtime instance state is initialized by gameplay.spawn.
local Slopes = require("data.movement.slopes")

-- Shared posture tuning for the player and zombies.
local PostureTuning = {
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
}

return {
	["entity.player.base"] = {
		components = {
			size = { width = 64, height = 128 },
			shape = { type = "oval", segments = 8 },
			weight = { kilograms = 70, unit = "kg" },
			movement = {
				maxSpeed = 800,
				sprintMultiplier = 2.2,
				acceleration = 2800,
				deceleration = 4200,
				airAcceleration = 1100,
				airDeceleration = 2200,
				-- One shared slope tune; no per-entity copies.
				slopes = Slopes,
				-- Advanced hold assist; simple derives its peak from these values.
				jumpLaunchSpeed = 1900,
				jumpHoldAcceleration = 700,
				jumpHoldTime = 0.55,
				-- Residual upward speed kept on release or exhaustion.
				jumpReleaseCut = 0.5,
				wallJumpSpeed = 460,
				-- Jumps need jumpMinCost stamina; jumpMinSpeed is the baseline hop.
				jumpMinSpeed = 420,
				jumpMinCost = 5,
				jumpMaxCost = 50,
				coyoteTime = 0.1,
				jumpBufferTime = 0.12,
			},
			stamina = {
				max = 100,
				sprintBaseDrain = 3,
				sprintSpeedDrain = 0.03,
				regen = 33,
				stationaryRegen = 39.6,
				delay = 0.1,
			},
			health = { current = 100, max = 100 },
			playerControl = {},
			posture = PostureTuning,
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
				-- Must exceed gravity along steep (~33 deg) slopes so zombies
				-- can climb them instead of slipping in place.
				acceleration = 3400,
				deceleration = 3400,
				airAcceleration = 1200,
				airDeceleration = 1800,
				-- Same slope mechanics as the player, same single tune.
				slopes = Slopes,
			},
			health = { current = 100, max = 100 },
			posture = PostureTuning,
			intent = {
				moveX = 0,
				sprintHeld = false,
				jumpPressed = false,
				jumpHeld = false,
				jumpReleased = false,
				postureRequest = nil,
			},
			zombieAI = {
				-- Direction and vision (Section II). sightRadius is used only
				-- to maintain (or lose) an existing chase; visionRange bounds
				-- the directional vision cone used for initial detection.
				direction = -1,
				sightRadius = 2000,
				visionRange = 1000,
				visionHalfAngle = 60,
				visionOcclusion = true,
				visionBlockOneWay = false,
				visionSamples = 16,
				-- Pursuit speeds (Section VI).
				chaseMultiplier = 2.4,
				wanderSpeedFactor = 0.45,
				speedVariance = 0.18,
				wanderTurnTime = 2.0,
				-- Locomotion and jump execution (Section III).
				jumpSpeed = 1666,
				jumpPrepTime = 0.017,
				landingTime = 0.10,
				groundGrace = 0.06,
				-- Navigation probes and reach limits (Sections IV, VII).
				edgeProbe = 16,
				groundProbe = 30,
				obstacleProbe = 14,
				jumpReachFactor = 0.80,
				jumpHeightFactor = 0.85,
				-- Maximum vertical jump distance allowed while chasing (px).
				chaseJumpMaxDistance = 600,
				maxSafeFall = 720,
				wallFailTime = 1.2,
				wallRetryTime = 0.45,
				wallProgress = 14,
				postureProgressTime = 0.30,
				postureMinProgress = 6,
				-- Player-confirmed one-way drops (Section VII).
				dropMinDy = 60,
				dropRangeX = 110,
				dropRangeY = 340,
				dropSettleSpeed = 80,
				dropConfirmTime = 0.10,
				dropDelayMin = 0.04,
				dropDelayMax = 0.18,
				dropHoldTime = 0.30,
				-- Stuck detection (Section VIII).
				stuckTime = 0.35,
				stuckMinProgress = 8,
				stuckRecoverTime = 0.40,
				backoffTime = 0.35,
				routeRefreshTime = 0.20,
				-- Give up an unreachable chase (too high, or repeated failed
				-- attempts / no progress) and investigate the last reachable
				-- sighting for a short time.
				investigateTime = 3.5,
				investigateTurnTime = 1.5,
				maxFailedJumps = 5,
				chaseStallTime = 7.0,
				progressResetDistance = 48,
				chaseTurnThreshold = 180,
				chaseJumpRangeX = 180,
				-- Reaction to nearby player jumps.
				reactRangeX = 150,
				reactRangeY = 170,
				reactChance = 0.45,
				reactDelayMin = 0.06,
				reactDelayMax = 0.28,
				reactCooldown = 0.90,
				reactMinJumpSpeed = 200,
			},
		},
		physics = { fixedRotation = true, friction = 0 },
	},
}

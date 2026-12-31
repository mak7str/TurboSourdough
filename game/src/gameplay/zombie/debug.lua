-- Zombie debug visualization (TASK VI.1, Sections II and IX).
-- Presentation only: reads ECS, physics and AI state; never modifies them.
-- Vision cone uses the exact polygon produced by Vision.polygon.
local Vision = require("src.gameplay.zombie.vision")

local Debug = {}
local sightCache = {}

local function drawWorldShape(data)
	local shape = data.fixture:getShape()
	local points = { shape:getPoints() }
	if #points < 4 then return end
	local worldPoints = {}
	for i = 1, #points, 2 do
		local wx, wy = data.object:getWorldPoint(points[i], points[i + 1])
		worldPoints[#worldPoints + 1] = wx
		worldPoints[#worldPoints + 1] = wy
	end
	if #worldPoints == 4 then
		love.graphics.line(worldPoints)
	else
		love.graphics.polygon("line", worldPoints)
	end
end

local function drawVision(physics, world, id, ai, now)
	local cached = sightCache[id]
	if not cached or now >= cached.refreshAt then
		cached = {
			polygon = Vision.polygon(physics, world, id, ai),
			refreshAt = now + 0.1,
		}
		sightCache[id] = cached
	end
	love.graphics.setColor(1, 1, 1, 0.5)
	love.graphics.polygon("fill", cached.polygon)
end

local function planTarget(plan)
	if not plan then return "none" end
	if plan.navTargetX then
		return string.format("%.0f,%.0f", plan.navTargetX, plan.navTargetY or 0)
	end
	return "none"
end

local function drawTrajectory(actor, ai, gravity)
	local plan = actor.plan
	if not plan or not plan.jump or not plan.navTargetX or not plan.navTargetY then
		return
	end
	local move = actor.movement or {}
	local speed = (move.maxSpeed or 140)
		* (ai.chaseMultiplier or 2.4) * (ai.speedFactor or 1)
	local vx = plan.moveDir * speed
	local vy = -(ai.jumpSpeed or 1600)
	local x, y = actor.x, actor.y - 32
	local px, py = x, y
	local boost = gravity * 0.9
	love.graphics.setColor(0.95, 0.75, 0.2, 0.8)
	for i = 1, 24 do
		local t = i / 30
		local nx = x + vx * t
		local ny = y + vy * t + 0.5 * boost * t * t
		if i > 1 then
			love.graphics.line(px, py, nx, ny)
		end
		px, py = nx, ny
	end
end

local function drawDiagnostics(actor)
	local ai = actor.ai
	local motion = ai.motion or {}
	local nav = ai.nav or {}
	local decision = ai.decision or {}
	local velocity = actor.velocity or { x = 0, y = 0 }
	local posture = actor.posture and actor.posture.current or "stand"
	local target = decision.targetX and string.format("%.0f,%.0f", decision.targetX, decision.targetY) or "none"
	local navTarget = planTarget(actor.plan)

	local lines = {
		string.format("AI: %s | motion: %s", decision.alert and "ALERT" or "IDLE", motion.state or "-"),
		string.format("v: %.0f, %.0f | grounded: %s", velocity.x, velocity.y, tostring(motion.grounded)),
		string.format("target: %s | dir: %d | posture: %s", target, actor.plan and actor.plan.moveDir or 0, posture),
		string.format("jump: %s (%s) | armed: %s", tostring(motion.jumpArmed), nav.jumpReason or "-", tostring(motion.jumpArmed)),
		string.format("nav: %s -> %s | action: %s", tostring(navTarget), tostring(nav.action), tostring(nav.action)),
		string.format("alert: %s | vision: %s | stuck: %s",
			tostring(decision.alert), tostring(decision.visionDetected), tostring(nav.stuck)),
	}
	love.graphics.setColor(1, 1, 1, 0.85)
	local y = actor.y - (actor.posture and actor.posture.standHeight or 128) - 16
	for _, line in ipairs(lines) do
		love.graphics.print(line, actor.x - 40, y)
		y = y - 14
	end
end

function Debug.draw(world, physics, config, ctx)
	if not config or (not config.visible_sight and not config.debugVision and not config.debug) then
		return
	end
	love.graphics.push()
	local now = love.timer.getTime()

	for id in world:query({ "zombieAI", "body", "position", "size" }) do
		local ai = world:get(id, "zombieAI")
		if not ai.alert then
			drawVision(physics, world, id, ai, now)
		else
			sightCache[id] = nil
		end
	end

	if config.debug then
		-- Collision boundaries.
		love.graphics.setColor(0.2, 0.9, 0.95, 0.55)
		for id in world:query({ "body", "static" }) do
			drawWorldShape(world:get(id, "body"))
		end
		love.graphics.setColor(0.95, 0.55, 0.2, 0.8)
		for id in world:query({ "body", "zombieAI" }) do
			drawWorldShape(world:get(id, "body"))
		end
		for id in world:query({ "body", "playerControl" }) do
			drawWorldShape(world:get(id, "body"))
		end

		-- Navigation graph connections.
		local graph = ctx and ctx.zombieNav and ctx.zombieNav.graph
		if graph then
			for _, from in ipairs(graph.nodes) do
				for _, edge in ipairs(graph.connections[from.id] or {}) do
					local to = graph.byId[edge.to]
					if to then
						if edge.kind == "jump" then
							love.graphics.setColor(1, 0.85, 0.2, 0.55)
						elseif edge.kind == "drop" then
							love.graphics.setColor(0.3, 0.65, 1, 0.55)
						else
							love.graphics.setColor(0.4, 1, 0.5, 0.55)
						end
						love.graphics.line(from.x1, from.y1, edge.targetX, edge.targetY)
					end
				end
			end
		end

		-- Per-zombie ground, target, trajectory and diagnostics.
		for id in world:query({ "zombieAI", "body", "position", "size" }) do
			local ai = world:get(id, "zombieAI")
			local body = world:get(id, "body")
			local motion = ai.motion or {}
			local decision = ai.decision or {}
			local x, y = body.object:getX(), body.object:getY()
			local feetY = y + body.height / 2

			love.graphics.setColor(0.2, 1, 0.4, 0.9)
			if motion.grounded then
				love.graphics.line(x - 14, feetY + 2, x + 14, feetY + 2)
			end
			if decision.targetX then
				love.graphics.setColor(1, 0.3, 0.3, 0.9)
				love.graphics.line(decision.targetX - 8, decision.targetY, decision.targetX + 8, decision.targetY)
				love.graphics.line(decision.targetX, decision.targetY - 8, decision.targetX, decision.targetY + 8)
			end

			local actor = {
				id = id, ai = ai, body = body,
				position = world:get(id, "position"),
				size = world:get(id, "size"),
				velocity = world:get(id, "velocity"),
				movement = world:get(id, "movement"),
				posture = world:get(id, "posture"),
				plan = ai.plan,
				x = x, y = y,
			}
			local gravity = physics:getGravityY(id) or 4200
			drawTrajectory(actor, ai, gravity)
			drawDiagnostics(actor)
		end
	end

	love.graphics.setColor(1, 1, 1, 1)
	love.graphics.pop()
end

return Debug

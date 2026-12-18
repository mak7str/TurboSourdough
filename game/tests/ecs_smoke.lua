local World = require("src.ecs.world")
local SystemRunner = require("src.ecs.system_runner")

local world = World.new()
world:registerComponent("position")
world:registerComponent("velocity")
world:registerComponent("player")

local player = world:create()
local platform = world:create()
assert(player ~= platform)

world:add(player, "position", { x = 12, y = 34 })
world:add(player, "velocity", { x = 2, y = -3 })
world:add(player, "player", {})
world:add(platform, "position", { x = 80, y = 90 })

assert(world:get(player, "position").x == 12)
assert(world:get(player, "velocity").y == -3)
assert(world:has(player, "player"))
assert(not world:has(platform, "velocity"))

local matched = {}
for id in world:query({ "position", "velocity" }) do
	matched[#matched + 1] = id
end
assert(#matched == 1 and matched[1] == player)

matched = {}
for id in world:query({ "position" }, { "player" }) do
	matched[#matched + 1] = id
end
assert(#matched == 1 and matched[1] == platform)

world:remove(player, "velocity")
assert(not world:has(player, "velocity"))
world:destroy(platform)
assert(not world:exists(platform))
assert(not world:has(platform, "position"))

local order = {}
local runner = SystemRunner.new()
runner:register("first", function(currentWorld, dt, context)
	assert(currentWorld == world and dt == 0.25 and context.marker == "smoke")
	order[#order + 1] = "first"
end)
runner:register("second", function()
	order[#order + 1] = "second"
end)
runner:update(world, 0.25, { marker = "smoke" })
assert(order[1] == "first" and order[2] == "second")

print("ECS smoke check passed")

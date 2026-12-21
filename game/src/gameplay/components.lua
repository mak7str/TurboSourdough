-- game/src/gameplay/components.lua
-- Component TYPES used by the prototype. No behaviour, no LÖVE.
local Components = {
	"content",
	"position",
	"size",
	"velocity",
	"body",
	"weight",
	"movement",
	"effectiveMovement",
	"effectivePhysics",
	"stamina",
	"health",
	"zombieAI",
	"intent",
	"jumpState",
	"playerControl",
	"posture",
	"static",
	"shape",
}

function Components.register(world)
	for _, name in ipairs(Components) do
		world:registerComponent(name)
	end
end

return Components

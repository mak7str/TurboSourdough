-- game/src/gameplay/components.lua
-- Component TYPES used by the prototype. No behaviour, no LÖVE.
local Components = {
	"position",
	"size",
	"velocity",
	"body",
	"movement",
	"stamina",
	"intent",
	"jumpState",
	"playerControl",
	"static",
	"slope",
}

function Components.register(world)
	for _, name in ipairs(Components) do
		world:registerComponent(name)
	end
end

return Components

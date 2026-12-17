local Components = {
	"position",
	"size",
	"weight",
	"velocity",
	"collider",
	"movement",
	"playerControl",
	"static",
}

function Components.register(world)
	for _, name in ipairs(Components) do
		world:registerComponent(name)
	end
end

return Components

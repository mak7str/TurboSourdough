-- Game modes describe RULES. Maps describe PLACES.
-- They are intentionally independent: one physical map may later support
-- several game modes, so do not add a map once per mode.
--
-- Adding a mode or map is data-only:
--   { id = "factory", labelKey = "factory", descriptionKey = "factoryDesc",
--     preview = "assets/images/maps/factory.png", available = true }
--
-- `available = false` keeps the entry visible but unselectable. Use
-- `locked = true` for content that exists but still has to be unlocked.
return {
	defaultMode = "random",
	defaultMap = "random",

	modes = {
		{ id = "random", labelKey = "random", available = true },
		{ id = "survival", labelKey = "survival", available = true },
		{ id = "campaign", labelKey = "campaign", available = false, locked = true },
	},

	-- No real map definitions exist yet. RANDOM is kept because settings
	-- already support it and it is the safe default for future content.
	maps = {
		{ id = "random", labelKey = "random", available = true },
	},
}

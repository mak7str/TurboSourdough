local languages = require("data.languages")
local config = require("general")

local Localization = {}

local currentLanguage = config.language.default

function Localization.setLanguage(language)
	-- Only accept a real language table. This is what stops a bad value in
	-- settings.txt from poisoning every later Localization.get() call.
	if type(languages[language]) == "table" then
		currentLanguage = language
	end
end

function Localization.getLanguage()
	return currentLanguage
end

function Localization.toggleLanguage()
	-- Walk config.language.available in a circle: en -> ua -> pl -> test -> en.
	-- The old version had an empty "pl" branch, so it got stuck there.
	local available = config.language.available

	for i, language in ipairs(available) do
		if language == currentLanguage then
			currentLanguage = available[i % #available + 1]
			return
		end
	end

	currentLanguage = available[1]
end

function Localization.get(section, key)
	-- Fallback chain:
	--   current language -> default language -> the key itself.
	-- Returning the key means a missing translation is visible but not fatal.
	local translation = languages[currentLanguage] or languages[config.language.default]
	local group = translation and translation[section]

	if not group and currentLanguage ~= config.language.default then
		local fallback = languages[config.language.default]
		group = fallback and fallback[section]
	end

	if not group then
		return key
	end

	return group[key] or key
end

return Localization

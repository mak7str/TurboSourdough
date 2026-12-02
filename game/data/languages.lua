-- One file, one shape for every language:
--   language -> section -> key = translated string
-- Every language MUST have the same keys, otherwise Localization.get() falls
-- back to the key name (e.g. "credits" printed on screen) instead of text.
local ok, v = pcall(require, "version")
local version = ok and v or "dev"

-- Rows are kept in local tables because table.concat needs a real table.
-- The old line `text = table.concat(CREDITS_ROWS, "\n")` used an undefined
-- variable here and crashed the whole file at load time.
local CREDITS_EN = {
	"Project created with OpenCode, ChatGPT, Gemini",
	"and me, a human named Max Rietendak.",
}
local CREDITS_UA = {
	"Проект створено за допомогою OpenCode, ChatGPT, Gemini",
	"та мною, людиною на ім'я Макс Стрихарчук.",
}
local CREDITS_PL = {
	"Projekt stworzony z pomocą OpenCode, ChatGPT, Gemini",
	"oraz ja, człowiek o imieniu Max Strzehowski.",
}
--[[ Test language: visible [test] markers make missing translations obvious.
local CREDITS_TEST = {
	"[test] Project created with OpenCode, ChatGPT, Gemini",
	"[test] and me, a human named Max Rietendak.",
}
]]
return {
	en = {
		menu = {
			title = "TURBO SOURDOUGH",
			subtitle = "Powerful natural sourdough starter designed for maximum fermentation strength",

			play = "PLAY",
			multiplay = "PLAY WITH FRIENDS",
			options = "OPTIONS",
			credits = "CREDITS",
			exit = "EXIT",

			version = "VERSION " .. version,
			comingSoon = "Coming soon",
		},

		playsingle = {
			title = "WHAT ARE WE PLAYING?",
			subtitle = "Choose a game mode",

			sectionModes = "GAME MODES",
			sectionHome = "HOME & SHOP",

			campaign = "CAMPAIGN",
			survival = "SURVIVAL",
			shop = "SHOP",
			home = "HOME",
		},

		options = {
			title = "OPTIONS",

			preferences = "PREFERENCES",
			graphics = "GRAPHICS",
			audio = "AUDIO",

			language = "LANGUAGE",
			lang = "ENGLISH",
			fpsCounter = "FPS COUNTER",
			fpsLimit = "FRAME LIMIT",
			menuScale = "MENU SCALE",

			resolution = "RESOLUTION",
			fullscreen = "FULLSCREEN",
			vsync = "VSYNC",

			masterVolume = "MASTER VOLUME",
			sfxVolume = "SOUND EFFECTS",
			musicVolume = "MUSIC",

			back = "BACK TO MENU",
			apply = "APPLY",
			reset = "RESET TO DEFAULTS",
		},

		common = {
			on = "YES",
			off = "NO",
			cancel = "CANCEL",
			adaptive = "ADAPTIVE",
			auto = "AUTO",
		},

		-- Used by Localization.get("credits", "title" / "text").
		credits = {
			title = "CREDITS",
			text = table.concat(CREDITS_EN, "\n"),
		},
	},

	ua = {
		menu = {
			title = "TURBO SOURDOUGH",
			subtitle = "Потужна натуральна закваска максимальної сили",

			play = "ГРАТИ",
			-- Your wording, kept as typed.
			multiplay = "ГРАТИ З ДРУЗЯМИ",
			options = "НАЛАШТУВАННЯ",
			credits = "АВТОРИ",
			exit = "ВИХІД",

			version = "ВЕРСІЯ " .. version,
			comingSoon = "Незабаром",
		},

		playsingle = {
			-- Kept your casual Ukrainian wording on purpose.
			title = "В ШО ГРАЄМО?",
			subtitle = "Обирай режим гри",

			sectionModes = "РЕЖИМИ ГРИ",
			sectionHome = "ХАТА ТА МАГАЗИН",

			campaign = "КАМПАНІЯ",
			survival = "ВИЖИВАННЯ",
			shop = "МАГАЗИН",
			home = "ХАТА",
		},

		options = {
			title = "НАЛАШТУВАННЯ",

			preferences = "ЗАГАЛЬНІ",
			graphics = "ГРАФІКА",
			audio = "ГУЧНІСТЬ",

			language = "МОВА",
			lang = "УКРАЇНСЬКА",
			fpsCounter = "ЛІЧИЛЬНИК КАДРІВ НА СЕКУНДУ",
			fpsLimit = "ОБМЕЖЕННЯ КАДРІВ",
			menuScale = "МАШТАБ ІНТЕРФЕЙСУ",

			resolution = "РОЗДІЛЬНА ЗДАТНІСТЬ",
			fullscreen = "ПОВНОЕКРАННИЙ РЕЖИМ",
			vsync = "ВЕРТИКАЛЬНА СИНХРОНІЗАЦІЯ",

			masterVolume = "ЗАГАЛЬНА ГУЧНІСТЬ",
			sfxVolume = "ЗВУКОВІ ЕФЕКТИ",
			musicVolume = "МУЗИКА",

			back = "ПОВЕРНУТИСЬ В МЕНЮ",
			apply = "ЗАСТОСУВАТИ",
			reset = "СКИНУТИ ДО ЗАВОДСЬКИХ",
		},

		common = {
			on = "ТАК",
			off = "НІ",
			cancel = "СКАСУВАТИ",
			adaptive = "АДАПТИВНА",
			auto = "АВТОМАТИЧНИЙ",
		},

		credits = {
			title = "АВТОРИ",
			text = table.concat(CREDITS_UA, "\n"),
		},
	},

	-- This used to be the string "spierdalaj". A string cannot be indexed with
	-- ["menu"], so selecting Polish crashed every Localization.get() call.
	pl = {
		menu = {
			title = "TURBO SOURDOUGH",
			subtitle = "Potężny naturalny zakwas o maksymalnej sile fermentacji",

			play = "GRAJ",
			multiplay = "GRAJ Z PRZYJACIÓŁMI",
			options = "OPCJE",
			credits = "TWÓRCY",
			exit = "WYJŚCIE",

			version = "WERSJA " .. version,
			comingSoon = "Wkrótce",
		},

		playsingle = {
			title = "W CO GRAMY?",
			subtitle = "Wybierz tryb gry",

			sectionModes = "TRYBY GRY",
			sectionHome = "DOM I SKLEP",

			campaign = "KAMPANIA",
			survival = "PRZETRWANIE",
			shop = "SKLEP",
			home = "DOM",
		},

		options = {
			title = "OPCJE",

			preferences = "PREFERENCJE",
			graphics = "GRAFIKA",
			audio = "DŹWIĘK",

			language = "JĘZYK",
			lang = "POLSKI",
			fpsCounter = "LICZNIK FPS",
			fpsLimit = "LIMIT KLATEK",
			menuScale = "SKALA MENU",

			resolution = "ROZDZIELCZOŚĆ",
			fullscreen = "PEŁNY EKRAN",
			vsync = "SYNCHRONIZACJA PIONOWA",

			masterVolume = "GŁÓWNY DŹWIĘK",
			sfxVolume = "EFEKTY DŹWIĘKOWE",
			musicVolume = "MUZYKA",

			back = "POWRÓT DO MENU",
			apply = "ZASTOSUJ",
			reset = "PRZYWRÓĆ USTAWIENIA",
		},

		common = {
			on = "TAK",
			off = "NIE",
			cancel = "ANULUJ",
			adaptive = "ADAPTACYJNA",
			auto = "AUTO",
		},

		credits = {
			title = "TWÓRCY",
			text = table.concat(CREDITS_PL, "\n"),
		},
	},

	-- Test pseudo-language. Its flag is assets/images/flags/test-flag.png.
	-- `lang` is the name shown in the Options selector after switching.
	test = {
		menu = {},

		playsingle = {}, -- same raw-key experiment as menu/options

		options = {},

		common = {},

		credits = {
			title = "TURBO SOURDOUGH",
			--text = table.concat(CREDITS_TEST, "\n"),
		},
		-- menu/options/common stay empty on purpose: new keys show as raw
		-- names in this pseudo-language instead of falling back to English.
	},
}

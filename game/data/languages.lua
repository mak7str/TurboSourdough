local ok, v = pcall(require, "version")
local version = ok and v or "dev"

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

		lobby = {
			profile = "PROFILE",
			equipment = "EQUIPMENT",
			shop = "SHOP",
			multiplayer = "MULTIPLAY",
			play = "GO",
			playSetup = "PLAY SETUP",
			options = "OPTIONS",
			credits = "CREDITS",
			exit = "EXIT",
			exitConfirmation = "EXIT TURBO SOURDOUGH?",
			gameplayUnavailable = "GAMEPLAY IS NOT AVAILABLE YET",

			on = "MODE:",
			to = "| MAP:",
		},

		play = {
			title = "MODE & MAP",
			gameMode = "GAME MODE",
			mapSelection = "MAP SELECTION",
			backToLobby = "BACK TO LOBBY",
			startGame = "START GAME",
			random = "RANDOM",
			survival = "SURVIVAL",
			campaign = "CAMPAIGN",
			noMaps = "NO MAPS DEFINED YET",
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
			controls = "CONTROLS",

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

			back = "BACK TO LOBBY",
			apply = "APPLY",
			reset = "RESET TO DEFAULTS",
			movement = "MOVEMENT",
			moveLeft = "MOVE LEFT",
			moveRight = "MOVE RIGHT",
			jumpUp = "JUMP",
			jumpOff = "DROP THROUGH PLATFORM",
			posture = "CHANGE POSTURE",
			sprint = "SPRINT (DOUBLE TAP L/R OR ASSIGNED KEY)",
			jumpMechanic = "JUMP MECHANIC",
			jumpSwitcher = "JUMP SWITCHER",
			simple = "SIMPLE",
			advanced = "ADVANCED",
			noKey = "NO KEY",
			pressInput = "PRESS A KEY OR JOYSTICK INPUT",
		},

		common = {
			on = "YES",
			off = "NO",
			cancel = "CANCEL",
			confirm = "CONFIRM",
			comingSoon = "COMING SOON",
			locked = "LOCKED",
			unavailable = "UNAVAILABLE",
			adaptive = "ADAPTIVE",
			auto = "AUTO",
		},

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

			multiplay = "ГРАТИ З ДРУЗЯМИ",
			options = "НАЛАШТУВАННЯ",
			credits = "АВТОРИ",
			exit = "ВИХІД",

			version = "ВЕРСІЯ " .. version,
			comingSoon = "Незабаром",
		},

		lobby = {
			profile = "ПРОФІЛЬ",
			equipment = "СПОРЯДЖЕННЯ",
			shop = "МАГАЗИН",
			multiplayer = "МУЛЬТИПЛЕЄР",
			play = "ПОГНАЛИ",
			playSetup = "ПАРАМЕТРИ ГРИ ",
			options = "НАЛАШТУВАННЯ",
			credits = "АВТОРИ",
			exit = "ВИХІД",
			exitConfirmation = "ВИЙТИ З TURBO SOURDOUGH?",
			gameplayUnavailable = "ГЕЙМПЛЕЙ ЩЕ НЕДОСТУПНИЙ",

			on = "РЕЖИМ:",
			to = "| КАРТА:",
		},

		play = {
			title = "НАЛАШТУВАННЯ ГРИ",
			gameMode = "РЕЖИМ ГРИ",
			mapSelection = "ВИБІР КАРТИ",
			backToLobby = "НАЗАД ДО ЛОБІ",
			startGame = "ПОЧАТИ ГРУ",
			random = "ВИПАДКОВО",
			survival = "ВИЖИВАННЯ",
			campaign = "КАМПАНІЯ",
			noMaps = "КАРТИ ЩЕ НЕ ДОДАНІ",
		},

		playsingle = {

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
			controls = "КЕРУВАННЯ",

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

			back = "НАЗАД ДО ЛОБІ",
			apply = "ЗАСТОСУВАТИ",
			reset = "СКИНУТИ ДО ЗАВОДСЬКИХ",
			movement = "РУХ",
			moveLeft = "РУХ ЛІВОРУЧ",
			moveRight = "РУХ ПРАВОРУЧ",
			jumpUp = "СТРИБОК",
			jumpOff = "ЗІЙТИ З ПЛАТФОРМИ",
			posture = "ЗМІНИТИ ПОЗУ",
			sprint = "СПРИНТ (ДВІЧІ ЛІВОРУЧ / ПРАВОРУЧ АБО КЛАВІША)",
			jumpMechanic = "МЕХАНІКА СТРИБКА",
			jumpSwitcher = "ЗМІНА МЕХАНІКИ СТРИБКА",
			simple = "ПРОСТА",
			advanced = "ПРОСУНУТА",
			noKey = "НЕ ПРИЗНАЧЕНО",
			pressInput = "НАТИСНІТЬ КЛАВІШУ АБО КНОПКУ ДЖОЙСТИКА",
		},

		common = {
			on = "ТАК",
			off = "НІ",
			cancel = "НІ",
			confirm = "ТАК",
			comingSoon = "НЕЗАБАРОМ",
			locked = "ЗАБЛОКОВАНО",
			unavailable = "НЕДОСТУПНО",
			adaptive = "АДАПТИВНА",
			auto = "АВТОМАТИЧНИЙ",
		},

		credits = {
			title = "АВТОРИ",
			text = table.concat(CREDITS_UA, "\n"),
		},
	},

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

		lobby = {
			profile = "PROFIL",
			equipment = "EKWIPUNEK",
			shop = "SKLEP",
			multiplayer = "MULTIPLAYER",
			play = "GO",
			playSetup = "USTAWIENIA GRY",
			options = "OPCJE",
			credits = "TWÓRCY",
			exit = "WYJŚCIE",
			exitConfirmation = "WYJŚĆ Z TURBO SOURDOUGH?",
			gameplayUnavailable = "ROZGRYWKA NIE JEST JESZCZE DOSTĘPNA",

			on = "TRYB:",
			to = "| MAPA:",
		},

		play = {
			title = "USTAWIENIA GRY",
			gameMode = "TRYB GRY",
			mapSelection = "WYBÓR MAPY",
			backToLobby = "POWRÓT DO LOBBY",
			startGame = "ROZPOCZNIJ GRĘ",
			random = "LOSOWO",
			survival = "PRZETRWANIE",
			campaign = "KAMPANIA",
			noMaps = "BRAK ZDEFINIOWANYCH MAP",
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
			controls = "STEROWANIE",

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

			back = "POWRÓT DO LOBBY",
			apply = "ZASTOSUJ",
			reset = "PRZYWRÓĆ USTAWIENIA",
			movement = "RUCH",
			moveLeft = "RUCH W LEWO",
			moveRight = "RUCH W PRAWO",
			jumpUp = "SKOK",
			jumpOff = "ZEJDŹ Z PLATFORMY",
			posture = "ZMIANA POSTAWY",
			sprint = "SPRINT (DWUKLIK LEWO / PRAWO LUB PRZYPISANY KLAWISZ)",
			jumpMechanic = "MECHANIKA SKOKU",
			jumpSwitcher = "PRZEŁĄCZANIE SKOKU",
			simple = "PROSTA",
			advanced = "ZAAWANSOWANA",
			noKey = "BRAK PRZYPISANIA",
			pressInput = "NACIŚNIJ KLAWISZ LUB PRZYCISK PADA",
		},

		common = {
			on = "TAK",
			off = "NIE",
			cancel = "ANULUJ",
			confirm = "POTWIERDŹ",
			comingSoon = "WKRÓTCE",
			locked = "ZABLOKOWANE",
			unavailable = "NIEDOSTĘPNE",
			adaptive = "ADAPTACYJNA",
			auto = "AUTO",
		},

		credits = {
			title = "TWÓRCY",
			text = table.concat(CREDITS_PL, "\n"),
		},
	},

	test = {
		menu = {},

		lobby = {},

		play = {},

		playsingle = {},

		options = {
			-- Debug locale: show the key itself instead of English text.
			-- Other missing keys keep the existing key/fallback behaviour.
			jumpMechanic = "[jumpMechanic]",
			jumpSwitcher = "[jumpSwitcher]",
			simple = "[simple]",
			advanced = "[advanced]",
		},

		common = {},

		credits = {
			title = "TURBO SOURDOUGH",
		},
	},
}

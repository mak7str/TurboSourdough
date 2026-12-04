local config = require("general")
local Button = require("src.ui.button")
local Localization = require("src.core.localization")
local Resources = require("src.core.resources")
local Settings = require("src.core.settings")

-- Lobby navigation is split into two independent focus groups:
--   1) the PLAY section (Multiplayer / PLAY / Play Setup)
--   2) the bottom bar (Profile / Equipment / Shop | Options / Credits / Exit)
--
-- The bottom bar is one continuous panel. The compact PLAY section is attached
-- directly to it in the central gap, not floating above it.
--
-- The component owns layout and drawing only. Lobby owns actions and focus.
local NavigationBar = {}
NavigationBar.__index = NavigationBar

-- Compact PLAY section sizes.
local MULTIPLAYER_BUTTON_HEIGHT = 40
local PLAY_BUTTON_HEIGHT = 100
local SETUP_BUTTON_HEIGHT = 40

local PLAY_BUTTONS = {
	{ section = "lobby", key = "multiplayer", callback = "multiplayer" },
	{ section = "lobby", key = "play", callback = "play" },
	{ section = "lobby", key = "playSetup", callback = "playSetup" },
}

-- Required visual order: left section is Profile / Equipment / Shop,
-- right section is Options / Credits / Exit.
local LEFT_BUTTONS = {
	{ section = "lobby", key = "profile", callback = "profile" },
	{ section = "lobby", key = "equipment", callback = "equipment" },
	{ section = "lobby", key = "shop", callback = "shop" },
}

local RIGHT_BUTTONS = {
	{ section = "lobby", key = "options", callback = "options" },
	{ section = "lobby", key = "credits", callback = "credits" },
	{ section = "lobby", key = "exit", callback = "exit" },
}

local function createSection(definitions, callbacks)
	local buttons = {}

	for _, definition in ipairs(definitions) do
		local button = Button.new({
			label = definition.key,
			action = callbacks and callbacks[definition.callback] or nil,
			style = config.ui.button,
		})

		button.labelSection = definition.section
		button.labelKey = definition.key

		table.insert(buttons, button)
	end

	return buttons
end

function NavigationBar.new(settings, callbacks)
	local self = setmetatable({}, NavigationBar)

	self.settings = settings
	self.callbacks = callbacks or {}

	self.playSection = createSection(PLAY_BUTTONS, self.callbacks)
	self.left = createSection(LEFT_BUTTONS, self.callbacks)
	self.right = createSection(RIGHT_BUTTONS, self.callbacks)

	-- Language flag changer in the empty middle section at center,
	-- same behaviour as the flag in menu.lua. Selectable like any button.
	self.languageButton = Button.new({
		label = "",
		action = function()
			self:cycleLanguage()
		end,
	})

	-- Flag images per language.
	self.flags = {}
	for _, language in ipairs(config.language.available) do
		self.flags[language] = Resources.image("assets/images/flags/" .. language .. "-flag.png")
	end

	-- Bottom focus row follows the visual order:
	-- left group, middle flag, right group.
	self.bottom = {}
	for _, button in ipairs(self.left) do
		table.insert(self.bottom, button)
	end
	table.insert(self.bottom, self.languageButton)
	for _, button in ipairs(self.right) do
		table.insert(self.bottom, button)
	end

	-- Up/Down in Lobby switches between these two rows.
	self.focusRows = { self.playSection, self.bottom }

	self.allButtons = {}
	for _, section in ipairs(self.focusRows) do
		for _, button in ipairs(section) do
			table.insert(self.allButtons, button)
		end
	end

	self.scale = 1
	self.width = 0
	self.height = 0
	self.barY = 0
	self.barHeight = 0
	self.bottomHeight = 0
	self.barSpacing = 0
	self.bottomWidth = 0
	self.centralSpacing = 0
	self.playTop = 0
	self.gameModeText = ""
	self.fonts = {}

	self:updateLabels()

	return self
end

function NavigationBar:updateLabels()
	for _, button in ipairs(self.allButtons) do
		if button.labelKey then
			button.label = Localization.get(button.labelSection, button.labelKey)
		end
	end

	-- Current gamemode, shown as a subtitle inside the big PLAY button.
	local settingsPlay = self.settings.play or {}
	local mode = settingsPlay.gamemode or config.play.defaultMode or "random"
	local modeKey = tostring(mode)
	local modeLabel = Localization.get("play", modeKey)

	-- Localization.get falls back to the key; still show the current mode.
	if modeLabel == "" then
		modeLabel = modeKey
	end

	self.gameModeText = string.upper(modeLabel)

	local playButton = self.playSection[2]
	if playButton then
		playButton.subtitle = self.gameModeText
	end
end

-- Same language cycling as the flag button in menu.lua.
function NavigationBar:cycleLanguage()
	local available = config.language.available
	local currentLanguage = Localization.getLanguage()

	for i, language in ipairs(available) do
		if language == currentLanguage then
			Localization.setLanguage(available[i % #available + 1])
			break
		end
	end

	if self.settings then
		self.settings.language = Localization.getLanguage()
		Settings.save(self.settings)
	end

	self:updateLabels()
end

function NavigationBar:layout(width, height)
	local scale = math.min(width / config.menu.designWidth, height / config.menu.designHeight)

	self.width = width
	self.height = height
	self.scale = scale

	local spacing = config.lobby.navButtonSpacing * scale
	local bottomHeight = config.lobby.navButtonHeight * scale

	-- The bar is exactly one button plus one spacing on every side.
	self.barHeight = bottomHeight + spacing * 1.5
	self.barY = height - self.barHeight
	self.bottomHeight = bottomHeight
	self.barSpacing = spacing

	-- Compact PLAY section.
	local playGap = 8 * scale
	local secondaryWidth = math.min(240 * scale, width * 0.12)
	local playWidth = math.min(280 * scale, width * 0.24)
	local multiplayerWidth = secondaryWidth
	local setupWidth = secondaryWidth
	local multiplayerHeight = MULTIPLAYER_BUTTON_HEIGHT * scale
	local playHeight = PLAY_BUTTON_HEIGHT * scale
	local setupHeight = SETUP_BUTTON_HEIGHT * scale
	local playSpan = multiplayerWidth + playWidth + setupWidth + playGap * 2

	-- Central spacing on each side is at least half of the current PLAY
	-- section width; the total central gap is at least the full PLAY width.
	local centralSpacing = math.max(spacing, playSpan * 0.5)
	self.centralSpacing = centralSpacing

	-- Buttons sit one spacing in from the screen edges and have the same
	-- central spacing around the PLAY section.
	local margin = spacing
	local sideAvailable = math.max(0, (width - margin * 2 - centralSpacing * 2) / 2)
	local bottomWidth = math.max(250 * scale, (sideAvailable - spacing * 2) / 3)
	local groupWidth = bottomWidth * 3 + spacing * 2

	self.bottomWidth = bottomWidth

	-- The formula put the buttons at exactly one spacing above and below.
	local bottomY = self.barY + spacing

	for index, button in ipairs(self.left) do
		button.width = bottomWidth
		button.height = bottomHeight
		button.x = margin + (index - 1) * (bottomWidth + spacing)
		button.y = bottomY
	end

	local rightX = width - margin - groupWidth

	for index, button in ipairs(self.right) do
		button.width = bottomWidth
		button.height = bottomHeight
		button.x = rightX + (index - 1) * (bottomWidth + spacing)
		button.y = bottomY
	end

	-- PLAY section attached to the top of the bar, with no floating gap.
	local playBottom = self.barY
	local playX = (width - playWidth) / 2

	local multiplayer = self.playSection[1]
	multiplayer.width = multiplayerWidth
	multiplayer.height = multiplayerHeight
	multiplayer.x = playX - playGap - multiplayerWidth
	multiplayer.y = playBottom - multiplayerHeight

	local play = self.playSection[2]
	play.width = playWidth
	play.height = playHeight
	play.x = playX
	play.y = playBottom - playHeight

	local setup = self.playSection[3]
	setup.width = setupWidth
	setup.height = setupHeight
	setup.x = playX + playWidth + playGap
	setup.y = playBottom - setupHeight

	local function font(size)
		return Resources.font(math.max(12, math.floor(size * scale)))
	end

	self.fonts.nav = font(19)
	self.fonts.play = font(38)
	self.fonts.gameMode = font(16)
	self.fonts.version = font(14)

	-- Current gamemode subtitle inside the big PLAY button.
	play.subtitleFont = self.fonts.gameMode

	-- Keep the public top for lobby status text above the whole PLAY section.
	self.playTop = play.y

	-- Empty middle section at center: version on top, flag changer below.
	local leftEnd = margin + #self.left * bottomWidth + (#self.left - 1) * spacing
	local middleX = leftEnd + spacing
	local middleWidth = math.max(0, rightX - spacing - middleX)
	local centerX = middleX + middleWidth / 2

	local flagSize = math.max(12, math.floor(26 * scale))
	local versionGap = math.max(2, math.floor(3 * scale))
	local versionHeight = self.fonts.version:getHeight()
	local stackHeight = versionHeight + versionGap + flagSize
	local stackTop = bottomY + (bottomHeight - stackHeight) / 2

	self.flagSize = flagSize
	self.middleX = middleX
	self.middleWidth = middleWidth
	self.versionY = stackTop

	local languageButton = self.languageButton
	languageButton.width = flagSize
	languageButton.height = flagSize
	languageButton.x = centerX - flagSize / 2
	languageButton.y = stackTop + versionHeight + versionGap
end

function NavigationBar:draw()
	local colors = config.ui.colors

	-- One continuous bar. No separate square or spacer in the middle.
	love.graphics.setColor(colors.panel)
	love.graphics.rectangle("fill", 0, self.barY, self.width, self.barHeight)

	love.graphics.setColor(colors.border)
	love.graphics.rectangle("line", 0, self.barY, self.width, self.barHeight)

	for _, button in ipairs(self.left) do
		button:draw(self.fonts.nav)
	end
	for _, button in ipairs(self.right) do
		button:draw(self.fonts.nav)
	end

	-- PLAY section attached to the bar.
	self.playSection[1]:draw(self.fonts.nav)
	self.playSection[2]:draw(self.fonts.play)
	self.playSection[3]:draw(self.fonts.nav)

	-- Small ready lamp on the primary action.
	local play = self.playSection[2]
	local lamp = math.max(3, 6 * self.scale)
	local green = colors.green

	love.graphics.setColor(green)
	love.graphics.rectangle("fill", play.x + play.width - lamp - 9 * self.scale, play.y + 9 * self.scale, lamp, lamp)

	-- Empty middle section at center: version + language flag changer.
	local muted = colors.muted

	love.graphics.setFont(self.fonts.version)
	love.graphics.setColor(muted[1], muted[2], muted[3], muted[4] or 1)
	love.graphics.printf(Localization.get("menu", "version"), self.middleX, self.versionY, self.middleWidth, "center")

	-- Language flag (same look as menu.lua); highlight when selected or hovered.
	local languageButton = self.languageButton
	local flag = self.flags[Localization.getLanguage()]

	if flag then
		local flagMaxSize = self.flagSize
		local flagScale = math.min(flagMaxSize / flag:getWidth(), flagMaxSize / flag:getHeight())
		local flagWidth = flag:getWidth() * flagScale
		local flagHeight = flag:getHeight() * flagScale

		local flagX = languageButton.x + (languageButton.width - flagWidth) / 2
		local flagY = languageButton.y + (languageButton.height - flagHeight) / 2

		if languageButton.selected or languageButton.hover > 0 then
			local alpha = math.max(languageButton.selected and 1 or 0, languageButton.hover)

			love.graphics.setColor(0.8, 0.2, 1, alpha)
			love.graphics.rectangle("line", flagX - 4, flagY - 4, flagWidth + 8, flagHeight + 8, 4, 4)
		end

		love.graphics.setColor(1, 1, 1, 1)
		love.graphics.draw(flag, flagX, flagY, 0, flagScale, flagScale)
	end

	love.graphics.setColor(1, 1, 1, 1)
end

return NavigationBar

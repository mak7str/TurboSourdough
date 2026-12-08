local config = require("general")
local Button = require("src.ui.button")
local Localization = require("src.core.localization")
local Resources = require("src.core.resources")
local Settings = require("src.core.settings")

-- ======================================================================
-- LOBBY NAVIGATION BAR
--
-- Two independent focus groups remain intact:
--   1) the GO section: map/mode selection / GO / multiplayer
--   2) the bottom bar: profile / equipment / shop | language | options / credits / exit
--
-- The component owns layout and drawing only. Lobby owns actions and focus.
-- ======================================================================

local NavigationBar = {}
NavigationBar.__index = NavigationBar

-- ----------------------------------------------------------------------
-- Drawing tuning
-- ----------------------------------------------------------------------

-- Small square blocks are placed around rounded rectangles. Tiny deterministic
-- offsets keep the curves slightly imperfect without changing frame to frame.
local FRAME_SQUARE_SCALE = 3.2
local FRAME_WOBBLE_SCALE = 0.42
local FRAME_CORNER_SCALE = 0.20
local FRAME_INSET_SCALE = 3

-- Three faint expanded copies create a light glow around focused frames.
local GLOW_LAYERS = 3
local GLOW_ALPHA = 0.11
local GLOW_EXPAND_SCALE = 2.4

-- Focused label colour = normal text mixed toward accent by this amount.
-- 0 = untinted, 0.45 = subtle accent tint, 1 = full accent colour.
local DEFAULT_TEXT_TINT_AMOUNT = 0.45
local FOCUSED_TEXT_LIFT_SCALE = 6

-- ----------------------------------------------------------------------
-- Button definitions
-- ----------------------------------------------------------------------

-- GO section order, top to bottom:
--   map/mode selection (existing playSetup callback / PlayOption screen)
--   GO (existing play callback; visible PLAY label renamed to GO)
--   multiplayer
local PLAY_BUTTONS = {
	{ section = "lobby", key = "playSetup", callback = "playSetup", iconKey = "mapMode", labelOverride = "MAP / MODE" },
	{ section = "lobby", key = "play", callback = "play", iconKey = "go", labelOverride = "GO" },
	{ section = "lobby", key = "multiplayer", callback = "multiplayer", iconKey = "multiplayer" },
}

-- Required bottom visual order: left section is Profile / Equipment / Shop,
-- right section is Options / Credits / Exit. Language flag sits in the middle.
local LEFT_BUTTONS = {
	{ section = "lobby", key = "profile", callback = "profile", iconKey = "profile" },
	{ section = "lobby", key = "equipment", callback = "equipment", iconKey = "equipment" },
	{ section = "lobby", key = "shop", callback = "shop", iconKey = "shop" },
}

local RIGHT_BUTTONS = {
	{ section = "lobby", key = "options", callback = "options", iconKey = "options" },
	{ section = "lobby", key = "credits", callback = "credits", iconKey = "credits" },
	{ section = "lobby", key = "exit", callback = "exit", iconKey = "exit" },
}

-- ----------------------------------------------------------------------
-- Small colour / geometry helpers
-- ----------------------------------------------------------------------

local function mix(a, b, amount)
	return a + (b - a) * amount
end

local function mixColor(a, b, amount)
	return {
		mix(a[1], b[1], amount),
		mix(a[2], b[2], amount),
		mix(a[3], b[3], amount),
		mix(a[4] or 1, b[4] or 1, amount),
	}
end

local function setColor(color, alphaMultiplier)
	local alpha = color[4] or 1

	if alphaMultiplier ~= nil then
		alpha = alpha * alphaMultiplier
	end

	love.graphics.setColor(color[1], color[2], color[3], alpha)
end

local function isFocused(button)
	return button.selected == true or button.focused == true
end

local function stableNoise(seed)
	-- Deterministic pseudo-noise: stable imperfection, no frame-to-frame shimmer.
	local value = math.sin(seed * 12.9898 + 78.233) * 43758.5453
	local fractional = value - math.floor(value)

	return fractional * 2 - 1
end

local function addArc(points, cx, cy, radius, startAngle, endAngle, segments)
	local count = segments or 3

	for i = 0, count do
		local angle = startAngle + (endAngle - startAngle) * (i / count)
		table.insert(points, { cx + math.cos(angle) * radius, cy + math.sin(angle) * radius })
	end
end

local function roundedRectPerimeter(x, y, width, height, radius, segments)
	-- Sample a rounded rectangle perimeter. The caller renders square blocks at
	-- these points, producing a curved form made from squares rather than a
	-- perfectly smooth vector outline.
	local points = {}
	local r = math.min(radius, width / 2, height / 2)
	local pi = math.pi

	table.insert(points, { x + r, y })
	table.insert(points, { x + width - r, y })
	addArc(points, x + width - r, y + r, r, -pi / 2, 0, segments)

	table.insert(points, { x + width, y + height - r })
	addArc(points, x + width - r, y + height - r, r, 0, pi / 2, segments)

	table.insert(points, { x + r, y + height })
	addArc(points, x + r, y + height - r, r, pi / 2, pi, segments)

	table.insert(points, { x, y + r })
	addArc(points, x + r, y + r, r, pi, pi * 1.5, segments)

	return points
end

local function drawSquareFrame(x, y, width, height, square, seed, color, alpha)
	local radius = math.min(width, height) * FRAME_CORNER_SCALE
	local perimeter = roundedRectPerimeter(x, y, width, height, radius, 4)
	local wobble = square * FRAME_WOBBLE_SCALE
	local halfSquare = square / 2

	setColor(color, alpha)

	for index, point in ipairs(perimeter) do
		local px = point[1] + stableNoise(seed + index * 2 - 1) * wobble - halfSquare
		local py = point[2] + stableNoise(seed + index * 2) * wobble - halfSquare

		-- Square primitives, intentionally not a smooth `rectangle("line")`.
		love.graphics.rectangle("fill", px, py, square, square)
	end
end

-- ----------------------------------------------------------------------
-- Button construction
-- ----------------------------------------------------------------------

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
		button.labelOverride = definition.labelOverride
		button.iconKey = definition.iconKey or definition.key

		table.insert(buttons, button)
	end

	return buttons
end

-- ----------------------------------------------------------------------
-- Construction
-- ----------------------------------------------------------------------

function NavigationBar.new(settings, callbacks)
	local self = setmetatable({}, NavigationBar)

	self.settings = settings
	self.callbacks = callbacks or {}

	-- Main triangular GO section and six bottom-bar buttons.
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
	self.languageButton.iconKey = "language"

	-- Flag images per language.
	self.flags = {}
	for _, language in ipairs(config.language.available) do
		self.flags[language] = Resources.image("assets/images/flags/" .. language .. "-flag.png")
	end

	-- Bottom focus row follows visual order: left group, middle flag, right group.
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
	self.gameModeText = "" -- Legacy public field; GO no longer renders a subtitle.
	self.fonts = {}

	-- Change to 0 for plain focused text, 1 for full accent tint, or anything
	-- between. Focused labels are the only button labels rendered.
	self.textTintAmount = DEFAULT_TEXT_TINT_AMOUNT

	self:updateLabels()

	return self
end

-- ----------------------------------------------------------------------
-- Labels / localization
-- ----------------------------------------------------------------------

function NavigationBar:updateLabels()
	for _, button in ipairs(self.allButtons) do
		if button.labelOverride then
			button.label = button.labelOverride
		elseif button.labelKey then
			button.label = Localization.get(button.labelSection, button.labelKey)
		end
	end

	-- Current gamemode, retained for callers/debugging. The new GO button does
	-- not render the old in-button PLAY subtitle; map/mode selection sits above it.
	local settingsPlay = self.settings.play or {}
	local mode = settingsPlay.gamemode or config.play.defaultMode or "random"
	local modeKey = tostring(mode)
	local modeLabel = Localization.get("play", modeKey)

	-- Localization.get falls back to the key; still show the current mode.
	if modeLabel == "" then
		modeLabel = modeKey
	end

	self.gameModeText = string.upper(modeLabel)

	local goButton = self.playSection[2]
	if goButton then
		goButton.subtitle = self.gameModeText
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

-- ----------------------------------------------------------------------
-- Layout
-- ----------------------------------------------------------------------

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

	-- --------------------------------------------------------------
	-- GO section: vertical layout.
	--   [map/mode selection]
	--   [       GO       ]
	--   [   multiplayer  ]
	-- Map/mode selection is above GO; multiplayer is below GO.
	-- --------------------------------------------------------------
	local stackGap = 8 * scale
	local secondaryWidth = math.min(240 * scale, width * 0.12)
	local goWidth = math.min(280 * scale, width * 0.24)
	local mapModeWidth = secondaryWidth
	local multiplayerWidth = secondaryWidth

	local mapModeHeight = 40 * scale
	local goHeight = 100 * scale
	local multiplayerHeight = 40 * scale
	local stackHeight = mapModeHeight + goHeight + multiplayerHeight + stackGap * 2

	-- Central spacing protects the centered GO column from bottom-bar buttons.
	local centralSpacing = math.max(spacing, goWidth * 0.5)
	self.centralSpacing = centralSpacing

	local margin = spacing
	local sideAvailable = math.max(0, (width - margin * 2 - centralSpacing * 2) / 2)
	local bottomWidth = math.max(250 * scale, (sideAvailable - spacing * 2) / 3)
	local groupWidth = bottomWidth * 3 + spacing * 2

	self.bottomWidth = bottomWidth

	local bottomY = self.barY + spacing

	-- Bottom left: Profile / Equipment / Shop.
	for index, button in ipairs(self.left) do
		button.width = bottomWidth
		button.height = bottomHeight
		button.x = margin + (index - 1) * (bottomWidth + spacing)
		button.y = bottomY
	end

	-- Bottom right: Options / Credits / Exit.
	local rightX = width - margin - groupWidth

	for index, button in ipairs(self.right) do
		button.width = bottomWidth
		button.height = bottomHeight
		button.x = rightX + (index - 1) * (bottomWidth + spacing)
		button.y = bottomY
	end

	-- Centered vertical GO column attached to the top of the bar.
	local stackTop = self.barY - stackHeight
	local centerX = width / 2

	local mapMode = self.playSection[1]
	mapMode.width = mapModeWidth
	mapMode.height = mapModeHeight
	mapMode.x = centerX - mapModeWidth / 2
	mapMode.y = stackTop

	local go = self.playSection[2]
	go.width = goWidth
	go.height = goHeight
	go.x = centerX - goWidth / 2
	go.y = mapMode.y + mapMode.height + stackGap

	local multiplayer = self.playSection[3]
	multiplayer.width = multiplayerWidth
	multiplayer.height = multiplayerHeight
	multiplayer.x = centerX - multiplayerWidth / 2
	multiplayer.y = go.y + go.height + stackGap

	local function font(size)
		return Resources.font(math.max(12, math.floor(size * scale)))
	end

	self.fonts.nav = font(19)
	self.fonts.go = font(38)
	self.fonts.play = self.fonts.go -- Compatibility for older callers.
	self.fonts.gameMode = font(16)
	self.fonts.version = font(14)

	-- Public top for lobby status text above the whole GO section.
	self.playTop = mapMode.y

	-- Empty middle section at center: version on top, flag changer below.
	local leftEnd = margin + #self.left * bottomWidth + (#self.left - 1) * spacing
	local middleX = leftEnd + spacing
	local middleWidth = math.max(0, rightX - spacing - middleX)
	local middleCenterX = middleX + middleWidth / 2

	local flagSize = math.max(12, math.floor(26 * scale))
	local versionGap = math.max(2, math.floor(3 * scale))
	local versionHeight = self.fonts.version:getHeight()
	local middleStackHeight = versionHeight + versionGap + flagSize
	local middleStackTop = bottomY + (bottomHeight - middleStackHeight) / 2

	self.flagSize = flagSize
	self.middleX = middleX
	self.middleWidth = middleWidth
	self.versionY = middleStackTop

	local languageButton = self.languageButton
	languageButton.width = flagSize
	languageButton.height = flagSize
	languageButton.x = middleCenterX - flagSize / 2
	languageButton.y = middleStackTop + versionHeight + versionGap
end

-- ----------------------------------------------------------------------
-- Custom button renderer
-- ----------------------------------------------------------------------

local function renderButtonFrame(button, scale, seed)
	-- SECTION 2: BUTTON FRAMES
	-- Fill first, then render square blocks around a slightly imperfect rounded
	-- perimeter. Focused frames receive several faint expanded copies as glow.
	local style = button.style or config.ui.button
	local inset = FRAME_INSET_SCALE * scale
	local x = button.x + inset
	local y = button.y + inset
	local frameWidth = math.max(1, button.width - inset * 2)
	local frameHeight = math.max(1, button.height - inset * 2)
	local square = math.max(2, FRAME_SQUARE_SCALE * scale)
	local focused = isFocused(button)

	local background = style.background or config.ui.colors.panel
	local selected = style.selected or background
	local fill = focused and mixColor(background, selected, 0.65) or background

	setColor(fill)
	love.graphics.rectangle("fill", button.x, button.y, button.width, button.height)

	local accent = style.accent or config.ui.colors.cyan
	local border = style.border or config.ui.colors.border
	local frameColor = focused and accent or border

	if focused then
		for layer = GLOW_LAYERS, 1, -1 do
			local expand = layer * square * GLOW_EXPAND_SCALE / GLOW_LAYERS
			local alpha = GLOW_ALPHA * (GLOW_LAYERS - layer + 1) / GLOW_LAYERS

			drawSquareFrame(
				x - expand,
				y - expand,
				frameWidth + expand * 2,
				frameHeight + expand * 2,
				square,
				seed + layer * 17,
				accent,
				alpha
			)
		end
	end

	drawSquareFrame(x, y, frameWidth, frameHeight, square, seed, frameColor, focused and 1 or 0.72)
end

local function renderButtonIcon(button, scale)
	-- SECTION 3: ICONS
	-- One stable icon key per button. No sprite is loaded yet. When artwork is
	-- ready, add per-button images keyed by `button.iconKey`, e.g.:
	--   profile, equipment, shop, mapMode, go, multiplayer,
	--   options, credits, exit, language
	--
	-- Commented sprite loading / drawing to add later:
	--
	-- local sprite = Resources.image("assets/images/icons/" .. button.iconKey .. ".png")
	-- local padding = 12 * scale
	-- local size = math.min(button.width, button.height) - padding * 2
	-- local spriteScale = math.min(size / sprite:getWidth(), size / sprite:getHeight())
	-- local spriteWidth = sprite:getWidth() * spriteScale
	-- local spriteHeight = sprite:getHeight() * spriteScale
	-- local spriteX = button.x + (button.width - spriteWidth) / 2
	-- local spriteY = button.y + (button.height - spriteHeight) / 2
	-- love.graphics.setColor(1, 1, 1, 1)
	-- love.graphics.draw(sprite, spriteX, spriteY, 0, spriteScale, spriteScale)

	-- Language button already has a real icon (flag); rendered separately below.
end

local function renderFocusedText(button, font, scale, tintAmount)
	-- SECTION 4: TEXT
	-- Button text is hidden unless this button is focused. When focused, the
	-- label is printed above the frame and mixed toward accent by `tintAmount`.
	if not isFocused(button) then
		return
	end

	local label = tostring(button.label or "")
	if label == "" then
		return
	end

	local style = button.style or config.ui.button
	local textColor = style.text or config.ui.colors.text
	local accent = style.accent or config.ui.colors.cyan
	local tintedText = mixColor(textColor, accent, tintAmount or DEFAULT_TEXT_TINT_AMOUNT)

	local textY = button.y - font:getHeight() - FOCUSED_TEXT_LIFT_SCALE * scale
	local textX = button.x + (button.width - font:getWidth(label)) / 2

	setColor(tintedText)
	love.graphics.setFont(font)
	love.graphics.print(label, textX, textY)
end

local function renderLanguageFlag(scale)
	-- Real language icon for the middle button. Other button icons remain
	-- commented sprite hooks above until individual artwork is supplied.
	local languageButton = nil

	-- The caller passes scale only; NavigationBar:draw renders this separately
	-- so it can access self.flags. This function intentionally does nothing.
end

-- ----------------------------------------------------------------------
-- Draw
-- ----------------------------------------------------------------------

function NavigationBar:draw()
	local colors = config.ui.colors
	local scale = self.scale

	-- ==============================================================
	-- SECTION 1: BASE
	-- Draw one triangular base. `love.graphics.polygon` is a better approach
	-- than stitching together thick lines; it produces clean filled geometry.
	-- A matching triangular border is drawn on top. No rectangular bar remains.
	-- ==============================================================
	local baseTop = self.barY
	local baseBottom = self.height
	local baseCenterX = self.width / 2

	local basePoints = {
		baseCenterX,
		baseTop,
		0,
		baseBottom,
		self.width,
		baseBottom,
	}

	setColor(colors.panel)
	love.graphics.polygon("fill", basePoints)

	setColor(colors.border)
	love.graphics.polygon("line", basePoints)

	-- Snapshot custom buttons. Language flag rendering is handled in ICONS.
	local buttons = self.allButtons or {}

	-- ==============================================================
	-- SECTION 2: BUTTON FRAMES
	-- ==============================================================
	for index, button in ipairs(buttons) do
		renderButtonFrame(button, scale, index * 31)
	end

	-- ==============================================================
	-- SECTION 3: ICONS
	-- Each button has its own `iconKey`; sprite loading is commented in
	-- renderButtonIcon() until individual icons are added.
	-- ==============================================================
	for _, button in ipairs(buttons) do
		if button ~= self.languageButton then
			renderButtonIcon(button, scale)
		end
	end

	-- Existing real icon for the language button: flag changer.
	local languageButton = self.languageButton
	if languageButton then
		local flag = self.flags[Localization.getLanguage()]

		if flag then
			local flagMaxSize = self.flagSize or languageButton.width
			local flagScale = math.min(flagMaxSize / flag:getWidth(), flagMaxSize / flag:getHeight())
			local flagWidth = flag:getWidth() * flagScale
			local flagHeight = flag:getHeight() * flagScale

			local flagX = languageButton.x + (languageButton.width - flagWidth) / 2
			local flagY = languageButton.y + (languageButton.height - flagHeight) / 2

			love.graphics.setColor(1, 1, 1, 1)
			love.graphics.draw(flag, flagX, flagY, 0, flagScale, flagScale)
		end
	end

	-- ==============================================================
	-- SECTION 4: TEXT
	-- No persistent button labels. Focused labels appear above frames only.
	-- `self.textTintAmount` controls accent tinting (0 = none, 1 = full).
	-- ==============================================================
	for _, button in ipairs(buttons) do
		local font = button == self.playSection[2] and (self.fonts.go or self.fonts.play) or self.fonts.nav
		renderFocusedText(button, font, scale, self.textTintAmount)
	end

	-- Supporting center content (not a button): version + language flag frame.
	local muted = colors.muted

	love.graphics.setFont(self.fonts.version)
	setColor(muted)
	love.graphics.printf(Localization.get("menu", "version"), self.middleX, self.versionY, self.middleWidth, "center")

	-- Reapply focus highlight around the already-rendered language flag when
	-- selected/hovered, matching the previous flag-button behaviour.
	if languageButton and (languageButton.selected or languageButton.focused or (languageButton.hover or 0) > 0.01) then
		local flag = self.flags[Localization.getLanguage()]

		if flag then
			-- Flag bounds are recomputed cheaply; icon itself is not hidden.
			local flagMaxSize = self.flagSize or languageButton.width
			local flagScale = math.min(flagMaxSize / flag:getWidth(), flagMaxSize / flag:getHeight())
			local flagWidth = flag:getWidth() * flagScale
			local flagHeight = flag:getHeight() * flagScale
			local flagX = languageButton.x + (languageButton.width - flagWidth) / 2
			local flagY = languageButton.y + (languageButton.height - flagHeight) / 2
			local alpha = math.max(languageButton.selected and 1 or 0, languageButton.hover or 0)

			love.graphics.setColor(0.8, 0.2, 1, alpha)
			love.graphics.rectangle("line", flagX - 4, flagY - 4, flagWidth + 8, flagHeight + 8, 4, 4)
		end
	end

	love.graphics.setColor(1, 1, 1, 1)
end

return NavigationBar

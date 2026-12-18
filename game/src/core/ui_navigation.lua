-- Shared UI navigation.
--
-- All the "which button is focused / what does Enter do" mechanics live here.
-- States only describe their widgets and call these functions.
--
-- Four presets:
--   linear - one focus list: Menu, Credits
--   grid   - rows / columns + optional tail button: Play, Survival
--   rows   - independent irregular rows with focus memory: Lobby, Play Setup
--   areas  - tabs / controls / footer: Options
--
-- Nothing here touches game time. Hover uses frameDt from frameUpdate();
-- gameplay still belongs in fixedUpdate(step).

local UINavigation = {}

local DOWN_KEYS = { down = true, s = true }
local UP_KEYS = { up = true, w = true }
local LEFT_KEYS = { left = true, a = true }
local RIGHT_KEYS = { right = true, d = true }
local ACTIVATE_KEYS = { ["return"] = true, kpenter = true, enter = true, space = true }

local function isDown(key)
	return DOWN_KEYS[key] == true
end

local function isUp(key)
	return UP_KEYS[key] == true
end

local function isLeft(key)
	return LEFT_KEYS[key] == true
end

local function isRight(key)
	return RIGHT_KEYS[key] == true
end

local function isActivate(key)
	return ACTIVATE_KEYS[key] == true
end

----------------------------------------------------------------------
-- LINEAR: a single ordered focus list
----------------------------------------------------------------------

UINavigation.linear = {}

-- cfg fields (all optional):
--   items       = focus list (default: state.focusButtons)
--   indexField  = focus index field (default: "selected")
--   focused     = true -> keyboard focus flag; mouse fill follows mouse activity
--   onEscape    = function(state) ... end
--   onMove      = function(state, index) ... end
--   onActivate  = function(state, index, item) ... end (overrides default click)
function UINavigation.linear.keypressed(state, key, cfg)
	cfg = cfg or {}

	local items = cfg.items or state.focusButtons
	local field = cfg.indexField or "selected"
	local count = #items

	if count == 0 then
		return false
	end

	-- Any handled key switches UI into keyboard mode. Hover stays off until
	-- a real mouse event switches it back.
	state.keyboardNav = true

	if key == "escape" then
		if cfg.onEscape then
			cfg.onEscape(state)
		end
		return true
	end

	local index = state[field] or 0

	if isDown(key) then
		if index == 0 then
			index = 1
		else
			index = index % count + 1
		end
	elseif isUp(key) then
		if index == 0 then
			index = count
		else
			index = (index - 2) % count + 1
		end
	elseif isActivate(key) then
		if index ~= 0 then
			local item = items[index]

			if cfg.onActivate then
				cfg.onActivate(state, index, item)
			elseif item and item.click then
				-- Clicking the centre is a reliable "activate" point even
				-- when the mouse is somewhere else.
				item:click(item.x + item.width / 2, item.y + item.height / 2)
			end
		end

		return true
	else
		return false
	end

	state[field] = index

	if cfg.onMove then
		cfg.onMove(state, index)
	end

	return true
end

-- Hover easing + focus flags. Items without :update() are skipped, so
-- Credits can put a false dummy in slot 1 for its invisible text focus.
function UINavigation.linear.updateHover(state, frameDt, mouseX, mouseY, cfg)
	cfg = cfg or {}

	local items = cfg.items or state.focusButtons
	local field = cfg.indexField or "selected"
	local mouseActive = state.keyboardNav ~= true

	for i, item in ipairs(items) do
		if item and item.update then
			item.selected = (i == state[field])
			item.focused = (cfg.focused == true) and item.selected
			item:update(frameDt, mouseX, mouseY, mouseActive)
		end
	end
end

function UINavigation.linear.clearFocus(state, cfg)
	cfg = cfg or {}
	state.keyboardNav = false
	state[cfg.indexField or "selected"] = 0
end

function UINavigation.linear.clickAll(state, x, y, items)
	state.keyboardNav = false

	for _, item in ipairs(items or {}) do
		if item and item.click and item:click(x, y) then
			return true
		end
	end

	return false
end

----------------------------------------------------------------------
-- GRID: rows / columns, with optional tail buttons (e.g. Back)
----------------------------------------------------------------------

UINavigation.grid = {}

-- Aliases: hover, focus clearing and mouse clicks are identical to linear.
UINavigation.grid.updateHover = UINavigation.linear.updateHover
UINavigation.grid.clearFocus = UINavigation.linear.clearFocus
UINavigation.grid.clickAll = UINavigation.linear.clickAll

-- cfg fields:
--   items      = full focus list: grid buttons first, then tail buttons
--   gridCount  = how many of `items` belong to the grid (default: all)
--   columns    = grid width (default: gridCount)
--   indexField = focus index field (default: "selected")
--   columnField= remembers the column when returning from a tail button
--   onEscape / onMove / onActivate = same hooks as linear
function UINavigation.grid.keypressed(state, key, cfg)
	cfg = cfg or {}

	local items = cfg.items or state.focusButtons
	local count = #items

	if count == 0 then
		return false
	end

	-- Keyboard mode: suppress mouse fill until a mouse event clears it.
	state.keyboardNav = true

	if key == "escape" then
		if cfg.onEscape then
			cfg.onEscape(state)
		end
		return true
	end

	local field = cfg.indexField or "selected"
	local columnField = cfg.columnField or "gridColumn"
	local gridCount = math.min(cfg.gridCount or count, count)
	local columns = math.max(1, cfg.columns or gridCount)
	local rows = math.ceil(gridCount / columns)
	local index = state[field] or 0

	if isActivate(key) then
		if index ~= 0 then
			local item = items[index]

			if cfg.onActivate then
				cfg.onActivate(state, index, item)
			elseif item and item.click then
				item:click(item.x + item.width / 2, item.y + item.height / 2)
			end
		end

		return true
	end

	-- Mouse is driving. Arrows take over at a sensible corner.
	if index == 0 then
		index = isLeft(key) and gridCount or 1
		state[columnField] = (index - 1) % columns + 1
	elseif index > gridCount then
		-- Tail button (Back). Up returns to the last row, same column.
		if isUp(key) then
			local column = state[columnField] or 1
			local lastRowStart = gridCount - ((gridCount - 1) % columns)
			index = math.min(gridCount, lastRowStart + column - 1)
		else
			return false
		end
	else
		local column = (index - 1) % columns + 1
		local row = math.floor((index - 1) / columns) + 1

		if isLeft(key) then
			column = (column - 2) % columns + 1
			index = math.min(gridCount, (row - 1) * columns + column)
		elseif isRight(key) then
			column = column % columns + 1
			index = math.min(gridCount, (row - 1) * columns + column)
		elseif isUp(key) then
			row = row == 1 and rows or row - 1
			index = math.min(gridCount, (row - 1) * columns + column)
		elseif isDown(key) then
			if row < rows then
				index = math.min(gridCount, row * columns + column)
			elseif gridCount < count then
				-- Last grid row -> first tail button.
				state[columnField] = column
				index = gridCount + 1
			else
				index = column
			end
		else
			return false
		end
	end

	if index <= gridCount then
		state[columnField] = (index - 1) % columns + 1
	end

	state[field] = index

	if cfg.onMove then
		cfg.onMove(state, index)
	end

	return true
end

----------------------------------------------------------------------
-- ROWS: irregular rows (lobby bar, play setup)
----------------------------------------------------------------------

UINavigation.rows = {}

local function firstNonEmptyRow(rows, start)
	local count = #rows

	for i = 0, count - 1 do
		local index = (start - 1 + i) % count + 1

		if rows[index] and #rows[index] > 0 then
			return index
		end
	end

	return nil
end

local function nextNonEmptyRow(rows, from, direction)
	local count = #rows

	for i = 1, count do
		local index = (from - 1 + direction * i) % count + 1

		if rows[index] and #rows[index] > 0 then
			return index
		end
	end

	return nil
end

-- cfg fields:
--   rows        = { { item, ... }, { item, ... }, ... }
--   rowField    = focus row field (default: "selectedRow")
--   colField    = focus column field (default: "selectedCol")
--   initialRow / initialCol = where arrows start when nothing is focused
--   onEscape / onMove / onActivate = same hooks as the other presets
--   crossRows   = "vertical" / "horizontal" (default: "vertical"):
--                 Up/Down switches rows, Left/Right moves inside a row.
--                 "horizontal" swaps those axes.
--   fixedEntry  = { [rowIndex] = colIndex }: always focus this column when
--                 entering a row (e.g. the primary action in a section).
--   rememberColumns = true: remember the last focused column in each row.
--
-- Only selectable items belong in `rows`. Locked cards can still be drawn
-- and clicked by the owning state, but they never receive keyboard focus.
function UINavigation.rows.keypressed(state, key, cfg)
	cfg = cfg or {}

	local rows = cfg.rows or {}

	if #rows == 0 then
		return false
	end

	state.keyboardNav = true

	if key == "escape" then
		if cfg.onEscape then
			cfg.onEscape(state)
		end
		return true
	end

	local rowField = cfg.rowField or "selectedRow"
	local colField = cfg.colField or "selectedCol"
	local memoryField = cfg.columnMemoryField or (rowField .. "ColumnMemory")
	local rowIndex = state[rowField] or 0
	local colIndex = state[colField] or 0
	local row = rows[rowIndex]
	local valid = row and #row > 0 and colIndex >= 1 and colIndex <= #row

	local function rememberColumn(index, column)
		if not cfg.rememberColumns then
			return
		end

		state[memoryField] = state[memoryField] or {}
		state[memoryField][index] = column
	end

	local function resolveColumn(index, fallback, side)
		local target = rows[index]

		if not target or #target == 0 then
			return 1
		end

		local sideEntry = cfg.rowSideEntry and cfg.rowSideEntry[index]

		-- When entering a row from the side (horizontal cross), prefer the
		-- remembered column for that side (e.g. left/right section of a bar).
		if side and sideEntry and sideEntry[side] then
			local sideMemoryField = memoryField .. "Side"
			local sideMemory = state[sideMemoryField]
			local remembered = sideMemory and sideMemory[index] and sideMemory[index][side]
			local chosen = remembered or sideEntry[side].default

			if chosen ~= nil then
				return math.max(1, math.min(chosen, #target))
			end
		end

		local fixed = cfg.fixedEntry and cfg.fixedEntry[index]

		if fixed ~= nil then
			return math.max(1, math.min(fixed, #target))
		end

		if cfg.rememberColumns then
			local memory = state[memoryField] and state[memoryField][index]

			if memory ~= nil then
				return math.max(1, math.min(memory, #target))
			end
		end

		return math.max(1, math.min(fallback or 1, #target))
	end

	local function rememberSideColumn(index, column)
		local sideEntry = cfg.rowSideEntry and cfg.rowSideEntry[index]
		if not sideEntry then
			return
		end

		local sideMemoryField = memoryField .. "Side"
		state[sideMemoryField] = state[sideMemoryField] or {}
		state[sideMemoryField][index] = state[sideMemoryField][index] or {}

		for sideName, sideDef in pairs(sideEntry) do
			local minCol = sideDef.min or 1
			local maxCol = sideDef.max or #((rows[index]) or {})
			if column >= minCol and column <= maxCol then
				state[sideMemoryField][index][sideName] = column
			end
		end
	end

	if not valid then
		rowIndex = firstNonEmptyRow(rows, cfg.initialRow or 1)

		if not rowIndex then
			return false
		end

		row = rows[rowIndex]
		colIndex = resolveColumn(rowIndex, cfg.initialCol or 1)

		state[rowField] = rowIndex
		state[colField] = colIndex
		rememberColumn(rowIndex, colIndex)
		rememberSideColumn(rowIndex, colIndex)

		if cfg.onMove then
			cfg.onMove(state, rowIndex, colIndex, row[colIndex])
		end

		if isActivate(key) then
			local item = row[colIndex]

			if cfg.onActivate then
				cfg.onActivate(state, rowIndex, colIndex, item)
			elseif item and item.click then
				item:click(item.x + item.width / 2, item.y + item.height / 2)
			end
		elseif not (isLeft(key) or isRight(key) or isUp(key) or isDown(key)) then
			return false
		end

		return true
	end

	if isActivate(key) then
		local item = row[colIndex]

		if cfg.onActivate then
			cfg.onActivate(state, rowIndex, colIndex, item)
		elseif item and item.click then
			item:click(item.x + item.width / 2, item.y + item.height / 2)
		end

		return true
	end

	local crossRows = cfg.crossRows or "vertical"
	if type(cfg.rowCrossRows) == "table" and cfg.rowCrossRows[rowIndex] then
		crossRows = cfg.rowCrossRows[rowIndex]
	end

	if crossRows == "horizontal" then
		if isUp(key) or isDown(key) then
			colIndex = isUp(key) and (colIndex - 2) % #row + 1 or colIndex % #row + 1
		elseif isLeft(key) or isRight(key) then
			local direction = isLeft(key) and -1 or 1
			local side = isLeft(key) and "left" or "right"

			rowIndex = nextNonEmptyRow(rows, rowIndex, direction)

			if not rowIndex then
				return false
			end

			row = rows[rowIndex]
			colIndex = resolveColumn(rowIndex, colIndex, side)
		else
			return false
		end
	elseif isLeft(key) then
		colIndex = (colIndex - 2) % #row + 1
	elseif isRight(key) then
		colIndex = colIndex % #row + 1
	elseif isUp(key) or isDown(key) then
		local direction = isUp(key) and -1 or 1

		rowIndex = nextNonEmptyRow(rows, rowIndex, direction)

		if not rowIndex then
			return false
		end

		row = rows[rowIndex]
		colIndex = resolveColumn(rowIndex, colIndex)
	else
		return false
	end

	state[rowField] = rowIndex
	state[colField] = colIndex
	rememberColumn(rowIndex, colIndex)
	rememberSideColumn(rowIndex, colIndex)

	if cfg.onMove then
		cfg.onMove(state, rowIndex, colIndex, row[colIndex])
	end

	return true
end

function UINavigation.rows.updateHover(state, frameDt, mouseX, mouseY, cfg)
	cfg = cfg or {}

	local rows = cfg.rows or {}
	local rowField = cfg.rowField or "selectedRow"
	local colField = cfg.colField or "selectedCol"
	local memoryField = cfg.columnMemoryField or (rowField .. "ColumnMemory")
	local mouseActive = state.keyboardNav ~= true

	-- Mouse-active mode: hovered button is selected; leaving all buttons clears selection.
	if mouseActive and cfg.hoverSelect ~= false then
		local hoveredRow = 0
		local hoveredCol = 0

		for rowIndex, row in ipairs(rows) do
			for columnIndex, item in ipairs(row) do
				if item and item.contains and item:contains(mouseX, mouseY) then
					hoveredRow = rowIndex
					hoveredCol = columnIndex
					break
				end
			end

			if hoveredRow ~= 0 then
				break
			end
		end

		state[rowField] = hoveredRow
		state[colField] = hoveredCol

		if hoveredRow ~= 0 and cfg.rememberColumns then
			state[memoryField] = state[memoryField] or {}
			state[memoryField][hoveredRow] = hoveredCol
		end

		-- Keep side-entry memory in sync (e.g. left/right bottom bar sections).
		local sideEntry = cfg.rowSideEntry and cfg.rowSideEntry[hoveredRow]
		if hoveredRow ~= 0 and sideEntry then
			local sideMemoryField = memoryField .. "Side"
			state[sideMemoryField] = state[sideMemoryField] or {}
			state[sideMemoryField][hoveredRow] = state[sideMemoryField][hoveredRow] or {}

			for sideName, sideDef in pairs(sideEntry) do
				local minCol = sideDef.min or 1
				local maxCol = sideDef.max or #((rows[hoveredRow]) or {})
				if hoveredCol >= minCol and hoveredCol <= maxCol then
					state[sideMemoryField][hoveredRow][sideName] = hoveredCol
				end
			end
		end
	end

	for rowIndex, row in ipairs(rows) do
		for columnIndex, item in ipairs(row) do
			if item and item.update then
				local focused = rowIndex == state[rowField] and columnIndex == state[colField]

				item.selected = focused
				item.focused = focused
				item:update(frameDt, mouseX, mouseY, mouseActive)
			end
		end
	end
end

function UINavigation.rows.clearFocus(state, cfg)
	cfg = cfg or {}
	state.keyboardNav = false
	state[cfg.rowField or "selectedRow"] = 0
	state[cfg.colField or "selectedCol"] = 0
end

function UINavigation.rows.mousepressed(state, x, y, cfg)
	cfg = cfg or {}

	local rows = cfg.rows or {}
	local rowField = cfg.rowField or "selectedRow"
	local colField = cfg.colField or "selectedCol"
	local memoryField = cfg.columnMemoryField or (rowField .. "ColumnMemory")

	state.keyboardNav = false

	for rowIndex, row in ipairs(rows) do
		for columnIndex, item in ipairs(row) do
			if item and item.contains and item:contains(x, y) then
				if item.click and item:click(x, y) then
					state[rowField] = rowIndex
					state[colField] = columnIndex

					if cfg.rememberColumns then
						state[memoryField] = state[memoryField] or {}
						state[memoryField][rowIndex] = columnIndex
					end
					return true
				end

				return false
			end
		end
	end

	return false
end

----------------------------------------------------------------------
-- AREAS: Options-style tabs / controls / footer
----------------------------------------------------------------------

UINavigation.areas = {}

-- Options keeps its widget lists in state.controlPages. The module only
-- decides how to move between them; it does not know what a setting means.
function UINavigation.areas.getControls(state)
	return state.controlPages[state.categoryIndex]
end

function UINavigation.areas.setCategory(state, index, moveFocus)
	if type(index) == "string" then
		for i, category in ipairs(state.categories) do
			if category == index then
				index = i
				break
			end
		end
	end

	state.categoryIndex = index
	state.controlIndex = 1

	if moveFocus ~= false then
		state.focusArea = "tabs"
	elseif #UINavigation.areas.getControls(state) == 0 and state.focusArea == "controls" then
		state.focusArea = "tabs"
	end
end

function UINavigation.areas.changeCategory(state, direction)
	local count = #state.categories

	state.categoryIndex = (state.categoryIndex - 1 + direction) % count + 1
	state.controlIndex = 1
	state.focusArea = "tabs"
end

-- Vertical inside "controls" moves between controls. Leaving the list
-- crosses into the neighbouring area, like the original Options code.
function UINavigation.areas.moveControl(state, direction)
	local count = #UINavigation.areas.getControls(state)
	if count == 0 then
		state.focusArea = direction > 0 and "footer" or "tabs"
		state.controlIndex = 1
		state.footerIndex = 1
		return
	end

	local nextIndex = state.controlIndex + direction

	if nextIndex < 1 then
		state.focusArea = "tabs"
	elseif nextIndex > count then
		state.focusArea = "footer"
		state.footerIndex = 1
	else
		state.controlIndex = nextIndex
	end
end

function UINavigation.areas.keypressed(state, key)
	state.keyboardNav = true

	if key == "escape" then
		state:returnToMenu()
		return
	end

	if isUp(key) then
		if state.focusArea == "tabs" then
			state.focusArea = "footer"
			state.footerIndex = 1
		elseif state.focusArea == "controls" then
			UINavigation.areas.moveControl(state, -1)
		else
			local controlCount = #UINavigation.areas.getControls(state)
			if controlCount > 0 then
				state.focusArea = "controls"
				state.controlIndex = controlCount
			else
				state.focusArea = "tabs"
			end
		end
	elseif isDown(key) then
		if state.focusArea == "tabs" then
			if #UINavigation.areas.getControls(state) > 0 then
				state.focusArea = "controls"
				state.controlIndex = 1
			else
				state.focusArea = "footer"
				state.footerIndex = 1
			end
		elseif state.focusArea == "controls" then
			UINavigation.areas.moveControl(state, 1)
		else
			state.focusArea = "tabs"
		end
	elseif isLeft(key) or isRight(key) then
		local direction = isLeft(key) and -1 or 1
		local dirKey = isLeft(key) and "left" or "right"

		if state.focusArea == "tabs" then
			UINavigation.areas.changeCategory(state, direction)
		elseif state.focusArea == "controls" then
			local control = UINavigation.areas.getControls(state)[state.controlIndex]

			if control and control.keypressed then
				control:keypressed(dirKey)
			end
		else
			local count = #state.footerButtons

			state.footerIndex = (state.footerIndex - 1 + direction) % count + 1
		end
	elseif isActivate(key) then
		if state.focusArea == "footer" then
			local button = state.footerButtons[state.footerIndex]

			if button and button.action then
				button.action()
			end
		elseif state.focusArea == "controls" then
			local control = UINavigation.areas.getControls(state)[state.controlIndex]

			if control and control.keypressed then
				control:keypressed("right")
			end
		end
		-- tabs: Enter intentionally does nothing, same as before.
	end
end

function UINavigation.areas.updateHover(state, frameDt, mouseX, mouseY)
	local mouseActive = state.keyboardNav ~= true

	for i, button in ipairs(state.tabs) do
		button.selected = (i == state.categoryIndex)
		button.focused = (state.focusArea == "tabs" and i == state.categoryIndex)
		button:update(frameDt, mouseX, mouseY, mouseActive)
		if not mouseActive and not button.selected then
			button.hover = 0
		end
	end

	local controls = UINavigation.areas.getControls(state)

	for i, control in ipairs(controls) do
		local keyboardFocus = (state.focusArea == "controls" and i == state.controlIndex)
		local mouseHover = mouseActive and control:contains(mouseX, mouseY)

		control.selected = keyboardFocus or mouseHover
		control.focused = keyboardFocus

		if control.update then
			control:update(frameDt, mouseX, mouseY, mouseActive)
		end
	end

	for i, button in ipairs(state.footerButtons) do
		local keyboardFocus = (state.focusArea == "footer" and i == state.footerIndex)
		local mouseHover = mouseActive and button:contains(mouseX, mouseY)

		button.selected = keyboardFocus or mouseHover
		button.focused = keyboardFocus
		button:update(frameDt, mouseX, mouseY, mouseActive)
		if not mouseActive and not keyboardFocus then
			button.hover = 0
		end
	end
end

function UINavigation.areas.mousepressed(state, x, y, button)
	if button ~= 1 then
		return
	end

	state.keyboardNav = false

	for i, tab in ipairs(state.tabs) do
		if tab:contains(x, y) then
			UINavigation.areas.setCategory(state, i, false)
			return
		end
	end

	for _, footerButton in ipairs(state.footerButtons) do
		if footerButton:contains(x, y) then
			footerButton:click(x, y)
			return
		end
	end

	local controls = UINavigation.areas.getControls(state)

	for i, control in ipairs(controls) do
		if control:contains(x, y) then
			state.focusArea = "controls"
			state.controlIndex = i

			if control.change then
				local direction = x < control.x + control.width / 2 and -1 or 1
				control:change(direction)
			elseif control.mousepressed then
				control:mousepressed(x, y)
			end

			return
		end
	end
end

function UINavigation.areas.mousemoved(state, x)
	state.keyboardNav = false

	for _, control in ipairs(UINavigation.areas.getControls(state)) do
		if control.mousemoved then
			control:mousemoved(x)
		end
	end
end

function UINavigation.areas.mousereleased(state)
	state.keyboardNav = false

	for _, control in ipairs(UINavigation.areas.getControls(state)) do
		if control.mousereleased then
			control:mousereleased()
		end
	end
end

return UINavigation

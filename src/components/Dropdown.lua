-- Obsidian Atelier :: Dropdown Component
-- Single & Multi select dropdown with inline search, checkmarks, and smooth expandable tray.

local UserInputService = game:GetService("UserInputService")

local Signal = require("core/Signal")
local Janitor = require("core/Janitor")
local Environment = require("core/Environment")
local Theme = require("core/Theme")
local Icons = require("core/Icons")
local Animator = require("core/Animator")
local Creator = require("core/Creator")

local Dropdown = {}

local function createLockOverlay(parent, janitor)
	local overlay = Creator.New("TextButton", {
		Name = "LockOverlay",
		BackgroundColor3 = Theme.Get("Chassis"),
		BackgroundTransparency = 0.42,
		BorderSizePixel = 0,
		Size = UDim2.fromScale(1, 1),
		Text = "",
		AutoButtonColor = false,
		Visible = false,
		ZIndex = 20,
		Parent = parent,
	})
	Creator.Corner(overlay, 6)
	Theme.Bind(overlay, { BackgroundColor3 = "Chassis" }, janitor)

	local badge = Creator.New("Frame", {
		Name = "LockBadge",
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -10, 0.5, 0),
		AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.fromOffset(0, 20),
		BackgroundColor3 = Theme.Get("Recessed"),
		BorderSizePixel = 0,
		ZIndex = 21,
		Parent = overlay,
	})
	Creator.Corner(badge, 4)
	Creator.Stroke(badge, "Rim", 1, 0)
	Creator.Padding(badge, 0, 6, 0, 6)
	Creator.List(badge, Enum.FillDirection.Horizontal, 4, Enum.HorizontalAlignment.Center, Enum.VerticalAlignment.Center)
	Theme.Bind(badge, { BackgroundColor3 = "Recessed" }, janitor)

	local lockIcon = Icons.Create("lock", {
		Size = UDim2.fromOffset(11, 11),
		ZIndex = 22,
	}, badge)
	Icons.SetColor(lockIcon, Theme.Get("Warning"))
	janitor:Add(Theme.Changed:Connect(function()
		Icons.SetColor(lockIcon, Theme.Get("Warning"))
	end))

	local lockLabel = Creator.New("TextLabel", {
		Name = "Reason",
		AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.fromOffset(0, 14),
		BackgroundTransparency = 1,
		Font = Enum.Font.GothamMedium,
		Text = "Locked",
		TextSize = 10,
		TextTruncate = Enum.TextTruncate.AtEnd,
		TextColor3 = Theme.Get("Warning"),
		ZIndex = 22,
		Parent = badge,
	})
	Theme.Bind(lockLabel, { TextColor3 = "Warning" }, janitor)
	local sizeCap = Creator.New("UISizeConstraint", {
		MaxSize = Vector2.new(220, 20),
		Parent = badge,
	})
	janitor:Add(overlay:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		sizeCap.MaxSize = Vector2.new(math.max(80, overlay.AbsoluteSize.X - 20), 20)
	end))

	return overlay, lockLabel
end

local function isArrayTable(t)
	if type(t) ~= "table" then
		return false
	end
	local count = 0
	for k in pairs(t) do
		if type(k) ~= "number" or k < 1 or math.floor(k) ~= k then
			return false
		end
		count = count + 1
	end
	return count == #t
end

local function copyArray(arr)
	local out = {}
	for i = 1, #arr do
		out[i] = arr[i]
	end
	return out
end

function Dropdown.new(ctx, options)
	options = options or {}
	local janitor = Janitor.new()
	local changedSignal = Signal.new()
	janitor:Add(changedSignal)

	local titleText = tostring(options.Title or "Dropdown")
	local descText = options.Desc and tostring(options.Desc) or nil
	local isMulti = options.Multi == true
	local allowNone = options.AllowNone ~= false
	local placeholder = tostring(options.Placeholder or "Select...")
	local searchableOpt = options.Searchable
	local callback = options.Callback
	local flag = type(options.Flag) == "string" and options.Flag or nil

	local valuesList = {}
	if type(options.Values) == "table" then
		for i = 1, #options.Values do
			valuesList[i] = options.Values[i]
		end
	end

	local function isStructuredOption(opt)
		return type(opt) == "table" and opt.Label ~= nil and opt.Value ~= nil
	end

	local function getOptionLabel(opt)
		if isStructuredOption(opt) then
			return tostring(opt.Label)
		end
		return tostring(opt)
	end

	local function getOptionValue(opt)
		if isStructuredOption(opt) then
			return opt.Value
		end
		return opt
	end

	local function findFirstIndex(val, used)
		if val == nil then
			return nil
		end
		for i = 1, #valuesList do
			if (not used or not used[i]) and getOptionValue(valuesList[i]) == val then
				return i
			end
		end
		return nil
	end

	local selectedIndex = nil
	local selectedSingle = nil
	local selectedIndices = {} -- [rowIndex] = true
	local selectedOrder = {}   -- ordered array of row indices
	local isOpen = false
	local locked = false
	local searchQuery = ""
	local currentBp = "desktop"
	local optionRows = {}
	local rowsDirty = true
	local lastBuiltRowHeight = nil

	local function getSelectedValues()
		local out = {}
		for i = 1, #selectedOrder do
			local idx = selectedOrder[i]
			local raw = valuesList[idx]
			if raw ~= nil then
				table.insert(out, getOptionValue(raw))
			end
		end
		return out
	end

	if ctx and ctx.Window and ctx.Window.Responsive and ctx.Window.Responsive.GetState then
		local rState = ctx.Window.Responsive:GetState()
		if rState and rState.Breakpoint then
			currentBp = rState.Breakpoint
		end
	end

	local function showSearchBar()
		if searchableOpt == true then
			return true
		end
		if searchableOpt == false then
			return false
		end
		return #valuesList >= 6
	end

	local root = Creator.Keycap({
		Name = "Dropdown_" .. titleText,
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		ClipsDescendants = true,
		Parent = ctx and ctx.Parent or nil,
	}, nil, janitor)
	janitor:Add(root)

	local content = Creator.New("Frame", {
		Name = "Content",
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		Parent = root,
	})
	local padding = Creator.Padding(content, 8, 12, 8, 12)
	Creator.List(content, Enum.FillDirection.Vertical, 6, Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Top)

	-- Label header
	local labelGroup = Creator.New("Frame", {
		Name = "LabelGroup",
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		LayoutOrder = 1,
		Parent = content,
	})
	Creator.List(labelGroup, Enum.FillDirection.Vertical, 2, Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Top)

	local titleLabel = Creator.New("TextLabel", {
		Name = "Title",
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 18),
		Font = Enum.Font.GothamMedium,
		Text = titleText,
		TextSize = 13,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
		TextColor3 = Theme.Get("TextPrimary"),
		LayoutOrder = 1,
		Parent = labelGroup,
	})
	Theme.Bind(titleLabel, { TextColor3 = "TextPrimary" }, janitor)

	local descLabel = Creator.New("TextLabel", {
		Name = "Desc",
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		Font = Enum.Font.Gotham,
		Text = descText or "",
		TextSize = 11,
		TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = Theme.Get("TextMuted"),
		Visible = descText ~= nil and descText ~= "",
		LayoutOrder = 2,
		Parent = labelGroup,
	})
	Theme.Bind(descLabel, { TextColor3 = "TextMuted" }, janitor)

	-- Trigger well
	local triggerWell = Creator.Recessed({
		Name = "Trigger",
		Size = UDim2.new(1, 0, 0, 32),
		LayoutOrder = 2,
	}, nil, janitor)
	triggerWell.Parent = content
	local triggerStroke = triggerWell:FindFirstChildOfClass("UIStroke")
	if triggerStroke then
		Theme.Bind(triggerStroke, {
			Color = function(t)
				return isOpen and t.Accent or t.Rim
			end,
		}, janitor)
	end

	local triggerBtn = Creator.New("TextButton", {
		Name = "TriggerButton",
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		Text = "",
		AutoButtonColor = false,
		ZIndex = 3,
		Parent = triggerWell,
	})

	local selectedText = Creator.New("TextLabel", {
		Name = "SelectedText",
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(10, 0),
		Size = UDim2.new(1, -34, 1, 0),
		Font = Enum.Font.GothamMedium,
		Text = placeholder,
		TextSize = 12,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
		TextColor3 = Theme.Get("TextMuted"),
		Parent = triggerWell,
	})

	local chevron = Icons.Create("chevronDown", {
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -9, 0.5, 0),
		Size = UDim2.fromOffset(14, 14),
	}, triggerWell)
	Icons.SetColor(chevron, isOpen and Theme.Get("Accent") or Theme.Get("TextMuted"))
	janitor:Add(Theme.Changed:Connect(function()
		Icons.SetColor(chevron, isOpen and Theme.Get("Accent") or Theme.Get("TextMuted"))
	end))

	-- Expandable option tray
	local tray = Creator.Recessed({
		Name = "Tray",
		Size = UDim2.new(1, 0, 0, 0),
		Visible = false,
		ClipsDescendants = true,
		LayoutOrder = 3,
	}, nil, janitor)
	tray.Parent = content
	Creator.Padding(tray, 6, 6, 6, 6)
	Creator.List(tray, Enum.FillDirection.Vertical, 5, Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Top)

	-- Inline search well
	local searchWell = Creator.New("Frame", {
		Name = "SearchWell",
		BackgroundColor3 = Theme.Get("Chassis"),
		BorderSizePixel = 0,
		Size = UDim2.new(1, 0, 0, 28),
		Visible = showSearchBar(),
		LayoutOrder = 1,
		Parent = tray,
	})
	Creator.Corner(searchWell, 4)
	Creator.Stroke(searchWell, "Rim", 1, 0)
	Theme.Bind(searchWell, { BackgroundColor3 = "Chassis" }, janitor)

	local searchIcon = Icons.Create("search", {
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 8, 0.5, 0),
		Size = UDim2.fromOffset(12, 12),
	}, searchWell)
	Icons.SetColor(searchIcon, Theme.Get("TextDim"))
	janitor:Add(Theme.Changed:Connect(function()
		Icons.SetColor(searchIcon, Theme.Get("TextDim"))
	end))

	local searchBox = Creator.New("TextBox", {
		Name = "SearchBox",
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(26, 0),
		Size = UDim2.new(1, -32, 1, 0),
		Font = Enum.Font.Gotham,
		PlaceholderText = "Search...",
		PlaceholderColor3 = Theme.Get("TextDim"),
		Text = "",
		TextSize = 12,
		ClipsDescendants = true,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = Theme.Get("TextPrimary"),
		ClearTextOnFocus = false,
		Parent = searchWell,
	})
	Theme.Bind(searchBox, {
		TextColor3 = "TextPrimary",
		PlaceholderColor3 = "TextDim",
	}, janitor)

	local optionsScroll = Creator.New("ScrollingFrame", {
		Name = "OptionsScroll",
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Size = UDim2.new(1, 0, 0, 0),
		CanvasSize = UDim2.fromOffset(0, 0),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollBarThickness = 3,
		VerticalScrollBarInset = Enum.ScrollBarInset.ScrollBar,
		ScrollBarImageColor3 = Theme.Get("Rim"),
		LayoutOrder = 2,
		Parent = tray,
	})
	Theme.Bind(optionsScroll, { ScrollBarImageColor3 = "Rim" }, janitor)
	Creator.List(optionsScroll, Enum.FillDirection.Vertical, 2, Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Top)

	local emptyLabel = Creator.New("TextLabel", {
		Name = "EmptyLabel",
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 26),
		Font = Enum.Font.Gotham,
		Text = "No matches",
		TextSize = 11,
		TextColor3 = Theme.Get("TextDim"),
		Visible = false,
		Parent = optionsScroll,
	})
	Theme.Bind(emptyLabel, { TextColor3 = "TextDim" }, janitor)

	local lockOverlay, lockLabel = createLockOverlay(root, janitor)

	local handle = {
		Type = "Dropdown",
		Instance = root,
		Flag = flag,
		Value = isMulti and {} or nil,
	}

	local function getRowHeight()
		return currentBp == "mobile" and 38 or 28
	end

	local function updateTriggerText()
		local hasValue = false
		if isMulti then
			if #selectedOrder > 0 then
				local parts = {}
				for i = 1, #selectedOrder do
					local idx = selectedOrder[i]
					if valuesList[idx] ~= nil then
						table.insert(parts, getOptionLabel(valuesList[idx]))
					end
				end
				if #parts > 0 then
					selectedText.Text = table.concat(parts, ", ")
					hasValue = true
				else
					selectedText.Text = placeholder
				end
			else
				selectedText.Text = placeholder
			end
		else
			if selectedIndex ~= nil and valuesList[selectedIndex] ~= nil then
				selectedText.Text = getOptionLabel(valuesList[selectedIndex])
				hasValue = true
			elseif selectedSingle ~= nil then
				selectedText.Text = tostring(selectedSingle)
				hasValue = true
			else
				selectedText.Text = placeholder
			end
		end
		selectedText.TextColor3 = hasValue and Theme.Get("TextPrimary") or Theme.Get("TextMuted")
	end

	Theme.Bind(selectedText, {
		TextColor3 = function(t)
			local hasValue = isMulti and (#selectedOrder > 0) or (selectedSingle ~= nil)
			return hasValue and t.TextPrimary or t.TextMuted
		end,
	}, janitor)

	local function isOptionSelected(index)
		if isMulti then
			return selectedIndices[index] == true
		end
		return selectedIndex == index
	end

	local function computeTrayHeight()
		local visibleCount = 0
		for i = 1, #optionRows do
			if optionRows[i].Row.Visible then
				visibleCount = visibleCount + 1
			end
		end
		local rowH = getRowHeight()
		local listH = visibleCount == 0 and 26 or (visibleCount * (rowH + 2) - 2)
		local maxScrollH = currentBp == "mobile" and 200 or 160
		local scrollH = math.min(listH, maxScrollH)
		optionsScroll.Size = UDim2.new(1, 0, 0, scrollH)
		local searchH = searchWell.Visible and (searchWell.Size.Y.Offset + 5) or 0
		return 12 + searchH + scrollH
	end

	local function refreshTrayVisuals()
		local rowH = getRowHeight()
		local q = string.lower(searchQuery)
		local anyVisible = false

		for i = 1, #optionRows do
			local entry = optionRows[i]
			local matches = (q == "") or (string.find(string.lower(entry.LabelText), q, 1, true) ~= nil)
			entry.Row.Visible = matches
			entry.Row.Size = UDim2.new(1, 0, 0, rowH)
			if matches then
				anyVisible = true
			end

			local sel = isOptionSelected(entry.Index)
			Animator.Cancel(entry.Row)
			entry.Check.Visible = sel
			entry.Row.BackgroundColor3 = sel and Theme.Get("KeycapActive") or Color3.fromRGB(0, 0, 0)
			entry.Row.BackgroundTransparency = sel and 0 or 1
			entry.Label.TextColor3 = sel and Theme.Get("TextPrimary") or Theme.Get("TextMuted")
			Icons.SetColor(entry.Check, Theme.Get("LedOn"))
		end

		emptyLabel.Visible = not anyVisible
		if isOpen then
			local targetH = computeTrayHeight()
			Animator.Tween(tray, Animator.Presets.Fast, { Size = UDim2.new(1, 0, 0, targetH) })
		end
	end

	local function syncValueField()
		if isMulti then
			handle.Value = getSelectedValues()
		else
			handle.Value = selectedSingle
		end
	end

	local function emitChange()
		syncValueField()
		if isMulti then
			local vals = getSelectedValues()
			local idxs = copyArray(selectedOrder)
			changedSignal:Fire(vals, idxs)
			if callback then
				Environment.SafeCall(callback, copyArray(vals), copyArray(idxs))
			end
		else
			changedSignal:Fire(selectedSingle, selectedIndex)
			if callback then
				Environment.SafeCall(callback, selectedSingle, selectedIndex)
			end
		end
	end

	local function rebuildOptions()
		for i = 1, #optionRows do
			optionRows[i].Row:Destroy()
		end
		optionRows = {}

		local rowH = getRowHeight()
		lastBuiltRowHeight = rowH
		rowsDirty = false
		local showSearch = showSearchBar()
		searchWell.Visible = showSearch
		if not showSearch and searchQuery ~= "" then
			searchQuery = ""
			searchBox.Text = ""
		end

		for i = 1, #valuesList do
			local rowIndex = i
			local optRaw = valuesList[rowIndex]
			local optVal = getOptionValue(optRaw)
			local optLabel = getOptionLabel(optRaw)
			local row = Creator.New("TextButton", {
				Name = "Opt_" .. tostring(rowIndex),
				Size = UDim2.new(1, 0, 0, rowH),
				BackgroundColor3 = Theme.Get("KeycapActive"),
				BackgroundTransparency = 1,
				BorderSizePixel = 0,
				Text = "",
				AutoButtonColor = false,
				LayoutOrder = rowIndex,
				Parent = optionsScroll,
			})
			Creator.Corner(row, 4)

			local check = Icons.Create("check", {
				AnchorPoint = Vector2.new(0, 0.5),
				Position = UDim2.new(0, 8, 0.5, 0),
				Size = UDim2.fromOffset(12, 12),
				Visible = false,
			}, row)
			Icons.SetColor(check, Theme.Get("LedOn"))

			local lbl = Creator.New("TextLabel", {
				Name = "Label",
				BackgroundTransparency = 1,
				Position = UDim2.fromOffset(26, 0),
				Size = UDim2.new(1, -32, 1, 0),
				Font = Enum.Font.GothamMedium,
				Text = optLabel,
				TextSize = 12,
				TextXAlignment = Enum.TextXAlignment.Left,
				TextTruncate = Enum.TextTruncate.AtEnd,
				TextColor3 = Theme.Get("TextMuted"),
				Parent = row,
			})

			row.MouseEnter:Connect(function()
				if UserInputService.TouchEnabled and not UserInputService.MouseEnabled then
					return
				end
				if not isOptionSelected(rowIndex) then
					Animator.Tween(row, Animator.Presets.Fast, {
						BackgroundColor3 = Theme.Get("KeycapHover"),
						BackgroundTransparency = 0,
					})
				end
			end)
			row.MouseLeave:Connect(function()
				if not isOptionSelected(rowIndex) then
					Animator.Tween(row, Animator.Presets.Fast, {
						BackgroundTransparency = 1,
					})
				end
			end)
			row.Activated:Connect(function()
				if locked then
					return
				end
				if isMulti then
					if selectedIndices[rowIndex] then
						selectedIndices[rowIndex] = nil
						for idx = #selectedOrder, 1, -1 do
							if selectedOrder[idx] == rowIndex then
								table.remove(selectedOrder, idx)
							end
						end
					else
						selectedIndices[rowIndex] = true
						table.insert(selectedOrder, rowIndex)
					end
					updateTriggerText()
					refreshTrayVisuals()
					emitChange()
				else
					local changed = true
					if selectedIndex == rowIndex then
						if allowNone then
							selectedIndex = nil
							selectedSingle = nil
						else
							changed = false
						end
					else
						selectedIndex = rowIndex
						selectedSingle = optVal
					end
					updateTriggerText()
					refreshTrayVisuals()
					if changed then
						emitChange()
					end
					handle:Close()
				end
			end)

			optionRows[rowIndex] = {
				Index = rowIndex,
				Value = optVal,
				LabelText = optLabel,
				Row = row,
				Check = check,
				Label = lbl,
			}
		end

		refreshTrayVisuals()
	end

	janitor:Add(Theme.Changed:Connect(function()
		if not rowsDirty then
			refreshTrayVisuals()
		end
	end))

	function handle:Open()
		if locked or isOpen then
			return handle
		end
		if rowsDirty then
			rebuildOptions()
		end
		isOpen = true
		tray.Visible = true
		if triggerStroke then
			Animator.Tween(triggerStroke, Animator.Presets.Fast, { Color = Theme.Get("Accent") })
		end
		Icons.SetColor(chevron, Theme.Get("Accent"))
		Animator.Tween(chevron, Animator.Presets.Fast, { Rotation = 180 })
		local targetH = computeTrayHeight()
		Animator.Tween(tray, Animator.Presets.Smooth, { Size = UDim2.new(1, 0, 0, targetH) })
		return handle
	end

	function handle:Close()
		if not isOpen then
			return handle
		end
		isOpen = false
		if searchBox:IsFocused() then
			searchBox:ReleaseFocus()
		end
		if triggerStroke then
			Animator.Tween(triggerStroke, Animator.Presets.Fast, { Color = Theme.Get("Rim") })
		end
		Icons.SetColor(chevron, Theme.Get("TextMuted"))
		Animator.Tween(chevron, Animator.Presets.Fast, { Rotation = 0 })
		Animator.Tween(tray, Animator.Presets.Fast, { Size = UDim2.new(1, 0, 0, 0) }, function()
			if not isOpen then
				tray.Visible = false
			end
		end)
		return handle
	end

	function handle:Get()
		if isMulti then
			return getSelectedValues()
		end
		return selectedSingle
	end

	function handle:GetIndex()
		if isMulti then
			return copyArray(selectedOrder)
		end
		return selectedIndex
	end

	function handle:SetIndex(idxOrArray, silent)
		if isMulti then
			selectedIndices = {}
			selectedOrder = {}
			if type(idxOrArray) == "table" then
				if isArrayTable(idxOrArray) then
					for i = 1, #idxOrArray do
						local idx = idxOrArray[i]
						if type(idx) == "number" and idx >= 1 and idx <= #valuesList and not selectedIndices[idx] then
							selectedIndices[idx] = true
							table.insert(selectedOrder, idx)
						end
					end
				else
					for idx, on in pairs(idxOrArray) do
						if on == true and type(idx) == "number" and idx >= 1 and idx <= #valuesList and not selectedIndices[idx] then
							selectedIndices[idx] = true
							table.insert(selectedOrder, idx)
						end
					end
					table.sort(selectedOrder)
				end
			elseif type(idxOrArray) == "number" and idxOrArray >= 1 and idxOrArray <= #valuesList then
				selectedIndices[idxOrArray] = true
				table.insert(selectedOrder, idxOrArray)
			end
		else
			if type(idxOrArray) == "number" and idxOrArray >= 1 and idxOrArray <= #valuesList then
				selectedIndex = idxOrArray
				selectedSingle = getOptionValue(valuesList[idxOrArray])
			else
				selectedIndex = nil
				selectedSingle = nil
			end
		end

		syncValueField()
		updateTriggerText()
		refreshTrayVisuals()

		if not silent then
			emitChange()
		end
		return handle
	end

	function handle:Set(val, silent)
		if isMulti then
			selectedIndices = {}
			selectedOrder = {}
			local used = {}
			local function addValue(item)
				local idx = findFirstIndex(item, used)
				if idx then
					used[idx] = true
					selectedIndices[idx] = true
					table.insert(selectedOrder, idx)
				end
			end
			if type(val) == "table" then
				if isArrayTable(val) then
					for i = 1, #val do
						if val[i] ~= nil then
							addValue(val[i])
						end
					end
				else
					for k, v in pairs(val) do
						if v == true then
							addValue(k)
						end
					end
				end
			elseif val ~= nil then
				addValue(val)
			end
		else
			if val == nil then
				selectedIndex = nil
				selectedSingle = nil
			else
				selectedIndex = findFirstIndex(val)
				selectedSingle = val
			end
		end

		syncValueField()
		updateTriggerText()
		refreshTrayVisuals()

		if not silent then
			emitChange()
		end
		return handle
	end

	function handle:SetValues(newValues)
		local prevMulti = isMulti and copyArray(selectedOrder) or nil
		local prevSingleIdx = selectedIndex
		local prevSingleVal = selectedSingle
		local prevValuesList = valuesList

		valuesList = {}
		if type(newValues) == "table" then
			for i = 1, #newValues do
				valuesList[i] = newValues[i]
			end
		end

		-- Reconcile existing selection without matching duplicate names en masse
		if isMulti then
			local newIndices = {}
			local newOrder = {}
			local used = {}
			for i = 1, #prevMulti do
				local oldIdx = prevMulti[i]
				local oldRaw = prevValuesList[oldIdx]
				if oldRaw ~= nil then
					local oldVal = getOptionValue(oldRaw)
					if not used[oldIdx] and valuesList[oldIdx] ~= nil and getOptionValue(valuesList[oldIdx]) == oldVal then
						used[oldIdx] = true
						newIndices[oldIdx] = true
						table.insert(newOrder, oldIdx)
					else
						local matched = findFirstIndex(oldVal, used)
						if matched then
							used[matched] = true
							newIndices[matched] = true
							table.insert(newOrder, matched)
						end
					end
				end
			end
			selectedIndices = newIndices
			selectedOrder = newOrder
		elseif prevSingleVal ~= nil then
			if prevSingleIdx and valuesList[prevSingleIdx] ~= nil and getOptionValue(valuesList[prevSingleIdx]) == prevSingleVal then
				selectedIndex = prevSingleIdx
			else
				selectedIndex = findFirstIndex(prevSingleVal)
				if selectedIndex == nil then
					selectedSingle = nil
				end
			end
		else
			selectedIndex = nil
		end

		if not showSearchBar() and searchQuery ~= "" then
			searchQuery = ""
			searchBox.Text = ""
		end

		syncValueField()
		updateTriggerText()

		if isOpen then
			rebuildOptions()
		else
			if #optionRows > 0 then
				for i = 1, #optionRows do
					optionRows[i].Row:Destroy()
				end
				optionRows = {}
			end
			rowsDirty = true
		end
		return handle
	end

	handle.Refresh = handle.SetValues

	function handle:OnChanged(fn)
		return changedSignal:Connect(fn)
	end

	function handle:SetTitle(str)
		titleText = tostring(str or "")
		titleLabel.Text = titleText
		root.Name = "Dropdown_" .. titleText
		return handle
	end

	function handle:SetDesc(str)
		descText = (str and str ~= "") and tostring(str) or nil
		descLabel.Text = descText or ""
		descLabel.Visible = descText ~= nil
		return handle
	end

	function handle:SetVisible(bool)
		root.Visible = bool == true
		if not bool then
			handle:Close()
		end
		return handle
	end

	function handle:Lock(reason)
		locked = true
		handle:Close()
		lockLabel.Text = (reason and tostring(reason) ~= "") and tostring(reason) or "Locked"
		lockOverlay.Visible = true
		return handle
	end

	function handle:Unlock()
		locked = false
		lockOverlay.Visible = false
		return handle
	end

	function handle:ApplyResponsive(bp, _rState)
		currentBp = bp or "desktop"
		if currentBp == "mobile" then
			padding.PaddingTop = UDim.new(0, 10)
			padding.PaddingBottom = UDim.new(0, 10)
			padding.PaddingLeft = UDim.new(0, 12)
			padding.PaddingRight = UDim.new(0, 12)
			triggerWell.Size = UDim2.new(1, 0, 0, 44)
			searchWell.Size = UDim2.new(1, 0, 0, 34)
		elseif currentBp == "compact" then
			padding.PaddingTop = UDim.new(0, 8)
			padding.PaddingBottom = UDim.new(0, 8)
			padding.PaddingLeft = UDim.new(0, 10)
			padding.PaddingRight = UDim.new(0, 10)
			triggerWell.Size = UDim2.new(1, 0, 0, 34)
			searchWell.Size = UDim2.new(1, 0, 0, 28)
		else
			padding.PaddingTop = UDim.new(0, 8)
			padding.PaddingBottom = UDim.new(0, 8)
			padding.PaddingLeft = UDim.new(0, 12)
			padding.PaddingRight = UDim.new(0, 12)
			triggerWell.Size = UDim2.new(1, 0, 0, 32)
			searchWell.Size = UDim2.new(1, 0, 0, 28)
		end
		if #optionRows > 0 then
			local nextRowH = getRowHeight()
			if lastBuiltRowHeight ~= nextRowH then
				if isOpen then
					lastBuiltRowHeight = nextRowH
					for i = 1, #optionRows do
						optionRows[i].Row.Size = UDim2.new(1, 0, 0, nextRowH)
					end
				else
					rowsDirty = true
				end
			end
		end
		if isOpen then
			refreshTrayVisuals()
		end
		return handle
	end

	function handle:Destroy()
		janitor:Destroy()
	end

	-- Input & Search wiring
	janitor:Add(triggerBtn.Activated:Connect(function()
		if locked then
			return
		end
		if isOpen then
			handle:Close()
		else
			handle:Open()
		end
	end))

	janitor:Add(searchBox:GetPropertyChangedSignal("Text"):Connect(function()
		searchQuery = searchBox.Text
		refreshTrayVisuals()
	end))

	-- Apply initial values & default (option rows are built lazily on first Open)
	local initialVal = options.Default
	if initialVal == nil then
		initialVal = options.Value
	end
	searchWell.Visible = showSearchBar()
	if initialVal ~= nil then
		handle:Set(initialVal, true)
	else
		updateTriggerText()
	end

	handle:ApplyResponsive(currentBp)
	if options.Locked then
		handle:Lock(options.LockReason)
	end

	if flag and ctx and ctx.Window and ctx.Window.RegisterFlag then
		ctx.Window:RegisterFlag(flag, handle)
	end
	if ctx and ctx.Window and ctx.Window.RegisterSearchable then
		ctx.Window:RegisterSearchable({
			Title = titleText,
			Desc = descText or "",
			Tab = ctx.Tab,
			Handle = handle,
		})
	end
	if ctx and ctx.Janitor then
		ctx.Janitor:Add(handle)
	end

	return handle
end

return Dropdown

-- Obsidian Atelier: Section.lua
-- Styled recessed-header collapsible container that hosts UI components.

local Janitor = require("core/Janitor")
local Theme = require("core/Theme")
local Icons = require("core/Icons")
local Animator = require("core/Animator")
local Creator = require("core/Creator")
local Environment = require("core/Environment")

local Toggle = require("components/Toggle")
local Slider = require("components/Slider")
local Dropdown = require("components/Dropdown")
local Button = require("components/Button")
local Input = require("components/Input")
local Keybind = require("components/Keybind")
local Colorpicker = require("components/Colorpicker")
local Display = require("components/Display")

local Section = {}
Section.__index = Section

function Section.new(tab, opts)
	opts = opts or {}
	local self = setmetatable({}, Section)

	self.Tab = tab
	self.Window = tab and tab.Window or nil
	self.Title = opts.Title or "Section"
	self.Icon = opts.Icon
	self.Collapsible = opts.Collapsible == true
	self.Collapsed = self.Collapsible and (opts.Collapsed == true) or false
	self.Column = opts.Column
	self.Visible = true
	self._chromeless = opts._chromeless == true
	self._components = {}
	self._orderCounter = 0
	self._order = opts._order or 0
	self._animToken = 0
	self._destroyed = false

	self.Janitor = Janitor.new()

	local root = Creator.New("Frame", {
		Name = self._chromeless and "DirectControls" or ("Section_" .. tostring(self.Title)),
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundColor3 = self._chromeless and Color3.new(0, 0, 0) or Theme.Get("Chassis"),
		BackgroundTransparency = self._chromeless and 1 or 0,
		BorderSizePixel = 0,
		ClipsDescendants = false,
		LayoutOrder = self._order,
	})
	self.Instance = root
	self.Janitor:Add(root, "Destroy")

	if not self._chromeless then
		Creator.Corner(root, 6)
		Creator.Stroke(root, "Rim", 1, 0.25)
		Theme.Bind(root, { BackgroundColor3 = "Chassis" }, self.Janitor)
		Creator.List(
			root,
			Enum.FillDirection.Vertical,
			0,
			Enum.HorizontalAlignment.Left,
			Enum.VerticalAlignment.Top,
			Enum.SortOrder.LayoutOrder
		)

		-- Recessed header bar
		local header = Creator.New("TextButton", {
			Name = "Header",
			AutoButtonColor = false,
			Text = "",
			Active = self.Collapsible,
			Selectable = self.Collapsible,
			Size = UDim2.new(1, 0, 0, 32),
			BackgroundColor3 = Theme.Get("Recessed"),
			BorderSizePixel = 0,
			LayoutOrder = 1,
		})
		header.Parent = root
		Creator.Corner(header, 6)
		Theme.Bind(header, { BackgroundColor3 = "Recessed" }, self.Janitor)

		-- Square off bottom corners of header with a subtle bottom strip
		local headerSquare = Creator.New("Frame", {
			Name = "BottomCap",
			AnchorPoint = Vector2.new(0, 1),
			Position = UDim2.new(0, 0, 1, 0),
			Size = UDim2.new(1, 0, 0, 6),
			BackgroundColor3 = Theme.Get("Recessed"),
			BorderSizePixel = 0,
			ZIndex = 1,
			Visible = not self.Collapsed,
		})
		headerSquare.Parent = header
		Theme.Bind(headerSquare, { BackgroundColor3 = "Recessed" }, self.Janitor)

		local headerRule = Creator.New("Frame", {
			Name = "Rule",
			AnchorPoint = Vector2.new(0, 1),
			Position = UDim2.new(0, 0, 1, 0),
			Size = UDim2.new(1, 0, 0, 1),
			BackgroundColor3 = Theme.Get("Rim"),
			BackgroundTransparency = 0.25,
			BorderSizePixel = 0,
			ZIndex = 2,
			Visible = not self.Collapsed,
		})
		headerRule.Parent = header
		Theme.Bind(headerRule, { BackgroundColor3 = "Rim" }, self.Janitor)

		local headerContent = Creator.New("Frame", {
			Name = "Content",
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			ZIndex = 3,
		})
		headerContent.Parent = header
		Creator.Padding(headerContent, 0, 10, 0, 10)
		Creator.List(
			headerContent,
			Enum.FillDirection.Horizontal,
			7,
			Enum.HorizontalAlignment.Left,
			Enum.VerticalAlignment.Center,
			Enum.SortOrder.LayoutOrder
		)

		local hasIcon = false
		if self.Icon then
			local ok, iconInst = Environment.SafeCall(function()
				return Icons.Create(self.Icon, {
					Size = UDim2.fromOffset(14, 14),
					Color = Theme.Get("Accent"),
					LayoutOrder = 1,
					ZIndex = 4,
				}, headerContent)
			end)
			if ok and iconInst then
				hasIcon = true
				if iconInst.Parent == nil then
					iconInst.Parent = headerContent
				end
				Environment.SafeCall(function()
					Icons.SetColor(iconInst, Theme.Get("Accent"))
				end)
				self.Janitor:Add(Theme.Changed:Connect(function()
					Environment.SafeCall(function()
						Icons.SetColor(iconInst, Theme.Get("Accent"))
					end)
				end), "Disconnect")
			end
		end

		local rightReserve = self.Collapsible and 20 or 0
		local leftReserve = hasIcon and 21 or 0
		local titleLabel = Creator.New("TextLabel", {
			Name = "Title",
			Size = UDim2.new(1, -(leftReserve + rightReserve), 1, 0),
			BackgroundTransparency = 1,
			Font = Enum.Font.GothamSemibold,
			Text = string.upper(tostring(self.Title)),
			TextSize = 11,
			TextColor3 = Theme.Get("TextMuted"),
			TextXAlignment = Enum.TextXAlignment.Left,
			TextYAlignment = Enum.TextYAlignment.Center,
			TextTruncate = Enum.TextTruncate.AtEnd,
			LayoutOrder = 2,
			ZIndex = 4,
		})
		titleLabel.Parent = headerContent
		Theme.Bind(titleLabel, { TextColor3 = "TextMuted" }, self.Janitor)

		local chevronHolder
		if self.Collapsible then
			chevronHolder = Creator.New("Frame", {
				Name = "Chevron",
				AnchorPoint = Vector2.new(1, 0.5),
				Position = UDim2.new(1, -10, 0.5, 0),
				Size = UDim2.fromOffset(14, 14),
				BackgroundTransparency = 1,
				BorderSizePixel = 0,
				Rotation = self.Collapsed and -90 or 0,
				ZIndex = 4,
			})
			chevronHolder.Parent = header

			local ok, chevInst = Environment.SafeCall(function()
				return Icons.Create("chevronDown", {
					Size = UDim2.fromOffset(14, 14),
					Color = Theme.Get("TextDim"),
					ZIndex = 4,
				}, chevronHolder)
			end)
			if ok and chevInst then
				if chevInst.Parent == nil then
					chevInst.Parent = chevronHolder
				end
				Environment.SafeCall(function()
					Icons.SetColor(chevInst, Theme.Get("TextDim"))
				end)
				self.Janitor:Add(Theme.Changed:Connect(function()
					Environment.SafeCall(function()
						Icons.SetColor(chevInst, Theme.Get("TextDim"))
					end)
				end), "Disconnect")
			end

			self.Janitor:Add(header.Activated:Connect(function()
				self:SetCollapsed(not self.Collapsed)
			end), "Disconnect")

			self.Janitor:Add(header.MouseEnter:Connect(function()
				Animator.Tween(titleLabel, Animator.Presets and Animator.Presets.Fast or TweenInfo.new(0.12), {
					TextColor3 = Theme.Get("TextPrimary"),
				})
			end), "Disconnect")

			self.Janitor:Add(header.MouseLeave:Connect(function()
				Animator.Tween(titleLabel, Animator.Presets and Animator.Presets.Fast or TweenInfo.new(0.12), {
					TextColor3 = Theme.Get("TextMuted"),
				})
			end), "Disconnect")
		end

		self._header = header
		self._headerSquare = headerSquare
		self._headerRule = headerRule
		self._titleLabel = titleLabel
		self._chevron = chevronHolder
	end

	-- Body clipping frame (allows smooth collapse/expand animation)
	local bodyClip = Creator.New("Frame", {
		Name = "BodyClip",
		Size = self.Collapsed and UDim2.new(1, 0, 0, 0) or UDim2.new(1, 0, 0, 0),
		AutomaticSize = self.Collapsed and Enum.AutomaticSize.None or Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ClipsDescendants = self.Collapsed,
		Visible = not self.Collapsed,
		LayoutOrder = 2,
	})
	bodyClip.Parent = root
	self._bodyClip = bodyClip

	local itemsFrame = Creator.New("Frame", {
		Name = "Items",
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
	})
	itemsFrame.Parent = bodyClip
	if not self._chromeless then
		Creator.Padding(itemsFrame, 8, 8, 8, 8)
	end
	local itemsLayout = Creator.List(
		itemsFrame,
		Enum.FillDirection.Vertical,
		6,
		Enum.HorizontalAlignment.Left,
		Enum.VerticalAlignment.Top,
		Enum.SortOrder.LayoutOrder
	)
	self._itemsLayout = itemsLayout
	self._itemsFrame = itemsFrame

	if self.Window and self.Window.Responsive then
		local state = self.Window.Responsive:GetState()
		if state then
			self:ApplyResponsive(state.Breakpoint, state)
		end
	end

	return self
end

function Section:_makeCtx()
	return {
		Parent = self._itemsFrame,
		Window = self.Window,
		Tab = self.Tab,
		Section = self,
		Janitor = self.Janitor,
	}
end

function Section:_registerComponent(handle)
	if not handle then
		return nil
	end
	self._orderCounter = self._orderCounter + 1
	if handle.Instance and handle.Instance:IsA("GuiObject") then
		handle.Instance.LayoutOrder = self._orderCounter
	end
	table.insert(self._components, handle)

	-- Ensure initial responsive state is applied immediately
	if self.Window and self.Window.Responsive and handle.ApplyResponsive then
		local state = self.Window.Responsive:GetState()
		if state then
			Environment.SafeCall(function()
				handle:ApplyResponsive(state.Breakpoint, state)
			end)
		end
	end

	-- Sync active count if a toggle was added already enabled
	if handle.Type == "Toggle" and self.Window and self.Window.UpdateActiveCount then
		self.Window:UpdateActiveCount()
	end

	return handle
end

local function deriveFlag(window, title)
	local raw = tostring(title or "")
	local out = {}
	for word in string.gmatch(raw, "[%w]+") do
		table.insert(out, string.upper(string.sub(word, 1, 1)) .. string.sub(word, 2))
	end
	local base = table.concat(out, "")
	if base == "" then
		return nil
	end
	local function isTaken(name)
		if window and window.Flags and window.Flags[name] ~= nil then
			return true
		end
		if window and window.Lib and window.Lib.Flags and window.Lib.Flags[name] ~= nil then
			return true
		end
		return false
	end
	if not isTaken(base) then
		return base
	end
	local n = 2
	while isTaken(base .. "_" .. tostring(n)) do
		n = n + 1
	end
	return base .. "_" .. tostring(n)
end

function Section:_applyAutoFlag(opts, stateful)
	if not stateful then
		return opts
	end
	if opts.Flag == true or (opts.Flag == nil and self.Window and self.Window._autoFlag) then
		local label = opts.Title or opts.Text
		if label and label ~= "" then
			local cloned = {}
			for k, v in pairs(opts) do
				cloned[k] = v
			end
			cloned.Flag = deriveFlag(self.Window, label)
			return cloned
		end
	end
	return opts
end

function Section:Toggle(optsOrTitle, defaultOrCb, cb)
	local opts
	if type(optsOrTitle) == "table" then
		opts = optsOrTitle
	else
		opts = { Title = tostring(optsOrTitle or "Toggle") }
		if type(defaultOrCb) == "function" then
			opts.Default = false
			opts.Callback = defaultOrCb
		else
			opts.Default = defaultOrCb == true
			opts.Callback = cb
		end
	end
	return self:_registerComponent(Toggle.new(self:_makeCtx(), self:_applyAutoFlag(opts, true)))
end

function Section:Slider(optsOrTitle, minVal, maxVal, defaultOrCb, cb)
	local opts
	if type(optsOrTitle) == "table" then
		opts = optsOrTitle
	else
		opts = {
			Title = tostring(optsOrTitle or "Slider"),
			Min = tonumber(minVal) or 0,
			Max = tonumber(maxVal) or 100,
		}
		if type(defaultOrCb) == "function" then
			opts.Default = opts.Min
			opts.Callback = defaultOrCb
		else
			opts.Default = tonumber(defaultOrCb) or opts.Min
			opts.Callback = cb
		end
	end
	return self:_registerComponent(Slider.new(self:_makeCtx(), self:_applyAutoFlag(opts, true)))
end

function Section:Dropdown(optsOrTitle, values, defaultOrCb, cb)
	local opts
	if type(optsOrTitle) == "table" then
		opts = optsOrTitle
	else
		opts = {
			Title = tostring(optsOrTitle or "Dropdown"),
			Values = type(values) == "table" and values or {},
		}
		if type(defaultOrCb) == "function" then
			opts.Callback = defaultOrCb
		else
			opts.Default = defaultOrCb
			opts.Callback = cb
		end
	end
	return self:_registerComponent(Dropdown.new(self:_makeCtx(), self:_applyAutoFlag(opts, true)))
end

function Section:Button(optsOrTitle, cb, variant)
	local opts
	if type(optsOrTitle) == "table" then
		opts = optsOrTitle
	else
		opts = {
			Title = tostring(optsOrTitle or "Button"),
			Callback = cb,
			Variant = variant,
		}
	end
	return self:_registerComponent(Button.new(self:_makeCtx(), opts))
end

function Section:Input(optsOrTitle, placeholderOrCb, cb)
	local opts
	if type(optsOrTitle) == "table" then
		opts = optsOrTitle
	else
		opts = { Title = tostring(optsOrTitle or "Input") }
		if type(placeholderOrCb) == "function" then
			opts.Callback = placeholderOrCb
		else
			opts.Placeholder = placeholderOrCb
			opts.Callback = cb
		end
	end
	return self:_registerComponent(Input.new(self:_makeCtx(), self:_applyAutoFlag(opts, true)))
end

function Section:Keybind(optsOrTitle, defaultOrCb, cb)
	local opts
	if type(optsOrTitle) == "table" then
		opts = optsOrTitle
	else
		opts = { Title = tostring(optsOrTitle or "Keybind") }
		if type(defaultOrCb) == "function" then
			opts.Callback = defaultOrCb
		else
			opts.Default = defaultOrCb
			opts.Callback = cb
		end
	end
	return self:_registerComponent(Keybind.new(self:_makeCtx(), self:_applyAutoFlag(opts, true)))
end

function Section:Colorpicker(optsOrTitle, defaultOrCb, cb)
	local opts
	if type(optsOrTitle) == "table" then
		opts = optsOrTitle
	else
		opts = { Title = tostring(optsOrTitle or "Color") }
		if type(defaultOrCb) == "function" then
			opts.Callback = defaultOrCb
		else
			opts.Default = defaultOrCb
			opts.Callback = cb
		end
	end
	return self:_registerComponent(Colorpicker.new(self:_makeCtx(), self:_applyAutoFlag(opts, true)))
end

function Section:Paragraph(optsOrTitle, content, variant)
	local opts
	if type(optsOrTitle) == "table" then
		opts = optsOrTitle
	else
		opts = {
			Title = tostring(optsOrTitle or "Note"),
			Content = content ~= nil and tostring(content) or "",
			Variant = variant,
		}
	end
	return self:_registerComponent(Display.Paragraph.new(self:_makeCtx(), opts))
end

function Section:Label(optsOrText, color)
	local opts
	if type(optsOrText) == "table" then
		opts = optsOrText
	else
		opts = {
			Text = tostring(optsOrText or ""),
			Color = color,
		}
	end
	return self:_registerComponent(Display.Label.new(self:_makeCtx(), opts))
end

function Section:Divider(optsOrText)
	local opts
	if type(optsOrText) == "table" then
		opts = optsOrText
	elseif optsOrText ~= nil then
		opts = { Text = tostring(optsOrText) }
	else
		opts = {}
	end
	return self:_registerComponent(Display.Divider.new(self:_makeCtx(), opts))
end

function Section:SetTitle(str)
	self.Title = tostring(str or "")
	if self._titleLabel then
		self._titleLabel.Text = string.upper(self.Title)
	end
end

function Section:SetCollapsed(collapsed, instant)
	if self._chromeless or not self.Collapsible then
		return
	end
	collapsed = collapsed == true
	if self.Collapsed == collapsed and not instant then
		return
	end
	self.Collapsed = collapsed
	self._animToken = (self._animToken or 0) + 1
	local myToken = self._animToken

	Animator.Cancel(self._bodyClip)
	if self._chevron then
		Animator.Cancel(self._chevron)
	end

	local smoothInfo = Animator.Presets and Animator.Presets.Smooth or TweenInfo.new(0.22, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)

	if collapsed then
		if instant then
			self._bodyClip.AutomaticSize = Enum.AutomaticSize.None
			self._bodyClip.ClipsDescendants = true
			self._bodyClip.Size = UDim2.new(1, 0, 0, 0)
			self._bodyClip.Visible = false
			if self._chevron then
				self._chevron.Rotation = -90
			end
			if self._headerSquare then
				self._headerSquare.Visible = false
			end
			if self._headerRule then
				self._headerRule.Visible = false
			end
			return
		end

		local startH = self._bodyClip.AbsoluteSize.Y
		if startH <= 0 then
			startH = self._itemsFrame.AbsoluteSize.Y
		end
		self._bodyClip.AutomaticSize = Enum.AutomaticSize.None
		self._bodyClip.ClipsDescendants = true
		self._bodyClip.Size = UDim2.new(1, 0, 0, startH)

		if self._chevron then
			Animator.Tween(self._chevron, smoothInfo, { Rotation = -90 })
		end

		Animator.Tween(self._bodyClip, smoothInfo, {
			Size = UDim2.new(1, 0, 0, 0),
		}, function(playbackState)
			if playbackState == Enum.PlaybackState.Cancelled or self._animToken ~= myToken then
				return
			end
			if self.Collapsed and not self._destroyed and self._bodyClip then
				self._bodyClip.Visible = false
				if self._headerSquare then
					self._headerSquare.Visible = false
				end
				if self._headerRule then
					self._headerRule.Visible = false
				end
			end
		end)
	else
		if self._headerSquare then
			self._headerSquare.Visible = true
		end
		if self._headerRule then
			self._headerRule.Visible = true
		end
		local startH = self._bodyClip.Visible and self._bodyClip.AbsoluteSize.Y or 0
		self._bodyClip.Visible = true

		if instant then
			self._bodyClip.ClipsDescendants = false
			self._bodyClip.AutomaticSize = Enum.AutomaticSize.Y
			self._bodyClip.Size = UDim2.new(1, 0, 0, 0)
			if self._chevron then
				self._chevron.Rotation = 0
			end
			return
		end

		local padH = self._chromeless and 0 or 16
		local layoutH = (self._itemsLayout and self._itemsLayout.AbsoluteContentSize.Y > 0)
			and (self._itemsLayout.AbsoluteContentSize.Y + padH)
			or 0
		local targetH = layoutH
		if targetH <= 0 then
			targetH = self._itemsFrame.AbsoluteSize.Y
		end
		if targetH <= 0 then
			targetH = #self._components * 40 + padH
		end
		self._bodyClip.AutomaticSize = Enum.AutomaticSize.None
		self._bodyClip.ClipsDescendants = true
		self._bodyClip.Size = UDim2.new(1, 0, 0, startH)

		if self._chevron then
			Animator.Tween(self._chevron, smoothInfo, { Rotation = 0 })
		end

		Animator.Tween(self._bodyClip, smoothInfo, {
			Size = UDim2.new(1, 0, 0, targetH),
		}, function(playbackState)
			if playbackState == Enum.PlaybackState.Cancelled or self._animToken ~= myToken then
				return
			end
			if not self.Collapsed and not self._destroyed and self._bodyClip then
				self._bodyClip.ClipsDescendants = false
				self._bodyClip.AutomaticSize = Enum.AutomaticSize.Y
				self._bodyClip.Size = UDim2.new(1, 0, 0, 0)
			end
		end)
	end
end

function Section:SetVisible(visible)
	self.Visible = visible == true
	if self.Instance then
		self.Instance.Visible = self.Visible
	end
end

function Section:GetEstimatedHeight()
	if not self.Visible then
		return 0
	end
	if self.Collapsed then
		return 34
	end
	local absH = self._itemsFrame and self._itemsFrame.AbsoluteSize.Y or 0
	if absH > 0 then
		return absH + (self._chromeless and 0 or 32)
	end
	return (self._chromeless and 0 or 48) + (#self._components * 42)
end

function Section:GetComponents()
	return self._components
end

function Section:ApplyResponsive(bp, state)
	if self._destroyed then
		return
	end
	if self._header then
		self._header.Size = UDim2.new(1, 0, 0, bp == "mobile" and 38 or 32)
	end
	for _, comp in ipairs(self._components) do
		if comp and comp.ApplyResponsive then
			Environment.SafeCall(function()
				comp:ApplyResponsive(bp, state)
			end)
		end
	end
end

function Section:Destroy()
	if self._destroyed then
		return
	end
	self._destroyed = true

	local deadHandles = {}
	for _, comp in ipairs(self._components) do
		if comp then
			deadHandles[comp] = true
			if comp.Flag and self.Window then
				if self.Window.Flags and self.Window.Flags[comp.Flag] == comp then
					self.Window.Flags[comp.Flag] = nil
				end
				if self.Window.Lib and self.Window.Lib.Flags and self.Window.Lib.Flags[comp.Flag] == comp then
					self.Window.Lib.Flags[comp.Flag] = nil
				end
			end
			if comp.Destroy then
				Environment.SafeCall(function()
					comp:Destroy()
				end)
			end
		end
	end
	table.clear(self._components)

	if self.Window and self.Window._searchables then
		local searchables = self.Window._searchables
		for i = #searchables, 1, -1 do
			local entry = searchables[i]
			if entry and deadHandles[entry.Handle] then
				table.remove(searchables, i)
			end
		end
	end

	if self.Tab and self.Tab._sections then
		local list = self.Tab._sections
		for i = #list, 1, -1 do
			if list[i] == self then
				table.remove(list, i)
				break
			end
		end
		if self.Tab._implicitSection == self then
			self.Tab._implicitSection = nil
		end
	end

	self.Janitor:Destroy()
	self.Instance = nil

	if self.Window and not self.Window._destroyed and self.Window.UpdateActiveCount then
		self.Window:UpdateActiveCount()
	end
end

return Section

-- Obsidian Atelier: Tab.lua
-- Adaptive scrolling tab page: 2-column balanced desktop / 1-column compact & mobile.

local RunService = game:GetService("RunService")

local Janitor = require("core/Janitor")
local Theme = require("core/Theme")
local Animator = require("core/Animator")
local Creator = require("core/Creator")
local Environment = require("core/Environment")
local Section = require("shell/Section")

local Tab = {}
Tab.__index = Tab

function Tab.new(window, opts)
	opts = opts or {}
	local self = setmetatable({}, Tab)

	self.Window = window
	self.Title = opts.Title or "Tab"
	self.Icon = opts.Icon
	self.Badge = opts.Badge
	self.Visible = true
	self.Selected = false
	self._order = opts._order or 0
	self._sections = {}
	self._sectionCounter = 0
	self._implicitSection = nil
	self._columns = 2
	self._reflowInitialized = false
	self._destroyed = false

	self.Janitor = Janitor.new()

	local page = Creator.New("ScrollingFrame", {
		Name = "TabPage_" .. tostring(self.Title),
		Size = UDim2.fromScale(1, 1),
		CanvasSize = UDim2.fromOffset(0, 0),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollBarThickness = 4,
		VerticalScrollBarInset = Enum.ScrollBarInset.ScrollBar,
		ScrollBarImageColor3 = Theme.Get("Rim"),
		ScrollBarImageTransparency = 0.2,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Visible = false,
		ClipsDescendants = true,
	})
	self.Page = page
	self.Instance = page
	self.Janitor:Add(page, "Destroy")
	Theme.Bind(page, { ScrollBarImageColor3 = "Rim" }, self.Janitor)

	if window and window._contentContainer then
		page.Parent = window._contentContainer
	end

	-- Wrapper Frame keeps UIPadding inside a regular Frame so ScrollingFrame
	-- does not shift Scale=1 children past the right edge.
	local canvasWrap = Creator.New("Frame", {
		Name = "CanvasWrap",
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ClipsDescendants = false,
	})
	canvasWrap.Parent = page
	self._canvasWrap = canvasWrap

	local pagePad = Creator.Padding(canvasWrap, 12, 12, 12, 12)
	self._pagePad = pagePad

	-- Single-column flow container (used for compact, landscape, and mobile)
	local singleCol = Creator.New("Frame", {
		Name = "SingleColumn",
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Visible = false,
	})
	singleCol.Parent = canvasWrap
	Creator.List(
		singleCol,
		Enum.FillDirection.Vertical,
		10,
		Enum.HorizontalAlignment.Left,
		Enum.VerticalAlignment.Top,
		Enum.SortOrder.LayoutOrder
	)
	self._singleCol = singleCol

	-- Two-column balanced container (used for desktop)
	local twoCol = Creator.New("Frame", {
		Name = "TwoColumn",
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Visible = true,
	})
	twoCol.Parent = canvasWrap
	self._twoCol = twoCol

	local leftCol = Creator.New("Frame", {
		Name = "LeftColumn",
		Size = UDim2.new(0.5, -5, 0, 0),
		Position = UDim2.fromScale(0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
	})
	leftCol.Parent = twoCol
	Creator.List(
		leftCol,
		Enum.FillDirection.Vertical,
		10,
		Enum.HorizontalAlignment.Left,
		Enum.VerticalAlignment.Top,
		Enum.SortOrder.LayoutOrder
	)
	self._leftCol = leftCol

	local rightCol = Creator.New("Frame", {
		Name = "RightColumn",
		Size = UDim2.new(0.5, -5, 0, 0),
		Position = UDim2.new(0.5, 5, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
	})
	rightCol.Parent = twoCol
	Creator.List(
		rightCol,
		Enum.FillDirection.Vertical,
		10,
		Enum.HorizontalAlignment.Left,
		Enum.VerticalAlignment.Top,
		Enum.SortOrder.LayoutOrder
	)
	self._rightCol = rightCol

	if window and window.Responsive then
		local state = window.Responsive:GetState()
		if state then
			self:ApplyResponsive(state.Breakpoint, state)
		end
	end

	return self
end

function Tab:_hasOnlyImplicitSection()
	local count = 0
	for _, sec in ipairs(self._sections) do
		if sec and not sec._destroyed then
			count = count + 1
			if not sec._chromeless then
				return false
			end
		end
	end
	return count == 1
end

function Tab:_reflowColumns(columns)
	columns = (columns == 2) and 2 or 1
	local useSingle = (columns == 1) or self:_hasOnlyImplicitSection()
	if self._reflowInitialized and self._columns == columns and self._usingSingle == useSingle then
		return
	end
	self._reflowInitialized = true
	self._columns = columns
	self._usingSingle = useSingle

	if not useSingle then
		self._singleCol.Visible = false
		self._twoCol.Visible = true

		local leftWeight = 0
		local rightWeight = 0

		for _, sec in ipairs(self._sections) do
			if sec and sec.Instance then
				local targetCol
				local weight = sec:GetEstimatedHeight()
				if sec.Visible and weight <= 0 then
					weight = 60
				end

				if sec.Column == 1 then
					targetCol = self._leftCol
					leftWeight = leftWeight + weight
				elseif sec.Column == 2 then
					targetCol = self._rightCol
					rightWeight = rightWeight + weight
				elseif leftWeight <= rightWeight then
					targetCol = self._leftCol
					leftWeight = leftWeight + weight
				else
					targetCol = self._rightCol
					rightWeight = rightWeight + weight
				end

				sec.Instance.Parent = targetCol
				sec.Instance.LayoutOrder = sec._order
			end
		end
	else
		self._twoCol.Visible = false
		self._singleCol.Visible = true

		for _, sec in ipairs(self._sections) do
			if sec and sec.Instance then
				sec.Instance.Parent = self._singleCol
				sec.Instance.LayoutOrder = sec._order
			end
		end
	end
end

function Tab:_placeSection(sec)
	if not sec or not sec.Instance then
		return
	end
	sec.Instance.LayoutOrder = sec._order

	if self._columns == 1 or self:_hasOnlyImplicitSection() then
		self._usingSingle = true
		self._twoCol.Visible = false
		self._singleCol.Visible = true
		sec.Instance.Parent = self._singleCol
		return
	end

	-- Transition out of single-column implicit mode when an explicit section arrives
	if self._usingSingle then
		self:_reflowColumns(self._columns)
		return
	end

	if sec.Column == 1 then
		sec.Instance.Parent = self._leftCol
		return
	elseif sec.Column == 2 then
		sec.Instance.Parent = self._rightCol
		return
	end

	local leftWeight = 0
	local rightWeight = 0
	for _, existing in ipairs(self._sections) do
		if existing ~= sec and existing.Instance then
			local w = existing:GetEstimatedHeight()
			if existing.Instance.Parent == self._leftCol then
				leftWeight = leftWeight + w
			elseif existing.Instance.Parent == self._rightCol then
				rightWeight = rightWeight + w
			end
		end
	end

	sec.Instance.Parent = (leftWeight <= rightWeight) and self._leftCol or self._rightCol
end

function Tab:Section(optsOrTitle, icon, column)
	local opts = {}
	if type(optsOrTitle) == "string" then
		opts = {
			Title = optsOrTitle,
			Icon = icon,
			Column = column,
		}
	elseif type(optsOrTitle) == "table" then
		for k, v in pairs(optsOrTitle) do
			opts[k] = v
		end
	end
	self._sectionCounter = self._sectionCounter + 1
	opts._order = opts._order or self._sectionCounter

	local sec = Section.new(self, opts)
	table.insert(self._sections, sec)
	self:_placeSection(sec)
	return sec
end

function Tab:_ensureImplicitSection()
	if self._implicitSection and not self._implicitSection._destroyed then
		return self._implicitSection
	end
	self._implicitSection = self:Section({
		Title = self.Title,
		_chromeless = true,
	})
	return self._implicitSection
end

-- Direct component factory methods (delegate into implicit chromeless section)
function Tab:Toggle(...)
	return self:_ensureImplicitSection():Toggle(...)
end

function Tab:Slider(...)
	return self:_ensureImplicitSection():Slider(...)
end

function Tab:Dropdown(...)
	return self:_ensureImplicitSection():Dropdown(...)
end

function Tab:Button(...)
	return self:_ensureImplicitSection():Button(...)
end

function Tab:Input(...)
	return self:_ensureImplicitSection():Input(...)
end

function Tab:Keybind(...)
	return self:_ensureImplicitSection():Keybind(...)
end

function Tab:Colorpicker(...)
	return self:_ensureImplicitSection():Colorpicker(...)
end

function Tab:Paragraph(...)
	return self:_ensureImplicitSection():Paragraph(...)
end

function Tab:Label(...)
	return self:_ensureImplicitSection():Label(...)
end

function Tab:Divider(...)
	return self:_ensureImplicitSection():Divider(...)
end

function Tab:Select()
	if self.Window and self.Window.SelectTab then
		self.Window:SelectTab(self)
	end
end

function Tab:SetVisible(visible)
	self.Visible = visible == true
	if self.Window and self.Window._updateTabVisuals then
		self.Window:_updateTabVisuals(self)
	end
	if self.Window and self.Window._layoutMobileTabWidths then
		self.Window:_layoutMobileTabWidths()
	end
	if not self.Visible and self.Selected and self.Window and self.Window._selectFirstVisibleTab then
		self.Window:_selectFirstVisibleTab(self)
	elseif self.Visible and self.Window and self.Window._selectedTab == nil and self.Window.SelectTab then
		self.Window:SelectTab(self)
	end
end

function Tab:SetTitle(str)
	self.Title = tostring(str or "")
	if self.Page then
		self.Page.Name = "TabPage_" .. self.Title
	end
	if self.Window and self.Window._updateTabVisuals then
		self.Window:_updateTabVisuals(self)
	end
end

function Tab:SetBadge(badge)
	self.Badge = badge
	if self.Window and self.Window._updateTabVisuals then
		self.Window:_updateTabVisuals(self)
	end
end

function Tab:ScrollToComponent(handle)
	if not handle or not handle.Instance or not self.Page then
		return
	end
	local inst = handle.Instance
	task.spawn(function()
		RunService.Heartbeat:Wait()
		if self._destroyed or not self.Page or not inst or not inst.Parent then
			return
		end
		-- Expand collapsed parent section if needed
		local expanded = false
		for _, sec in ipairs(self._sections) do
			if sec.Collapsed and sec.Instance and inst:IsDescendantOf(sec.Instance) then
				sec:SetCollapsed(false, true)
				expanded = true
			end
		end
		if expanded then
			RunService.Heartbeat:Wait()
		end
		if self._destroyed or not self.Page or not inst or not inst.Parent then
			return
		end
		local pageTop = self.Page.AbsolutePosition.Y
		local itemTop = inst.AbsolutePosition.Y
		local rawY = (itemTop - pageTop) + self.Page.CanvasPosition.Y - 24
		local maxY = math.max(0, self.Page.AbsoluteCanvasSize.Y - self.Page.AbsoluteWindowSize.Y)
		local targetY = math.clamp(rawY, 0, maxY)
		Animator.Tween(self.Page, Animator.Presets and Animator.Presets.Smooth or TweenInfo.new(0.22), {
			CanvasPosition = Vector2.new(0, targetY),
		})
	end)
end

function Tab:GetSections()
	return self._sections
end

function Tab:ApplyResponsive(bp, state)
	if self._destroyed then
		return
	end
	local cols = (state and state.ContentColumns) or (bp == "desktop" and 2 or 1)

	if self._pagePad then
		if bp == "mobile" then
			self._pagePad.PaddingTop = UDim.new(0, 8)
			self._pagePad.PaddingRight = UDim.new(0, 8)
			self._pagePad.PaddingBottom = UDim.new(0, 12)
			self._pagePad.PaddingLeft = UDim.new(0, 8)
		elseif bp == "compact" then
			self._pagePad.PaddingTop = UDim.new(0, 10)
			self._pagePad.PaddingRight = UDim.new(0, 10)
			self._pagePad.PaddingBottom = UDim.new(0, 10)
			self._pagePad.PaddingLeft = UDim.new(0, 10)
		else
			self._pagePad.PaddingTop = UDim.new(0, 12)
			self._pagePad.PaddingRight = UDim.new(0, 12)
			self._pagePad.PaddingBottom = UDim.new(0, 12)
			self._pagePad.PaddingLeft = UDim.new(0, 12)
		end
	end

	if self.Page then
		self.Page.ScrollBarThickness = bp == "mobile" and 3 or 4
	end

	self:_reflowColumns(cols)

	for _, sec in ipairs(self._sections) do
		if sec and sec.ApplyResponsive then
			Environment.SafeCall(function()
				sec:ApplyResponsive(bp, state)
			end)
		end
	end
end

function Tab:Destroy()
	if self._destroyed then
		return
	end
	self._destroyed = true

	if self.Window and self.Window._removeTab then
		self.Window:_removeTab(self)
	end

	for i = #self._sections, 1, -1 do
		local sec = self._sections[i]
		if sec and sec.Destroy then
			Environment.SafeCall(function()
				sec:Destroy()
			end)
		end
	end
	table.clear(self._sections)
	self._implicitSection = nil

	self.Janitor:Destroy()
	self.Page = nil
	self.Instance = nil
end

return Tab

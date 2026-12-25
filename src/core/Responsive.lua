-- Responsive: Viewport breakpoints, safe clamping, and mouse/touch drag & resize controllers

local Environment = require("core/Environment")
local Janitor = require("core/Janitor")
local Signal = require("core/Signal")

local Responsive = {}
Responsive.__index = Responsive

local function _getViewportSize()
	local cam = Environment.GetCamera()
	if cam then
		local ok, vp = pcall(function()
			return cam.ViewportSize
		end)
		if ok and typeof(vp) == "Vector2" and vp.X > 0 and vp.Y > 0 then
			return vp
		end
	end
	return Vector2.new(1280, 720)
end

local function _getGuiInset()
	local guiService = Environment.GetService("GuiService")
	if guiService then
		local ok, topLeft = pcall(function()
			local tl = guiService:GetGuiInset()
			return tl
		end)
		if ok and typeof(topLeft) == "Vector2" then
			return topLeft
		end
	end
	return Vector2.new(0, 0)
end

local function _toVector2Size(val, fallback)
	if val == nil then
		return fallback
	end
	if typeof(val) == "Vector2" then
		return val
	end
	if typeof(val) == "UDim2" then
		return Vector2.new(val.X.Offset, val.Y.Offset)
	end
	if type(val) == "table" then
		return Vector2.new(tonumber(val.X or val[1]) or fallback.X, tonumber(val.Y or val[2]) or fallback.Y)
	end
	return fallback
end

local function _isPointerInput(input)
	return input.UserInputType == Enum.UserInputType.MouseButton1
		or input.UserInputType == Enum.UserInputType.Touch
end

local function _isMoveInput(input)
	return input.UserInputType == Enum.UserInputType.MouseMovement
		or input.UserInputType == Enum.UserInputType.Touch
end

local function _classifyBreakpoint(width, height)
	local isLandscapeCompact = (height <= 360 and width >= 400)
	local bp
	if width < 400 then
		bp = "mobile"
	elseif width < 560 or height <= 360 then
		bp = "compact"
	else
		bp = "desktop"
	end
	return bp, isLandscapeCompact
end

function Responsive.new(externalJanitor)
	local self = setmetatable({
		_janitor = Janitor.new(),
		_changed = Signal.new(),
		_state = nil,
		_lastWinWidth = nil,
		_lastWinHeight = nil,
		_destroyed = false,
	}, Responsive)

	self._janitor:Add(self._changed, "Destroy")
	self:_bindViewportSignals()
	self:Evaluate()

	if externalJanitor and type(externalJanitor.Add) == "function" then
		externalJanitor:Add(self, "Destroy")
	end

	return self
end

function Responsive:_bindCamera(cam)
	self._janitor:Remove("cameraViewport")
	if not cam then
		return
	end
	local ok, sig = pcall(function()
		return cam:GetPropertyChangedSignal("ViewportSize")
	end)
	if ok and sig then
		local conn = sig:Connect(function()
			self:Evaluate(self._lastWinWidth, self._lastWinHeight)
		end)
		self._janitor:Add(conn, "Disconnect", "cameraViewport")
	end
end

function Responsive:_bindViewportSignals()
	self:_bindCamera(Environment.GetCamera())

	local ws = Environment.GetService("Workspace") or workspace
	if ws then
		local ok, sig = pcall(function()
			return ws:GetPropertyChangedSignal("CurrentCamera")
		end)
		if ok and sig then
			local conn = sig:Connect(function()
				self:_bindCamera(Environment.GetCamera())
				self:Evaluate(self._lastWinWidth, self._lastWinHeight)
			end)
			self._janitor:Add(conn, "Disconnect", "cameraChanged")
		end
	end
end

function Responsive:Evaluate(winWidth, winHeight)
	if self._destroyed then
		return self._state
	end

	local vp = _getViewportSize()
	local inset = _getGuiInset()

	if winWidth ~= nil then
		self._lastWinWidth = winWidth
	end
	if winHeight ~= nil then
		self._lastWinHeight = winHeight
	end

	local width = tonumber(winWidth) or tonumber(self._lastWinWidth) or vp.X
	local height = tonumber(winHeight) or tonumber(self._lastWinHeight) or math.max(1, vp.Y - inset.Y)
	local bp, isLandscapeCompact = _classifyBreakpoint(width, height)
	local isMobileDevice = Environment.IsMobileDevice()

	local prev = self._state
	local nextState = {
		Breakpoint = bp,
		Width = width,
		Height = height,
		ViewportSize = vp,
		GuiInset = inset,
		IsLandscapeCompact = isLandscapeCompact,
		IsMobileDevice = isMobileDevice,
		TouchRowHeight = (bp == "mobile") and 44 or 36,
		ContentColumns = (bp == "desktop") and 2 or 1,
	}

	self._state = nextState

	local changed = prev == nil
		or prev.Breakpoint ~= nextState.Breakpoint
		or prev.Width ~= nextState.Width
		or prev.Height ~= nextState.Height
		or prev.IsLandscapeCompact ~= nextState.IsLandscapeCompact
		or prev.TouchRowHeight ~= nextState.TouchRowHeight
		or prev.ContentColumns ~= nextState.ContentColumns
		or prev.ViewportSize ~= nextState.ViewportSize

	if changed and prev ~= nil then
		self._changed:Fire(nextState, prev)
	end

	return nextState
end

function Responsive:GetState()
	if not self._state then
		return self:Evaluate()
	end
	return self._state
end

function Responsive:OnChanged(fn)
	return self._changed:Connect(fn)
end

function Responsive:ComputeWindowSize(desiredSize, minSize, maxSize)
	local vp = _getViewportSize()
	local inset = _getGuiInset()

	local safeMarginX = (vp.X < 560) and 12 or 24
	local safeMarginY = (vp.Y < 480) and 12 or 24
	local availW = math.max(160, vp.X - safeMarginX * 2)
	local availH = math.max(160, vp.Y - inset.Y - safeMarginY * 2)

	local desired = _toVector2Size(desiredSize, Vector2.new(620, 440))
	local minV = _toVector2Size(minSize, Vector2.new(280, 220))
	local maxV = _toVector2Size(maxSize, Vector2.new(availW, availH))

	-- Never exceed available viewport even if minSize is larger than screen
	local effMaxW = math.min(maxV.X, availW)
	local effMaxH = math.min(maxV.Y, availH)
	local effMinW = math.min(minV.X, effMaxW)
	local effMinH = math.min(minV.Y, effMaxH)

	local w = math.clamp(desired.X, effMinW, effMaxW)
	local h = math.clamp(desired.Y, effMinH, effMaxH)
	return UDim2.fromOffset(math.round(w), math.round(h))
end

function Responsive:ClampPosition(posUDim2, absSize, anchorPoint, ignoreGuiInset)
	local vp = _getViewportSize()
	local inset = _getGuiInset()
	local size = _toVector2Size(absSize, Vector2.new(0, 0))
	local anchor = (typeof(anchorPoint) == "Vector2") and anchorPoint or Vector2.new(0, 0)

	local useInset = ignoreGuiInset
	if useInset == nil then
		useInset = true
	end

	local rawX = posUDim2.X.Scale * vp.X + posUDim2.X.Offset
	local rawY = posUDim2.Y.Scale * vp.Y + posUDim2.Y.Offset

	local topLeftX = rawX - size.X * anchor.X
	local topLeftY = rawY - size.Y * anchor.Y

	local minX = 0
	local maxX = math.max(0, vp.X - size.X)
	local minY = useInset and math.min(inset.Y, math.max(0, vp.Y - size.Y)) or 0
	local maxH = useInset and vp.Y or math.max(0, vp.Y - inset.Y)
	local maxY = math.max(minY, maxH - size.Y)

	local clampedTopLeftX = math.clamp(topLeftX, minX, maxX)
	local clampedTopLeftY = math.clamp(topLeftY, minY, maxY)

	return UDim2.fromOffset(
		math.round(clampedTopLeftX + size.X * anchor.X),
		math.round(clampedTopLeftY + size.Y * anchor.Y)
	)
end

local function _usesIgnoreGuiInset(inst)
	if not inst then
		return true
	end
	local ok, sg = pcall(function()
		return inst:FindFirstAncestorOfClass("ScreenGui")
	end)
	if ok and sg then
		local okProp, val = pcall(function()
			return sg.IgnoreGuiInset
		end)
		if okProp then
			return val == true
		end
	end
	return true
end

function Responsive:MakeDraggable(handle, target, externalJanitor, onDragEnd)
	local uis = Environment.GetService("UserInputService")
	if not handle or not target or not uis then
		return nil
	end

	local localJanitor = Janitor.new()
	local dragging = false
	local activeInput = nil
	local dragStart = nil
	local startPos = nil
	local activeChangedConn = nil
	local activeEndedConn = nil
	local activeFocusConn = nil
	local activeStateConn = nil

	local function disconnectActive()
		if activeChangedConn then
			activeChangedConn:Disconnect()
			activeChangedConn = nil
		end
		if activeEndedConn then
			activeEndedConn:Disconnect()
			activeEndedConn = nil
		end
		if activeFocusConn then
			activeFocusConn:Disconnect()
			activeFocusConn = nil
		end
		if activeStateConn then
			activeStateConn:Disconnect()
			activeStateConn = nil
		end
	end

	local function finishDrag()
		if not dragging then
			return
		end
		dragging = false
		activeInput = nil
		disconnectActive()
		if type(onDragEnd) == "function" then
			pcall(onDragEnd, target.Position)
		end
	end

	local beganConn = handle.InputBegan:Connect(function(input)
		if dragging or not _isPointerInput(input) then
			return
		end
		dragging = true
		activeInput = input
		dragStart = input.Position
		startPos = target.Position
		disconnectActive()
		activeChangedConn = uis.InputChanged:Connect(function(moveInput)
			if not dragging or not _isMoveInput(moveInput) then
				return
			end
			if activeInput and activeInput.UserInputType == Enum.UserInputType.Touch and moveInput ~= activeInput then
				return
			end
			local delta = moveInput.Position - dragStart
			local parent = target.Parent
			local refSize = (parent and parent:IsA("GuiBase2d")) and parent.AbsoluteSize or _getViewportSize()
			local baseX = startPos.X.Scale * refSize.X + startPos.X.Offset + delta.X
			local baseY = startPos.Y.Scale * refSize.Y + startPos.Y.Offset + delta.Y
			target.Position = self:ClampPosition(UDim2.fromOffset(baseX, baseY), target.AbsoluteSize, target.AnchorPoint, _usesIgnoreGuiInset(target))
		end)
		activeEndedConn = uis.InputEnded:Connect(function(endInput)
			if not dragging then
				return
			end
			if endInput == activeInput or (endInput.UserInputType == Enum.UserInputType.MouseButton1 and activeInput and activeInput.UserInputType == Enum.UserInputType.MouseButton1) then
				finishDrag()
			end
		end)
		pcall(function()
			activeFocusConn = uis.WindowFocusReleased:Connect(finishDrag)
		end)
		pcall(function()
			activeStateConn = input:GetPropertyChangedSignal("UserInputState"):Connect(function()
				local s = input.UserInputState
				if s == Enum.UserInputState.End or s == Enum.UserInputState.Cancel then
					finishDrag()
				end
			end)
		end)
	end)

	localJanitor:Add(beganConn, "Disconnect")
	localJanitor:Add(disconnectActive)

	if externalJanitor and type(externalJanitor.Add) == "function" then
		externalJanitor:Add(localJanitor, "Destroy")
	else
		self._janitor:Add(localJanitor, "Destroy")
	end

	return localJanitor
end

function Responsive:MakeResizable(grip, target, minSize, maxSize, onResize, externalJanitor)
	local uis = Environment.GetService("UserInputService")
	if not grip or not target or not uis then
		return nil
	end

	local localJanitor = Janitor.new()
	local resizing = false
	local activeInput = nil
	local startPointer = nil
	local startAbsSize = nil
	local startRelTopLeft = nil
	local activeChangedConn = nil
	local activeEndedConn = nil
	local activeFocusConn = nil
	local activeStateConn = nil

	local function disconnectActive()
		if activeChangedConn then
			activeChangedConn:Disconnect()
			activeChangedConn = nil
		end
		if activeEndedConn then
			activeEndedConn:Disconnect()
			activeEndedConn = nil
		end
		if activeFocusConn then
			activeFocusConn:Disconnect()
			activeFocusConn = nil
		end
		if activeStateConn then
			activeStateConn:Disconnect()
			activeStateConn = nil
		end
	end

	local function finishResize()
		if not resizing then
			return
		end
		resizing = false
		activeInput = nil
		disconnectActive()
	end

	local minV = _toVector2Size(minSize, Vector2.new(280, 220))
	local maxV = _toVector2Size(maxSize, Vector2.new(1200, 900))

	local beganConn = grip.InputBegan:Connect(function(input)
		if resizing or not _isPointerInput(input) then
			return
		end
		resizing = true
		activeInput = input
		startPointer = input.Position
		startAbsSize = target.AbsoluteSize
		local parent = target.Parent
		local parentPos = (parent and parent:IsA("GuiBase2d")) and parent.AbsolutePosition or Vector2.new(0, 0)
		startRelTopLeft = target.AbsolutePosition - parentPos
		disconnectActive()
		activeChangedConn = uis.InputChanged:Connect(function(moveInput)
			if not resizing or not _isMoveInput(moveInput) then
				return
			end
			if activeInput and activeInput.UserInputType == Enum.UserInputType.Touch and moveInput ~= activeInput then
				return
			end
			local curParent = target.Parent
			local parentSize = (curParent and curParent:IsA("GuiBase2d")) and curParent.AbsoluteSize or _getViewportSize()
			local delta = moveInput.Position - startPointer

			local maxAvailW = math.max(minV.X, parentSize.X - math.max(0, startRelTopLeft.X))
			local maxAvailH = math.max(minV.Y, parentSize.Y - math.max(0, startRelTopLeft.Y))
			local effMaxW = math.min(maxV.X, maxAvailW, parentSize.X)
			local effMaxH = math.min(maxV.Y, maxAvailH, parentSize.Y)
			local effMinW = math.min(minV.X, effMaxW)
			local effMinH = math.min(minV.Y, effMaxH)

			local newW = math.round(math.clamp(startAbsSize.X + delta.X, effMinW, effMaxW))
			local newH = math.round(math.clamp(startAbsSize.Y + delta.Y, effMinH, effMaxH))

			target.Size = UDim2.fromOffset(newW, newH)
			if type(onResize) == "function" then
				pcall(onResize, newW, newH)
			end
		end)
		activeEndedConn = uis.InputEnded:Connect(function(endInput)
			if not resizing then
				return
			end
			if endInput == activeInput or (endInput.UserInputType == Enum.UserInputType.MouseButton1 and activeInput and activeInput.UserInputType == Enum.UserInputType.MouseButton1) then
				finishResize()
			end
		end)
		pcall(function()
			activeFocusConn = uis.WindowFocusReleased:Connect(finishResize)
		end)
		pcall(function()
			activeStateConn = input:GetPropertyChangedSignal("UserInputState"):Connect(function()
				local s = input.UserInputState
				if s == Enum.UserInputState.End or s == Enum.UserInputState.Cancel then
					finishResize()
				end
			end)
		end)
	end)

	localJanitor:Add(beganConn, "Disconnect")
	localJanitor:Add(disconnectActive)

	if externalJanitor and type(externalJanitor.Add) == "function" then
		externalJanitor:Add(localJanitor, "Destroy")
	else
		self._janitor:Add(localJanitor, "Destroy")
	end

	return localJanitor
end

function Responsive:Destroy()
	if self._destroyed then
		return
	end
	self._destroyed = true
	self._janitor:Destroy()
end

return Responsive

-- Creator: Tactile anodized-hardware Roblox GUI constructors

local Theme = require("core/Theme")

local Creator = {}

local function _toUDim(val, defaultPx)
	if val == nil then
		return UDim.new(0, defaultPx or 0)
	end
	if typeof(val) == "UDim" then
		return val
	end
	return UDim.new(0, tonumber(val) or 0)
end

local function _applyChildren(inst, children)
	if type(children) ~= "table" then
		return
	end
	for key, child in pairs(children) do
		if child ~= nil then
			if type(key) == "string" then
				pcall(function()
					child.Name = key
				end)
			end
			pcall(function()
				child.Parent = inst
			end)
		end
	end
end

function Creator.New(className, props, children)
	local inst = Instance.new(className)
	local parent = nil
	local bindings = nil
	local janitor = nil

	if type(props) == "table" then
		parent = props.Parent
		bindings = props.ThemeBindings
		janitor = props.Janitor
		for key, val in pairs(props) do
			if key ~= "Parent" and key ~= "ThemeBindings" and key ~= "Janitor" then
				inst[key] = val
			end
		end
	end

	_applyChildren(inst, children)

	if bindings then
		Theme.Bind(inst, bindings, janitor)
	end

	if parent ~= nil then
		inst.Parent = parent
	end

	return inst
end

function Creator.Corner(parent, radius)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = _toUDim(radius, 6)
	if parent ~= nil then
		corner.Parent = parent
	end
	return corner
end

function Creator.Stroke(parent, colorOrToken, thickness, transparency, applyStrokeMode, janitor)
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = thickness or 1
	stroke.Transparency = transparency or 0
	stroke.ApplyStrokeMode = applyStrokeMode or Enum.ApplyStrokeMode.Border

	local target = colorOrToken
	if target == nil then
		target = "Rim"
	end

	if type(target) == "string" then
		if target:sub(1, 1) == "#" then
			stroke.Color = Theme.Hex(target)
		else
			Theme.Bind(stroke, { Color = target }, janitor)
		end
	elseif typeof(target) == "Color3" then
		stroke.Color = target
	else
		Theme.Bind(stroke, { Color = "Rim" }, janitor)
	end

	if parent ~= nil then
		stroke.Parent = parent
	end
	return stroke
end

function Creator.Padding(parent, t, r, b, l)
	local pad = Instance.new("UIPadding")
	local top, right, bottom, left
	if r == nil and b == nil and l == nil then
		top, right, bottom, left = t, t, t, t
	elseif b == nil and l == nil then
		top, bottom = t, t
		right, left = r, r
	else
		top, right, bottom, left = t or 0, r or 0, b or 0, l or 0
	end
	pad.PaddingTop = _toUDim(top, 0)
	pad.PaddingRight = _toUDim(right, 0)
	pad.PaddingBottom = _toUDim(bottom, 0)
	pad.PaddingLeft = _toUDim(left, 0)
	if parent ~= nil then
		pad.Parent = parent
	end
	return pad
end

function Creator.List(parent, direction, padding, hAlign, vAlign, sortOrder)
	local list = Instance.new("UIListLayout")
	list.FillDirection = direction or Enum.FillDirection.Vertical
	list.Padding = _toUDim(padding, 6)
	list.HorizontalAlignment = hAlign or Enum.HorizontalAlignment.Left
	list.VerticalAlignment = vAlign or Enum.VerticalAlignment.Top
	list.SortOrder = sortOrder or Enum.SortOrder.LayoutOrder
	if parent ~= nil then
		list.Parent = parent
	end
	return list
end

function Creator.Gradient(parent, topColor, bottomColor, rotation)
	local grad = Instance.new("UIGradient")
	grad.Rotation = rotation or 90
	grad.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, topColor or Color3.fromRGB(255, 255, 255)),
		ColorSequenceKeypoint.new(1, bottomColor or Color3.fromRGB(218, 224, 234)),
	})
	if parent ~= nil then
		grad.Parent = parent
	end
	return grad
end

function Creator.Keycap(props, children, janitor)
	local opts = (type(props) == "table") and props or {}
	local radius = opts.CornerRadius or 6
	local strokeToken = opts.StrokeToken or "Rim"
	local bgToken = opts.BgToken or "Keycap"
	local parent = opts.Parent

	local frame = Instance.new("Frame")
	frame.BorderSizePixel = 0
	frame.BackgroundColor3 = Theme.Get(bgToken)
	frame.AutoLocalize = false

	for key, val in pairs(opts) do
		if key ~= "Parent"
			and key ~= "CornerRadius"
			and key ~= "StrokeToken"
			and key ~= "BgToken"
			and key ~= "ThemeBindings"
			and key ~= "Janitor"
		then
			frame[key] = val
		end
	end

	local bindJanitor = janitor or opts.Janitor
	local hasCustomBgBinding = type(opts.ThemeBindings) == "table" and opts.ThemeBindings.BackgroundColor3 ~= nil
	if not hasCustomBgBinding and (opts.BackgroundColor3 == nil or opts.BgToken ~= nil) then
		Theme.Bind(frame, { BackgroundColor3 = bgToken }, bindJanitor)
	end
	if type(opts.ThemeBindings) == "table" then
		Theme.Bind(frame, opts.ThemeBindings, bindJanitor)
	end

	-- Subtle vertical anodized top-lit sheen (multiplies smoothly with BackgroundColor3)
	Creator.Gradient(frame, Color3.fromRGB(255, 255, 255), Color3.fromRGB(214, 220, 232), 90)
	Creator.Corner(frame, radius)
	Creator.Stroke(frame, strokeToken, 1, 0, Enum.ApplyStrokeMode.Border, bindJanitor)

	_applyChildren(frame, children)

	if parent ~= nil then
		frame.Parent = parent
	end
	return frame
end

function Creator.Recessed(props, children, janitor)
	local opts = (type(props) == "table") and props or {}
	local radius = opts.CornerRadius or 6
	local strokeToken = opts.StrokeToken or "Rim"
	local bgToken = opts.BgToken or "Recessed"
	local parent = opts.Parent

	local frame = Instance.new("Frame")
	frame.BorderSizePixel = 0
	frame.BackgroundColor3 = Theme.Get(bgToken)
	frame.AutoLocalize = false

	for key, val in pairs(opts) do
		if key ~= "Parent"
			and key ~= "CornerRadius"
			and key ~= "StrokeToken"
			and key ~= "BgToken"
			and key ~= "ThemeBindings"
			and key ~= "Janitor"
		then
			frame[key] = val
		end
	end

	local bindJanitor = janitor or opts.Janitor
	local hasCustomBgBinding = type(opts.ThemeBindings) == "table" and opts.ThemeBindings.BackgroundColor3 ~= nil
	if not hasCustomBgBinding and (opts.BackgroundColor3 == nil or opts.BgToken ~= nil) then
		Theme.Bind(frame, { BackgroundColor3 = bgToken }, bindJanitor)
	end
	if type(opts.ThemeBindings) == "table" then
		Theme.Bind(frame, opts.ThemeBindings, bindJanitor)
	end

	Creator.Corner(frame, radius)
	Creator.Stroke(frame, strokeToken, 1, 0, Enum.ApplyStrokeMode.Border, bindJanitor)

	_applyChildren(frame, children)

	if parent ~= nil then
		frame.Parent = parent
	end
	return frame
end

function Creator.LedDot(size, on, janitor)
	local dotSize = tonumber(size) or 8
	local isOn = on == true

	local root = Instance.new("Frame")
	root.Name = "LedDot"
	root.BackgroundTransparency = 1
	root.BorderSizePixel = 0
	root.Size = UDim2.fromOffset(dotSize, dotSize)
	root:SetAttribute("On", isOn)

	local halo = Instance.new("Frame")
	halo.Name = "Halo"
	halo.AnchorPoint = Vector2.new(0.5, 0.5)
	halo.Position = UDim2.fromScale(0.5, 0.5)
	halo.Size = UDim2.fromOffset(dotSize + 8, dotSize + 8)
	halo.BorderSizePixel = 0
	halo.ZIndex = 1
	halo.BackgroundColor3 = Theme.Get("LedOn")
	halo.BackgroundTransparency = isOn and 0.68 or 1
	Creator.Corner(halo, UDim.new(1, 0))
	halo.Parent = root

	local core = Instance.new("Frame")
	core.Name = "Core"
	core.AnchorPoint = Vector2.new(0.5, 0.5)
	core.Position = UDim2.fromScale(0.5, 0.5)
	core.Size = UDim2.fromScale(1, 1)
	core.BorderSizePixel = 0
	core.ZIndex = 2
	core.BackgroundColor3 = isOn and Theme.Get("LedOn") or Theme.Get("LedOff")
	Creator.Corner(core, UDim.new(1, 0))
	core.Parent = root

	Theme.Bind(halo, { BackgroundColor3 = "LedOn" }, janitor)
	Theme.Bind(core, {
		BackgroundColor3 = function(t)
			return root:GetAttribute("On") and t.LedOn or t.LedOff
		end,
	}, janitor)

	return root
end

return Creator

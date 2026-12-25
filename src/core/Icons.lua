-- Icons: Crisp native Frame geometric vector icons + rbxassetid support (zero external HTTP)

local Icons = {}

local _registry = {}
-- Strong map cleared on root.Destroying so Luau GC never drops live icons
local _colorTargets = {}

local function _newFrame(parent, props)
	local f = Instance.new("Frame")
	f.BorderSizePixel = 0
	f.BackgroundTransparency = 1
	for k, v in pairs(props) do
		f[k] = v
	end
	f.Parent = parent
	return f
end

local function _round(parent, radius)
	local c = Instance.new("UICorner")
	c.CornerRadius = radius or UDim.new(1, 0)
	c.Parent = parent
	return c
end

local function _stroke(parent, color, thickness)
	local s = Instance.new("UIStroke")
	s.Color = color
	s.Thickness = thickness or 1.5
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = parent
	return s
end

local function _bar(root, targets, cx, cy, w, h, rot, color, radius)
	local f = _newFrame(root, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(cx, cy),
		Size = UDim2.fromScale(w, h),
		Rotation = rot or 0,
		BackgroundColor3 = color,
		BackgroundTransparency = 0,
	})
	_round(f, radius or UDim.new(1, 0))
	table.insert(targets.fills, f)
	return f
end

local function _line(root, targets, x1, y1, x2, y2, color, thickness)
	local dx = x2 - x1
	local dy = y2 - y1
	local len = math.sqrt(dx * dx + dy * dy)
	local angle = math.deg(math.atan2(dy, dx))
	local cx = (x1 + x2) * 0.5
	local cy = (y1 + y2) * 0.5
	local f = _newFrame(root, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(cx, cy),
		Size = UDim2.new(len, 0, 0, thickness or 1.6),
		Rotation = angle,
		BackgroundColor3 = color,
		BackgroundTransparency = 0,
	})
	_round(f, UDim.new(1, 0))
	table.insert(targets.fills, f)
	return f
end

local function _box(root, targets, cx, cy, w, h, color, radius, thickness)
	local f = _newFrame(root, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(cx, cy),
		Size = UDim2.fromScale(w, h),
		BackgroundTransparency = 1,
	})
	_round(f, radius or UDim.new(0, 2))
	local s = _stroke(f, color, thickness or 1.4)
	table.insert(targets.strokes, s)
	return f
end

local function _ring(root, targets, cx, cy, d, color, thickness)
	local f = _newFrame(root, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(cx, cy),
		Size = UDim2.fromScale(d, d),
		BackgroundTransparency = 1,
	})
	_round(f, UDim.new(1, 0))
	local s = _stroke(f, color, thickness or 1.4)
	table.insert(targets.strokes, s)
	return f
end

local function _dot(root, targets, cx, cy, d, color)
	local f = _newFrame(root, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(cx, cy),
		Size = UDim2.fromScale(d, d),
		BackgroundColor3 = color,
		BackgroundTransparency = 0,
	})
	_round(f, UDim.new(1, 0))
	table.insert(targets.fills, f)
	return f
end

-- Register all 41 crisp geometric hardware icons
local _builtins = {
	home = function(r, t, c)
		_line(r, t, 0.16, 0.48, 0.50, 0.18, c, 1.6)
		_line(r, t, 0.50, 0.18, 0.84, 0.48, c, 1.6)
		_line(r, t, 0.26, 0.44, 0.26, 0.82, c, 1.5)
		_line(r, t, 0.74, 0.44, 0.74, 0.82, c, 1.5)
		_line(r, t, 0.26, 0.82, 0.74, 0.82, c, 1.5)
		_line(r, t, 0.43, 0.82, 0.43, 0.59, c, 1.4)
		_line(r, t, 0.57, 0.82, 0.57, 0.59, c, 1.4)
		_line(r, t, 0.43, 0.59, 0.57, 0.59, c, 1.4)
	end,

	farming = function(r, t, c)
		_line(r, t, 0.50, 0.84, 0.50, 0.26, c, 1.6)
		_line(r, t, 0.50, 0.58, 0.26, 0.40, c, 1.6)
		_line(r, t, 0.50, 0.48, 0.74, 0.30, c, 1.6)
		_dot(r, t, 0.24, 0.37, 0.17, c)
		_dot(r, t, 0.76, 0.27, 0.17, c)
		_line(r, t, 0.28, 0.84, 0.72, 0.84, c, 1.5)
	end,

	wheat = function(r, t, c)
		_line(r, t, 0.50, 0.86, 0.50, 0.16, c, 1.4)
		_line(r, t, 0.50, 0.70, 0.30, 0.56, c, 1.5)
		_line(r, t, 0.50, 0.70, 0.70, 0.56, c, 1.5)
		_line(r, t, 0.50, 0.50, 0.30, 0.36, c, 1.5)
		_line(r, t, 0.50, 0.50, 0.70, 0.36, c, 1.5)
		_line(r, t, 0.50, 0.32, 0.35, 0.20, c, 1.4)
		_line(r, t, 0.50, 0.32, 0.65, 0.20, c, 1.4)
	end,

	combat = function(r, t, c)
		_line(r, t, 0.20, 0.80, 0.76, 0.24, c, 1.6)
		_line(r, t, 0.20, 0.60, 0.40, 0.80, c, 1.5)
		_line(r, t, 0.76, 0.24, 0.82, 0.18, c, 1.6)
		_dot(r, t, 0.18, 0.82, 0.13, c)
	end,

	swords = function(r, t, c)
		_line(r, t, 0.20, 0.20, 0.80, 0.80, c, 1.6)
		_line(r, t, 0.80, 0.20, 0.20, 0.80, c, 1.6)
		_line(r, t, 0.62, 0.82, 0.82, 0.62, c, 1.5)
		_line(r, t, 0.18, 0.62, 0.38, 0.82, c, 1.5)
	end,

	target = function(r, t, c)
		_ring(r, t, 0.50, 0.50, 0.66, c, 1.4)
		_ring(r, t, 0.50, 0.50, 0.30, c, 1.3)
		_line(r, t, 0.50, 0.08, 0.50, 0.26, c, 1.4)
		_line(r, t, 0.50, 0.74, 0.50, 0.92, c, 1.4)
		_line(r, t, 0.08, 0.50, 0.26, 0.50, c, 1.4)
		_line(r, t, 0.74, 0.50, 0.92, 0.50, c, 1.4)
	end,

	teleport = function(r, t, c)
		_ring(r, t, 0.50, 0.50, 0.68, c, 1.4)
		_dot(r, t, 0.50, 0.50, 0.20, c)
		_line(r, t, 0.16, 0.84, 0.42, 0.58, c, 1.4)
		_line(r, t, 0.58, 0.42, 0.84, 0.16, c, 1.4)
	end,

	map = function(r, t, c)
		_box(r, t, 0.50, 0.50, 0.70, 0.56, c, UDim.new(0, 2), 1.4)
		_line(r, t, 0.38, 0.24, 0.38, 0.76, c, 1.3)
		_line(r, t, 0.62, 0.24, 0.62, 0.76, c, 1.3)
	end,

	pin = function(r, t, c)
		_ring(r, t, 0.50, 0.36, 0.40, c, 1.5)
		_dot(r, t, 0.50, 0.36, 0.14, c)
		_line(r, t, 0.33, 0.49, 0.50, 0.84, c, 1.5)
		_line(r, t, 0.67, 0.49, 0.50, 0.84, c, 1.5)
	end,

	settings = function(r, t, c)
		_ring(r, t, 0.50, 0.50, 0.46, c, 1.6)
		_ring(r, t, 0.50, 0.50, 0.18, c, 1.3)
		for i = 0, 7 do
			local a = math.rad(i * 45)
			local x1 = 0.50 + math.cos(a) * 0.28
			local y1 = 0.50 + math.sin(a) * 0.28
			local x2 = 0.50 + math.cos(a) * 0.39
			local y2 = 0.50 + math.sin(a) * 0.39
			_line(r, t, x1, y1, x2, y2, c, 1.8)
		end
	end,

	sliders = function(r, t, c)
		_line(r, t, 0.16, 0.26, 0.84, 0.26, c, 1.4)
		_dot(r, t, 0.36, 0.26, 0.18, c)
		_line(r, t, 0.16, 0.50, 0.84, 0.50, c, 1.4)
		_dot(r, t, 0.66, 0.50, 0.18, c)
		_line(r, t, 0.16, 0.74, 0.84, 0.74, c, 1.4)
		_dot(r, t, 0.44, 0.74, 0.18, c)
	end,

	search = function(r, t, c)
		_ring(r, t, 0.43, 0.43, 0.48, c, 1.6)
		_line(r, t, 0.62, 0.62, 0.84, 0.84, c, 1.8)
	end,

	minimize = function(r, t, c)
		_line(r, t, 0.20, 0.56, 0.80, 0.56, c, 1.8)
	end,

	close = function(r, t, c)
		_line(r, t, 0.24, 0.24, 0.76, 0.76, c, 1.8)
		_line(r, t, 0.76, 0.24, 0.24, 0.76, c, 1.8)
	end,

	x = function(r, t, c)
		_line(r, t, 0.24, 0.24, 0.76, 0.76, c, 1.8)
		_line(r, t, 0.76, 0.24, 0.24, 0.76, c, 1.8)
	end,

	check = function(r, t, c)
		_line(r, t, 0.18, 0.52, 0.40, 0.74, c, 1.9)
		_line(r, t, 0.40, 0.74, 0.82, 0.28, c, 1.9)
	end,

	chevronDown = function(r, t, c)
		_line(r, t, 0.22, 0.36, 0.50, 0.66, c, 1.8)
		_line(r, t, 0.50, 0.66, 0.78, 0.36, c, 1.8)
	end,

	chevronRight = function(r, t, c)
		_line(r, t, 0.36, 0.22, 0.66, 0.50, c, 1.8)
		_line(r, t, 0.66, 0.50, 0.36, 0.78, c, 1.8)
	end,

	bell = function(r, t, c)
		_ring(r, t, 0.50, 0.42, 0.40, c, 1.4)
		_line(r, t, 0.24, 0.68, 0.76, 0.68, c, 1.6)
		_line(r, t, 0.30, 0.44, 0.26, 0.68, c, 1.4)
		_line(r, t, 0.70, 0.44, 0.74, 0.68, c, 1.4)
		_dot(r, t, 0.50, 0.80, 0.14, c)
	end,

	info = function(r, t, c)
		_ring(r, t, 0.50, 0.50, 0.72, c, 1.4)
		_dot(r, t, 0.50, 0.30, 0.13, c)
		_line(r, t, 0.50, 0.46, 0.50, 0.70, c, 1.7)
	end,

	warning = function(r, t, c)
		_line(r, t, 0.50, 0.18, 0.16, 0.80, c, 1.5)
		_line(r, t, 0.50, 0.18, 0.84, 0.80, c, 1.5)
		_line(r, t, 0.16, 0.80, 0.84, 0.80, c, 1.5)
		_line(r, t, 0.50, 0.40, 0.50, 0.58, c, 1.7)
		_dot(r, t, 0.50, 0.69, 0.11, c)
	end,

	danger = function(r, t, c)
		_ring(r, t, 0.50, 0.50, 0.72, c, 1.5)
		_line(r, t, 0.36, 0.36, 0.64, 0.64, c, 1.6)
		_line(r, t, 0.64, 0.36, 0.36, 0.64, c, 1.6)
	end,

	success = function(r, t, c)
		_ring(r, t, 0.50, 0.50, 0.72, c, 1.5)
		_line(r, t, 0.32, 0.52, 0.45, 0.65, c, 1.6)
		_line(r, t, 0.45, 0.65, 0.70, 0.38, c, 1.6)
	end,

	save = function(r, t, c)
		_box(r, t, 0.50, 0.50, 0.68, 0.68, c, UDim.new(0, 2), 1.4)
		_box(r, t, 0.50, 0.29, 0.36, 0.22, c, UDim.new(0, 1), 1.2)
		_box(r, t, 0.50, 0.69, 0.40, 0.26, c, UDim.new(0, 1), 1.2)
	end,

	folder = function(r, t, c)
		_box(r, t, 0.50, 0.55, 0.72, 0.50, c, UDim.new(0, 2), 1.4)
		_line(r, t, 0.16, 0.28, 0.42, 0.28, c, 1.6)
		_line(r, t, 0.42, 0.28, 0.48, 0.34, c, 1.4)
	end,

	trash = function(r, t, c)
		_line(r, t, 0.18, 0.26, 0.82, 0.26, c, 1.5)
		_line(r, t, 0.38, 0.18, 0.62, 0.18, c, 1.4)
		_box(r, t, 0.50, 0.58, 0.50, 0.52, c, UDim.new(0, 2), 1.4)
		_line(r, t, 0.42, 0.42, 0.42, 0.70, c, 1.3)
		_line(r, t, 0.58, 0.42, 0.58, 0.70, c, 1.3)
	end,

	lock = function(r, t, c)
		_box(r, t, 0.50, 0.62, 0.56, 0.40, c, UDim.new(0, 2), 1.5)
		_ring(r, t, 0.50, 0.34, 0.32, c, 1.5)
		_dot(r, t, 0.50, 0.62, 0.13, c)
	end,

	unlock = function(r, t, c)
		_box(r, t, 0.50, 0.64, 0.56, 0.40, c, UDim.new(0, 2), 1.5)
		_line(r, t, 0.34, 0.44, 0.34, 0.26, c, 1.5)
		_line(r, t, 0.34, 0.26, 0.56, 0.20, c, 1.5)
		_line(r, t, 0.56, 0.20, 0.66, 0.30, c, 1.5)
		_dot(r, t, 0.50, 0.64, 0.13, c)
	end,

	key = function(r, t, c)
		_ring(r, t, 0.32, 0.62, 0.34, c, 1.5)
		_line(r, t, 0.44, 0.50, 0.80, 0.22, c, 1.6)
		_line(r, t, 0.68, 0.31, 0.76, 0.40, c, 1.5)
		_line(r, t, 0.58, 0.39, 0.65, 0.47, c, 1.5)
	end,

	palette = function(r, t, c)
		_ring(r, t, 0.50, 0.50, 0.72, c, 1.4)
		_dot(r, t, 0.36, 0.38, 0.13, c)
		_dot(r, t, 0.60, 0.34, 0.13, c)
		_dot(r, t, 0.66, 0.56, 0.13, c)
		_dot(r, t, 0.42, 0.64, 0.13, c)
	end,

	refresh = function(r, t, c)
		_ring(r, t, 0.50, 0.50, 0.60, c, 1.5)
		_line(r, t, 0.70, 0.20, 0.76, 0.36, c, 1.6)
		_line(r, t, 0.60, 0.36, 0.76, 0.36, c, 1.6)
	end,

	plus = function(r, t, c)
		_line(r, t, 0.50, 0.20, 0.50, 0.80, c, 1.8)
		_line(r, t, 0.20, 0.50, 0.80, 0.50, c, 1.8)
	end,

	minus = function(r, t, c)
		_line(r, t, 0.20, 0.50, 0.80, 0.50, c, 1.8)
	end,

	eye = function(r, t, c)
		_line(r, t, 0.14, 0.50, 0.50, 0.28, c, 1.4)
		_line(r, t, 0.50, 0.28, 0.86, 0.50, c, 1.4)
		_line(r, t, 0.14, 0.50, 0.50, 0.72, c, 1.4)
		_line(r, t, 0.50, 0.72, 0.86, 0.50, c, 1.4)
		_ring(r, t, 0.50, 0.50, 0.24, c, 1.4)
	end,

	zap = function(r, t, c)
		_line(r, t, 0.58, 0.14, 0.26, 0.54, c, 1.7)
		_line(r, t, 0.26, 0.54, 0.54, 0.54, c, 1.6)
		_line(r, t, 0.54, 0.54, 0.40, 0.86, c, 1.7)
		_line(r, t, 0.40, 0.86, 0.74, 0.44, c, 1.6)
		_line(r, t, 0.74, 0.44, 0.48, 0.44, c, 1.5)
	end,

	shield = function(r, t, c)
		_line(r, t, 0.50, 0.16, 0.20, 0.28, c, 1.5)
		_line(r, t, 0.50, 0.16, 0.80, 0.28, c, 1.5)
		_line(r, t, 0.20, 0.28, 0.24, 0.58, c, 1.5)
		_line(r, t, 0.80, 0.28, 0.76, 0.58, c, 1.5)
		_line(r, t, 0.24, 0.58, 0.50, 0.84, c, 1.5)
		_line(r, t, 0.76, 0.58, 0.50, 0.84, c, 1.5)
	end,

	star = function(r, t, c)
		local pts = {}
		for i = 0, 9 do
			local a = math.rad(-90 + i * 36)
			local rad = (i % 2 == 0) and 0.36 or 0.15
			table.insert(pts, { 0.50 + math.cos(a) * rad, 0.52 + math.sin(a) * rad })
		end
		for i = 1, 10 do
			local p1 = pts[i]
			local p2 = pts[(i % 10) + 1]
			_line(r, t, p1[1], p1[2], p2[1], p2[2], c, 1.3)
		end
	end,

	user = function(r, t, c)
		_ring(r, t, 0.50, 0.32, 0.30, c, 1.5)
		_line(r, t, 0.22, 0.80, 0.32, 0.60, c, 1.5)
		_line(r, t, 0.78, 0.80, 0.68, 0.60, c, 1.5)
		_line(r, t, 0.32, 0.60, 0.68, 0.60, c, 1.5)
	end,

	code = function(r, t, c)
		_line(r, t, 0.34, 0.28, 0.16, 0.50, c, 1.6)
		_line(r, t, 0.16, 0.50, 0.34, 0.72, c, 1.6)
		_line(r, t, 0.66, 0.28, 0.84, 0.50, c, 1.6)
		_line(r, t, 0.84, 0.50, 0.66, 0.72, c, 1.6)
		_line(r, t, 0.56, 0.24, 0.44, 0.76, c, 1.4)
	end,

	menu = function(r, t, c)
		_line(r, t, 0.18, 0.28, 0.82, 0.28, c, 1.7)
		_line(r, t, 0.18, 0.50, 0.82, 0.50, c, 1.7)
		_line(r, t, 0.18, 0.72, 0.82, 0.72, c, 1.7)
	end,

	grip = function(r, t, c)
		_line(r, t, 0.32, 0.82, 0.82, 0.32, c, 1.4)
		_line(r, t, 0.56, 0.82, 0.82, 0.56, c, 1.4)
		_dot(r, t, 0.78, 0.78, 0.11, c)
	end,
}

for name, drawer in pairs(_builtins) do
	_registry[name] = drawer
end

local function _normalizeAssetId(icon)
	if type(icon) == "number" then
		return "rbxassetid://" .. tostring(icon)
	end
	if type(icon) ~= "string" then
		return nil
	end
	if icon:match("^rbxassetid://%d+$") or icon:match("^rbxthumb://") then
		return icon
	end
	if icon:match("^%d+$") then
		return "rbxassetid://" .. icon
	end
	return nil
end

function Icons.Register(name, def)
	if type(name) ~= "string" or name == "" then
		return false
	end
	_registry[name] = def
	return true
end

function Icons.List()
	local names = {}
	for name in pairs(_registry) do
		table.insert(names, name)
	end
	table.sort(names)
	return names
end

function Icons.SetColor(inst, color3)
	if inst == nil or typeof(color3) ~= "Color3" then
		return
	end
	local targets = _colorTargets[inst]
	if targets then
		for i = 1, #targets.fills do
			local f = targets.fills[i]
			pcall(function()
				f.BackgroundColor3 = color3
			end)
		end
		for i = 1, #targets.strokes do
			local s = targets.strokes[i]
			pcall(function()
				s.Color = color3
			end)
		end
		for i = 1, #targets.images do
			local img = targets.images[i]
			pcall(function()
				img.ImageColor3 = color3
			end)
		end
		for i = 1, #targets.texts do
			local lbl = targets.texts[i]
			pcall(function()
				lbl.TextColor3 = color3
			end)
		end
		return
	end

	pcall(function()
		if inst:IsA("ImageLabel") or inst:IsA("ImageButton") then
			inst.ImageColor3 = color3
		elseif inst:IsA("TextLabel") or inst:IsA("TextButton") then
			inst.TextColor3 = color3
		elseif inst:IsA("Frame") then
			for _, desc in ipairs(inst:GetDescendants()) do
				if desc:IsA("UIStroke") then
					desc.Color = color3
				elseif desc:IsA("Frame") and desc.BackgroundTransparency < 1 then
					desc.BackgroundColor3 = color3
				elseif desc:IsA("ImageLabel") or desc:IsA("ImageButton") then
					desc.ImageColor3 = color3
				elseif desc:IsA("TextLabel") or desc:IsA("TextButton") then
					desc.TextColor3 = color3
				end
			end
		end
	end)
end

function Icons.Create(icon, props, parent)
	local opts = (type(props) == "table") and props or {}
	local color = opts.Color or opts.ImageColor3 or opts.TextColor3 or Color3.fromRGB(237, 241, 247)
	local size = opts.Size or UDim2.fromOffset(16, 16)

	local targets = {
		fills = {},
		strokes = {},
		images = {},
		texts = {},
	}

	local def = (type(icon) == "string") and _registry[icon] or nil
	local assetId = _normalizeAssetId(def ~= nil and def or icon)

	local root
	if assetId then
		root = Instance.new("ImageLabel")
		root.Name = "Icon_" .. tostring(icon)
		root.BackgroundTransparency = 1
		root.BorderSizePixel = 0
		root.Size = size
		root.Image = assetId
		root.ImageColor3 = color
		root.ScaleType = Enum.ScaleType.Fit
		table.insert(targets.images, root)
	elseif type(def) == "function" then
		root = Instance.new("Frame")
		root.Name = "Icon_" .. tostring(icon)
		root.BackgroundTransparency = 1
		root.BorderSizePixel = 0
		root.Size = size
		local arc = Instance.new("UIAspectRatioConstraint")
		arc.AspectRatio = 1
		arc.Parent = root
		def(root, targets, color)
	elseif type(def) == "table" and type(def.glyph) == "string" then
		root = Instance.new("TextLabel")
		root.Name = "Icon_" .. tostring(icon)
		root.BackgroundTransparency = 1
		root.BorderSizePixel = 0
		root.Size = size
		root.Text = def.glyph
		root.TextColor3 = color
		root.TextScaled = true
		root.Font = def.font or Enum.Font.GothamBold
		table.insert(targets.texts, root)
	else
		-- Clean fallback ring-dot badge for unknown icon names
		root = Instance.new("Frame")
		root.Name = "Icon_" .. tostring(icon or "unknown")
		root.BackgroundTransparency = 1
		root.BorderSizePixel = 0
		root.Size = size
		_ring(root, targets, 0.50, 0.50, 0.62, color, 1.4)
		_dot(root, targets, 0.50, 0.50, 0.20, color)
		local arc = Instance.new("UIAspectRatioConstraint")
		arc.AspectRatio = 1
		arc.Parent = root
	end

	for k, v in pairs(opts) do
		if k ~= "Color" and k ~= "ImageColor3" and k ~= "TextColor3" and k ~= "Parent" then
			pcall(function()
				root[k] = v
			end)
		end
	end

	_colorTargets[root] = targets
	pcall(function()
		root.Destroying:Connect(function()
			_colorTargets[root] = nil
		end)
	end)

	local targetParent = parent or opts.Parent
	if targetParent ~= nil then
		root.Parent = targetParent
	end
	return root
end

return Icons

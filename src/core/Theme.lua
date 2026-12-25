-- Theme: Hardware design tokens, built-in presets, and reactive property bindings

local Signal = require("core/Signal")

local Theme = {}

local function _toColor3(value)
	if typeof(value) == "Color3" then
		return value
	end
	if type(value) == "string" then
		local clean = value:gsub("#", ""):gsub("%s+", "")
		if (#clean == 3 or #clean == 6) and clean:match("^[0-9a-fA-F]+$") ~= nil then
			return Theme.Hex(clean)
		end
	end
	return nil
end

function Theme.Hex(str)
	if typeof(str) == "Color3" then
		return str
	end
	local hex = tostring(str or ""):gsub("#", ""):gsub("%s+", "")
	if #hex == 3 then
		hex = hex:sub(1, 1):rep(2) .. hex:sub(2, 2):rep(2) .. hex:sub(3, 3):rep(2)
	end
	if #hex ~= 6 then
		return Color3.fromRGB(255, 255, 255)
	end
	local r = tonumber(hex:sub(1, 2), 16) or 255
	local g = tonumber(hex:sub(3, 4), 16) or 255
	local b = tonumber(hex:sub(5, 6), 16) or 255
	return Color3.fromRGB(r, g, b)
end

function Theme.ToHex(color3)
	if typeof(color3) ~= "Color3" then
		return "#FFFFFF"
	end
	local r = math.clamp(math.round(color3.R * 255), 0, 255)
	local g = math.clamp(math.round(color3.G * 255), 0, 255)
	local b = math.clamp(math.round(color3.B * 255), 0, 255)
	return string.format("#%02X%02X%02X", r, g, b)
end

local function _normalizePreset(raw, base)
	local out = {}
	if base then
		for k, v in pairs(base) do
			out[k] = v
		end
	end
	for k, v in pairs(raw) do
		local c = _toColor3(v)
		if c then
			out[k] = c
		end
	end
	return out
end

local _rawPresets = {
	Obsidian = {
		Chassis = "#16181C",
		Recessed = "#101215",
		Keycap = "#1E2128",
		KeycapHover = "#252932",
		KeycapActive = "#1B2427",
		Rim = "#2C313C",
		RimActive = "#2A4F46",
		Accent = "#38BDF8",
		AccentContrast = "#082F49",
		LedOn = "#34D399",
		LedOff = "#4B5563",
		Danger = "#F43F5E",
		Warning = "#F59E0B",
		TextPrimary = "#EDF1F7",
		TextMuted = "#8A94A6",
		TextDim = "#646E80",
	},
	Slate = {
		Chassis = "#181C24",
		Recessed = "#11151C",
		Keycap = "#212733",
		KeycapHover = "#29303E",
		KeycapActive = "#1F2C38",
		Rim = "#333C4D",
		RimActive = "#3B5B7E",
		Accent = "#60A5FA",
		AccentContrast = "#0C2140",
		LedOn = "#2DD4BF",
		LedOff = "#4E5B70",
		Danger = "#FB7185",
		Warning = "#FBBF24",
		TextPrimary = "#F1F5F9",
		TextMuted = "#94A3B8",
		TextDim = "#64748B",
	},
	Amber = {
		Chassis = "#191714",
		Recessed = "#12100E",
		Keycap = "#23201B",
		KeycapHover = "#2B2721",
		KeycapActive = "#2A2419",
		Rim = "#3A342B",
		RimActive = "#6A5026",
		Accent = "#F59E0B",
		AccentContrast = "#2B1902",
		LedOn = "#FBBF24",
		LedOff = "#5C5447",
		Danger = "#F43F5E",
		Warning = "#FB923C",
		TextPrimary = "#F7F3EB",
		TextMuted = "#A89F91",
		TextDim = "#756C5E",
	},
	Emerald = {
		Chassis = "#121917",
		Recessed = "#0C1210",
		Keycap = "#192421",
		KeycapHover = "#202E2A",
		KeycapActive = "#172E28",
		Rim = "#283B35",
		RimActive = "#245C4B",
		Accent = "#10B981",
		AccentContrast = "#04251B",
		LedOn = "#34D399",
		LedOff = "#485E57",
		Danger = "#F43F5E",
		Warning = "#F59E0B",
		TextPrimary = "#ECF7F3",
		TextMuted = "#85A399",
		TextDim = "#5B756C",
	},
	Crimson = {
		Chassis = "#1A1517",
		Recessed = "#120E10",
		Keycap = "#241D20",
		KeycapHover = "#2E2529",
		KeycapActive = "#301D24",
		Rim = "#3D3035",
		RimActive = "#6E2E3E",
		Accent = "#F43F5E",
		AccentContrast = "#2D0812",
		LedOn = "#FB7185",
		LedOff = "#5E4D53",
		Danger = "#FF4D6D",
		Warning = "#F59E0B",
		TextPrimary = "#F7EEF0",
		TextMuted = "#A89298",
		TextDim = "#735F65",
	},
}

Theme.Presets = {}
local _obsidianBase = _normalizePreset(_rawPresets.Obsidian, nil)
for name, raw in pairs(_rawPresets) do
	Theme.Presets[name] = _normalizePreset(raw, _obsidianBase)
end

Theme.Current = {}
for k, v in pairs(Theme.Presets.Obsidian) do
	Theme.Current[k] = v
end

Theme.ActiveName = "Obsidian"
Theme.Changed = Signal.new()

-- Strong binding registry cleaned deterministically via Inst.Destroying
-- (avoids Roblox Luau weak-key GC evicting still-live Instances without Lua refs)
local _bindings = {}
local _destroyConns = {}

local function _setProp(inst, prop, value)
	inst[prop] = value
end

local function _cleanupInstance(inst)
	_bindings[inst] = nil
	local dconn = _destroyConns[inst]
	if dconn then
		_destroyConns[inst] = nil
		pcall(function()
			dconn:Disconnect()
		end)
	end
end

local function _applyBindings(inst, propMap)
	if inst == nil or type(propMap) ~= "table" then
		return
	end
	for prop, target in pairs(propMap) do
		local color = nil
		local targetType = type(target)
		if targetType == "function" then
			local ok, res = pcall(target, Theme.Current)
			if ok then
				color = _toColor3(res)
			end
		elseif targetType == "string" then
			if Theme.Current[target] ~= nil then
				color = Theme.Current[target]
			elseif target:sub(1, 1) == "#" then
				color = _toColor3(target)
			end
		elseif typeof(target) == "Color3" then
			color = target
		end
		if color ~= nil then
			pcall(_setProp, inst, prop, color)
		end
	end
end

local function _applyAllBindings()
	-- Snapshot before iterating so callbacks creating new bindings stay safe
	local snapshot = {}
	local count = 0
	for inst, propMap in pairs(_bindings) do
		count = count + 1
		snapshot[count] = { inst, propMap }
	end
	for i = 1, count do
		local pair = snapshot[i]
		local inst = pair[1]
		if _bindings[inst] ~= nil then
			_applyBindings(inst, pair[2])
		end
	end
end

function Theme.Get(tokenName)
	local val = Theme.Current[tokenName]
	if val ~= nil then
		return val
	end
	if type(tokenName) == "string" and tokenName:sub(1, 1) == "#" then
		return Theme.Hex(tokenName)
	end
	return Theme.Current.TextPrimary or Color3.fromRGB(237, 241, 247)
end

function Theme.Bind(inst, propMap, janitor)
	if inst == nil or type(propMap) ~= "table" then
		return nil
	end
	local entry = _bindings[inst]
	if not entry then
		entry = {}
		_bindings[inst] = entry
		pcall(function()
			_destroyConns[inst] = inst.Destroying:Connect(function()
				_cleanupInstance(inst)
			end)
		end)
	end
	local ownedKeys = {}
	for prop, target in pairs(propMap) do
		entry[prop] = target
		ownedKeys[prop] = target
	end
	_applyBindings(inst, ownedKeys)

	local handle
	local function disconnect()
		if not handle or not handle.Connected then
			return
		end
		handle.Connected = false
		local currentEntry = _bindings[inst]
		if currentEntry then
			for prop, target in pairs(ownedKeys) do
				if currentEntry[prop] == target then
					currentEntry[prop] = nil
				end
			end
			if next(currentEntry) == nil then
				_cleanupInstance(inst)
			end
		end
	end

	handle = {
		Connected = true,
		Disconnect = disconnect,
		Destroy = disconnect,
	}

	if janitor and type(janitor.Add) == "function" then
		janitor:Add(handle, "Disconnect")
	end
	return handle
end

function Theme.SetTheme(nameOrTable)
	if type(nameOrTable) == "string" then
		local preset = Theme.Presets[nameOrTable]
		if not preset then
			if type(warn) == "function" then
				warn("[ObsidianAtelier][Theme] Unknown preset: " .. nameOrTable)
			end
			return false
		end
		for k, v in pairs(preset) do
			Theme.Current[k] = v
		end
		Theme.ActiveName = nameOrTable
		_applyAllBindings()
		Theme.Changed:Fire(Theme.Current, Theme.ActiveName)
		return true
	elseif type(nameOrTable) == "table" then
		local normalized = _normalizePreset(nameOrTable, Theme.Presets.Obsidian)
		for k, v in pairs(normalized) do
			Theme.Current[k] = v
		end
		Theme.ActiveName = "Custom"
		_applyAllBindings()
		Theme.Changed:Fire(Theme.Current, Theme.ActiveName)
		return true
	end
	return false
end

function Theme.SetAccent(color3OrHex)
	local c = _toColor3(color3OrHex)
	if not c then
		return false
	end
	Theme.Current.Accent = c
	-- Pick legible contrast text color from perceived luminance
	local lum = 0.2126 * c.R + 0.7152 * c.G + 0.0722 * c.B
	if lum > 0.45 then
		Theme.Current.AccentContrast = Color3.fromRGB(
			math.floor(c.R * 42),
			math.floor(c.G * 42),
			math.floor(c.B * 42)
		)
	else
		Theme.Current.AccentContrast = Color3.fromRGB(242, 246, 252)
	end
	_applyAllBindings()
	Theme.Changed:Fire(Theme.Current, Theme.ActiveName)
	return true
end

function Theme.Override(partialTable)
	if type(partialTable) ~= "table" then
		return false
	end
	local changed = false
	for k, v in pairs(partialTable) do
		local c = _toColor3(v)
		if c then
			Theme.Current[k] = c
			changed = true
		end
	end
	if changed then
		_applyAllBindings()
		Theme.Changed:Fire(Theme.Current, Theme.ActiveName)
	end
	return changed
end

function Theme.RegisterPreset(name, tokenTable)
	if type(name) ~= "string" or name == "" or type(tokenTable) ~= "table" then
		return false
	end
	Theme.Presets[name] = _normalizePreset(tokenTable, Theme.Presets.Obsidian)
	return true
end

function Theme.GetPresets()
	local names = {}
	for name in pairs(Theme.Presets) do
		table.insert(names, name)
	end
	table.sort(names)
	return names
end

return Theme

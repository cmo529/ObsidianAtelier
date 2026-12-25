-- Animator: Cancellable TweenService wrapper with hardware motion presets

local Environment = require("core/Environment")

local Animator = {}

local function _makeInfo(duration, style, direction)
	local ok, info = pcall(function()
		return TweenInfo.new(duration, style, direction)
	end)
	if ok then
		return info
	end
	return { Time = duration }
end

Animator.Presets = {
	Snap = _makeInfo(0.10, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
	Fast = _makeInfo(0.14, Enum.EasingStyle.Quart, Enum.EasingDirection.Out),
	Smooth = _makeInfo(0.22, Enum.EasingStyle.Quint, Enum.EasingDirection.Out),
	Spring = _makeInfo(0.32, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
}

-- Weak keys prevent memory leaks when instances are destroyed
local _active = setmetatable({}, { __mode = "k" })

local function _resolveInfo(presetOrInfo)
	if presetOrInfo == nil then
		return Animator.Presets.Fast
	end
	local t = type(presetOrInfo)
	if t == "string" then
		return Animator.Presets[presetOrInfo] or Animator.Presets.Fast
	elseif t == "number" then
		return _makeInfo(presetOrInfo, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
	end
	return presetOrInfo
end

local function _applyDirect(inst, props)
	for prop, val in pairs(props) do
		pcall(function()
			inst[prop] = val
		end)
	end
end

function Animator.Cancel(inst, propName)
	if inst == nil then
		return
	end
	local map = _active[inst]
	if not map then
		return
	end
	if propName ~= nil then
		local tween = map[propName]
		if tween then
			map[propName] = nil
			pcall(function()
				tween:Cancel()
			end)
		end
		if next(map) == nil then
			_active[inst] = nil
		end
		return
	end

	local seen = {}
	for prop, tween in pairs(map) do
		map[prop] = nil
		if tween and not seen[tween] then
			seen[tween] = true
			pcall(function()
				tween:Cancel()
			end)
		end
	end
	_active[inst] = nil
end

function Animator.Tween(inst, presetOrInfo, props, callback)
	if inst == nil or type(props) ~= "table" or next(props) == nil then
		if type(callback) == "function" then
			pcall(callback)
		end
		return nil
	end

	local info = _resolveInfo(presetOrInfo)
	local map = _active[inst]
	if not map then
		map = {}
		_active[inst] = map
	end

	-- Cancel any existing tweens touching any of the requested properties
	local toCancel = {}
	for prop in pairs(props) do
		local existing = map[prop]
		if existing and not toCancel[existing] then
			toCancel[existing] = true
			pcall(function()
				existing:Cancel()
			end)
		end
	end

	local tweenService = Environment.GetService("TweenService")
	if not tweenService then
		_applyDirect(inst, props)
		if type(callback) == "function" then
			pcall(callback)
		end
		return nil
	end

	local okCreate, tween = pcall(function()
		return tweenService:Create(inst, info, props)
	end)

	if not okCreate or tween == nil then
		_applyDirect(inst, props)
		if type(callback) == "function" then
			pcall(callback)
		end
		return nil
	end

	for prop in pairs(props) do
		map[prop] = tween
	end

	local completedConn
	completedConn = tween.Completed:Connect(function(playbackState)
		if completedConn then
			completedConn:Disconnect()
			completedConn = nil
		end
		local currentMap = _active[inst]
		if currentMap then
			for prop in pairs(props) do
				if currentMap[prop] == tween then
					currentMap[prop] = nil
				end
			end
			if next(currentMap) == nil then
				_active[inst] = nil
			end
		end
		if type(callback) == "function" then
			pcall(callback, playbackState)
		end
	end)

	local okPlay = pcall(function()
		tween:Play()
	end)
	if not okPlay then
		if completedConn then
			completedConn:Disconnect()
		end
		_applyDirect(inst, props)
		if type(callback) == "function" then
			pcall(callback)
		end
		return nil
	end

	return tween
end

return Animator

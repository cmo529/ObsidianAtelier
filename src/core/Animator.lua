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

-- Strong map keyed by instance; entries are deterministically cleared on completion/cancel
local _active = {}
local _tweenService = nil

local function _getTweenService()
	if not _tweenService then
		_tweenService = Environment.GetService("TweenService")
	end
	return _tweenService
end

local function _setProp(inst, prop, val)
	inst[prop] = val
end

local function _cancelTween(tween)
	tween:Cancel()
end

local function _disconnectConn(conn)
	conn:Disconnect()
end

local function _createTween(ts, inst, info, props)
	return ts:Create(inst, info, props)
end

local function _playTween(tween)
	tween:Play()
end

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
		pcall(_setProp, inst, prop, val)
	end
end

local function _cancelEntry(inst, entry)
	if not entry or entry.cancelled then
		return
	end
	entry.cancelled = true
	if entry.conn then
		local c = entry.conn
		entry.conn = nil
		pcall(_disconnectConn, c)
	end
	local map = _active[inst]
	if map and entry.props then
		for prop in pairs(entry.props) do
			if map[prop] == entry then
				map[prop] = nil
			end
		end
		if next(map) == nil then
			_active[inst] = nil
		end
	end
	if entry.tween then
		pcall(_cancelTween, entry.tween)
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
		local entry = map[propName]
		if entry then
			_cancelEntry(inst, entry)
		end
		return
	end

	local toCancel = {}
	for _, entry in pairs(map) do
		if entry and not toCancel[entry] then
			toCancel[entry] = true
		end
	end
	for entry in pairs(toCancel) do
		_cancelEntry(inst, entry)
	end
	_active[inst] = nil
end

function Animator.Tween(inst, presetOrInfo, props, callback)
	if inst == nil or type(props) ~= "table" or next(props) == nil then
		if type(callback) == "function" then
			pcall(callback, Enum.PlaybackState.Completed)
		end
		return nil
	end

	local info = _resolveInfo(presetOrInfo)
	local map = _active[inst]
	if map then
		local toCancel = {}
		for prop in pairs(props) do
			local existing = map[prop]
			if existing and not toCancel[existing] then
				toCancel[existing] = true
			end
		end
		for existing in pairs(toCancel) do
			_cancelEntry(inst, existing)
		end
	end

	local tweenService = _getTweenService()
	if not tweenService then
		_applyDirect(inst, props)
		if type(callback) == "function" then
			pcall(callback, Enum.PlaybackState.Completed)
		end
		return nil
	end

	local okCreate, tween = pcall(_createTween, tweenService, inst, info, props)

	if not okCreate or tween == nil then
		_applyDirect(inst, props)
		if type(callback) == "function" then
			pcall(callback, Enum.PlaybackState.Completed)
		end
		return nil
	end

	local propsCopy = {}
	for prop in pairs(props) do
		propsCopy[prop] = true
	end
	local entry = {
		tween = tween,
		conn = nil,
		props = propsCopy,
		cancelled = false,
	}

	-- Re-fetch or re-create map after cancellations (safe under Immediate SignalBehavior)
	map = _active[inst]
	if not map then
		map = {}
		_active[inst] = map
	end
	for prop in pairs(propsCopy) do
		map[prop] = entry
	end

	entry.conn = tween.Completed:Connect(function(playbackState)
		if entry.conn then
			local c = entry.conn
			entry.conn = nil
			pcall(_disconnectConn, c)
		end
		local currentMap = _active[inst]
		if currentMap then
			for prop in pairs(propsCopy) do
				if currentMap[prop] == entry then
					currentMap[prop] = nil
				end
			end
			if next(currentMap) == nil then
				_active[inst] = nil
			end
		end
		if not entry.cancelled and playbackState == Enum.PlaybackState.Completed and type(callback) == "function" then
			pcall(callback, playbackState)
		end
	end)

	local okPlay = pcall(_playTween, tween)
	if not okPlay then
		entry.cancelled = true
		if entry.conn then
			local c = entry.conn
			entry.conn = nil
			pcall(_disconnectConn, c)
		end
		local currentMap = _active[inst]
		if currentMap then
			for prop in pairs(propsCopy) do
				if currentMap[prop] == entry then
					currentMap[prop] = nil
				end
			end
			if next(currentMap) == nil then
				_active[inst] = nil
			end
		end
		_applyDirect(inst, props)
		if type(callback) == "function" then
			pcall(callback, Enum.PlaybackState.Completed)
		end
		return nil
	end

	return tween
end

return Animator

--!nocheck
-- TweenService on the virtual clock.
local S = require('./scheduler')
local T = require('./types')
local Core = require('./instance')
local roblox = require('@lune/roblox')

local data, DATA = Core.data, Core.DATA

local Tween = {}
local active = {} -- array of tween data

function Tween.reset()
	table.clear(active)
end

local function lerpUDim(a, b, t)
	return roblox.UDim.new(a.Scale + (b.Scale - a.Scale) * t, a.Offset + (b.Offset - a.Offset) * t)
end

local function lerp(a, b, t)
	local k = T.typeof(a)
	if k == 'number' then
		return a + (b - a) * t
	elseif k == 'boolean' then
		return if t >= 1 then b else a
	elseif k == 'UDim' then
		return lerpUDim(a, b, t)
	elseif k == 'UDim2' then
		return roblox.UDim2.new(lerpUDim(a.X, b.X, t), lerpUDim(a.Y, b.Y, t))
	elseif k == 'Rect' then
		return roblox.Rect.new(a.Min:Lerp(b.Min, t), a.Max:Lerp(b.Max, t))
	end
	return a:Lerp(b, t)
end

local CAN = {
	number = true, boolean = true, Vector2 = true, Vector3 = true, CFrame = true, Color3 = true, UDim = true,
	UDim2 = true, Rect = true, EnumItem = false,
}

local function bounceOut(t)
	local n, d = 7.5625, 2.75
	if t < 1 / d then
		return n * t * t
	elseif t < 2 / d then
		t -= 1.5 / d
		return n * t * t + 0.75
	elseif t < 2.5 / d then
		t -= 2.25 / d
		return n * t * t + 0.9375
	end
	t -= 2.625 / d
	return n * t * t + 0.984375
end

-- all written as the "In" curve
local CURVES = {
	Linear = function(t)
		return t
	end,
	Sine = function(t)
		return 1 - math.cos(t * math.pi / 2)
	end,
	Quad = function(t)
		return t * t
	end,
	Cubic = function(t)
		return t ^ 3
	end,
	Quart = function(t)
		return t ^ 4
	end,
	Quint = function(t)
		return t ^ 5
	end,
	Exponential = function(t)
		return t == 0 and 0 or 2 ^ (10 * t - 10)
	end,
	Circular = function(t)
		return 1 - math.sqrt(1 - t * t)
	end,
	Back = function(t)
		return 2.70158 * t ^ 3 - 1.70158 * t * t
	end,
	Elastic = function(t)
		if t == 0 or t == 1 then
			return t
		end
		return -(2 ^ (10 * t - 10)) * math.sin((t * 10 - 10.75) * 2 * math.pi / 3)
	end,
	Bounce = function(t)
		return 1 - bounceOut(1 - t)
	end,
}

local function ease(style, direction, t)
	local f = CURVES[style.Name]
	if style.Name == 'Linear' then
		return t
	elseif direction.Name == 'In' then
		return f(t)
	elseif direction.Name == 'Out' then
		return 1 - f(1 - t)
	end
	return t < 0.5 and f(t * 2) / 2 or 1 - f(2 - t * 2) / 2
end

local function setState(tw, name)
	Core.set(tw, 'PlaybackState', T.Enum.PlaybackState[name])
end

local function finish(tw, name)
	local i = table.find(active, tw)
	if i then
		table.remove(active, i)
	end
	tw.ext.elapsed = 0
	setState(tw, name)
	Core.fire(tw, 'Completed', T.Enum.PlaybackState[name])
end

local function play(self)
	local tw = data(self)
	local e = tw.ext
	if Core.read(tw, 'PlaybackState') ~= T.Enum.PlaybackState.Paused then
		e.elapsed = 0
		e.from = {}
		for prop in e.goal do
			e.from[prop] = e.target.proxy[prop]
		end
	end
	-- a new tween takes a property away from an older one
	for _, other in table.clone(active) do
		if other ~= tw and other.ext.target == e.target then
			for prop in e.goal do
				if other.ext.goal[prop] ~= nil then
					finish(other, 'Cancelled')
					break
				end
			end
		end
	end
	if not table.find(active, tw) then
		table.insert(active, tw)
	end
	setState(tw, 'Playing')
end

local function step(tw, dt)
	local e = tw.ext
	if tw.ctx.dead or e.target.destroyed then
		table.remove(active, table.find(active, tw))
		return
	end
	e.elapsed += dt
	local info = e.info
	local run = info.Time * (info.Reverses and 2 or 1)
	local cycle = info.DelayTime + run
	local n = cycle > 0 and math.floor(e.elapsed / cycle) or math.huge
	local over = info.RepeatCount >= 0 and (e.elapsed >= cycle * (info.RepeatCount + 1) - 1e-9)
	local alpha
	if over or cycle <= 0 then
		alpha = info.Reverses and 0 or 1
	else
		local at = e.elapsed - n * cycle - info.DelayTime
		if at < 0 then
			return
		end
		local x = info.Time > 0 and at / info.Time or 1
		if x > 1 then
			x = info.Reverses and math.max(0, 2 - x) or 1
		end
		alpha = ease(info.EasingStyle, info.EasingDirection, x)
	end
	for prop, goal in e.goal do
		e.target.proxy[prop] = lerp(e.from[prop], goal, alpha)
	end
	if over then
		finish(tw, 'Completed')
	end
end

function Tween.step(dt)
	for _, tw in table.clone(active) do
		if table.find(active, tw) then
			step(tw, dt)
		end
	end
end

local function create(ctx, inst, info, goal)
	local target = DATA[inst]
	assert(target, 'TweenService:Create argument 1 must be an Instance')
	assert(T.typeof(info) == 'TweenInfo', 'TweenService:Create argument 2 must be a TweenInfo')
	for prop, value in goal do
		local ok, now = pcall(function()
			return target.proxy[prop]
		end)
		if not ok then
			error('TweenService:Create no property named \'' .. tostring(prop) .. '\' for object \'' .. target.name .. '\'', 3)
		end
		local a, b = T.typeof(now), T.typeof(value)
		if a ~= b or not CAN[a] then
			error(string.format('TweenService:Create property named \'%s\' cannot be tweened due to type mismatch (%s, %s)',
				prop, a, b), 3)
		end
	end
	local tw = Core.create('Tween', ctx)
	tw.ext.target, tw.ext.info, tw.ext.goal, tw.ext.elapsed = target, info, table.clone(goal), 0
	return tw.proxy
end

Core.def('TweenService', {
	methods = {
		Create = function(self, inst, info, goal)
			return create(data(self).ctx, inst, info, goal)
		end,
		GetValue = function(_, alpha, style, direction)
			return ease(style, direction, math.clamp(alpha, 0, 1))
		end,
	},
})

Core.def('TweenBase', {
	events = { 'Completed' },
	methods = {
		Play = play,
		Cancel = function(self)
			local tw = data(self)
			if table.find(active, tw) or Core.read(tw, 'PlaybackState') == T.Enum.PlaybackState.Paused then
				finish(tw, 'Cancelled')
			end
		end,
		Pause = function(self)
			local tw = data(self)
			local i = table.find(active, tw)
			if i then
				table.remove(active, i)
				setState(tw, 'Paused')
			end
		end,
	},
})

Core.def('Tween', {
	get = {
		Instance = function(d)
			return d.ext.target.proxy
		end,
		TweenInfo = function(d)
			return d.ext.info
		end,
	},
})

local function guiTween(prop)
	return function(self, goal, direction, style, time, override, callback)
		local d = data(self)
		local info = T.TweenInfo.new(time or 1, style or T.Enum.EasingStyle.Quad, direction or T.Enum.EasingDirection.Out)
		local tween = create(d.ctx, self, info, { [prop] = goal })
		if callback then
			tween.Completed:Once(callback)
		end
		tween:Play()
		return true
	end
end

Core.def('GuiObject', {
	methods = { TweenPosition = guiTween('Position'), TweenSize = guiTween('Size') },
})

return Tween

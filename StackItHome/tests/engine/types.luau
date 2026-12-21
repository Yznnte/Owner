--!nocheck
-- Enum (from the API dump) and the datatypes @lune/roblox does not have.
local api = require('./api')
local roblox = require('@lune/roblox')

local T = {}

-- newproxy userdata ignore __type, so game code gets this typeof instead
local TYPES = setmetatable({}, { __mode = 'k' })
T.TYPES = TYPES
function T.typeof(v)
	return TYPES[v] or typeof(v)
end

local function proxy(typeName: string, index, tostr, newindex)
	local p = newproxy(true)
	TYPES[p] = typeName
	local mt = getmetatable(p)
	mt.__index = index
	mt.__newindex = newindex
	if tostr then
		mt.__tostring = tostr
	end
	return p
end

local function strictIndex(typeName: string, members)
	return function(_, key)
		local v = members[key]
		if v == nil then
			error(tostring(key) .. ' is not a valid member of ' .. typeName, 2)
		end
		return v
	end
end

-- ENUM -------------------------------------------------------------------------------------------
local enumCache = {}

local function makeEnum(name: string)
	local list = api.enums[name]
	if not list then
		return nil
	end
	local byName, byValue, all = {}, {}, {}
	local enum
	local members = {
		GetEnumItems = function()
			return table.clone(all)
		end,
		FromName = function(_, n)
			return byName[n]
		end,
		FromValue = function(_, v)
			return byValue[v]
		end,
	}
	enum = proxy('Enum', function(_, key)
		local v = byName[key] or members[key]
		if not v then
			error(string.format('%s is not a valid member of "Enum.%s"', tostring(key), name), 2)
		end
		return v
	end, function()
		return name
	end)
	for _, it in list do
		local item
		item = proxy('EnumItem', strictIndex('EnumItem', {
			Name = it[1], Value = it[2], EnumType = enum,
			IsA = function(_, n)
				return n == name
			end,
		}), function()
			return 'Enum.' .. name .. '.' .. it[1]
		end)
		byName[it[1]] = item
		byValue[it[2]] = byValue[it[2]] or item
		table.insert(all, item)
	end
	return enum
end

local function getEnum(name: string)
	local e = enumCache[name]
	if not e then
		e = makeEnum(name)
		enumCache[name] = e
	end
	return e
end

T.Enum = proxy('Enums', function(_, key)
	if key == 'GetEnums' then
		return function()
			local out = {}
			for n in api.enums do
				table.insert(out, getEnum(n))
			end
			return out
		end
	end
	return getEnum(key) or error(tostring(key) .. ' is not a valid member of "Enum"', 2)
end)

-- turns any value coming from @lune/roblox defaults into our world
function T.fromLune(v)
	if typeof(v) == 'EnumItem' then
		local e, i = string.match(tostring(v), '^Enum%.([%w_]+)%.([%w_]+)$')
		-- the database knows a few enums the API dump does not
		local ok, item = pcall(function()
			return T.Enum[e][i]
		end)
		return ok and item or nil
	end
	return v
end

-- RANDOM (xorshift; same seed = same run here, not the same numbers as Roblox) ---------------------
local Random = {}
local autoSeed = 7919

local function newRandom(state: number)
	local self
	local function nextBits()
		state = bit32.bxor(state, bit32.lshift(state, 13))
		state = bit32.bxor(state, bit32.rshift(state, 17))
		state = bit32.bxor(state, bit32.lshift(state, 5))
		return state
	end
	local function check(s)
		if s ~= self then
			error('Expected \':\' not \'.\' calling a Random method', 3)
		end
	end
	local m = {}
	function m.NextNumber(s, a: number?, b: number?)
		check(s)
		local r = nextBits() / 4294967296
		if a then
			return a + r * (b - a)
		end
		return r
	end
	function m.NextInteger(s, a: number, b: number)
		check(s)
		a, b = math.ceil(a), math.floor(b)
		if b < a then
			error('invalid argument #2 to \'NextInteger\' (interval is empty)', 2)
		end
		return a + nextBits() % (b - a + 1)
	end
	function m.NextUnitVector(s)
		local z, t = m.NextNumber(s, -1, 1), m.NextNumber(s, 0, math.pi * 2)
		local r = math.sqrt(1 - z * z)
		return roblox.Vector3.new(r * math.cos(t), r * math.sin(t), z)
	end
	function m.Shuffle(s, t)
		for i = #t, 2, -1 do
			local j = m.NextInteger(s, 1, i)
			t[i], t[j] = t[j], t[i]
		end
	end
	function m.Clone(s)
		check(s)
		return newRandom(state)
	end
	self = proxy('Random', strictIndex('Random', m))
	return self
end

function Random.new(seed: number?)
	if seed == nil then
		autoSeed += 104729
		seed = autoSeed
	end
	local s = bit32.bxor(math.floor(seed) % 4294967296, 0x9E3779B9)
	local r = newRandom(if s == 0 then 1 else s)
	r:NextNumber()
	r:NextNumber()
	return r
end
T.Random = Random

-- TWEENINFO --------------------------------------------------------------------------------------
T.TweenInfo = {}
function T.TweenInfo.new(time, style, direction, repeats, reverses, delayTime)
	if style ~= nil and T.typeof(style) ~= 'EnumItem' then
		error('TweenInfo.new: EasingStyle expected', 2)
	end
	return proxy('TweenInfo', strictIndex('TweenInfo', {
		Time = time or 1, EasingStyle = style or T.Enum.EasingStyle.Quad,
		EasingDirection = direction or T.Enum.EasingDirection.Out, RepeatCount = repeats or 0,
		Reverses = reverses or false, DelayTime = delayTime or 0,
	}))
end

-- PARAMS -----------------------------------------------------------------------------------------
local function params(typeName: string, defaults)
	local v = table.clone(defaults)
	v.FilterDescendantsInstances = {}
	local p
	p = proxy(typeName, function(_, key)
		if key == 'AddToFilter' then
			return function(_, x)
				for _, i in (type(x) == 'table' and x or { x }) do
					table.insert(v.FilterDescendantsInstances, i)
				end
			end
		end
		if v[key] == nil then
			error(tostring(key) .. ' is not a valid member of ' .. typeName, 2)
		end
		return v[key]
	end, nil, function(_, key, value)
		if v[key] == nil then
			error(tostring(key) .. ' is not a valid member of ' .. typeName, 2)
		end
		v[key] = value
	end)
	return p
end

T.RaycastParams = {
	new = function()
		return params('RaycastParams', {
			FilterType = T.Enum.RaycastFilterType.Exclude, IgnoreWater = false, CollisionGroup = 'Default',
			RespectCanCollide = false, BruteForceAllSlow = false,
		})
	end,
}
T.OverlapParams = {
	new = function()
		return params('OverlapParams', {
			FilterType = T.Enum.RaycastFilterType.Exclude, MaxParts = 0, CollisionGroup = 'Default',
			RespectCanCollide = false, BruteForceAllSlow = false,
		})
	end,
}

function T.raycastResult(fields)
	return proxy('RaycastResult', strictIndex('RaycastResult', fields))
end

-- Font takes enum items, so it has to be built from ours
T.Font = {}
local function font(family, weight, style)
	weight = weight or T.Enum.FontWeight.Regular
	style = style or T.Enum.FontStyle.Normal
	return proxy('Font', strictIndex('Font', {
		Family = family, Weight = weight, Style = style,
		Bold = weight.Value >= 600,
	}))
end
T.Font.new = font
function T.Font.fromEnum(e)
	return font('rbxasset://fonts/families/' .. e.Name .. '.json')
end
function T.Font.fromName(name, weight, style)
	return font('rbxasset://fonts/families/' .. name .. '.json', weight, style)
end
function T.Font.fromId(id, weight, style)
	return font('rbxassetid://' .. id, weight, style)
end

return T

--!nocheck
--!native
--!optimize 2
-- Property defaults (from the reflection database inside Lune) and type checks on writes.
local api = require('./api')
local T = require('./types')
local roblox = require('@lune/roblox')

local V = {}
local DATA

function V.bind(data)
	DATA = data
end

local db = roblox.getReflectionDatabase()
local classDefaults = {}

-- places where the database has no default or Studio differs
local OVERRIDE = {
	Humanoid = { Health = 100 },
	Player = { CameraMaxZoomDistance = 400, CameraMinZoomDistance = 0.5 },
	Lighting = { ClockTime = 14 },
	UIListLayout = {
		FillDirection = T.Enum.FillDirection.Vertical, HorizontalAlignment = T.Enum.HorizontalAlignment.Left,
		VerticalAlignment = T.Enum.VerticalAlignment.Top,
	},
	Camera = { FieldOfView = 70, ViewportSize = roblox.Vector2.new(844, 390), CFrame = roblox.CFrame.new(0, 20, 20) },
	ScreenGui = { Enabled = true, DisplayOrder = 0, ResetOnSpawn = true },
	SurfaceGui = { Enabled = true },
	BillboardGui = { Enabled = true },
}

local byType = {
	Vector3 = roblox.Vector3.zero, Vector2 = roblox.Vector2.zero, CFrame = roblox.CFrame.identity,
	Color3 = roblox.Color3.new(), UDim2 = roblox.UDim2.new(), UDim = roblox.UDim.new(), ContentId = '', Content = '',
	ProtectedString = '',
}

local NONE = {}
local resolved = {} -- [class][key]

local function compute(class: string, key: string, m)
	local t = classDefaults[class]
	if not t then
		t = {}
		local c = db:GetClass(class)
		while c do
			for k, v in c.DefaultProperties do
				if t[k] == nil then
					t[k] = T.fromLune(v)
				end
			end
			c = c.Superclass and db:GetClass(c.Superclass)
		end
		local at = api.classes[class]
		while at do
			for k, v in OVERRIDE[at.name] or {} do
				t[k] = v
			end
			at = at.super and api.classes[at.super]
		end
		classDefaults[class] = t
	end
	local v = t[key]
	if v ~= nil then
		local k = string.sub(m.type, 1, 1)
		-- the database stores some values differently than the API exposes them
		if (k == 'D' and T.typeof(v) == string.sub(m.type, 2)) or (k == 'b' and type(v) == 'boolean')
			or (k == 'n' and type(v) == 'number') or (k == 's' and type(v) == 'string') or (k == 'E' and T.typeof(v) == 'EnumItem')
		then
			return v
		end
		if key == 'FontFace' then
			return T.Font.fromName('SourceSansPro')
		end
	end
	local k = string.sub(m.type, 1, 1)
	if k == 'b' then
		return false
	elseif k == 'n' then
		return 0
	elseif k == 's' then
		return ''
	elseif k == 'E' then
		local name = string.sub(m.type, 2)
		return T.Enum[name][api.enums[name][1][1]]
	elseif k == 'D' then
		return byType[string.sub(m.type, 2)]
	end
	return nil
end

function V.default(class: string, key: string, m)
	local t = resolved[class]
	if not t then
		t = {}
		resolved[class] = t
	end
	local v = t[key]
	if v == nil then
		v = compute(class, key, m)
		t[key] = if v == nil then NONE else v
		return v
	end
	return if v == NONE then nil else v
end

local CHECKED = {
	Vector3 = true, Vector2 = true, CFrame = true, Color3 = true, UDim = true, UDim2 = true, Rect = true,
	NumberRange = true, NumberSequence = true, ColorSequence = true, Font = true, BrickColor = true,
}

function V.coerce(class: string, key: string, m, value)
	local k, name = string.sub(m.type, 1, 1), string.sub(m.type, 2)
	local ok = true
	if k == 'b' then
		ok = type(value) == 'boolean'
	elseif k == 'n' then
		ok = type(value) == 'number'
	elseif k == 's' then
		if type(value) == 'number' then
			value = tostring(value)
		end
		ok = type(value) == 'string'
	elseif k == 'E' then
		if T.typeof(value) == 'EnumItem' then
			ok = value.EnumType == T.Enum[name]
		else
			local found
			for _, item in T.Enum[name]:GetEnumItems() do
				if item.Name == value or item.Value == value then
					found = item
					break
				end
			end
			ok, value = found ~= nil, found
		end
	elseif k == 'I' then
		if value ~= nil then
			local d = DATA[value]
			ok = d ~= nil and api.isA(d.class, name)
		end
	elseif CHECKED[name] then
		ok = T.typeof(value) == name
	end
	if not ok then
		error(string.format('invalid argument #3 to \'%s.%s\' (%s expected, got %s)', class, key,
			k == 'b' and 'boolean' or k == 'n' and 'number' or k == 's' and 'string' or name, T.typeof(value)), 3)
	end
	return value
end

return V

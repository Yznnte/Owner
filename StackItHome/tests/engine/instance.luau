--!nocheck
--!native
--!optimize 2
-- The Instance core: proxies with the members of the real API, parenting, destroying.
local api = require('./api')
local T = require('./types')
local S = require('./scheduler')
local Signal = require('./signal')
local roblox = require('@lune/roblox')
local V = require('./values')

local Core = {}
local DATA = setmetatable({}, { __mode = 'k' })
Core.DATA = DATA
V.bind(DATA)

-- CLASS BEHAVIOUR: other files register methods, computed getters/setters and supported events
local defs, resolved = {}, {}

function Core.def(class: string, def)
	local at = defs[class]
	if not at then
		at = { methods = {}, get = {}, set = {}, events = {} }
		defs[class] = at
	end
	for _, field in { 'methods', 'get', 'set' } do
		for k, v in def[field] or {} do
			at[field][k] = v
		end
	end
	for _, name in def.events or {} do
		at.events[name] = true
	end
	at.init = def.init or at.init
end

function Core.lookup(class: string, field: string, key: string)
	local c = resolved[class]
	if not c then
		c = { methods = {}, get = {}, set = {}, events = {}, inits = {} }
		local at = api.classes[class]
		while at do
			local d = defs[at.name]
			if d then
				for _, f in { 'methods', 'get', 'set', 'events' } do
					for k, v in d[f] do
						if c[f][k] == nil then
							c[f][k] = v
						end
					end
				end
				if d.init then
					table.insert(c.inits, 1, d.init)
				end
			end
			at = at.super and api.classes[at.super]
		end
		resolved[class] = c
	end
	if key then
		return c[field][key]
	end
	return c[field]
end

function Core.data(inst, what: string?)
	local d = DATA[inst]
	if not d then
		error((what or 'Instance') .. ' expected, got ' .. T.typeof(inst), 3)
	end
	return d
end

function Core.fire(d, name: string, ...)
	local s = d.signals[name]
	if s then
		Signal.fire(s, ...)
	end
end

function Core.signal(d, name: string)
	local s = d.signals[name]
	if not s then
		s = Signal.new(d.ctx, d.class .. '.' .. name)
		d.signals[name] = s
		local hook = d.onConnect and d.onConnect[name]
		s.onConnect = hook
		if d.locked then
			s.list = {}
		end
	end
	return s
end

local function fullName(d): string
	local parts = {}
	while d and d.class ~= 'DataModel' do
		table.insert(parts, 1, d.name)
		d = d.parent
	end
	return table.concat(parts, '.')
end
Core.fullName = fullName

function Core.findChild(d, name: string)
	for _, c in d.children do
		if c.name == name then
			return c
		end
	end
	return nil
end

function Core.read(d, key: string)
	local m = api.member(d.class, key)
	if not m or m.kind ~= 'P' then
		error('internal: no property ' .. d.class .. '.' .. key)
	end
	local get = Core.lookup(d.class, 'get', key)
	if get then
		return get(d)
	end
	local v = d.props[key]
	if v == nil then
		return V.default(d.class, key, m)
	end
	if string.byte(m.type) == 73 then -- 'I': instance references are translated into the reader's tree
		return Core.translate(v, d.ctx)
	end
	return v
end

-- the same instance as seen from another context (nil if that side does not have it)
function Core.translate(proxy, ctx)
	local d = DATA[proxy]
	if not d then
		return nil
	end
	if d.ctx == ctx then
		return proxy
	end
	local server = d.source or d
	if ctx.isServer then
		return server.ctx.isServer and server.proxy or nil
	end
	local t = server.twins and server.twins[ctx]
	return t and t.proxy or nil
end

function Core.changed(d, key: string)
	local changed = d.signals.Changed
	if changed then
		if api.isA(d.class, 'ValueBase') then
			if key == 'Value' then
				Signal.fire(changed, Core.read(d, key))
			end
		else
			Signal.fire(changed, key)
		end
	end
	local s = d.propSignals and d.propSignals[key]
	if s then
		Signal.fire(s)
	end
end

-- engine-internal write: fires signals and replicates
function Core.set(d, key: string, value)
	local old = d.props[key]
	if old == nil then
		old = V.default(d.class, key, api.member(d.class, key))
	end
	if old == value then
		return
	end
	d.props[key] = value
	if d.signals.Changed or d.propSignals then
		Core.changed(d, key)
	end
	if d.twins then
		for _, t in d.twins do
			Core.set(t, key, value)
		end
	end
end

local stubs = {}
local function stub(class: string, key: string)
	local id = class .. ':' .. key
	local f = stubs[id]
	if not f then
		f = function()
			local msg = 'not implemented: ' .. id
			S.report('error', msg, debug.traceback(msg, 2), S.current())
			error(msg, 2)
		end
		stubs[id] = f
	end
	return f
end

-- per class and property: what a plain read needs, so that hot code does not search every time
local fast = {}
local function plain(class: string, key)
	local t = fast[class]
	if not t then
		t = {}
		fast[class] = t
	end
	local e = t[key]
	if e == nil then
		local m = api.member(class, key)
		e = m ~= nil and m.kind == 'P' and m.mode ~= 'x' and string.byte(m.type) ~= 73
			and Core.lookup(class, 'get', key) == nil
		t[key] = e
	end
	return e
end

local function index(d, key)
	local m = api.member(d.class, key)
	if m then
		local kind = m.kind
		if kind == 'P' then
			if m.mode == 'x' then
				error(string.format('The current thread cannot read \'%s\' (lacking capability)', key), 3)
			end
			return Core.read(d, key)
		elseif m.locked then
			error(string.format('The current thread cannot use \'%s\' (lacking capability)', key), 3)
		elseif kind == 'F' then
			return Core.lookup(d.class, 'methods', key) or stub(d.class, key)
		elseif kind == 'S' then
			if not Core.lookup(d.class, 'events', key) then
				local msg = 'not implemented: event ' .. d.class .. '.' .. key
				S.report('error', msg, debug.traceback(msg, 3), S.current())
				error(msg, 3)
			end
			return Core.signal(d, key).proxy
		end
		error(string.format('%s is a callback member of %s; you can only set the callback value', key, d.class), 3)
	end
	if type(key) == 'string' then
		local c = Core.findChild(d, key)
		if c then
			return c.proxy
		end
	end
	error(string.format('%s is not a valid member of %s "%s"', tostring(key), d.class, fullName(d)), 3)
end

local function newindex(d, key, value)
	if key == 'Parent' then
		if value ~= nil and not DATA[value] then
			error('invalid argument #3 (Instance expected, got ' .. T.typeof(value) .. ')', 3)
		end
		Core.setParent(d, value and DATA[value], 3)
		return
	end
	local m = api.member(d.class, key)
	if not m or (m.kind ~= 'P' and m.kind ~= 'C') then
		error(string.format('%s is not a valid member of %s "%s"', tostring(key), d.class, fullName(d)), 3)
	end
	if m.kind == 'C' then
		d.props[key] = value
		local hook = d.onConnect and d.onConnect[key]
		if hook then
			hook()
		end
		return
	end
	if m.mode ~= 'w' then
		error(string.format('Unable to assign property %s. Property is read only', key), 3)
	end
	value = V.coerce(d.class, key, m, value)
	local set = Core.lookup(d.class, 'set', key)
	if set then
		set(d, value)
	elseif string.byte(m.type) == 73 and value == nil then
		if d.props[key] ~= nil then
			d.props[key] = nil
			Core.changed(d, key)
			for _, t in d.twins or {} do
				t.props[key] = nil
				Core.changed(t, key)
			end
		end
	else
		Core.set(d, key, value)
	end
end

function Core.create(class: string, ctx)
	local proxy = newproxy(true)
	local d = {
		proxy = proxy, class = class, ctx = ctx, name = class, children = {}, props = {},
		attrs = {}, tags = {}, signals = {}, ext = {},
	}
	local mt = getmetatable(proxy)
	T.TYPES[proxy] = 'Instance'
	mt.__index = function(_, key)
		local v = d.props[key]
		if v ~= nil and plain(class, key) then
			return v
		end
		return index(d, key)
	end
	mt.__newindex = function(_, key, value)
		newindex(d, key, value)
	end
	mt.__tostring = function()
		return d.name
	end
	mt.__metatable = 'The metatable is locked'
	DATA[proxy] = d
	for _, init in Core.lookup(class, 'inits') do
		init(d)
	end
	return d
end

-- Instance.new as game code of one context sees it
function Core.constructor(ctx)
	return {
		new = function(class: string, parent)
			local c = api.classes[class]
			if not c or c.notCreatable or c.service then
				error(string.format('Unable to create an Instance of type "%s"', tostring(class)), 2)
			end
			local d = Core.create(class, ctx)
			if parent then
				Core.setParent(d, Core.data(parent), 2)
			end
			return d.proxy
		end,
		fromExisting = function(inst)
			return (Core.data(inst).proxy :: any):Clone()
		end,
	}
end

return Core

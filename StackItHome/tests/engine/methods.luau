--!nocheck
--!native
--!optimize 2
-- Methods every Instance has: searching, attributes, tags, signals, Clone, Destroy.
local api = require('./api')
local S = require('./scheduler')
local Signal = require('./signal')
local Core = require('./instance')
local T = require('./types')
require('./tree')

local data = Core.data
local M = {}

local function find(d, pred, recursive: boolean?)
	for _, c in d.children do
		if pred(c) then
			return c
		end
		if recursive then
			local f = find(c, pred, true)
			if f then
				return f
			end
		end
	end
	return nil
end

local function px(d)
	return d and d.proxy or nil
end

function M.FindFirstChild(self, name, recursive)
	local d = data(self)
	if type(name) ~= 'string' then
		error('invalid argument #1 to \'FindFirstChild\' (string expected)', 2)
	end
	return px(find(d, function(c)
		return c.name == name
	end, recursive))
end

function M.FindFirstDescendant(self, name)
	return M.FindFirstChild(self, name, true)
end

function M.FindFirstChildOfClass(self, class)
	return px(find(data(self), function(c)
		return c.class == class
	end))
end

function M.FindFirstChildWhichIsA(self, class, recursive)
	return px(find(data(self), function(c)
		return api.isA(c.class, class)
	end, recursive))
end

local function ancestor(self, pred)
	local a = data(self).parent
	while a and not pred(a) do
		a = a.parent
	end
	return px(a)
end

function M.FindFirstAncestor(self, name)
	return ancestor(self, function(a)
		return a.name == name
	end)
end

function M.FindFirstAncestorOfClass(self, class)
	return ancestor(self, function(a)
		return a.class == class
	end)
end

function M.FindFirstAncestorWhichIsA(self, class)
	return ancestor(self, function(a)
		return api.isA(a.class, class)
	end)
end

function M.WaitForChild(self, name, timeout)
	local d = data(self)
	local c = Core.findChild(d, name)
	if c then
		return c.proxy
	end
	local co = coroutine.running()
	d.waiters = d.waiters or {}
	local list = d.waiters[name]
	if not list then
		list = {}
		d.waiters[name] = list
	end
	table.insert(list, co)
	local ctx = S.current()
	if timeout then
		S.after(timeout, ctx, function()
			local i = table.find(list, co)
			if i then
				table.remove(list, i)
				S.resume(co, nil)
			end
		end)
	else
		local trace = debug.traceback()
		S.after(5, ctx, function()
			if table.find(list, co) then
				S.report('warn', string.format('Infinite yield possible on \'%s:WaitForChild("%s")\'', Core.fullName(d), name), trace, ctx)
			end
		end)
	end
	return coroutine.yield()
end

function M.GetChildren(self)
	local out = {}
	for i, c in data(self).children do
		out[i] = c.proxy
	end
	return out
end

local function collect(d, out)
	for _, c in d.children do
		table.insert(out, c.proxy)
		collect(c, out)
	end
	return out
end

function M.GetDescendants(self)
	return collect(data(self), {})
end

function M.GetFullName(self)
	return Core.fullName(data(self))
end

function M.IsA(self, class)
	return api.isA(data(self).class, class)
end

function M.IsDescendantOf(self, other)
	local a = data(self).parent
	if other == nil then
		return false
	end
	while a do
		if a.proxy == other then
			return true
		end
		a = a.parent
	end
	return false
end

function M.IsAncestorOf(self, other)
	return M.IsDescendantOf(other, self)
end

-- ATTRIBUTES -------------------------------------------------------------------------------------
local ATTR = {
	string = true, boolean = true, number = true, Vector3 = true, Vector2 = true, CFrame = true, Color3 = true,
	UDim = true, UDim2 = true, BrickColor = true, NumberRange = true, NumberSequence = true, ColorSequence = true,
	Rect = true, Font = true, EnumItem = true,
}

local function setAttr(d, name, value)
	if d.attrs[name] == value then
		return
	end
	d.attrs[name] = value
	Core.fire(d, 'AttributeChanged', name)
	local s = d.attrSignals and d.attrSignals[name]
	if s then
		Signal.fire(s)
	end
	for _, t in d.twins or {} do
		setAttr(t, name, value)
	end
end

function M.SetAttribute(self, name, value)
	local d = data(self)
	if type(name) ~= 'string' or #name > 100 or not string.match(name, '^[%w_]+$') or string.sub(name, 1, 3) == 'RBX' then
		error('Attribute name "' .. tostring(name) .. '" is not allowed', 2)
	end
	if value ~= nil and not ATTR[T.typeof(value)] then
		error(T.typeof(value) .. ' is not a supported attribute type', 2)
	end
	setAttr(d, name, value)
end

function M.GetAttribute(self, name)
	return data(self).attrs[name]
end

function M.GetAttributes(self)
	return table.clone(data(self).attrs)
end

function M.GetAttributeChangedSignal(self, name)
	local d = data(self)
	d.attrSignals = d.attrSignals or {}
	local s = d.attrSignals[name]
	if not s then
		s = Signal.new(d.ctx, 'attribute ' .. name)
		d.attrSignals[name] = s
	end
	return s.proxy
end

function M.GetPropertyChangedSignal(self, name)
	local d = data(self)
	local m = api.member(d.class, name)
	if not m or m.kind ~= 'P' then
		error(string.format('%s is not a valid property name.', tostring(name)), 2)
	end
	d.propSignals = d.propSignals or {}
	local s = d.propSignals[name]
	if not s then
		s = Signal.new(d.ctx, d.class .. '.' .. name .. ' changed')
		d.propSignals[name] = s
	end
	return s.proxy
end

-- TAGS -------------------------------------------------------------------------------------------
local function setTag(d, tag: string, on: boolean)
	if (d.tags[tag] ~= nil) == on then
		return
	end
	d.tags[tag] = if on then true else nil
	if d.inGame then
		Core.tagIndex(d, tag, on)
	end
	for _, t in d.twins or {} do
		setTag(t, tag, on)
	end
end
Core.setTag = setTag

function M.AddTag(self, tag)
	assert(type(tag) == 'string', 'AddTag: string expected')
	setTag(data(self), tag, true)
end

function M.RemoveTag(self, tag)
	setTag(data(self), tag, false)
end

function M.HasTag(self, tag)
	return data(self).tags[tag] ~= nil
end

function M.GetTags(self)
	local out = {}
	for tag in data(self).tags do
		table.insert(out, tag)
	end
	table.sort(out)
	return out
end

-- LIFE -------------------------------------------------------------------------------------------
function M.Destroy(self)
	Core.destroy(data(self))
end
M.Remove = M.Destroy

function M.ClearAllChildren(self)
	for _, c in table.clone(data(self).children) do
		Core.destroy(c)
	end
end

function M.Clone(self)
	local c = Core.clone(data(self))
	return c and c.proxy
end

Core.def('Instance', {
	methods = M,
	events = {
		'AncestryChanged', 'AttributeChanged', 'ChildAdded', 'ChildRemoved', 'DescendantAdded', 'DescendantRemoving',
		'Destroying', 'Changed',
	},
	get = {
		Name = function(d)
			return d.name
		end,
		ClassName = function(d)
			return d.class
		end,
		Parent = function(d)
			return d.parent and d.parent.proxy or nil
		end,
	},
	set = {
		Name = function(d, name)
			if d.name == name then
				return
			end
			d.name = name
			Core.changed(d, 'Name')
			if d.parent then
				Core.wake(d.parent, d)
			end
			for _, t in d.twins or {} do
				t.name = name
				Core.changed(t, 'Name')
				if t.parent then
					Core.wake(t.parent, t)
				end
			end
		end,
	},
})

return M

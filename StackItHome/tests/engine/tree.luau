--!nocheck
--!native
--!optimize 2
-- Parenting, replication from the server tree into each client tree, destroying and cloning.
local api = require('./api')
local S = require('./scheduler')
local Signal = require('./signal')
local Core = require('./instance')

local DATA = Core.DATA
local fire = Core.fire

local OWNER_ONLY = { PlayerGui = true, Backpack = true, StarterGear = true }

local function walk(d, fn)
	fn(d)
	for _, c in d.children do
		walk(c, fn)
	end
end
Core.walk = walk

-- CollectionService: only instances inside the DataModel are listed
function Core.tagIndex(d, tag: string, on: boolean)
	local ctx = d.ctx
	local set = ctx.tagged[tag]
	if not set then
		set = { list = {}, has = {} }
		ctx.tagged[tag] = set
	end
	if on and not set.has[d] then
		set.has[d] = true
		table.insert(set.list, d)
		local s = ctx.tagAdded[tag]
		if s then
			Signal.fire(s, d.proxy)
		end
	elseif not on and set.has[d] then
		set.has[d] = nil
		table.remove(set.list, table.find(set.list, d))
		local s = ctx.tagRemoved[tag]
		if s then
			Signal.fire(s, d.proxy)
		end
	end
end

local function wake(parent, child)
	local waiters = parent.waiters and parent.waiters[child.name]
	if waiters then
		parent.waiters[child.name] = nil
		for _, co in waiters do
			S.resume(co, child.proxy)
		end
	end
end
Core.wake = wake

-- moves d inside its own tree and fires what Roblox fires; no replication here
local function move(d, parent)
	local old = d.parent
	if old == parent then
		return false
	end
	if old then
		local a = old
		while a do
			if a.signals.DescendantRemoving then
				walk(d, function(x)
					fire(a, 'DescendantRemoving', x.proxy)
				end)
			end
			a = a.parent
		end
		table.remove(old.children, table.find(old.children, d))
	end
	d.parent = parent
	if parent then
		table.insert(parent.children, d)
	end
	local inGame = parent ~= nil and parent.inGame == true
	if inGame ~= (d.inGame == true) then
		walk(d, function(x)
			x.inGame = inGame
			for tag in x.tags do
				Core.tagIndex(x, tag, inGame)
			end
			if x.onGame then
				x.onGame(inGame)
			end
		end)
	end
	return true, old
end

local function announce(d, old)
	local parent = d.parent
	if old then
		fire(old, 'ChildRemoved', d.proxy)
	end
	walk(d, function(x)
		if x.signals.AncestryChanged then
			fire(x, 'AncestryChanged', d.proxy, parent and parent.proxy or nil)
		end
	end)
	if parent and d.parent == parent then
		fire(parent, 'ChildAdded', d.proxy)
		local a = parent
		while a do
			if a.signals.DescendantAdded then
				walk(d, function(x)
					fire(a, 'DescendantAdded', x.proxy)
				end)
			end
			a = a.parent
		end
		wake(parent, d)
	end
	if d.signals.Changed or d.propSignals then
		Core.changed(d, 'Parent')
	end
end

local function visible(d, ctx): boolean
	if d.class == 'Camera' then
		return false
	end
	if OWNER_ONLY[d.class] then
		local p = d.parent
		return p ~= nil and p.ext.userId == ctx.userId
	end
	return true
end

local function twin(s, ctx)
	local t = Core.create(s.class, ctx)
	t.name, t.source = s.name, s
	t.props = table.clone(s.props)
	t.attrs = table.clone(s.attrs)
	t.tags = table.clone(s.tags)
	for k, v in s.ext do
		if type(v) ~= 'table' then
			t.ext[k] = v
		end
	end
	s.twins[ctx] = t
	for _, c in s.children do
		c.replicated, c.twins = true, c.twins or {}
		if visible(c, ctx) then
			local ct = c.twins[ctx] or twin(c, ctx)
			move(ct, t)
		end
	end
	if s.onTwin then
		s.onTwin(t)
	end
	return t
end
Core.twin = twin

-- used when a client context is built: hangs a fresh twin into its DataModel
function Core.attach(t, parent)
	move(t, parent)
end

local function drop(s)
	walk(s, function(x)
		x.replicated, x.twins = false, nil
	end)
end

-- called after a server instance moved: brings every client tree in line
local function replicate(s)
	local parent = s.parent
	local wanted = parent and parent.replicated
	if wanted then
		if not s.replicated then
			walk(s, function(x)
				x.replicated, x.twins = true, x.twins or {}
			end)
		end
		local seen = {}
		for ctx, pt in parent.twins do
			if visible(s, ctx) then
				seen[ctx] = true
				local t = s.twins[ctx] or twin(s, ctx)
				if not t.locked and not pt.locked then
					local moved, old = move(t, pt)
					if moved then
						announce(t, old)
					end
				end
			end
		end
		for ctx, t in s.twins do
			if not seen[ctx] then
				local moved, old = move(t, nil)
				if moved then
					announce(t, old)
				end
				s.twins[ctx] = nil
			end
		end
	elseif s.replicated then
		for _, t in s.twins do
			local moved, old = move(t, nil)
			if moved then
				announce(t, old)
			end
		end
		drop(s)
	end
end

function Core.setParent(d, parent, level: number?)
	level = (level or 2) + 1
	if d.parent == parent then
		return
	end
	if d.locked then
		error(string.format('The Parent property of %s is locked, current parent: NULL, new parent %s', d.name,
			parent and parent.name or 'NULL'), level)
	end
	if d.isService then
		error('Cannot change the parent of the service ' .. d.name, level)
	end
	local a = parent
	while a do
		if a == d then
			error(string.format('Attempt to set %s as its own parent or descendant', d.name), level)
		end
		a = a.parent
	end
	if parent and parent.ctx ~= d.ctx then
		error('fake engine: parenting across client/server trees', level)
	end
	local _, old = move(d, parent)
	if d.ctx.isServer then
		replicate(d)
	end
	announce(d, old)
end

function Core.destroy(d)
	if d.destroyed or d.isService then
		return
	end
	d.destroyed = true
	fire(d, 'Destroying')
	if d.twins then
		local twins = table.clone(d.twins)
		for _, t in twins do
			Core.destroy(t)
		end
		d.twins, d.replicated = nil, false
	end
	local moved, old = move(d, nil)
	if moved then
		announce(d, old)
	end
	d.locked = true
	if d.onDestroy then
		d.onDestroy()
	end
	for _, c in table.clone(d.children) do
		Core.destroy(c)
	end
	for _, s in d.signals do
		Signal.clear(s)
	end
	for _, s in d.propSignals or {} do
		Signal.clear(s)
	end
	for _, s in d.attrSignals or {} do
		Signal.clear(s)
	end
end

function Core.clone(d)
	local map = {}
	local function copy(x)
		if x.props.Archivable == false then
			return nil
		end
		local c = Core.create(x.class, x.ctx)
		c.name = x.name
		c.props = table.clone(x.props)
		c.attrs = table.clone(x.attrs)
		c.tags = table.clone(x.tags)
		for k, v in x.ext do
			if type(v) ~= 'table' then
				c.ext[k] = v
			end
		end
		map[x.proxy] = c.proxy
		for _, child in x.children do
			local cc = copy(child)
			if cc then
				move(cc, c)
			end
		end
		return c
	end
	local root = copy(d)
	if not root then
		return nil
	end
	walk(root, function(x)
		for k, v in x.props do
			if DATA[v] and map[v] then
				x.props[k] = map[v]
			end
		end
	end)
	return root
end

return Core

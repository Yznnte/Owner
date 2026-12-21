--!nocheck
-- RemoteEvents and RemoteFunctions: arguments are validated, copied and delivered one frame later.
local S = require('./scheduler')
local T = require('./types')
local Core = require('./instance')

local data, DATA = Core.data, Core.DATA
local fire = Core.fire

local Net = {}
local packets = {}
Net.sent = 0

function Net.reset()
	packets, Net.sent = {}, 0
end

local VALUES = {
	Vector3 = true, Vector2 = true, CFrame = true, Color3 = true, UDim = true, UDim2 = true, EnumItem = true,
	BrickColor = true, NumberRange = true, NumberSequence = true, ColorSequence = true, Rect = true, Ray = true,
	Instance = true, Font = true, Vector3int16 = true, Vector2int16 = true, PhysicalProperties = true,
}

-- throws on everything Roblox would refuse or silently mangle
local function copy(v, path: string, seen, swap)
	local t = type(v)
	if t == 'nil' or t == 'boolean' or t == 'number' or t == 'string' then
		return v
	end
	if t == 'function' or t == 'thread' then
		error('cannot send a ' .. t .. ' (' .. path .. ')', 0)
	end
	if t ~= 'table' then
		local name = T.typeof(v)
		if not VALUES[name] then
			error('cannot send a ' .. name .. ' value (' .. path .. ')', 0)
		end
		if name == 'Instance' and swap then
			return swap(v)
		end
		return v
	end
	if seen[v] then
		error('cannot send a cyclic table (' .. path .. ')', 0)
	end
	seen[v] = true
	local count, strings, numbers = 0, 0, 0
	for k in v do
		count += 1
		if type(k) == 'string' then
			strings += 1
		elseif type(k) == 'number' then
			numbers += 1
		else
			error('invalid key of type ' .. T.typeof(k) .. ' in a sent table (' .. path .. ')', 0)
		end
	end
	if strings > 0 and numbers > 0 then
		error('cannot send a mixed table: string and number keys (' .. path .. ')', 0)
	end
	local out = {}
	if numbers > 0 then
		for i = 1, count do
			if v[i] == nil then
				error('cannot send a sparse array, or a dictionary with number keys (' .. path .. ')', 0)
			end
			out[i] = copy(v[i], path .. '[' .. i .. ']', seen, swap)
		end
	else
		for k, x in v do
			out[k] = copy(x, path .. '.' .. k, seen, swap)
		end
	end
	seen[v] = nil
	return out
end
Net.copy = copy

local function pack(what: string, ...)
	local args = table.pack(...)
	for i = 1, args.n do
		local ok, e = pcall(copy, args[i], what .. ' argument ' .. i, {})
		if not ok then
			error(e, 3)
		end
		args[i] = copy(args[i], '', {})
	end
	return args
end

local function deliverable(args, ctx)
	local out = { n = args.n }
	for i = 1, args.n do
		out[i] = copy(args[i], '', {}, function(inst)
			return Core.translate(inst, ctx)
		end)
	end
	return out
end

local function hand(p)
	local d, name = p.to, p.event
	if d.destroyed or d.ctx.dead then
		return
	end
	local args = deliverable(p.args, d.ctx)
	local sig = d.signals[name]
	if not sig or #sig.list == 0 then
		-- like Roblox: kept until somebody listens
		d.queue = d.queue or {}
		if #d.queue < 256 then
			table.insert(d.queue, p)
		else
			S.report('warn', 'Remote event invocation queue exhausted for ' .. Core.fullName(d), nil, d.ctx)
		end
		return
	end
	if p.from then
		local player = Core.translate(p.from.proxy, d.ctx)
		if player then
			fire(d, name, player, table.unpack(args, 1, args.n))
		end
	else
		fire(d, name, table.unpack(args, 1, args.n))
	end
end

function Net.step()
	local list = packets
	packets = {}
	for _, p in list do
		hand(p)
	end
end

local function send(to, event: string, args, from)
	Net.sent += 1
	table.insert(packets, { to = to, event = event, args = args, from = from })
end

local function clientOnly(d, what)
	if d.ctx.isServer then
		error(what .. ' can only be called from the client', 3)
	end
end

local function serverOnly(d, what)
	if not d.ctx.isServer then
		error(what .. ' can only be called from the server', 3)
	end
end

local function twinFor(d, player)
	local p = DATA[player]
	if not p or p.class ~= 'Player' then
		error('FireClient: player argument must be a Player object', 3)
	end
	for ctx, t in d.twins or {} do
		if ctx.userId == p.ext.userId then
			return t
		end
	end
	return nil
end

local function remoteInit(d)
	d.onConnect = {}
	for _, event in { 'OnServerEvent', 'OnClientEvent' } do
		d.onConnect[event] = function()
			local q = d.queue
			if q then
				d.queue = nil
				-- after Connect returns
				S.after(0, d.ctx, function()
					for _, p in q do
						hand(p)
					end
				end)
			end
		end
	end
end

local methods = {
	FireServer = function(self, ...)
		local d = data(self)
		clientOnly(d, 'FireServer')
		if d.source then
			send(d.source, 'OnServerEvent', pack('FireServer', ...), DATA[d.ctx.player])
		end
	end,
	FireClient = function(self, player, ...)
		local d = data(self)
		serverOnly(d, 'FireClient')
		local args = pack('FireClient', ...)
		local t = twinFor(d, player)
		if t then
			send(t, 'OnClientEvent', args)
		end
	end,
	FireAllClients = function(self, ...)
		local d = data(self)
		serverOnly(d, 'FireAllClients')
		local args = pack('FireAllClients', ...)
		local list = {}
		for ctx, t in d.twins or {} do
			table.insert(list, t)
		end
		table.sort(list, function(a, b)
			return a.ctx.userId < b.ctx.userId
		end)
		for _, t in list do
			send(t, 'OnClientEvent', args)
		end
	end,
}

for _, class in { 'RemoteEvent', 'UnreliableRemoteEvent' } do
	Core.def(class, { init = remoteInit, events = { 'OnServerEvent', 'OnClientEvent' }, methods = methods })
end

local function invoke(target, callback: string, args, player)
	local fn = target.props[callback]
	if not fn then
		error('RemoteFunction has no ' .. callback .. ' callback (the real engine would yield forever)', 3)
	end
	local a = deliverable(args, target.ctx)
	local result
	if player then
		result = table.pack(fn(Core.translate(player, target.ctx), table.unpack(a, 1, a.n)))
	else
		result = table.pack(fn(table.unpack(a, 1, a.n)))
	end
	return result
end

Core.def('RemoteFunction', {
	methods = {
		InvokeServer = function(self, ...)
			local d = data(self)
			clientOnly(d, 'InvokeServer')
			local r = invoke(d.source, 'OnServerInvoke', pack('InvokeServer', ...), d.ctx.player)
			local out = deliverable(r, d.ctx)
			return table.unpack(out, 1, out.n)
		end,
		InvokeClient = function(self, player, ...)
			local d = data(self)
			serverOnly(d, 'InvokeClient')
			local r = invoke(twinFor(d, player), 'OnClientInvoke', pack('InvokeClient', ...))
			local out = deliverable(r, d.ctx)
			return table.unpack(out, 1, out.n)
		end,
	},
})

Core.def('BindableEvent', {
	events = { 'Event' },
	methods = {
		Fire = function(self, ...)
			fire(data(self), 'Event', ...)
		end,
	},
})
Core.def('BindableFunction', {
	methods = {
		Invoke = function(self, ...)
			local fn = data(self).props.OnInvoke
			assert(fn, 'BindableFunction has no OnInvoke callback')
			return fn(...)
		end,
	},
})

return Net

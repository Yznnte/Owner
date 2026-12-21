--!nocheck
--!native
--!optimize 2
-- RBXScriptSignal / RBXScriptConnection.
local S = require('./scheduler')
local T = require('./types')

local Signal = {}
local signals = setmetatable({}, { __mode = 'k' }) -- proxy -> state
local connections = setmetatable({}, { __mode = 'k' })

local function connectionProxy(state, conn)
	local p = newproxy(true)
	local mt = getmetatable(p)
	T.TYPES[p] = 'RBXScriptConnection'
	mt.__index = function(_, key)
		if key == 'Connected' then
			return conn.connected
		elseif key == 'Disconnect' or key == 'disconnect' then
			return function()
				if conn.connected then
					conn.connected = false
					local i = table.find(state.list, conn)
					if i then
						table.remove(state.list, i)
					end
				end
			end
		end
		error(tostring(key) .. ' is not a valid member of RBXScriptConnection', 2)
	end
	connections[p] = conn
	return p
end

local methods = {}
local function stateOf(self)
	return signals[self] or error('Expected \':\' not \'.\' calling a signal method', 3)
end

local function connect(state, fn, once)
	if type(fn) ~= 'function' then
		error('Attempt to connect failed: Passed value is not a function', 3)
	end
	local conn = { fn = fn, connected = true, once = once, ctx = S.current() or state.ctx }
	table.insert(state.list, conn)
	if state.onConnect then
		state.onConnect()
	end
	return connectionProxy(state, conn)
end

function methods.Connect(self, fn)
	return connect(stateOf(self), fn, false)
end
methods.ConnectParallel = methods.Connect
function methods.Once(self, fn)
	return connect(stateOf(self), fn, true)
end
function methods.Wait(self)
	local state = stateOf(self)
	local co = coroutine.running()
	local conn
	conn = {
		connected = true, once = true, ctx = S.current() or state.ctx,
		resume = function(...)
			S.resume(co, ...)
		end,
	}
	table.insert(state.list, conn)
	return coroutine.yield()
end

-- returns the proxy (what game code sees) and the state (what the engine fires)
function Signal.new(ctx, name: string)
	local state = { list = {}, ctx = ctx, name = name }
	local p = newproxy(true)
	local mt = getmetatable(p)
	T.TYPES[p] = 'RBXScriptSignal'
	mt.__tostring = function()
		return 'Signal ' .. name
	end
	mt.__index = function(_, key)
		return methods[key] or error(tostring(key) .. ' is not a valid member of RBXScriptSignal', 2)
	end
	signals[p] = state
	state.proxy = p
	return state
end

function Signal.fire(state, ...)
	local list = state.list
	local n = #list
	if n == 0 then
		return
	end
	local snapshot = table.clone(list)
	for _, conn in snapshot do
		if not conn.connected then
			continue
		end
		if conn.once then
			conn.connected = false
			local i = table.find(list, conn)
			if i then
				table.remove(list, i)
			end
		end
		if conn.resume then
			if not (conn.ctx and conn.ctx.dead) then
				conn.resume(...)
			end
		else
			S.fire(conn.ctx, conn.fn, ...)
		end
	end
end

function Signal.clear(state)
	for _, conn in state.list do
		if not conn.resume then
			conn.connected = false
		end
	end
	table.clear(state.list)
end

return Signal

--!nocheck
--!native
--!optimize 2
-- Virtual clock, the task library and the one place where every error and warning ends up.
local S = {}

S.EPOCH = 1800000000
S.now = 0 -- virtual seconds since the start of the run
S.errors = {} -- { kind = 'error'|'warn', message, trace, side, time }
S.echo = false -- print errors as they happen

local timers = {} -- binary heap of { at, seq, co, ctx, args }
local deferred = {}
local seq = 0
local ctxOf = setmetatable({}, { __mode = 'k' })
local cancelled = setmetatable({}, { __mode = 'k' })

function S.reset()
	S.now, S.errors, timers, deferred, seq = 0, {}, {}, {}, 0
end

function S.report(kind: string, message: any, trace: string?, ctx: any?)
	local e = {
		kind = kind, message = tostring(message), trace = trace or debug.traceback(),
		side = ctx and ctx.name or '?', time = S.now,
	}
	if #S.errors < 500 then
		table.insert(S.errors, e)
	end
	if S.echo then
		print(string.format('[%s %s t=%.2f] %s\n%s', e.side, kind, e.time, e.message, e.trace))
	end
end

function S.current(): any
	return ctxOf[coroutine.running()]
end

local function resume(co, ...)
	local ctx = ctxOf[co]
	if cancelled[co] or (ctx and ctx.dead) or coroutine.status(co) ~= 'suspended' then
		return
	end
	local ok, err = coroutine.resume(co, ...)
	if not ok then
		S.report('error', err, debug.traceback(co), ctx)
	end
end
S.resume = resume

local function make(ctx, f)
	if type(f) == 'thread' then
		return f
	end
	if type(f) ~= 'function' then
		error('task: function or thread expected, got ' .. type(f), 3)
	end
	local co = coroutine.create(f)
	ctxOf[co] = ctx or ctxOf[coroutine.running()]
	return co
end

-- idle threads are reused, so signals that fire every frame do not create garbage
local free = {}
local function runner()
	local co = coroutine.running()
	local job = table.pack(coroutine.yield())
	while true do
		local ctx = ctxOf[co]
		local ok, err = xpcall(job[1], function(e)
			S.report('error', e, debug.traceback(nil, 2), ctx)
			return e
		end, table.unpack(job, 2, job.n))
		local _ = ok or err
		ctxOf[co] = nil
		table.insert(free, co)
		job = table.pack(coroutine.yield())
	end
end

function S.fire(ctx, f, ...)
	if ctx and ctx.dead then
		return
	end
	local co = table.remove(free)
	if not co or coroutine.status(co) ~= 'suspended' then
		co = coroutine.create(runner)
		coroutine.resume(co)
	end
	ctxOf[co], cancelled[co] = ctx, nil
	local ok, err = coroutine.resume(co, f, ...)
	if not ok then
		S.report('error', err, debug.traceback(co), ctx)
	end
end

local function less(a, b)
	return a.at < b.at or (a.at == b.at and a.seq < b.seq)
end

local function push(node)
	seq += 1
	node.seq = seq
	table.insert(timers, node)
	local i = #timers
	while i > 1 do
		local p = i // 2
		if not less(timers[i], timers[p]) then
			break
		end
		timers[i], timers[p] = timers[p], timers[i]
		i = p
	end
end

local function pop()
	local top = timers[1]
	local last = table.remove(timers)
	if #timers > 0 then
		timers[1] = last
		local i, n = 1, #timers
		while true do
			local l, r, m = i * 2, i * 2 + 1, i
			if l <= n and less(timers[l], timers[m]) then
				m = l
			end
			if r <= n and less(timers[r], timers[m]) then
				m = r
			end
			if m == i then
				break
			end
			timers[i], timers[m] = timers[m], timers[i]
			i = m
		end
	end
	return top
end

function S.after(t: number, ctx, f, ...)
	local co = make(ctx, f)
	push({ at = S.now + math.max(0, t or 0), co = co, args = table.pack(...) })
	return co
end

function S.flush()
	local guard = 0
	while #deferred > 0 do
		local list = deferred
		deferred = {}
		for _, d in list do
			resume(d.co, table.unpack(d.args, 1, d.args.n))
		end
		guard += 1
		if guard > 50 then
			S.report('error', 'task.defer re-entrancy limit (a deferred function keeps deferring itself)')
			deferred = {}
		end
	end
end

-- resumes everything that is due at the current time
function S.runDue()
	local due = {}
	while timers[1] and timers[1].at <= S.now + 1e-9 do
		table.insert(due, pop())
	end
	for _, node in due do
		if node.sleeping then
			resume(node.co, S.now - node.started)
		else
			resume(node.co, table.unpack(node.args, 1, node.args.n))
		end
	end
	S.flush()
end

-- the task table of one context: threads remember who they belong to
function S.library(ctx)
	local task = {}
	function task.spawn(f, ...)
		local co = make(ctx, f)
		resume(co, ...)
		return co
	end
	function task.defer(f, ...)
		local co = make(ctx, f)
		table.insert(deferred, { co = co, args = table.pack(...) })
		return co
	end
	function task.delay(t, f, ...)
		if t ~= nil and type(t) ~= 'number' then
			error('invalid argument #1 to \'delay\' (number expected)', 2)
		end
		return S.after(t, ctx, f, ...)
	end
	function task.wait(t)
		if not coroutine.isyieldable() then
			error('task.wait called outside of a thread (test code must use engine.advance)', 2)
		end
		push({ at = S.now + math.max(t or 0, 1 / 60), co = coroutine.running(), sleeping = true, started = S.now })
		return coroutine.yield()
	end
	function task.cancel(co)
		if type(co) ~= 'thread' then
			error('invalid argument #1 to \'cancel\' (thread expected)', 2)
		end
		if co == coroutine.running() then
			error('cannot cancel the running thread', 2)
		end
		cancelled[co] = true
		if coroutine.status(co) == 'suspended' then
			coroutine.close(co)
		end
	end
	task.synchronize = function() end
	task.desynchronize = function() end
	return task
end

return S

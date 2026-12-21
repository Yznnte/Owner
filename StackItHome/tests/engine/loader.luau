--!nocheck
-- Rojo-style tree from disk, per-context environments and require.
local fs = require('@lune/fs')
local luau = require('@lune/luau')
local S = require('./scheduler')
local T = require('./types')
local Core = require('./instance')
local roblox = require('@lune/roblox')

local data, DATA = Core.data, Core.DATA

local Loader = {}
Loader.echo = false
Loader.output = {} -- everything printed by game code

local function classOf(file: string): (string?, string)
	local name = string.match(file, '^(.*)%.server%.lua[u]?$')
	if name then
		return 'Script', name
	end
	name = string.match(file, '^(.*)%.client%.lua[u]?$')
	if name then
		return 'LocalScript', name
	end
	name = string.match(file, '^(.*)%.lua[u]?$')
	if name then
		return 'ModuleScript', name
	end
	return nil, file
end

local function script(ctx, class, name, path, parent)
	local d = Core.create(class, ctx)
	d.name = name
	d.ext.path = path
	-- read now: Lune's file functions yield, which must not happen inside game threads
	d.ext.source = fs.readFile(path)
	Core.setParent(d, parent)
	return d
end

-- mirrors a source folder under `parent` as an instance called `name`
function Loader.mount(ctx, path: string, name: string, parent)
	local entries = fs.readDir(path)
	table.sort(entries)
	local folder
	for _, file in entries do
		local class, base = classOf(file)
		if class and base == 'init' then
			folder = script(ctx, class, name, path .. '/' .. file, parent)
		end
	end
	if not folder then
		folder = Core.create('Folder', ctx)
		folder.name = name
		Core.setParent(folder, parent)
	end
	for _, file in entries do
		local full = path .. '/' .. file
		if fs.isDir(full) then
			Loader.mount(ctx, full, file, folder)
		else
			local class, base = classOf(file)
			if class and base ~= 'init' then
				script(ctx, class, base, full, folder)
			end
		end
	end
	return folder
end

local realOs = os

local function globals(ctx)
	if ctx.globals then
		return ctx.globals
	end
	local task = S.library(ctx)
	ctx.task = task
	local function show(...)
		local parts = {}
		for i = 1, select('#', ...) do
			parts[i] = tostring((select(i, ...)))
		end
		return table.concat(parts, ' ')
	end
	local g = {
		game = ctx.game.proxy, Game = ctx.game.proxy,
		workspace = ctx.services.Workspace.proxy, Workspace = ctx.services.Workspace.proxy,
		Instance = Core.constructor(ctx),
		Enum = T.Enum, typeof = T.typeof, Random = T.Random, TweenInfo = T.TweenInfo, RaycastParams = T.RaycastParams,
		OverlapParams = T.OverlapParams, Font = T.Font,
		task = task, wait = task.wait, delay = task.delay, spawn = task.spawn,
		shared = ctx.shared, _G = ctx.shared,
		tick = function()
			return S.EPOCH + S.now
		end,
		time = function()
			return S.now
		end,
		elapsedTime = function()
			return S.now
		end,
		os = {
			clock = function()
				return S.now
			end,
			time = function(t)
				if t then
					return realOs.time(t)
				end
				return math.floor(S.EPOCH + S.now)
			end,
			date = function(format, t)
				return realOs.date(format, t or math.floor(S.EPOCH + S.now))
			end,
			difftime = function(a, b)
				return a - b
			end,
		},
		print = function(...)
			local line = string.format('[%s t=%.1f] %s', ctx.name, S.now, show(...))
			table.insert(Loader.output, line)
			if Loader.echo then
				print(line)
			end
		end,
		warn = function(...)
			S.report('warn', show(...), debug.traceback(), ctx)
		end,
		require = nil,
	}
	g.DateTime = {
		now = function()
			local t = S.EPOCH + S.now
			return { UnixTimestamp = math.floor(t), UnixTimestampMillis = math.floor(t * 1000) }
		end,
		fromUnixTimestamp = function(t)
			return { UnixTimestamp = math.floor(t), UnixTimestampMillis = math.floor(t * 1000) }
		end,
	}
	for _, name in {
		'Vector3', 'Vector2', 'CFrame', 'Color3', 'UDim', 'UDim2', 'Rect', 'NumberRange', 'NumberSequence',
		'NumberSequenceKeypoint', 'ColorSequence', 'ColorSequenceKeypoint', 'BrickColor', 'Ray', 'PhysicalProperties',
		'Region3', 'Vector3int16', 'Vector2int16', 'Region3int16', 'Faces', 'Axes',
	} do
		g[name] = roblox[name]
	end
	ctx.globals = g
	return g
end
Loader.globals = globals

local function run(ctx, d, ...)
	local env = table.clone(globals(ctx))
	env.script = d.proxy
	env.require = function(target)
		return Loader.require(ctx, target, d)
	end
	local chunk = luau.load(d.ext.source, { debugName = '@' .. d.ext.path, environment = env, injectGlobals = true })
	return chunk(...)
end

local function resolve(from, path: string)
	local at
	local rest = string.match(path, '^@self/(.*)$')
	if rest then
		at = from
	elseif string.sub(path, 1, 2) == './' then
		at, rest = from.parent, string.sub(path, 3)
	elseif string.sub(path, 1, 3) == '../' then
		at, rest = from.parent, path
	else
		error('require: a string path must start with ./, ../ or @self/ (got "' .. path .. '")', 3)
	end
	for _, piece in string.split(rest, '/') do
		if piece == '..' then
			at = at and at.parent
		elseif piece ~= '.' then
			at = at and Core.findChild(at, piece)
		end
		if not at then
			error('require: could not resolve "' .. path .. '" from ' .. Core.fullName(from), 3)
		end
	end
	return at
end

function Loader.require(ctx, target, from)
	local d
	if type(target) == 'string' then
		d = resolve(from, target)
	elseif DATA[target] then
		d = DATA[target]
	else
		error('Attempted to call require with invalid argument(s): ' .. T.typeof(target), 3)
	end
	if d.class ~= 'ModuleScript' then
		error('require: ' .. Core.fullName(d) .. ' is a ' .. d.class .. ', not a ModuleScript', 3)
	end
	if d.ctx ~= ctx then
		error('fake engine: require across client/server trees', 3)
	end
	local hit = ctx.modules[d]
	if hit then
		if hit.loading then
			if hit.loading == coroutine.running() then
				error('Requested module was required recursively: ' .. Core.fullName(d), 3)
			end
			table.insert(hit.waiting, coroutine.running())
			coroutine.yield()
		end
		if hit.failed then
			error('Requested module experienced an error while loading: ' .. Core.fullName(d), 3)
		end
		return hit.value
	end
	hit = { loading = coroutine.running(), waiting = {} }
	ctx.modules[d] = hit
	local function done()
		hit.loading = nil
		for _, co in hit.waiting do
			S.resume(co)
		end
	end
	local results
	local ok, err = xpcall(function()
		results = table.pack(run(ctx, d))
	end, function(e)
		S.report('error', e, debug.traceback(nil, 2), ctx)
		return e
	end)
	if not ok then
		hit.failed = true
		done()
		error(err, 0)
	end
	if results.n ~= 1 then
		hit.failed = true
		done()
		error('Module code did not return exactly one value: ' .. Core.fullName(d), 3)
	end
	hit.value = results[1]
	done()
	return hit.value
end

-- starts every Script / LocalScript below `root`
function Loader.boot(ctx, root, class: string)
	local list = {}
	Core.walk(root, function(x)
		if x.class == class and x.props.Disabled ~= true and x.props.Enabled ~= false then
			table.insert(list, x)
		end
	end)
	for _, d in list do
		globals(ctx).task.spawn(function()
			run(ctx, d)
		end)
	end
end

return Loader

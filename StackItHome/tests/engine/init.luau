--!nocheck
--[[
	Fake Roblox runtime for Lune. One game at a time.

	local engine = require('./engine')
	engine.start({ players = 2, profiles = { [1001] = savedValue }, world = 'stub'?, echo = true?, seed = 1? })
	engine.advance(seconds)            -- virtual time, 60 frames per second
	local p = engine.players[1]        -- client handle, see Player below
	engine.errors()                    -- every error and warning with traceback
	engine.server.require('Data')      -- server (or shared) module for assertions
]]
local fs = require('@lune/fs')
local process = require('@lune/process')
local luau = require('@lune/luau')

local S = require('@self/scheduler')
local T = require('@self/types')
local Core = require('@self/instance')
local Session = require('@self/session')
local Store = require('@self/store')
local Gui = require('@self/gui')
local C = require('@self/characters')
local Loader = require('@self/loader')
local World = require('@self/worldgen')
local Net = require('@self/net')
local roblox = require('@lune/roblox')

local Vector3 = roblox.Vector3
local DATA = Core.DATA

local engine = {}
engine.players = {}
engine.types = T
engine.store = Store
engine.scheduler = S

local session, options
local HZ = 60

local Player = {}
Player.__index = Player

local function clientScripts(self)
	local ps = self.client:FindFirstChild('PlayerScripts')
	return ps and ps:FindFirstChild('Stack')
end

-- a client module, as that client's scripts see it
function Player:require(name: string)
	local folder = assert(clientScripts(self), 'client scripts are not running yet')
	local target = folder
	for _, piece in string.split(name, '/') do
		target = target:FindFirstChild(piece) or self.game.ReplicatedStorage.Stack:FindFirstChild(piece)
		assert(target, 'no client module ' .. name)
	end
	return Loader.require(self.ctx, target, nil)
end

function Player:character()
	return self.client.Character
end

-- position of the character as the SERVER sees it
function Player:position()
	local c = self.instance.Character
	local root = c and c:FindFirstChild('HumanoidRootPart')
	return root and root.Position
end

local function humanoid(self)
	local c = self.client.Character
	local h = c and c:FindFirstChildOfClass('Humanoid')
	return h and DATA[h]
end

-- order to walk in a straight line; returns at once. Time passes only in engine.advance
function Player:walkTo(x: number, z: number)
	local h = assert(humanoid(self), self.name .. ' has no character yet')
	h.ext.scripted = Vector3.new(x, 0, z)
	C.track(h)
end

function Player:walking(): boolean
	local h = humanoid(self)
	return h ~= nil and h.ext.scripted ~= nil
end

function Player:stop()
	local h = humanoid(self)
	if h then
		h.ext.scripted, h.ext.target, h.ext.move = nil, nil, nil
	end
end

-- walkTo and advance time until there (or until `timeout` seconds passed). Returns arrived
function Player:goTo(x: number, z: number, timeout: number?): boolean
	self:walkTo(x, z)
	local left = timeout or 60
	while self:walking() and left > 0 do
		engine.advance(0.1)
		left -= 0.1
	end
	local p = self:position()
	return p ~= nil and (Vector3.new(p.X - x, 0, p.Z - z)).Magnitude < 1
end

function Player:teleport(x: number, z: number)
	local c = self.instance.Character
	c:PivotTo(roblox.CFrame.new(x, 3, z))
end

function Player:gui()
	return self.client:FindFirstChild('PlayerGui')
end

-- a button's own words: its name, its text and the labels directly on it (not of a whole window)
local function textOf(d)
	local out = { d.name, d.props.Text or '' }
	for _, c in d.children do
		if c.class ~= 'TextButton' then
			Core.walk(c, function(x)
				table.insert(out, x.props.Text or '')
			end)
		end
	end
	return table.concat(out, '\n')
end

-- the first button that can be pressed and whose words contain `what` (plain, case ignored); a button
-- that says it itself wins over one that only contains such a label somewhere inside
function Player:findButton(what: string)
	local gui = DATA[self:gui()]
	local low = string.lower(what)
	local found, size
	Core.walk(gui, function(d)
		local text = string.lower(textOf(d))
		if string.find(text, low, 1, true) and not Gui.blocked(d.proxy, DATA[self.client]) and (not size or #text < size) then
			found, size = d.proxy, #text
		end
	end)
	return found
end

function Player:buttons()
	local out = {}
	Core.walk(DATA[self:gui()], function(d)
		if not Gui.blocked(d.proxy, DATA[self.client]) then
			table.insert(out, d.proxy)
		end
	end)
	return out
end

-- presses a button of this client's PlayerGui; errors if a player could not press it
function Player:click(button)
	local why = Gui.blocked(button, DATA[self.client])
	if why then
		error(self.name .. ' cannot click ' .. tostring(button) .. ': ' .. why, 2)
	end
	Gui.click(button)
	S.flush()
end

function Player:tap(kind: string)
	Gui.tap(self.ctx, kind)
	if kind == 'Jump' then
		local h = humanoid(self)
		if h then
			h.ext.wantJump = true
			C.track(h)
		end
	end
end

function Player:leave()
	if self.left then
		return
	end
	self.left = true
	Session.leave(session, self.ctx)
	table.remove(engine.players, table.find(engine.players, self))
end

local function handle(ctx)
	local self = setmetatable({
		ctx = ctx, userId = ctx.userId, name = ctx.name, client = ctx.player, instance = ctx.serverPlayer.proxy,
		game = ctx.game.proxy, workspace = ctx.services.Workspace.proxy,
	}, Player)
	table.insert(engine.players, self)
	return self
end

function engine.join(userId: number?)
	options.nextId += 1
	return handle(Session.join(session, userId or options.nextId, options))
end

function engine.rejoin(player)
	player:leave()
	return handle(Session.join(session, player.userId, options))
end

local function findRoot(): string
	for _, root in { process.cwd, process.cwd .. '../', process.cwd .. '../../' } do
		if fs.isDir(root .. 'src/shared') then
			return (string.gsub(root, '/$', ''))
		end
	end
	error('run from the project folder (src/shared not found)')
end

function engine.start(opts)
	options = table.clone(opts or {})
	options.nextId = 1000
	S.echo = options.echo == true
	Loader.echo = options.echo == true
	table.clear(engine.players)
	session = Session.boot(options.root or findRoot(), options)
	for userId, value in options.profiles or {} do
		Store.seeds[userId] = value
	end
	local server = session.server
	engine.server = {
		ctx = server,
		game = server.game.proxy,
		workspace = server.workspace.proxy,
		require = function(name: string)
			for _, service in { server.services.ServerScriptService, server.services.ReplicatedStorage } do
				local folder = Core.findChild(service, 'Stack')
				local d = folder and Core.findChild(folder, name)
				if d then
					return Loader.require(server, d.proxy, nil)
				end
			end
			error('no server or shared module called ' .. name, 2)
		end,
	}
	engine.worldSource = World.source
	S.runDue()
	for _ = 1, options.players or 1 do
		engine.join()
	end
	return engine
end

-- how often RenderStepped / BindToRenderStep run (default 60). 15 makes long runs much faster
function engine.setRenderRate(hz: number)
	session.renderHz = math.clamp(hz, 1, 60)
end

function engine.advance(seconds: number)
	local frames = math.max(1, math.floor(seconds * HZ + 0.5))
	for _ = 1, frames do
		Session.frame(session, 1 / HZ)
	end
end

-- run a snippet as a script of the server (player == nil) or of that player's client
function engine.exec(player, source: string)
	local ctx = player and player.ctx or session.server
	local env = table.clone(Loader.globals(ctx))
	env.require = function(target)
		return Loader.require(ctx, target, nil)
	end
	local chunk = luau.load(source, { debugName = '=exec', environment = env, injectGlobals = true })
	return chunk()
end

-- run code that yields (DataStore, WaitForChild ...) as a server thread and wait for it
function engine.run(fn, timeout: number?)
	local result
	S.library(session.server).spawn(function()
		result = table.pack(fn())
	end)
	local left = timeout or 30
	while not result and left > 0 do
		engine.advance(0.1)
		left -= 0.1
	end
	assert(result, 'engine.run: did not finish')
	return table.unpack(result, 1, result.n)
end

-- game:BindToClose, as when the server shuts down. Returns once every callback has returned (or after
-- `limit` seconds, default 30 like Roblox): the seconds it took, and whether all of them returned
function engine.shutdown(limit: number?): (number, boolean)
	local open, t0 = 0, S.now
	for _, fn in session.server.closing do
		open += 1
		S.fire(session.server, function()
			fn()
			open -= 1
		end)
	end
	while open > 0 and S.now - t0 < (limit or 30) do
		engine.advance(1 / HZ)
	end
	return S.now - t0, open == 0
end

-- how long every DataStore request takes (default 0.05 s)
function engine.setDataStoreLatency(seconds: number)
	Store.LATENCY = seconds
end

function engine.befriend(userId: number, otherId: number)
	Store.friends[userId .. '_' .. otherId] = true
	Store.friends[otherId .. '_' .. userId] = true
end

function engine.time(): number
	return S.now
end

function engine.errors()
	return S.errors
end

function engine.output()
	return Loader.output
end

function engine.sent(): number
	return Net.sent
end

function engine.formatErrors(limit: number?): string
	local seen, order = {}, {}
	for _, e in S.errors do
		local k = e.side .. e.kind .. e.message
		if not seen[k] then
			seen[k] = { e = e, n = 0 }
			table.insert(order, seen[k])
		end
		seen[k].n += 1
	end
	local out = {}
	for i, s in order do
		if i > (limit or 15) then
			table.insert(out, '... ' .. (#order - i + 1) .. ' more')
			break
		end
		local e = s.e
		table.insert(out, string.format('[%s %s x%d t=%.2f] %s\n%s', e.side, e.kind, s.n, e.time, e.message, e.trace))
	end
	return table.concat(out, '\n')
end

function engine.failDataStore(how)
	Store.fail = how
end

-- the player pays: calls the server's ProcessReceipt, returns its decision
function engine.purchase(player, productId: number)
	local service = session.server.services.MarketplaceService
	local fn = service and service.props.ProcessReceipt
	assert(fn, 'no ProcessReceipt callback was set')
	options.receipt = (options.receipt or 0) + 1
	return engine.run(function()
		return fn({
			PlayerId = player.userId, ProductId = productId, PurchaseId = 'receipt-' .. options.receipt, CurrencySpent = 100,
			CurrencyType = T.Enum.CurrencyType.Robux, PlaceIdWherePurchased = 1,
		})
	end)
end

function engine.givePass(player, passId: number)
	Store.passes[player.userId] = Store.passes[player.userId] or {}
	Store.passes[player.userId][passId] = true
	local service = session.server.services.MarketplaceService
	if service then
		Core.fire(service, 'PromptGamePassPurchaseFinished', player.instance, passId, true)
	end
end

return engine

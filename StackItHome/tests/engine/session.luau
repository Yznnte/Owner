--!nocheck
-- One server context, one context per client, joining, leaving and the frame loop.
local S = require('./scheduler')
local T = require('./types')
local Core = require('./instance')
require('./methods')
require('./world')
local Services = require('./services')
local C = require('./characters')
require('./players')
local Net = require('./net')
local Store = require('./store')
local Tween = require('./tween')
require('./gui')
local Loader = require('./loader')
local World = require('./worldgen')
local roblox = require('@lune/roblox')

local Vector3, Vector2, CFrame = roblox.Vector3, roblox.Vector2, roblox.CFrame
local fire = Core.fire

local Session = {}

local REPLICATED = {
	'Workspace', 'Players', 'ReplicatedFirst', 'ReplicatedStorage', 'StarterGui', 'StarterPack', 'StarterPlayer',
	'SoundService', 'Lighting', 'Teams', 'TextChatService',
}
local OTHER = { 'RunService', 'CollectionService', 'ServerScriptService', 'ServerStorage' }

local function context(name: string, isServer: boolean, userId: number?)
	local ctx = {
		name = name, isServer = isServer, userId = userId, dead = false, tagged = {}, tagAdded = {}, tagRemoved = {},
		services = {}, bindings = {}, modules = {}, shared = {}, closing = {}, viewport = Vector2.new(844, 390),
	}
	local game = Core.create('DataModel', ctx)
	game.name, game.inGame, game.isService = 'Game', true, true
	ctx.game = game
	return ctx
end

local function newCamera(ctx, workspace)
	local camera = Core.create('Camera', ctx)
	camera.name = 'Camera'
	camera.props.ViewportSize = ctx.viewport
	camera.props.CFrame = CFrame.lookAt(Vector3.new(0, 12, -20), Vector3.zero)
	Core.setParent(camera, workspace)
	workspace.props.CurrentCamera = camera.proxy
	ctx.camera = camera
end

function Session.boot(root: string, options)
	S.reset()
	Net.reset()
	Tween.reset()
	C.reset()
	Store.reset()
	table.clear(Services.sharedStore)
	table.clear(Loader.output)
	math.randomseed(options.seed or 12345)

	local server = context('server', true)
	for _, class in REPLICATED do
		local s = Services.get(server, class)
		s.replicated, s.twins = true, {}
	end
	for _, class in OTHER do
		Services.get(server, class)
	end
	server.workspace = server.services.Workspace
	server.players = server.services.Players
	local terrain = Core.create('Terrain', server)
	Core.setParent(terrain, server.workspace)
	server.workspace.props.Terrain = terrain.proxy
	newCamera(server, server.workspace)

	local src = root .. '/src'
	Loader.mount(server, src .. '/shared', 'Stack', server.services.ReplicatedStorage)
	Loader.mount(server, src .. '/server', 'Stack', Services.get(server, 'ServerScriptService'))
	local starter = Core.create('StarterPlayerScripts', server)
	Core.setParent(starter, server.services.StarterPlayer)
	Loader.mount(server, src .. '/client', 'Stack', starter)
	World.build(server, server.workspace, root, options.world)
	C.ground = World.pits(src)

	Loader.boot(server, server.services.ServerScriptService, 'Script')
	return { server = server, clients = {}, root = root, renderHz = options.renderHz or 60, renderTime = 0 }
end

local function new(class: string, ctx, name: string, parent)
	local d = Core.create(class, ctx)
	d.name = name
	if parent then
		Core.setParent(d, parent)
	end
	return d
end

local function others(session, player, event: string)
	for _, c in session.clients do
		local t = player.twins and player.twins[c]
		if t and c ~= player.client then
			fire(c.services.Players, event, t.proxy)
		end
	end
end

function Session.join(session, userId: number, options)
	local server = session.server
	local name = 'Player' .. userId
	local ctx = context(name, false, userId)
	ctx.viewport = options.viewport or ctx.viewport
	-- the client starts with a copy of everything replicated
	for _, class in REPLICATED do
		local s = server.services[class]
		local t = Core.twin(s, ctx)
		t.isService = true
		ctx.services[class] = t
		Core.attach(t, ctx.game)
	end
	for _, class in OTHER do
		Services.get(ctx, class)
	end
	newCamera(ctx, ctx.services.Workspace)
	local uis = Services.get(ctx, 'UserInputService')
	uis.props.TouchEnabled, uis.props.KeyboardEnabled, uis.props.MouseEnabled = true, false, false
	table.insert(session.clients, ctx)

	local player = Core.create('Player', server)
	player.name = name
	player.ext.userId = userId
	player.props.DisplayName = name
	new('PlayerGui', server, 'PlayerGui', player)
	new('Backpack', server, 'Backpack', player)
	Core.setParent(player, server.players)
	local mine = player.twins[ctx]
	ctx.player = mine.proxy
	player.client = ctx
	ctx.serverPlayer = player

	others(session, player, 'PlayerAdded')
	fire(server.players, 'PlayerAdded', player.proxy)

	S.after(options.scriptDelay or 0.1, ctx, function()
		local scripts = new('PlayerScripts', ctx, 'PlayerScripts', mine)
		local starter = Core.findChild(ctx.services.StarterPlayer, 'StarterPlayerScripts')
		for _, child in starter.children do
			Core.setParent(Core.clone(child), scripts)
		end
		Loader.boot(ctx, scripts, 'LocalScript')
	end)
	S.after(options.characterDelay or 0.3, server, function()
		if not player.destroyed and server.players.props.CharacterAutoLoads ~= false then
			C.loadCharacter(server, player)
		end
	end)
	return ctx
end

function Session.leave(session, ctx)
	local server = session.server
	local player = ctx.serverPlayer
	if ctx.dead or player.destroyed then
		return
	end
	others(session, player, 'PlayerRemoving')
	fire(server.players, 'PlayerRemoving', player.proxy)
	ctx.dead = true
	table.remove(session.clients, table.find(session.clients, ctx))
	local character = player.props.Character and Core.DATA[player.props.Character]
	if character then
		Core.destroy(character)
	end
	local function forget(s)
		if s.twins then
			s.twins[ctx] = nil
		end
		for _, c in s.children do
			forget(c)
		end
	end
	forget(server.game)
	Core.destroy(player)
end

-- the default follow camera, so WorldToViewportPoint means something
local function camera(ctx)
	local cam = ctx.camera
	local kind = cam.props.CameraType
	if kind and kind ~= T.Enum.CameraType.Custom then
		return
	end
	local mine = ctx.player and Core.DATA[ctx.player]
	local model = mine and mine.props.Character
	local m = model and Core.DATA[Core.translate(model, ctx)]
	local root = m and Core.findChild(m, 'HumanoidRootPart')
	if root then
		local p = root.props.CFrame.Position
		Core.set(cam, 'CFrame', CFrame.lookAt(p + Vector3.new(0, 10, -18), p))
		Core.set(cam, 'Focus', CFrame.new(p))
	end
end

local function each(session, fn)
	fn(session.server)
	for _, c in table.clone(session.clients) do
		fn(c)
	end
end

local function run(session, event: string, ...)
	local a, b = ...
	each(session, function(ctx)
		fire(ctx.services.RunService, event, a, b)
	end)
end

function Session.frame(session, dt: number)
	S.now += dt
	Net.step()
	S.flush()
	-- rendering may run slower than the simulation (a slow phone; also much faster to test)
	session.renderTime += dt
	if session.renderTime >= 1 / session.renderHz - 1e-6 then
		local rdt = session.renderTime
		session.renderTime = 0
		for _, ctx in table.clone(session.clients) do
			camera(ctx)
			for _, binding in table.clone(ctx.bindings) do
				S.fire(ctx, binding.fn, rdt)
			end
			fire(ctx.services.RunService, 'PreRender', rdt)
			fire(ctx.services.RunService, 'RenderStepped', rdt)
		end
	end
	run(session, 'PreAnimation', dt)
	run(session, 'Stepped', S.now, dt)
	run(session, 'PreSimulation', dt)
	C.step(dt)
	Tween.step(dt)
	run(session, 'PostSimulation', dt)
	run(session, 'Heartbeat', dt)
	S.runDue()
end

return Session

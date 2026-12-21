--[=[
    @class blueprint UiStub
    @description: Just enough of Roblox to run the UI modules in Lune: instances, signals and the
    services they use. Nothing here is checked against the engine.
]=]

local fs = require('@lune/fs')
local luau = require('@lune/luau')
local roblox = require('@lune/roblox')

local Stub = {}

local function signal()
	local list = {}
	return {
		Connect = function(_, fn)
			table.insert(list, fn)
			return { Disconnect = function() end }
		end,
		Fire = function(_, ...)
			for _, fn in table.clone(list) do
				fn(...)
			end
		end,
	}
end

local EVENTS = {
	Activated = true, MouseButton1Down = true, MouseButton1Up = true, MouseLeave = true, InputBegan = true,
	Heartbeat = true, RenderStepped = true, OnClientEvent = true, PlayerRemoving = true,
}
Stub.GUI = { Frame = true, TextLabel = true, TextButton = true, ViewportFrame = true, ScrollingFrame = true }
local DEFAULTS = {
	Visible = true, Enabled = true, LayoutOrder = 0, ZIndex = 1, DisplayOrder = 0, BackgroundTransparency = 0,
	Transparency = 0, Scale = 1,
}

local methods = {}
local Meta = {}

local function new(className, name)
	local self = { ClassName = className, _props = { Name = name or className }, _children = {}, _signals = {} }
	return setmetatable(self, Meta)
end

Meta.__index = function(self, key)
	local v = rawget(self, '_props')[key]
	if v ~= nil then
		return v
	end
	if methods[key] then
		return methods[key]
	end
	if EVENTS[key] then
		local signals = rawget(self, '_signals')
		signals[key] = signals[key] or signal()
		return signals[key]
	end
	if key == 'Parent' then
		return rawget(self, '_parent')
	end
	for _, c in rawget(self, '_children') do
		if rawget(c, '_props').Name == key then
			return c
		end
	end
	return DEFAULTS[key]
end

Meta.__newindex = function(self, key, value)
	if key == 'Parent' then
		local old = rawget(self, '_parent')
		if old then
			local i = table.find(rawget(old, '_children'), self)
			if i then
				table.remove(rawget(old, '_children'), i)
			end
		end
		rawset(self, '_parent', value)
		if value then
			table.insert(rawget(value, '_children'), self)
		end
		return
	end
	rawget(self, '_props')[key] = value
end

function methods.GetChildren(self)
	return table.clone(rawget(self, '_children'))
end
function methods.FindFirstChild(self, name)
	for _, c in rawget(self, '_children') do
		if c.Name == name then
			return c
		end
	end
	return nil
end
methods.WaitForChild = methods.FindFirstChild
function methods.FindFirstChildOfClass(self, class)
	for _, c in rawget(self, '_children') do
		if c.ClassName == class then
			return c
		end
	end
	return nil
end
function methods.IsA(self, class)
	return self.ClassName == class or (class == 'BasePart' and (self.ClassName == 'Part' or self.ClassName == 'WedgePart'))
end
function methods.Destroy(self)
	self.Parent = nil
end
function methods.Clone(self)
	local copy = new(self.ClassName)
	rawset(copy, '_props', table.clone(rawget(self, '_props')))
	for _, c in rawget(self, '_children') do
		local child = methods.Clone(c)
		child.Parent = copy
	end
	return copy
end
function methods.ScaleTo() end
function methods.GetAttribute(self, name)
	return rawget(self, '_props')['@' .. name]
end
function methods.GetPropertyChangedSignal(self, name)
	local signals = rawget(self, '_signals')
	signals['changed' .. name] = signals['changed' .. name] or signal()
	return signals['changed' .. name]
end
function methods.GetBoundingBox(self)
	local Vector3 = roblox.Vector3
	local lo, hi = Vector3.new(1e9, 1e9, 1e9), Vector3.new(-1e9, -1e9, -1e9)
	for _, p in rawget(self, '_children') do
		if p.Size and p.CFrame and p.Transparency < 1 then
			local s, cf = p.Size, p.CFrame
			for x = -1, 1, 2 do
				for y = -1, 1, 2 do
					for z = -1, 1, 2 do
						local v = cf * Vector3.new(s.X * x / 2, s.Y * y / 2, s.Z * z / 2)
						lo = Vector3.new(math.min(lo.X, v.X), math.min(lo.Y, v.Y), math.min(lo.Z, v.Z))
						hi = Vector3.new(math.max(hi.X, v.X), math.max(hi.Y, v.Y), math.max(hi.Z, v.Z))
					end
				end
			end
		end
	end
	return roblox.CFrame.new((lo + hi) / 2), hi - lo
end

--[=[ @public method world: a fresh game. `screen` is the whole screen, `inset` the top bar ]=]
function Stub.world(root: string, screen: { number }, inset: number, touch: boolean)
	local world = { delayed = {}, sent = {}, time = 1000000 }

	local function folder(name, parent, class)
		local f = new(class or 'Folder', name)
		f.Parent = parent
		return f
	end
	local function module(name, parent, path)
		local m = folder(name, parent, 'ModuleScript')
		m._path = root .. path
		return m
	end
	local replicated = folder('ReplicatedStorage')
	local shared = folder('Stack', replicated)
	for _, file in fs.readDir(root .. '/src/shared') do
		module((string.gsub(file, '%.luau$', '')), shared, '/src/shared/' .. file)
	end
	local toClient = folder('StackToClient', replicated, 'RemoteEvent')
	local toServer = folder('StackToServer', replicated, 'RemoteEvent')
	toServer.FireServer = function(_, ...)
		table.insert(world.sent, { ... })
	end

	local client = folder('Stack')
	for _, name in { 'State', 'Towers', 'Sound' } do
		module(name, client, `/src/client/{name}.luau`)
	end
	local ui = module('UI', client, '/src/client/UI/init.luau')
	for _, file in fs.readDir(root .. '/src/client/UI') do
		if file ~= 'init.luau' then
			module((string.gsub(file, '%.luau$', '')), ui, '/src/client/UI/' .. file)
		end
	end

	local players = folder('Players', nil, 'Players')
	local function player(id, name, x, z)
		local p = folder(name, players, 'Player')
		p.UserId = id
		local character = folder('Character')
		local hrp = folder('HumanoidRootPart', character, 'Part')
		hrp.Position = roblox.Vector3.new(x, 3, z)
		p.Character = character
		return p
	end
	players.LocalPlayer = player(1, 'Me', 0, 0)
	folder('PlayerGui', players.LocalPlayer)
	players.GetPlayers = function()
		local list = {}
		for _, c in players:GetChildren() do
			table.insert(list, c)
		end
		return list
	end
	world.addPlayer = player
	world.playerGui = players.LocalPlayer.PlayerGui
	world.me = players.LocalPlayer

	local run = folder('RunService')
	run.IsServer = function()
		return false
	end
	local input = folder('UserInputService')
	input.TouchEnabled = touch
	input.KeyboardEnabled = not touch
	local tween = folder('TweenService')
	tween.Create = function(_, obj, _, goal)
		return {
			Cancel = function() end,
			Play = function()
				for k, v in goal do
					if k ~= 'TextTransparency' and k ~= 'Transparency' then
						obj[k] = v
					end
				end
			end,
		}
	end
	local starter = folder('StarterGui')
	starter.SetCoreGuiEnabled = function() end
	local services = {
		ReplicatedStorage = replicated, Players = players, RunService = run, UserInputService = input,
		TweenService = tween, StarterGui = starter, SocialService = folder('SocialService'), TextChatService = folder('TextChatService'),
	}
	world.run, world.toClient = run, toClient

	local env = {
		Instance = { new = function(class)
			local i = new(class)
			if class == 'ScreenGui' then
				i.AbsoluteSize = roblox.Vector2.new(screen[1], screen[2] - inset)
			end
			return i
		end },
		game = { GetService = function(_, name)
			return assert(services[name], 'no service ' .. name)
		end },
		workspace = {
			GetServerTimeNow = function()
				return world.time
			end,
			FindFirstChild = function()
				return nil
			end,
		},
		task = {
			spawn = function(fn, ...)
				fn(...)
			end,
			delay = function(_, fn)
				table.insert(world.delayed, fn)
			end,
		},
		TweenInfo = { new = function() end },
	}
	for _, name in { 'UDim', 'UDim2', 'Vector2', 'Vector3', 'CFrame', 'Color3', 'Enum', 'ColorSequence', 'ColorSequenceKeypoint' } do
		env[name] = (roblox :: any)[name]
	end

	local loaded = {}
	local function load(script)
		local path = script._path
		if loaded[path] == nil then
			local scoped = table.clone(env)
			scoped.script = script
			scoped.require = function(target)
				if type(target) == 'string' then -- './Name' next to this file
					return load(script.Parent:FindFirstChild(string.match(target, '^%./(.+)$')))
				end
				return load(target)
			end
			loaded[path] = luau.load(fs.readFile(path), { debugName = path, environment = scoped, injectGlobals = true })()
		end
		return loaded[path]
	end

	world.require = load
	function world.set(script, value) -- replace a module that is not part of the UI
		loaded[script._path] = value
	end
	world.client, world.shared = client, shared
	return world
end

return Stub

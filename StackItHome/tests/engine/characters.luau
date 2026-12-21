--!nocheck
-- Players, their characters and the movement of humanoids (the owner's client simulates them).
local S = require('./scheduler')
local T = require('./types')
local Core = require('./instance')
local World = require('./world')
local roblox = require('@lune/roblox')

local Vector3, CFrame = roblox.Vector3, roblox.CFrame
local data, DATA = Core.data, Core.DATA
local fire = Core.fire

local C = {}

-- replaced by tests that want holes in the floor: return nil for a pit
C.ground = function(_x: number, _z: number): number?
	return 0
end

local function new(ctx, class: string, name: string, parent, props)
	local d = Core.create(class, ctx)
	d.name = name
	for k, v in props or {} do
		d.props[k] = v
	end
	Core.setParent(d, parent)
	return d
end
C.new = new

local LIMBS = {
	{ 'Head', Vector3.new(1.2, 1.2, 1.2), Vector3.new(0, 1.5, 0) },
	{ 'UpperTorso', Vector3.new(2, 1.6, 1), Vector3.new(0, 0.2, 0) },
	{ 'LowerTorso', Vector3.new(2, 0.4, 1), Vector3.new(0, -0.8, 0) },
	{ 'LeftUpperArm', Vector3.new(1, 1.2, 1), Vector3.new(-1.5, 0.2, 0) },
	{ 'RightUpperArm', Vector3.new(1, 1.2, 1), Vector3.new(1.5, 0.2, 0) },
	{ 'LeftFoot', Vector3.new(1, 0.4, 1), Vector3.new(-0.5, -2.8, 0) },
	{ 'RightFoot', Vector3.new(1, 0.4, 1), Vector3.new(0.5, -2.8, 0) },
}

local function spawnPoint(server)
	local found
	Core.walk(server.workspace, function(x)
		if not found and x.class == 'SpawnLocation' then
			found = World.cframeOf(x).Position
		end
	end)
	return found or Vector3.zero
end

local function buildCharacter(server, player)
	local model = Core.create('Model', server)
	model.name = player.name
	model.ext.ownerId = player.ext.userId
	local at = CFrame.new(spawnPoint(server) + Vector3.new(0, 3, 0))
	local root = new(server, 'Part', 'HumanoidRootPart', model, {
		Size = Vector3.new(2, 2, 1), CFrame = at, Transparency = 1,
	})
	for _, limb in LIMBS do
		new(server, 'Part', limb[1], model, { Size = limb[2], CFrame = at * CFrame.new(limb[3]), CanCollide = false })
	end
	local hum = new(server, 'Humanoid', 'Humanoid', model, {
		HipHeight = 2, RigType = T.Enum.HumanoidRigType.R15, DisplayName = player.props.DisplayName,
	})
	new(server, 'Animator', 'Animator', hum)
	model.props.PrimaryPart = root.proxy
	return model, hum, root
end

function C.loadCharacter(server, player)
	if player.destroyed then
		return
	end
	local old = player.props.Character and DATA[player.props.Character]
	if old then
		fire(player, 'CharacterRemoving', old.proxy)
		for ctx, t in player.twins or {} do
			fire(t, 'CharacterRemoving', Core.translate(old.proxy, ctx))
		end
		Core.destroy(old)
		for ctx, t in player.twins or {} do
			if ctx.userId == player.ext.userId then
				C.resetGui(t)
			end
		end
	end
	local model, hum = buildCharacter(server, player)
	Core.setParent(model, server.workspace)
	Core.set(player, 'Character', model.proxy)
	C.follow(hum) -- every character obeys gravity, walking or not
	fire(player, 'CharacterAdded', model.proxy)
	for ctx, t in player.twins or {} do
		local m = Core.translate(model.proxy, ctx)
		if m then
			fire(t, 'CharacterAdded', m)
			fire(t, 'CharacterAppearanceLoaded', m)
		end
	end
	fire(player, 'CharacterAppearanceLoaded', model.proxy)
	Core.signal(hum, 'Died')
	hum.signals.Died.proxy:Once(function()
		S.after(server.players.props.RespawnTime or 5, server, function()
			if not player.destroyed and player.props.Character == model.proxy then
				C.loadCharacter(server, player)
			end
		end)
	end)
end

-- Roblox deletes ScreenGuis with ResetOnSpawn when the character respawns
function C.resetGui(playerTwin)
	local gui = Core.findChild(playerTwin, 'PlayerGui')
	if gui then
		for _, g in table.clone(gui.children) do
			if g.class == 'ScreenGui' and g.props.ResetOnSpawn ~= false then
				Core.destroy(g)
			end
		end
	end
end

-- HUMANOID ---------------------------------------------------------------------------------------
-- the humanoid whose ext holds the walking state: the one on the owner's client
local function driver(d)
	local s = d.source or d
	local owner = s.parent and s.parent.ext.ownerId
	if owner and s.twins then
		for ctx, t in s.twins do
			if ctx.userId == owner then
				return t
			end
		end
	end
	return d
end

local moving = {} -- [humanoid data] = true
C.moving = moving

function C.follow(serverHumanoid)
	C.track(driver(serverHumanoid))
end

function C.reset()
	table.clear(moving)
end

local function setHealth(d, value)
	value = math.clamp(value, 0, Core.read(d, 'MaxHealth'))
	if value == Core.read(d, 'Health') then
		return
	end
	Core.set(d, 'Health', value)
	fire(d, 'HealthChanged', value)
	for _, t in d.twins or {} do
		fire(t, 'HealthChanged', value)
	end
	if value <= 0 and not d.ext.dead then
		d.ext.dead = true
		fire(d, 'Died')
		for _, t in d.twins or {} do
			fire(t, 'Died')
		end
	end
end

local function jump(d)
	local t = driver(d)
	t.ext.wantJump = true
	moving[t] = true
end

local ZERO = Vector3.zero

local function step(h, dt)
	local model = h.parent
	local root = model and Core.findChild(model, 'HumanoidRootPart')
	if not root or h.destroyed or h.ctx.dead then
		moving[h] = nil
		return
	end
	local e = h.ext
	local cf = World.cframeOf(root)
	local pos = cf.Position
	local stuck = root.props.Anchored or e.dead
	local speed = Core.read(h, 'WalkSpeed')
	local source = h.source
	-- a script that writes the velocity (a throw) is taken over
	local wrote = root.props.AssemblyLinearVelocity
	if wrote and wrote ~= e.lastVel then
		e.vy = wrote.Y
		e.fling = Vector3.new(wrote.X, 0, wrote.Z)
		e.lastVel = wrote
	end
	if e.wantJump and Core.read(h, 'Sit') then
		Core.set(h, 'Sit', false)
		if source then
			Core.set(source, 'Sit', false)
		end
		e.wantJump = false
	end
	if Core.read(h, 'Sit') then
		stuck = true -- a sitting player does not walk until it jumps off
	end
	local dir, finished = ZERO, nil
	if not stuck then
		local target = e.scripted or e.target
		if target then
			local flat = Vector3.new(target.X - pos.X, 0, target.Z - pos.Z)
			if flat.Magnitude <= speed * dt then
				pos = Vector3.new(target.X, pos.Y, target.Z)
				dir = ZERO
				finished = true
			elseif speed > 0 then
				dir = flat.Unit
			end
			if not finished and e.target == target and S.now - e.targetAt > 8 then
				finished = false
			end
		elseif e.move and e.move.Magnitude > 0.001 then
			local flat = Vector3.new(e.move.X, 0, e.move.Z)
			dir = flat.Magnitude > 1 and flat.Unit or flat
		end
	end
	local y, vy = pos.Y, e.vy or 0
	local ground = C.ground(pos.X, pos.Z)
	local rest = ground and ground + Core.read(h, 'HipHeight') + (root.props.Size or ZERO).Y / 2
	local grounded = rest ~= nil and math.abs(y - rest) < 0.05 and vy <= 0
	if e.wantJump then
		e.wantJump = false
		if grounded and not stuck then
			vy, grounded = Core.read(h, 'JumpPower'), false
			fire(h, 'StateChanged', T.Enum.HumanoidStateType.Running, T.Enum.HumanoidStateType.Jumping)
			fire(h, 'Jumping', true)
		end
	end
	pos += dir * speed * dt
	if root.props.Anchored then
		vy = 0
	elseif grounded then
		y, vy = rest, 0
	else
		vy -= 196.2 * dt
		y += vy * dt
		if rest and vy <= 0 and y <= rest and y > rest - 4 then
			y, vy = rest, 0
			fire(h, 'StateChanged', T.Enum.HumanoidStateType.Freefall, T.Enum.HumanoidStateType.Landed)
		end
	end
	e.vy = vy
	local fling = e.fling
	if fling and (not grounded or vy > 0) then
		pos += fling * dt
	else
		e.fling = nil
		fling = nil
	end
	pos = Vector3.new(pos.X, y, pos.Z)

	local vel = dir * speed + (fling or ZERO) + Vector3.new(0, vy, 0)
	e.lastVel = vel
	local srcRoot = root.source
	if root.props.AssemblyLinearVelocity ~= vel then
		Core.set(root, 'AssemblyLinearVelocity', vel)
		if srcRoot then
			Core.set(srcRoot, 'AssemblyLinearVelocity', vel)
		end
	end
	if h.props.MoveDirection ~= dir then
		Core.set(h, 'MoveDirection', dir)
		if source then
			Core.set(source, 'MoveDirection', dir)
		end
		fire(h, 'Running', (dir * speed).Magnitude)
	end
	local floor = if y == rest then T.Enum.Material.Grass else T.Enum.Material.Air
	Core.set(h, 'FloorMaterial', floor)
	if source then
		Core.set(source, 'FloorMaterial', floor)
	end

	local turn = dir.Magnitude > 0.001 and Core.read(h, 'AutoRotate')
	if pos ~= cf.Position or turn then
		local look = turn and CFrame.lookAt(pos, pos + dir) or CFrame.new(pos) * cf.Rotation
		World.setCFrame(root, look)
	end

	if finished ~= nil then
		if e.scripted then
			if finished then
				e.scripted = nil
			end
		else
			e.target = nil
			fire(h, 'MoveToFinished', finished)
			if source then
				fire(source, 'MoveToFinished', finished)
			end
		end
	end
	if y < -500 then
		setHealth(h.source or h, 0)
		moving[h] = nil
	end
end

function C.step(dt)
	local list = {}
	for h in moving do
		table.insert(list, h)
	end
	table.sort(list, function(a, b)
		return a.ext.order < b.ext.order
	end)
	for _, h in list do
		step(h, dt)
	end
end

local order = 0
function C.track(h)
	if not h.ext.order then
		order += 1
		h.ext.order = order
	end
	moving[h] = true
end

local function orderedTrack(d)
	local t = driver(d)
	C.track(t)
	return t
end

Core.def('Humanoid', {
	events = {
		'Died', 'HealthChanged', 'Jumping', 'MoveToFinished', 'Running', 'StateChanged', 'FreeFalling', 'Seated',
		'Touched', 'Climbing',
	},
	get = {
		MoveDirection = function(d)
			return d.props.MoveDirection or ZERO
		end,
		FloorMaterial = function(d)
			return d.props.FloorMaterial or T.Enum.Material.Grass
		end,
		RootPart = function(d)
			local r = d.parent and Core.findChild(d.parent, 'HumanoidRootPart')
			return r and r.proxy
		end,
		WalkToPoint = function(d)
			return driver(d).ext.target or ZERO
		end,
	},
	set = {
		Health = setHealth,
		Jump = function(d, v)
			if v then
				jump(d)
			end
		end,
	},
	methods = {
		MoveTo = function(self, point)
			assert(T.typeof(point) == 'Vector3', 'MoveTo: Vector3 expected')
			local t = orderedTrack(data(self))
			t.ext.target, t.ext.targetAt, t.ext.move = point, S.now, nil
		end,
		Move = function(self, dir, relative)
			assert(T.typeof(dir) == 'Vector3', 'Move: Vector3 expected')
			local t = orderedTrack(data(self))
			t.ext.move, t.ext.target = dir, nil
		end,
		ChangeState = function(self, state)
			local d = data(self)
			if state == T.Enum.HumanoidStateType.Jumping then
				jump(d)
			elseif state == T.Enum.HumanoidStateType.Dead then
				setHealth(d, 0)
			end
			d.ext.state = state
		end,
		GetState = function(self)
			local d = driver(data(self))
			if d.ext.dead then
				return T.Enum.HumanoidStateType.Dead
			elseif (d.ext.vy or 0) > 0 then
				return T.Enum.HumanoidStateType.Jumping
			elseif (d.ext.vy or 0) < 0 then
				return T.Enum.HumanoidStateType.Freefall
			end
			return T.Enum.HumanoidStateType.Running
		end,
		SetStateEnabled = function(self, state, on)
			data(self).ext['state' .. state.Name] = on
		end,
		GetStateEnabled = function(self, state)
			return data(self).ext['state' .. state.Name] ~= false
		end,
		TakeDamage = function(self, n)
			local d = data(self)
			setHealth(d, Core.read(d, 'Health') - n)
		end,
		UnequipTools = function() end,
	},
})

local function track(d)
	local p = newproxy(true)
	T.TYPES[p] = 'Instance'
	local playing = false
	local stopped = require('./signal').new(d.ctx, 'AnimationTrack.Stopped')
	local values = { Length = 1, Looped = false, Priority = T.Enum.AnimationPriority.Core, Speed = 1, TimePosition = 0 }
	local methods = {
		Play = function()
			playing = true
		end,
		Stop = function()
			playing = false
		end,
		AdjustSpeed = function(_, s)
			values.Speed = s
		end,
		AdjustWeight = function() end,
		Destroy = function()
			playing = false
		end,
		GetMarkerReachedSignal = function()
			return require('./signal').new(d.ctx, 'marker').proxy
		end,
	}
	local mt = getmetatable(p)
	mt.__index = function(_, key)
		if key == 'IsPlaying' then
			return playing
		elseif key == 'Stopped' or key == 'Ended' then
			return stopped.proxy
		end
		local v = methods[key]
		if v == nil then
			v = values[key]
		end
		if v == nil then
			error('not implemented: AnimationTrack.' .. tostring(key), 2)
		end
		return v
	end
	mt.__newindex = function(_, key, v)
		values[key] = v
	end
	return p
end

Core.def('Animator', {
	methods = {
		LoadAnimation = function(self)
			return track(data(self))
		end,
		GetPlayingAnimationTracks = function()
			return {}
		end,
	},
})

-- PLAYER -----------------------------------------------------------------------------------------
local function flatDistance(self, point)
	local c = data(self).props.Character
	local m = c and DATA[Core.translate(c, data(self).ctx)]
	local r = m and Core.findChild(m, 'HumanoidRootPart')
	return r and (World.cframeOf(r).Position - point).Magnitude or 0
end

Core.def('Player', {
	events = { 'CharacterAdded', 'CharacterRemoving', 'CharacterAppearanceLoaded', 'Chatted', 'Idled', 'OnTeleport' },
	get = {
		UserId = function(d)
			return d.ext.userId
		end,
		AccountAge = function()
			return 100
		end,
		HasVerifiedBadge = function()
			return false
		end,
		LocaleId = function()
			return 'en-us'
		end,
	},
	methods = {
		GetNetworkPing = function()
			return 0.05
		end,
		DistanceFromCharacter = flatDistance,
		IsFriendsWith = function()
			return false
		end,
		IsFriendsWithAsync = function()
			return false
		end,
		IsInGroup = function()
			return false
		end,
		GetRankInGroup = function()
			return 0
		end,
		GetMouse = function(self)
			local d = data(self)
			d.ext.mouse = d.ext.mouse or Core.create('PlayerMouse', d.ctx)
			return d.ext.mouse.proxy
		end,
	},
})
Core.def('Mouse', { events = { 'Button1Down', 'Button1Up', 'Button2Down', 'Button2Up', 'Move', 'Idle' } })

return C

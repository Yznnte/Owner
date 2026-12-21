--!strict
--[=[
    @class blueprint Main
    @description: Starts the server, lets players in and out, routes what clients ask for, runs the clock.
]=]

local PhysicsService = game:GetService('PhysicsService')
local Players = game:GetService('Players')
local ReplicatedStorage = game:GetService('ReplicatedStorage')
local RunService = game:GetService('RunService')

local Shared = ReplicatedStorage:WaitForChild('Stack', 30)
local Config = require(Shared.Config)
local Economy = require(Shared.Economy)
local Net = require(Shared.Net)
local Session = require(script.Parent.Session)
local Data = require(script.Parent.Data)
local Loot = require(script.Parent.Loot)
local Plots = require(script.Parent.Plots)
local Carry = require(script.Parent.Carry)
local Social = require(script.Parent.Social)
local Shop = require(script.Parent.Shop)
local Events = require(script.Parent.Events)
local Funnel = require(script.Parent.Funnel)

local AUTOSAVE = 120
local MAX_CALLS = 25 -- per second and player; more is dropped silently

-- players walk through each other: nobody can block a pad or push a tower over by standing in the way
PhysicsService:RegisterCollisionGroup('Players')
PhysicsService:CollisionGroupSetCollidable('Players', 'Players', false)

-- WHAT CLIENTS MAY ASK FOR -------------------------------------------------------------------------
local early: { [Player]: boolean } = {} -- asked for the world before the save and the passes were loaded
local loaded: { [Player]: boolean } = {}

local function ready(s: Session.Session)
	if s.Ready then
		return
	end
	if not loaded[s.Player] then
		early[s.Player] = true
		return
	end
	s.Ready = true
	Session.send(s, 'Sync', Session.view(s))
	Session.send(s, 'Loot', Loot.snapshot(), {})
	for i = 1, #Plots.Pad do
		Plots.announce(i, s)
	end
	for id, o in Session.All do
		if #o.Stack > 0 then
			Session.send(s, 'Stack', id, o.Stack)
		end
		if o.Riding then
			Session.send(s, 'Ride', id, o.Riding)
		end
	end
	Events.welcome(s)
	local away = Economy.offline(s.P, os.time(), s.Passes.Night == true)
	if away > 0 then
		s.P.Cash += away
		s.Dirty = true
		Session.send(s, 'Gift', 'Offline', away)
		Funnel.cash(s, away, 'TimedReward', 'Offline')
	end
	s.P.LastSeen = os.time()
	Funnel.step(s, 'Joined')
end

local CLIENT_STEPS: { [string]: boolean } = { GuideLoot = true, GuideHome = true, GuideUpgrade = true, GuideDone = true }

local actions: { [string]: (Session.Session, ...any) -> () } = {
	Ready = ready,
	Topple = function(s, x, z)
		if type(x) == 'number' and type(z) == 'number' then
			Carry.topple(s, x, z)
		end
	end,
	Buy = Shop.buy,
	Unlock = Shop.unlock,
	Rebirth = Shop.rebirth,
	Bonk = Social.bonk,
	Ride = Social.ride,
	HopOff = Social.hopOff,
	BonkSetting = function(s, on)
		s.P.Bonk = on == true
		s.Dirty = true
	end,
	Daily = Shop.daily,
	Pass = Shop.promptPass,
	Product = Shop.promptProduct,
	Step = function(s, name)
		if type(name) == 'string' and CLIENT_STEPS[name] then
			s.P.Steps[name] = true
			s.Dirty = true
		end
	end,
}

local calls: { [Player]: { At: number, N: number } } = {}
Net.ToServer.OnServerEvent:Connect(function(player: Player, kind: any, ...)
	local s = Session.get(player)
	local action = if type(kind) == 'string' then actions[kind] else nil
	if not s and kind == 'Ready' and player.Parent == Players then
		early[player] = true -- the client asks only once; join answers when the save is here
	end
	if not s or not action then
		return
	end
	local c = calls[player]
	local now = os.clock()
	if not c or now - c.At >= 1 then
		c = { At = now, N = 0 }
		calls[player] = c
	end
	c.N += 1
	if c.N <= MAX_CALLS then
		action(s, ...)
	end
end)

-- PLAYERS ------------------------------------------------------------------------------------------
local function character(s: Session.Session, char: Model)
	local function group(part: Instance)
		if part:IsA('BasePart') then
			part.CollisionGroup = 'Players'
		end
	end
	char.DescendantAdded:Connect(group)
	for _, d in char:GetDescendants() do
		group(d)
	end
	local hum = char:WaitForChild('Humanoid', 10) :: Humanoid?
	local root = char:WaitForChild('HumanoidRootPart', 10)
	if not hum or not root or s.Gone then
		return
	end
	hum.Died:Connect(function()
		Carry.lost(s)
	end)
	-- Roblox puts the character on its own spawn point around now; make sure ours comes last
	task.wait()
	Plots.home(s)
	task.wait(0.2)
	local at = Plots.SpawnAt[s.Plot]
	if at and root.Parent and ((root :: BasePart).Position - at.Position).Magnitude > 40 then
		Plots.home(s)
	end
end

local function leaderstats(s: Session.Session)
	local folder = Instance.new('Folder')
	folder.Name = 'leaderstats'
	local best = Instance.new('IntValue')
	best.Name = 'Best Stack'
	best.Value = s.P.Best
	best.Parent = folder
	local cash = Instance.new('StringValue')
	cash.Name = 'Cash'
	cash.Value = Economy.short(s.P.Cash)
	cash.Parent = folder
	folder.Parent = s.Player
end

local function join(player: Player)
	local profile, saves = Data.load(player.UserId, function()
		return player.Parent == Players
	end)
	if player.Parent ~= Players then
		return
	end
	local s = Session.new(player, profile, saves)
	leaderstats(s)
	if not Plots.claim(s) then
		warn('[Stack] no free plot: set the server size to ' .. Config.Plots)
	end
	player.CharacterAdded:Connect(function(char)
		character(s, char)
	end)
	if player.Character then
		task.spawn(character, s, player.Character)
	end
	Shop.loadPasses(s)
	if s.Gone then
		return
	end
	loaded[player] = true
	if early[player] then
		ready(s)
	end
	Plots.announce(s.Plot)
	task.spawn(Social.meet, s)
	if not saves and not RunService:IsStudio() then
		task.delay(6, Session.toast, s, 'Saving does not work right now. Please rejoin later.', 'bad')
	end
end

local saving = 0 -- last saves under way; the server may not close before they are done

local function leave(player: Player)
	calls[player], early[player], loaded[player] = nil, nil, nil
	local s = Session.get(player)
	if not s or s.Gone then
		return
	end
	s.Gone = true
	Carry.lost(s)
	Session.All[player.UserId] = nil
	Social.part(s)
	Plots.free(s)
	for _, o in Session.All do -- somebody who found the server full moves in
		if o.Plot == 0 and Plots.claim(o) then
			Plots.home(o)
			break
		end
	end
	if s.Saves then
		s.P.LastSeen = os.time()
		saving += 1
		Data.save(player.UserId, s.P, true)
		saving -= 1
	end
end

-- START --------------------------------------------------------------------------------------------
Plots.start()
Loot.start()
Shop.start()
Events.start()
Players.PlayerAdded:Connect(join)
Players.PlayerRemoving:Connect(leave)
for _, p in Players:GetPlayers() do
	task.spawn(join, p)
end

game:BindToClose(function()
	for _, s in table.clone(Session.All) do
		task.spawn(leave, s.Player)
	end
	local t0 = os.clock()
	while saving > 0 and os.clock() - t0 < 25 do
		task.wait(0.1)
	end
end)

-- CLOCK --------------------------------------------------------------------------------------------
local fast, slow, saveAt = 0, 0, 0
RunService.Heartbeat:Connect(function(dt)
	fast += dt
	slow += dt
	saveAt += dt
	if fast >= 0.1 then
		local d = math.min(fast, 0.5)
		fast = 0
		Carry.step(d)
		Loot.step(Events.luck())
		Session.flush()
	end
	if slow >= 1 then
		local seconds = slow
		slow = 0
		for _, s in Session.All do
			if s.Ready then
				local income = Economy.income(s.P, s.Friends)
				s.P.Cash += income * seconds
				s.P.Played += seconds
				Session.send(s, 'Cash', s.P.Cash, income)
				-- other clients show their bonk button only for players who can really be bonked
				s.Player:SetAttribute('CanBonk', s.P.Bonk and s.P.Played >= Config.Bonk.Protect)
				local stats = s.Player:FindFirstChild('leaderstats')
				if stats then
					(stats :: any).Cash.Value = Economy.short(s.P.Cash);
					(stats :: any)['Best Stack'].Value = s.P.Best
				end
			end
		end
	end
	if saveAt >= AUTOSAVE then
		saveAt = 0
		local i = 0
		for id, s in Session.All do
			if s.Saves then
				i += 1
				task.delay(i * 0.5, function()
					if not s.Gone then
						s.P.LastSeen = os.time()
						Data.save(id, s.P, false, function()
							return not s.Gone
						end)
					end
				end)
			end
		end
	end
end)

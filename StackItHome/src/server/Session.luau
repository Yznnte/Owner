--!strict
--[=[
    @class blueprint Session
    @description: One record per player on the server, plus the few helpers everybody needs
    (sending, marking the private view as changed). Holds no game rules.
]=]

local Players = game:GetService('Players')
local ReplicatedStorage = game:GetService('ReplicatedStorage')

local Shared = ReplicatedStorage.Stack
local Config = require(Shared.Config)
local Economy = require(Shared.Economy)
local Balance = require(Shared.Balance)
local Net = require(Shared.Net)

export type Session = {
	Player: Player,
	P: Economy.Profile,
	Saves: boolean, -- false = the data store did not answer, nothing of this visit is written
	Passes: { [string]: boolean },
	Ready: boolean, -- the client has asked for the world
	Joined: number,
	Plot: number,
	-- carrying
	Stack: { Economy.Entry },
	Sim: Balance.State,
	NextPick: number,
	Pos: Vector3?, -- last believed position
	Budget: number, -- studs this player may still move before we stop believing it
	Distrust: number, -- os.clock() until which nothing is picked up or banked
	-- friends
	Rider: number?, -- UserId on top of my tower
	Riding: number?, -- UserId whose tower I sit on
	NextBonk: number,
	Friends: number, -- friends on this server
	Dirty: boolean,
	Gone: boolean,
}

local Session = {
	All = {} :: { [number]: Session },
}

function Session.new(player: Player, profile: Economy.Profile, saves: boolean): Session
	local s: Session = {
		Player = player, P = profile, Saves = saves, Passes = {}, Ready = false, Joined = os.clock(), Plot = 0,
		Stack = {}, Sim = Balance.new(player.UserId % 100), NextPick = 0, Pos = nil, Budget = 60, Distrust = 0,
		Rider = nil, Riding = nil, NextBonk = 0, Friends = 0, Dirty = true, Gone = false,
	}
	Session.All[player.UserId] = s
	return s
end

function Session.get(player: Player): Session?
	return Session.All[player.UserId]
end

function Session.root(s: Session): BasePart?
	local char = s.Player.Character
	local hum = char and char:FindFirstChildOfClass('Humanoid')
	if not char or not hum or hum.Health <= 0 then
		return nil
	end
	return char:FindFirstChild('HumanoidRootPart') :: BasePart?
end

-- NUMBERS ------------------------------------------------------------------------------------------
function Session.capacity(s: Session): number
	return Economy.capacity(s.P, s.Passes.Steady == true)
end

function Session.speed(s: Session): number
	return Economy.stat('Boots', s.P.Up.Boots or 0)
end

function Session.load(s: Session): number
	local n = #s.Stack
	if n == 0 then
		return 0
	end
	return Balance.load(n + (if s.Rider then Config.Ride.Weight else 0), Session.capacity(s))
end

-- SENDING ------------------------------------------------------------------------------------------
function Session.send(s: Session, kind: string, ...: any)
	if s.Ready then
		Net.ToClient:FireClient(s.Player, kind, ...)
	end
end

function Session.sendAll(kind: string, ...: any)
	for _, s in Session.All do
		if s.Ready then
			Net.ToClient:FireClient(s.Player, kind, ...)
		end
	end
end

function Session.toast(s: Session, text: string, tone: string)
	Session.send(s, 'Toast', text, tone)
end

--[=[ @public method view: the private state for the owner's UI ]=]
function Session.view(s: Session): { [string]: any }
	local p = s.P
	return {
		Cash = p.Cash, Up = p.Up, Zone = p.Zone, Museum = p.Museum, Rebirths = p.Rebirths, Best = p.Best, BestPay = p.BestPay,
		Delivered = p.Delivered, Bonk = p.Bonk, Income = Economy.income(p, s.Friends), Mult = Economy.multiplier(p, s.Friends),
		Capacity = Session.capacity(s), Speed = Session.speed(s), Radius = Economy.stat('Magnet', p.Up.Magnet or 0),
		DailyAt = p.LastDaily + Config.Daily.Hours * 3600, Steps = p.Steps, Passes = s.Passes, Friends = s.Friends,
	}
end

--[=[ @public method flush: sends the view of everybody whose state changed (called a few times per second) ]=]
function Session.flush()
	for _, s in Session.All do
		if s.Dirty and s.Ready then
			s.Dirty = false
			Session.send(s, 'Sync', Session.view(s))
		end
	end
end

function Session.byId(userId: any): Session?
	if type(userId) ~= 'number' then
		return nil
	end
	local s = Session.All[userId]
	if s and s.Player.Parent == Players then
		return s
	end
	return nil
end

return Session

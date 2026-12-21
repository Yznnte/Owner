--!strict
--[=[
    @class blueprint Carry
    @description: Picking up, carrying, falling over, bringing home. The client decides when its own tower
    falls (so it feels fair), the server runs the same pendulum with a wider limit and overrules it.
]=]

local ReplicatedStorage = game:GetService('ReplicatedStorage')

local Shared = ReplicatedStorage.Stack
local Config = require(Shared.Config)
local Economy = require(Shared.Economy)
local Balance = require(Shared.Balance)
local Session = require(script.Parent.Session)
local Loot = require(script.Parent.Loot)
local Plots = require(script.Parent.Plots)
local Funnel = require(script.Parent.Funnel)

local Carry = {
	Wanted = nil :: string?,
}

--[=[ @public method dropRider: ends a ride from either side ]=]
function Carry.dropRider(carrier: Session.Session)
	local id = carrier.Rider
	if not id then
		return
	end
	carrier.Rider = nil
	local r = Session.All[id]
	if r then
		r.Riding = nil
		r.Pos = nil
		r.Budget = 120 -- it lands somewhere around the tower
	end
	Session.sendAll('Ride', id, 0)
end

function Carry.topple(s: Session.Session, dirX: number, dirZ: number)
	local n = #s.Stack
	if n == 0 then
		return
	end
	local len = math.sqrt(dirX * dirX + dirZ * dirZ)
	if len < 1e-3 or len ~= len or len == math.huge then
		dirX, dirZ, len = 0, 1, 1
	end
	dirX, dirZ = dirX / len, dirZ / len
	local entries = s.Stack
	s.Stack = {}
	Balance.reset(s.Sim)
	s.NextPick = os.clock() + 1.2 -- a moment to laugh before the magnet works again
	Session.sendAll('Topple', s.Player.UserId, dirX, dirZ, n)
	Carry.dropRider(s)
	local at = s.Pos
	if at then
		Loot.spill(entries, Vector3.new(at.X, 0, at.Z), dirX, dirZ, s.Player.UserId)
	end
	Funnel.step(s, 'FirstTopple')
end

function Carry.bank(s: Session.Session)
	local entries = s.Stack
	local p = s.P
	local rider = if s.Rider then Session.All[s.Rider] else nil
	local best = p.Best
	local pay = Economy.deliver(p, entries, Carry.Wanted, rider ~= nil, s.Friends)
	s.Stack = {}
	Balance.reset(s.Sim)
	s.NextPick = os.clock() + 0.5
	s.Dirty = true
	Funnel.step(s, if p.Steps.FirstDelivery then 'SecondDelivery' else 'FirstDelivery')
	Funnel.cash(s, pay.Total, 'Gameplay', 'Delivery')
	if rider then
		local share = Economy.riderShare(rider.P, pay.Total)
		rider.P.Cash += share
		rider.Dirty = true
		Session.send(rider, 'Gift', 'RideShare', share)
		Funnel.cash(rider, share, 'Gameplay', 'RideShare')
	end
	Carry.dropRider(s)
	for _, o in Session.All do
		Session.send(o, 'Bank', s.Player.UserId, entries, if o == s
			then {
				Total = pay.Total, StackMult = pay.StackMult, New = pay.New, Wanted = pay.Wanted, Rider = rider ~= nil,
				Best = p.Best > best,
			}
			else nil)
	end
	Plots.announce(s.Plot)
	Session.flush()
end

--[=[
    @private method trust
    @description: a bucket of studs that fills with the walking speed. Lag gives a full bucket, a teleport
    empties it: then this player neither picks up nor banks for a moment. Nobody is moved or kicked.
]=]
local function trust(s: Session.Session, pos: Vector3, dt: number): boolean
	local speed = Session.speed(s) * 1.35
	s.Budget = math.min(s.Budget + speed * dt, speed * 2.5 + 12)
	local last = s.Pos
	s.Pos = pos
	if last then
		local moved = math.sqrt((pos.X - last.X) ^ 2 + (pos.Z - last.Z) ^ 2)
		s.Budget -= moved
		if s.Budget < 0 then
			s.Budget = 0
			s.Distrust = os.clock() + 2
		end
	end
	return os.clock() >= s.Distrust
end

local function update(s: Session.Session, dt: number)
	local root = Session.root(s)
	if not root then
		return
	end
	if s.Riding then
		s.Pos = nil
		return
	end
	local pos = root.Position
	if pos.Y < Config.PitY then
		-- fell into the river: the loot is gone with it, the player stands on the road again
		if #s.Stack > 0 then
			local n = #s.Stack
			s.Stack = {}
			Balance.reset(s.Sim)
			Session.sendAll('Topple', s.Player.UserId, 0, 1, n)
			Carry.dropRider(s)
		end
		local back = 70
		for _, b in Config.Bridges do
			if pos.Z > b.Z0 - 10 then
				back = b.Z0 - 8
			end
		end
		s.Pos = Vector3.new(0, 3.5, back)
		s.Budget = 60
		;(s.Player.Character :: Model):PivotTo(CFrame.new(0, 3.5, back) * CFrame.Angles(0, math.pi, 0))
		Session.send(s, 'Fell')
		return
	end

	local old = s.Pos
	local trusted = trust(s, pos, dt)
	local load = Session.load(s)
	if load > 0 and old then
		local pace = Balance.pace(Session.speed(s)) / dt
		local vx, vz = (pos.X - old.X) * pace, (pos.Z - old.Z) * pace
		-- after a lag spike the position jumps: nobody runs that fast, so it must not throw the tower
		local v, top = math.sqrt(vx * vx + vz * vz), Config.Balance.Speed * 1.25
		if v > top then
			vx, vz = vx / v * top, vz / v * top
		end
		if Balance.step(s.Sim, dt, vx, vz, load, pos.X, pos.Z, Config.Balance.ServerLimit) then
			Carry.topple(s, s.Sim.x, s.Sim.z)
			return
		end
	end
	if not trusted then
		return
	end
	if #s.Stack > 0 and Plots.isHome(s, pos, Config.PadRadius) then
		Carry.bank(s)
		return
	end
	local now = os.clock()
	local radius = Economy.stat('Magnet', s.P.Up.Magnet or 0)
	local maxZone = math.min(s.P.Zone + 1, #Config.Zones) -- a friend's spilled treasure from the next zone is fine
	while now >= s.NextPick and #s.Stack < Config.MaxStack do
		local d = Loot.nearest(pos.X, pos.Z, radius, maxZone, s.Player.UserId)
		if not d or (d.Home and d.Zone > s.P.Zone) then
			break
		end
		s.NextPick = math.max(s.NextPick + Config.PickupGap, now - 0.2)
		local entry = { K = d.K, V = d.V }
		table.insert(s.Stack, entry)
		Loot.remove(d, s.Player.UserId)
		Session.sendAll('Push', s.Player.UserId, d.Id, entry)
		if #s.Stack == 1 then
			Funnel.step(s, 'FirstItem')
		elseif #s.Stack == 5 then
			Funnel.step(s, 'FiveItems')
		end
	end
end

--[=[ @public method step: 10 times per second for everybody ]=]
function Carry.step(dt: number)
	for _, s in Session.All do
		if s.Ready then
			update(s, dt)
		end
	end
end

--[=[ @public method lost: the character died or left: whatever it carried rolls over the street ]=]
function Carry.lost(s: Session.Session)
	if s.Riding then
		local c = Session.All[s.Riding]
		if c then
			Carry.dropRider(c)
		end
	end
	Carry.topple(s, 0, 1)
	Carry.dropRider(s)
	s.Pos = nil
	s.Budget = 120
end

return Carry

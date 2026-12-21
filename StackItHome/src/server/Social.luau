--!strict
--[=[
    @class blueprint Social
    @description: What players do with each other: sit on a friend's tower, give a tower a soft bonk.
]=]

local ReplicatedStorage = game:GetService('ReplicatedStorage')

local Shared = ReplicatedStorage.Stack
local Config = require(Shared.Config)
local Balance = require(Shared.Balance)
local Session = require(script.Parent.Session)
local Carry = require(script.Parent.Carry)

local Social = {}

local pals: { [string]: boolean } = {} -- 'userId_userId' of friends who are both here

local function distance(a: Session.Session, b: Session.Session): number
	local ra, rb = Session.root(a), Session.root(b)
	if not ra or not rb then
		return math.huge
	end
	return ((ra.Position - rb.Position) * Vector3.new(1, 0, 1)).Magnitude
end

function Social.ride(s: Session.Session, targetId: any)
	local t = Session.byId(targetId)
	if not t or t == s or s.Riding or t.Riding or t.Rider or #s.Stack > 0 or s.Rider then
		return
	end
	if #t.Stack < Config.Ride.MinStack or distance(s, t) > Config.Ride.Reach + 3 then
		return
	end
	s.Riding, t.Rider = t.Player.UserId, s.Player.UserId
	Session.sendAll('Ride', s.Player.UserId, t.Player.UserId)
	Session.toast(t, s.Player.DisplayName .. ' sits on your tower! +25%', 'good')
end

function Social.hopOff(s: Session.Session)
	local c = if s.Riding then Session.All[s.Riding] else nil
	if c then
		Carry.dropRider(c)
	end
end

function Social.bonk(s: Session.Session, targetId: any)
	local t = Session.byId(targetId)
	local now = os.clock()
	if not t or t == s or s.Riding or now < s.NextBonk or not s.P.Bonk or not t.P.Bonk then
		return
	end
	local a, b = Session.root(s), Session.root(t)
	if not a or not b or #t.Stack < Config.Bonk.MinStack or t.P.Played < Config.Bonk.Protect then
		return
	end
	if b.Position.Z < Config.SafeZ or distance(s, t) > Config.Bonk.Reach + 3 then
		return
	end
	s.NextBonk = now + Config.Bonk.Cooldown
	local d = b.Position - a.Position
	local len = math.max(0.1, math.sqrt(d.X * d.X + d.Z * d.Z))
	local dx, dz = d.X / len, d.Z / len
	Balance.kick(t.Sim, dx, dz, Config.Balance.Bonk, Session.load(t))
	Session.sendAll('Bonk', s.Player.UserId, t.Player.UserId)
	Session.send(t, 'Kick', dx, dz, Config.Balance.Bonk, s.Player.DisplayName)
end

--[=[ @public method meet: a new player: who here is a friend? Both sides get the bonus. Yields. ]=]
function Social.meet(s: Session.Session)
	for _, o in table.clone(Session.All) do
		if o ~= s then
			local ok, friends = pcall(function()
				return s.Player:IsFriendsWithAsync(o.Player.UserId)
			end)
			-- the question took a moment: the other side may have counted this pair already
			local known = pals[s.Player.UserId .. '_' .. o.Player.UserId] or pals[o.Player.UserId .. '_' .. s.Player.UserId]
			if ok and friends and not known and not s.Gone and not o.Gone then
				s.Friends += 1
				o.Friends += 1
				o.Dirty, s.Dirty = true, true
				pals[s.Player.UserId .. '_' .. o.Player.UserId] = true
				Session.toast(o, 'Your friend ' .. s.Player.DisplayName .. ' is here! +10% cash', 'good')
			end
		end
	end
end

function Social.part(s: Session.Session)
	for id, o in Session.All do
		local a, b = s.Player.UserId .. '_' .. id, id .. '_' .. s.Player.UserId
		if pals[a] or pals[b] then
			pals[a], pals[b] = nil, nil
			o.Friends = math.max(0, o.Friends - 1)
			o.Dirty = true
		end
	end
end

return Social

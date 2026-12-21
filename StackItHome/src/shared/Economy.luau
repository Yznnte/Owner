--!strict
--[=[
    @class blueprint Economy
    @description: Pure rules: what things cost, what a delivery pays, what the museum earns.
    An item key is 'zone_slot' ('3_7'); a stack entry is { K = key, V = variant id }.
]=]

local Config = require('./Config')

export type Entry = { K: string, V: string }
export type Shelf = { N: number, V: string } -- deliveries of this item, best variant
export type Profile = {
	Version: number,
	Cash: number,
	Up: { [string]: number },
	Zone: number,
	Museum: { [string]: Shelf },
	Rebirths: number,
	Best: number, -- biggest stack ever brought home
	BestPay: number, -- best delivery since the last rebirth
	Delivered: number,
	Played: number, -- seconds
	LastSeen: number, -- unix time
	LastDaily: number,
	Bonk: boolean,
	Steps: { [string]: boolean }, -- tutorial and funnel steps already done
	Receipts: { [string]: boolean },
}

local Economy = {}

local VariantMult: { [string]: number } = {}
local VariantRank: { [string]: number } = {}
for i, v in Config.Variants do
	VariantMult[v.Id] = v.Mult
	VariantRank[v.Id] = i
end
Economy.VariantRank = VariantRank

function Economy.key(zone: number, slot: number): string
	return zone .. '_' .. slot
end

function Economy.parse(key: string): (number, number)
	local a, b = string.match(key, '^(%d+)_(%d+)$')
	return tonumber(a) or 1, tonumber(b) or 1
end

function Economy.newProfile(): Profile
	return {
		Version = Config.Version, Cash = 0, Up = { Balance = 0, Boots = 0, Magnet = 0 }, Zone = 1, Museum = {},
		Rebirths = 0, Best = 0, BestPay = 0, Delivered = 0, Played = 0, LastSeen = 0, LastDaily = 0, Bonk = true,
		Steps = {}, Receipts = {},
	}
end

function Economy.itemValue(key: string, variant: string): number
	local zone, slot = Economy.parse(key)
	return Config.Zones[zone].Value * Config.Slots[slot].Mult * (VariantMult[variant] or 1)
end

--[=[ @public method roll: picks a slot and a variant; r1, r2 in [0, 1), luck multiplies the rare variants ]=]
function Economy.roll(r1: number, r2: number, luck: number): (number, string)
	local total = 0
	for _, s in Config.Slots do
		total += s.Weight
	end
	local at, slot = r1 * total, #Config.Slots
	for i, s in Config.Slots do
		at -= s.Weight
		if at < 0 then
			slot = i
			break
		end
	end
	local variant, acc = 'N', 0
	for i = #Config.Variants, 2, -1 do
		acc += Config.Variants[i].Chance * luck
		if r2 < acc then
			variant = Config.Variants[i].Id
			break
		end
	end
	return slot, variant
end

-- UPGRADES ---------------------------------------------------------------------------------------
function Economy.upgradeCost(track: string, level: number): number?
	local u = Config.Upgrades[track]
	if not u or level >= u.Max then
		return nil
	end
	return math.floor(u.Cost * u.Growth ^ level + 0.5)
end

function Economy.stat(track: string, level: number): number
	local u = Config.Upgrades[track]
	return u.Base + u.Step * level
end

function Economy.capacity(p: Profile, steady: boolean): number
	local c = Economy.stat('Balance', p.Up.Balance or 0) + Config.Rebirth.Balance * p.Rebirths
	return if steady then c * 1.25 else c
end

-- MUSEUM -----------------------------------------------------------------------------------------
function Economy.shelfLevel(count: number): number
	local level = 0
	for i, need in Config.Museum.Levels do
		if count >= need then
			level = i
		end
	end
	return level
end

function Economy.rowComplete(p: Profile, zone: number): boolean
	for slot = 1, #Config.Slots do
		if not p.Museum[Economy.key(zone, slot)] then
			return false
		end
	end
	return true
end

--[=[ @public method multiplier: museum rows, friends on this server, rebirths ]=]
function Economy.multiplier(p: Profile, friends: number?): number
	local m = 1 + Config.Friends.Bonus * math.min(friends or 0, Config.Friends.Max)
	for zone = 1, #Config.Zones do
		if Economy.rowComplete(p, zone) then
			m += Config.Museum.RowBonus
		end
	end
	return m * (1 + Config.Rebirth.Bonus * p.Rebirths)
end

--[=[ @public method income: cash per second of the whole museum. Shiny exhibits count half their extra value ]=]
function Economy.income(p: Profile, friends: number?): number
	local sum = 0
	for key, shelf in p.Museum do
		local extra = ((VariantMult[shelf.V] or 1) - 1) * 0.5
		sum += Economy.itemValue(key, 'N') * (1 + extra) * Economy.shelfLevel(shelf.N)
	end
	return sum * Config.Museum.Rate * Economy.multiplier(p, friends)
end

function Economy.offline(p: Profile, now: number, night: boolean): number
	if p.LastSeen <= 0 or now <= p.LastSeen then
		return 0
	end
	local hours = if night then 24 else Config.Museum.OfflineHours
	local seconds = math.min(now - p.LastSeen, hours * 3600)
	return math.floor(Economy.income(p) * Config.Museum.OfflineRate * seconds)
end

-- DELIVERY ---------------------------------------------------------------------------------------
export type Pay = { Total: number, Base: number, StackMult: number, New: { string }, Wanted: number }

--[=[ @public method pay: what this stack is worth. Does not change the profile. ]=]
function Economy.pay(p: Profile, stack: { Entry }, wanted: string?, rider: boolean, friends: number?): Pay
	local base, hits = 0, 0
	local new: { string } = {}
	local seen: { [string]: boolean } = {}
	for _, e in stack do
		local v = Economy.itemValue(e.K, e.V)
		if e.K == wanted then
			v *= Config.Wanted.Mult
			hits += 1
		end
		base += v
		if not p.Museum[e.K] and not seen[e.K] then
			seen[e.K] = true
			table.insert(new, e.K)
		end
	end
	local mult = 1 + Config.StackBonus * math.max(0, #stack - 1)
	if rider then
		mult += Config.Ride.Bonus
	end
	return {
		Total = math.floor(base * mult * Economy.multiplier(p, friends) + 0.5), Base = base, StackMult = mult, New = new, Wanted = hits,
	}
end

--[=[ @public method deliver: books a stack into the profile ]=]
function Economy.deliver(p: Profile, stack: { Entry }, wanted: string?, rider: boolean, friends: number?): Pay
	local pay = Economy.pay(p, stack, wanted, rider, friends)
	for _, e in stack do
		local shelf = p.Museum[e.K]
		if not shelf then
			p.Museum[e.K] = { N = 1, V = e.V }
		else
			shelf.N += 1
			if (VariantRank[e.V] or 1) > (VariantRank[shelf.V] or 1) then
				shelf.V = e.V
			end
		end
	end
	p.Cash += pay.Total
	p.Delivered += #stack
	p.Best = math.max(p.Best, #stack)
	p.BestPay = math.max(p.BestPay, pay.Total)
	return pay
end

--[=[ @public method riderShare: what the friend on top gets; capped by what the friend could carry alone ]=]
function Economy.riderShare(rider: Profile, total: number): number
	local own = Config.Zones[rider.Zone].Value * 2.5 * Economy.capacity(rider, false) * Economy.multiplier(rider)
	return math.floor(math.min(total * Config.Ride.Share, own))
end

function Economy.rebirthCost(rebirths: number): number
	return Config.Rebirth.Cost * Config.Rebirth.Growth ^ rebirths
end

function Economy.rebirth(p: Profile): boolean
	local cost = Economy.rebirthCost(p.Rebirths)
	if p.Cash < cost then
		return false
	end
	p.Cash = 0
	p.Up = { Balance = 0, Boots = 0, Magnet = 0 }
	p.Zone = 1
	p.BestPay = 0
	p.Rebirths += 1
	return true
end

function Economy.daily(p: Profile): number
	return math.floor(math.max(100, p.BestPay * Config.Daily.Minutes))
end

local SUFFIX = { '', 'K', 'M', 'B', 'T', 'Qa', 'Qi', 'Sx', 'Sp' }
function Economy.short(n: number): string
	if n < 1000 then
		return tostring(math.floor(n))
	end
	local i = 1
	while n >= 999.5 and i < #SUFFIX do
		n /= 1000
		i += 1
	end
	local s = if n >= 100 then string.format('%.0f', n) elseif n >= 10 then string.format('%.1f', n) else string.format('%.2f', n)
	if string.find(s, '%.') then
		s = string.gsub(string.gsub(s, '0+$', ''), '%.$', '')
	end
	return s .. SUFFIX[i]
end

return Economy

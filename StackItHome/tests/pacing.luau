--!nocheck
-- How long does everything take? A bot plays the real economy with an estimate for walking and picking up.
local Config = require('../src/shared/Config')
local Economy = require('../src/shared/Economy')

local function rng(seed) local s = seed return function() s = (s * 16807) % 2147483647 return s / 2147483647 end end

local function play(seed, hours, greed, failRate, log)
	local r = rng(seed)
	local p = Economy.newProfile()
	local t, trips, marks = 0, 0, {}
	local function mark(name) if not marks[name] then marks[name] = t end end
	while t < hours * 3600 do
		local zone = p.Zone
		local def = Config.Zones[zone]
		local cap = Economy.capacity(p, false)
		local n = math.min(Config.MaxStack, math.max(3, math.floor(cap * greed)))
		local speed, radius = Economy.stat('Boots', p.Up.Boots), Economy.stat('Magnet', p.Up.Magnet)
		local density = def.Spawn / (Config.LootX * 2 * 90)
		local rate = math.min(1 / Config.PickupGap, density * 2 * radius * speed * 0.6)
		-- loot runs out: a zone gives back `Spawn` items every RespawnTime
		rate = math.min(rate, def.Spawn / Config.RespawnTime * 0.8)
		-- the first loot lies between the plots, later you go to the front part of your zone
		local way = if zone == 1 and n <= 14 then 85 else Config.PlotRadius + def.Z0 + 30
		local time = way / speed + n / rate + way / (speed * 0.76) + 5
		t += time
		p.Cash += Economy.income(p) * time
		trips += 1
		if r() > failRate then
			local stack = {}
			for i = 1, n do
				local slot, v = Economy.roll(r(), r(), 1)
				stack[i] = { K = Economy.key(zone, slot), V = v }
			end
			local pay = Economy.deliver(p, stack, nil, false)
			mark('first delivery')
			if log and trips <= 12 then
				print(string.format('  trip %2d  %4.0fs  zone %d  %3d items  +%s  cash %s', trips, t, zone, n, Economy.short(pay.Total), Economy.short(p.Cash)))
			end
		end
		-- buying: the next zone when it is near, else the cheapest useful upgrade
		while true do
			local nextZone = Config.Zones[p.Zone + 1]
			if nextZone and p.Cash >= nextZone.Cost then
				p.Cash -= nextZone.Cost p.Zone += 1 mark('zone ' .. p.Zone)
			else
				if p.Zone == #Config.Zones and p.Cash >= Economy.rebirthCost(p.Rebirths) then
					Economy.rebirth(p) mark('rebirth ' .. p.Rebirths)
				end
				local goal = if nextZone then nextZone.Cost else Economy.rebirthCost(p.Rebirths)
				local best, cost
				for name in Config.Upgrades do
					local c = Economy.upgradeCost(name, p.Up[name])
					local weight = if name == 'Balance' then 1 else 0.45
					if c and (not best or c / weight < cost) then best, cost = name, c / weight end
				end
				local c = best and Economy.upgradeCost(best, p.Up[best])
				if c and c <= p.Cash and c < goal * 0.3 then
					p.Cash -= c p.Up[best] += 1 mark('first upgrade')
				else break end
			end
		end
	end
	local found = 0
	for _ in p.Museum do found += 1 end
	return marks, p, trips, found
end

local names = { 'first delivery', 'first upgrade', 'zone 2', 'zone 3', 'zone 4', 'zone 5', 'rebirth 1', 'rebirth 2', 'rebirth 3', 'rebirth 5' }
print('first minutes:')
play(7, 0.2, 1.1, 0.1, true)
for _, kind in { { 'child', 0.8, 0.12 }, { 'normal', 1.1, 0.1 }, { 'expert', 1.4, 0.12 } } do
	local sum, count, exhibits, trips = {}, {}, 0, 0
	for seed = 1, 12 do
		local m, p, tr, found = play(seed * 977, 10, kind[2], kind[3])
		exhibits += found trips += tr
		for k, v in m do sum[k] = (sum[k] or 0) + v count[k] = (count[k] or 0) + 1 end
	end
	local line = kind[1] .. ': '
	for _, n in names do if count[n] then line ..= n .. ' ' .. string.format('%.1f', sum[n] / count[n] / 60) .. 'm  ' end end
	print(line, 'museum after 10h', exhibits / 12, 'trips', math.floor(trips / 12))
	_G[kind[1]] = { sum = sum, count = count }
end
local function min(kind, n) local g = _G[kind] return g.count[n] and g.sum[n] / g.count[n] / 60 or 1e9 end
local bad = 0
local function want(ok, text) if not ok then bad += 1 print('FAIL ' .. text) end end
want(min('normal', 'first delivery') < 1, 'first delivery inside the first minute')
want(min('child', 'first upgrade') < 1.5, 'first upgrade right after it')
want(min('normal', 'zone 2') >= 2 and min('normal', 'zone 2') <= 6, 'zone 2 after 2-6 minutes')
want(min('normal', 'zone 3') >= 9 and min('normal', 'zone 3') <= 18, 'zone 3 after 9-18 minutes')
want(min('normal', 'zone 4') >= 22 and min('normal', 'zone 4') <= 45, 'zone 4 after 22-45 minutes')
want(min('normal', 'zone 5') >= 50 and min('normal', 'zone 5') <= 100, 'zone 5 after 50-100 minutes')
want(min('normal', 'rebirth 1') >= 90 and min('normal', 'rebirth 1') <= 180, 'first rebirth after 1.5-3 hours')
if bad > 0 then error(bad .. ' pacing goals missed') end
print('pacing ok')

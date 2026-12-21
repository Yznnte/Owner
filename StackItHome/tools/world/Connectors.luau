--!strict
--[=[
    @class blueprint Connectors
    @description: The hazard stretch before every zone, its gate, and the hazard visuals.
    All boxes come from Config.Hazards and Config.Bridges.
]=]

local Kit = require('./Kit')
local Gates = require('./Gates')
local Hazards = require('./Hazards')
local Zones = require('./Zones')
local Themes = require('./Themes')
local Config = require('../../src/shared/Config')

local V3, CF = Kit.Vector3, Kit.CFrame

local Connectors = {}

local EDGE = Config.ZoneWidth / 2

local function bridgeAt(z0: number): Config.Bridge?
	for _, b in Config.Bridges do
		if b.Z0 == z0 then
			return b
		end
	end
	return nil
end

-- normal ground: a lane between two meadows
local function land(m: any, i: number, z0: number, z1: number, rng: Kit.Rng)
	local half = Config.RoadWidth / 2
	local t = Themes[i - 1]
	local next = Themes[i]
	-- the road turns into the next zone's colour half way
	local mid = (z0 + z1) / 2
	Kit.slab(m, -half, half, z0, mid, -4, 0, t.Road, { name = 'Road', collide = true, shadow = false })
	Kit.slab(m, -half, half, mid, z1, -4, 0, next.Road, { name = 'Road', collide = true, shadow = false })
	for _, s in { -1, 1 } do
		local a, b = s * half, s * EDGE
		local x0, x1 = math.min(a, b), math.max(a, b)
		Kit.slab(m, x0, x1, z0, mid, -4, 0, t.Ground, { name = 'Floor', collide = true, shadow = false })
		Kit.slab(m, x0, x1, mid, z1, -4, 0, next.Ground, { name = 'Floor', collide = true, shadow = false })
		Kit.fence(m, s * EDGE, z0, s * EDGE, z1, t.Fence)
		Kit.wall(m, s * (EDGE + 0.4), z0, s * (EDGE + 0.4), z1, 16)
		for k = 0, 1 do
			local x, z = s * rng(40, 54), z0 + 13 + k * 24
			Kit.tree(
				m,
				x,
				z,
				rng(0.9, 1.3),
				if k < 1 then Kit.shade(t.Ledge, -0.1) else Kit.shade(next.Ledge, -0.08),
				nil,
				rng
			)
		end
	end
	Kit.slab(m, -EDGE + 3, EDGE - 3, z0 + 0.5, z1 - 0.5, -18, -4, t.Earth, { shadow = false })
end

-- narrow deck over a pit
local function pit(world: any, m: any, i: number, bridge: Config.Bridge, index: number, rng: Kit.Rng)
	local z0, z1 = bridge.Z0, bridge.Z1
	local hz = Kit.model(world.Hazards, 'Bridge' .. index)
	hz:SetAttribute('Kind', 'Bridge')
	local choc = index == 1
	local half = bridge.Width / 2
	local plank = if choc then { 236, 178, 104 } else { 150, 214, 248 }
	local rail = if choc then { 244, 92, 148 } else { 98, 90, 140 }
	Kit.slab(hz, -half, half, z0, z1, -1.4, 0, plank, { name = 'Deck', collide = true, shadow = true })
	for k = 0, math.floor((z1 - z0) / 7) - 1 do
		Kit.slab(
			hz,
			-half + 0.2,
			half - 0.2,
			z0 + k * 7 + 2,
			z0 + k * 7 + 5,
			-0.1,
			0.03,
			Kit.shade(plank, 0.18),
			{ shadow = false }
		)
	end
	for _, s in { -1, 1 } do
		-- a low lip shows the edge without stopping anyone from falling
		Kit.slab(hz, s * half - 0.5, s * half + 0.5, z0, z1, -0.3, 0.25, rail, { shadow = false })
		for k = 0, 3 do
			local z = z0 + 2 + k * (z1 - z0 - 4) / 3
			Kit.post(hz, s * (half + 0.6), -6, z, 1.6, 7.4, rail)
		end
	end
	local y = Config.PitY - 8
	local floor = Kit.model(world.Hazards, 'Pit' .. index)
	floor:SetAttribute('Kind', 'Pit')
	local liquid = if choc then { 138, 80, 48 } else { 44, 34, 78 }
	-- the client lets candy bubbles rise from the part named River
	Kit.slab(
		floor,
		-30,
		30,
		z0 + 0.5,
		z1 - 0.5,
		y - 4,
		y,
		liquid,
		{ name = if choc then 'River' else 'PitFloor', shadow = false }
	)
	for _, s in { -1, 1 } do
		local a, b = s * 30, s * (EDGE + Zones.Ledge)
		Kit.slab(
			floor,
			math.min(a, b),
			math.max(a, b),
			z0 + 0.5,
			z1 - 0.5,
			y - 4,
			y,
			liquid,
			{ name = 'PitFloor', shadow = false }
		)
	end
	-- cliffs at both ends
	local earth =
		{ if choc then Themes[2].Earth else Themes[4].Earth, if choc then Themes[3].Earth else Themes[5].Earth }
	Kit.slab(floor, -EDGE, EDGE, z0, z0 + 0.6, y, -4, earth[1], { shadow = false })
	Kit.slab(floor, -EDGE, EDGE, z1 - 0.6, z1, y, -4, earth[2], { shadow = false })
	for k = 1, 16 do
		local s = if k % 2 == 0 then 1 else -1
		local x, z = s * rng(half + 8, 100), rng(z0 + 6, z1 - 6)
		if choc then
			Kit.disc(
				floor,
				x,
				y + 0.2 + (k % 4) * 0.1,
				z,
				rng(4, 9),
				0.3,
				Kit.shade(liquid, if k % 3 == 0 then 0.34 else 0.18),
				{ shadow = false }
			)
			if k % 4 == 0 then
				Kit.ball(floor, x, y + 1, z, rng(3, 6), if k % 8 == 0 then { 250, 244, 236 } else { 255, 150, 200 })
			end
		else
			Kit.ball(floor, x, y + rng(1, 14), z, rng(0.6, 1.6), { 255, 236, 150 }, { mat = 'Neon' })
		end
	end
	if choc then
		-- chocolate waterfalls on both sides
		for _, s in { -1, 1 } do
			local x = s * (EDGE + 20)
			Kit.post(floor, x, y, (z0 + z1) / 2, 12, 34, { 244, 92, 148 }, { shadow = true })
			Kit.disc(floor, x, 15, (z0 + z1) / 2, 11, 3, { 250, 238, 220 })
			Kit.disc(floor, x, 15.6, (z0 + z1) / 2, 9, 1, liquid)
			Kit.slab(
				floor,
				x - s * 11,
				x - s * 8,
				(z0 + z1) / 2 - 4,
				(z0 + z1) / 2 + 4,
				y,
				15.4,
				Kit.shade(liquid, 0.15)
			)
		end
	end
end

function Connectors.build(world: any, rng: Kit.Rng)
	Kit.model(world, 'Hazards', 'Folder')
	local gates = Kit.model(world, 'Gates', 'Folder')
	local nPit = 0
	for i = 2, #Config.Zones do
		local z0, z1 = Config.Zones[i - 1].Z1, Config.Zones[i].Z0
		local m = Kit.model(world.Zones:FindFirstChild('Zone' .. (i - 1)), 'Connector')
		local bridge = bridgeAt(z0)
		if bridge then
			nPit += 1
			pit(world, m, i, bridge, nPit, rng)
		else
			land(m, i, z0, z1, rng)
		end
		Gates.build(gates, i, bridge)
	end
	Hazards.build(world.Hazards)
end

return Connectors

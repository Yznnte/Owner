--!strict
--[=[
    @class blueprint Plaza
    @description: The hub: ground under the plots, paved plaza, paths to every pad, hedge border.
]=]

local Kit = require('./Kit')
local Config = require('../../src/shared/Config')

local V3, CF = Kit.Vector3, Kit.CFrame

local Plaza = {}

local GRASS = { 112, 200, 86 }
local PATH = { 236, 205, 148 }
local STONE = { 225, 212, 186 }
local HEDGE = { 62, 158, 76 }
local BORDER = 178 -- radius of the hedge around the plots
local ARC = 111 -- degrees to each side of -Z

Plaza.Border = BORDER

-- point at an angle measured from -Z towards +X
local function polar(deg: number, r: number): (number, number)
	local a = math.rad(deg)
	return math.sin(a) * r, -math.cos(a) * r
end
Plaza.polar = polar

function Plaza.plotAngle(i: number): number
	return -Config.PlotArc / 2 + (i - 1) * Config.PlotArc / (Config.Plots - 1)
end

local function flat(
	parent: any,
	x0: number,
	x1: number,
	z0: number,
	z1: number,
	top: number,
	color: Kit.Color,
	name: string?
)
	Kit.slab(parent, x0, x1, z0, z1, top - 0.1, top, color, { name = name, shadow = false })
end

local function hedge(parent: any, x0: number, z0: number, x1: number, z1: number, rng: Kit.Rng)
	local a, b = V3.new(x0, 0, z0), V3.new(x1, 0, z1)
	local len = (b - a).Magnitude
	local mid = (a + b) / 2 + V3.new(0, 1.8, 0)
	Kit.part(parent, V3.new(3.4, 3.6, len + 1), CF.lookAt(mid, b + V3.new(0, 1.8, 0)), HEDGE, { shadow = true })
	for i = 1, math.floor(len / 20) do
		local p = a:Lerp(b, (i - 0.5) / math.floor(len / 20))
		Kit.ball(parent, p.X, 3.5, p.Z, rng(3.6, 4.8), Kit.shade(HEDGE, rng(0, 0.18)))
	end
	Kit.wall(parent, x0, z0, x1, z1, 16)
end

function Plaza.build(world: any, rng: Kit.Rng)
	local m = Kit.model(world, 'Plaza', 'Folder')
	local zoneStart = Config.Zones[1].Z0

	-- the island the hub stands on
	local ground =
		Kit.slab(m, -190, 190, -190, zoneStart, -4, 0, GRASS, { name = 'Ground', collide = true, shadow = false })
	ground.CastShadow = false
	Kit.slab(m, -184, 184, -184, zoneStart - 2, -16, -4, { 176, 128, 88 }, { shadow = false })
	Kit.slab(m, -150, 150, -150, zoneStart - 8, -28, -16, { 146, 104, 76 }, { shadow = false })

	-- paved plaza in rings
	Kit.disc(m, 0, 0.12, 0, Config.PlazaRadius, 0.1, STONE, { shadow = false })
	Kit.disc(m, 0, 0.18, 0, Config.PlazaRadius - 5, 0.1, PATH, { shadow = false })
	Kit.disc(m, 0, 0.24, 0, 30, 0.1, { 246, 224, 170 }, { shadow = false })
	Kit.disc(m, 0, 0.3, 0, 25, 0.1, { 110, 196, 232 }, { shadow = false })
	Kit.disc(m, 0, 0.36, 0, 18, 0.1, { 246, 224, 170 }, { shadow = false })
	-- star in the middle
	for i = 0, 4 do
		local x, z = polar(180 + i * 72, 8)
		local y = 0.36 + i * 0.008
		Kit.part(
			m,
			V3.new(4.6, 0.1, 15),
			CF.lookAt(V3.new(x, y, z), V3.new(0, y, 0)),
			{ 255, 196, 60 },
			{ shadow = false }
		)
	end
	Kit.disc(m, 0, 0.45, 0, 5, 0.1, { 255, 224, 110 }, { shadow = false })

	-- road from the plaza to the first zone
	local half = Config.RoadWidth / 2
	flat(m, -half, half, 29, zoneStart, 0.3, PATH, 'Road')
	for _, s in { -1, 1 } do
		flat(m, s * half - 0.8, s * half + 0.8, 70, zoneStart, 0.36, { 250, 238, 205 })
	end
	-- arrows pointing to the loot
	for i = 0, 2 do
		local z = 44 + i * 10
		for _, s in { -1, 1 } do
			Kit.part(
				m,
				V3.new(2, 0.1, 8),
				CF.new(s * 2.6, 0.36, z) * CF.Angles(0, -s * math.rad(48), 0),
				{ 255, 170, 60 },
				{ shadow = false }
			)
		end
	end

	-- paths from the plaza to each pad
	for i = 1, Config.Plots do
		local deg = Plaza.plotAngle(i)
		local x0, z0 = polar(deg, Config.PlazaRadius - 4)
		local x1, z1 = polar(deg, Config.PlotRadius - 8)
		local y = 0.04
		local mid = V3.new((x0 + x1) / 2, y, (z0 + z1) / 2)
		Kit.part(
			m,
			V3.new(12, 0.1, (V3.new(x1 - x0, 0, z1 - z0)).Magnitude + 6),
			CF.lookAt(mid, V3.new(x1, y, z1)),
			PATH,
			{ shadow = false }
		)
	end

	-- lamps and flower tubs between the paths
	for i = 1, Config.Plots - 1 do
		local deg = (Plaza.plotAngle(i) + Plaza.plotAngle(i + 1)) / 2
		local x, z = polar(deg, Config.PlazaRadius + 4)
		Kit.post(m, x, 0, z, 1, 9, { 70, 90, 130 })
		Kit.ball(m, x, 9.8, z, 2.6, { 255, 232, 150 }, { mat = 'Neon' })
		for _, off in { -8, 8 } do
			local fx, fz = polar(deg + off * 0.55, Config.PlazaRadius + 1.5)
			Kit.post(m, fx, 0, fz, 4, 1.4, { 186, 126, 84 })
			Kit.ball(m, fx, 1.9, fz, 3, if off > 0 then { 255, 118, 150 } else { 255, 204, 70 })
		end
		-- trees behind, in the gap between two plots
		for _, spot in { { -2, 120 }, { 1.5, 154 } } do
			local tx, tz = polar(deg + spot[1], spot[2])
			Kit.tree(m, tx, tz, rng(0.9, 1.35), { 84, 186, 78 }, nil, rng)
		end
	end

	-- grass patches
	for i = 1, 14 do
		local x, z = polar(rng(-105, 105), rng(84, 170))
		Kit.disc(
			m,
			x,
			0.02 + (i % 2) * 0.02,
			z,
			rng(4, 9),
			0.1,
			Kit.shade(GRASS, if i % 2 == 0 then 0.1 else -0.05),
			{ shadow = false }
		)
	end

	-- hedge border: an arc behind the plots, then straight to the first zone
	local px, pz = polar(-ARC, BORDER)
	local n = 12
	for i = 1, n do
		local x, z = polar(-ARC + i * ARC * 2 / n, BORDER)
		hedge(m, px, pz, x, z, rng)
		px, pz = x, z
	end
	local edge = Config.ZoneWidth / 2
	local lx, lz = polar(-ARC, BORDER)
	hedge(m, -edge, zoneStart, lx, lz, rng)
	hedge(m, px, pz, edge, zoneStart, rng)

	-- forest behind the hedge
	for i = 0, 10 do
		local x, z = polar(-105 + i * 21 + rng(-4, 4), BORDER + rng(5, 9))
		Kit.tree(m, x, z, rng(1.3, 2.1), { 66, 164, 82 }, nil, rng)
	end
	for _, s in { -1, 1 } do
		for i = 1, 3 do
			Kit.tree(
				m,
				s * (edge + 8 + i * 33) + rng(-4, 4),
				zoneStart - 8 - rng(0, 8),
				rng(1.2, 1.8),
				{ 74, 174, 80 },
				nil,
				rng
			)
		end
	end
end

return Plaza

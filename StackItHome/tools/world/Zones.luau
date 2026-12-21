--!strict
--[=[
    @class blueprint Zones
    @description: The floor of the five zones, their fences and the side islands for the landmarks.
    The floor inside the fences stays flat and free for loot; only the outer 10 studs get props.
]=]

local Kit = require('./Kit')
local Config = require('../../src/shared/Config')
local Themes = require('./Themes')

local Zones = {}

local EDGE = Config.ZoneWidth / 2
local HALF = Config.RoadWidth / 2
local LEDGE = 46 -- how far the landmark islands reach beyond the fence

-- the islands reach a little past their zone, but never over a pit
local function overhang(z: number): number
	for _, b in Config.Bridges do
		if z == b.Z0 or z == b.Z1 then
			return 0
		end
	end
	return 4
end

Zones.Edge = EDGE
Zones.Ledge = LEDGE

-- flat coloured spot, never collides
local function spot(parent: any, x: number, z: number, r: number, top: number, color: Kit.Color)
	Kit.disc(parent, x, top, z, r, 0.1, color, { shadow = false })
end

-- one island slab: the walkable top plus darker earth below
function Zones.island(
	parent: any,
	x0: number,
	x1: number,
	z0: number,
	z1: number,
	color: Kit.Color,
	earth: Kit.Color,
	name: string
)
	Kit.slab(parent, x0, x1, z0, z1, -4, 0, color, { name = name, collide = true, shadow = false })
	Kit.slab(parent, x0 + 3, x1 - 3, z0 + 0.5, z1 - 0.5, -18, -4, earth, { shadow = false })
end

function Zones.build(world: any, rng: Kit.Rng)
	local folder = Kit.model(world, 'Zones', 'Folder')
	for i, zone in Config.Zones do
		local m = Kit.model(folder, 'Zone' .. i)
		local t = Themes[i]
		local z0, z1 = zone.Z0, zone.Z1

		Kit.slab(m, -HALF, HALF, z0, z1, -4, 0, t.Road, { name = 'Road', collide = true, shadow = false })
		for _, s in { -1, 1 } do
			local a, b = s * HALF, s * EDGE
			Kit.slab(
				m,
				math.min(a, b),
				math.max(a, b),
				z0,
				z1,
				-4,
				0,
				t.Ground,
				{ name = 'Floor', collide = true, shadow = false }
			)
			-- landmark islands outside the fence
			Zones.island(
				m,
				math.min(b, b + s * LEDGE),
				math.max(b, b + s * LEDGE),
				z0 - overhang(z0),
				z1 + overhang(z1),
				t.Ledge,
				t.Earth,
				'Ledge'
			)
			-- curb along the road
			Kit.slab(m, a - 0.8, a + 0.8, z0, z1, -0.08, 0.14, t.Curb, { shadow = false })
			Kit.fence(m, s * EDGE, z0, s * EDGE, z1, t.Fence)
			Kit.wall(m, s * (EDGE + 0.4), z0, s * (EDGE + 0.4), z1, 16)
		end
		Kit.slab(m, -EDGE + 3, EDGE - 3, z0 + 0.5, z1 - 0.5, -18, -4, t.Earth, { shadow = false })

		-- road markings
		for k = 0, 6 do
			local z = z0 + 8 + k * 14
			Kit.slab(m, -0.7, 0.7, z - 2, z + 2, -0.07, 0.05, t.Mark, { shadow = false })
		end
		-- soft patches so the floor is not one flat colour
		for k = 1, 6 do
			local s = if k % 2 == 0 then 1 else -1
			local r = rng(4, 8)
			spot(
				m,
				s * rng(HALF + r + 1, EDGE - r - 1),
				z0 + (k - 0.5) / 6 * (z1 - z0 - 18) + 9,
				r,
				0.02 + (k % 4) * 0.02,
				t.Patch
			)
		end

		t.Build(m, z0, z1, rng)
	end

	-- the end of the road
	local last = Config.Zones[#Config.Zones]
	local e = Kit.model(folder:FindFirstChild('Zone' .. #Config.Zones), 'End')
	Kit.fence(e, -EDGE, last.Z1, EDGE, last.Z1, Themes[#Config.Zones].Fence)
	Kit.wall(e, -EDGE, last.Z1 + 0.5, EDGE, last.Z1 + 0.5, 16)
end

return Zones

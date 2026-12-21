--!strict
--[=[
    @class blueprint MoonBase
    @description: Zone 5: glass dome, rocket, craters, satellite dish and the Earth in the sky.
]=]

local Kit = require('./Kit')

local V3, CF = Kit.Vector3, Kit.CFrame

local HULL = { 222, 228, 240 }
local RED = { 240, 78, 82 }
local GLOW = { 96, 240, 232 }
local DARK = { 88, 82, 118 }
local ROCK = { 160, 156, 182 }

local function crater(m: any, x: number, z: number, r: number, rim: boolean)
	Kit.disc(m, x, 0.06, z, r, 0.1, { 112, 106, 138 }, { shadow = false })
	Kit.disc(m, x, 0.09, z, r * 0.65, 0.1, { 94, 88, 120 }, { shadow = false })
	if rim then
		for k = 0, 7 do
			local a = k / 8 * math.pi * 2
			Kit.ball(m, x + math.cos(a) * r, -r * 0.08, z + math.sin(a) * r, r * 0.55, ROCK)
		end
	end
end

local function rocket(m: any, x: number, z: number)
	local r = Kit.model(m, 'Rocket')
	Kit.post(r, x, 0, z, 26, 2, DARK)
	Kit.post(r, x, 2, z, 7, 5, DARK)
	Kit.post(r, x, 7, z, 14, 36, HULL, { shadow = true })
	for _, y in { 12, 38 } do
		Kit.post(r, x, y, z, 14.6, 2.4, RED)
	end
	Kit.cone(r, x, 43, z, 7, 16, 7, RED)
	Kit.post(r, x, 58, z, 0.8, 5, HULL)
	Kit.ball(r, x, 63.6, z, 2, GLOW, { mat = 'Neon' })
	for _, y in { 22, 31 } do
		local axis = CF.Angles(0, math.pi / 2, 0)
		Kit.part(r, V3.new(1, 6, 6), CF.new(x, y, z - 6.8) * axis, RED, { shape = 'Cylinder' })
		Kit.part(r, V3.new(1.4, 4.4, 4.4), CF.new(x, y, z - 6.9) * axis, GLOW, { shape = 'Cylinder', mat = 'Neon' })
	end
	for k = 0, 3 do
		local turn = CF.new(x, 0, z) * CF.Angles(0, k * math.pi / 2 + math.pi / 4, 0)
		Kit.wedge(r, V3.new(1.6, 16, 7), turn * CF.new(0, 13, -10), RED, { shadow = true })
		Kit.part(r, V3.new(1.8, 5, 3), turn * CF.new(0, 4.5, -12), DARK)
	end
end

local function dome(m: any, x: number, z: number)
	local d = Kit.model(m, 'Dome')
	Kit.post(d, x, 0, z, 38, 4, HULL)
	Kit.post(d, x, 4, z, 38.6, 1, GLOW, { mat = 'Neon' })
	Kit.ball(d, x, 4, z, 34, { 150, 214, 250 }, { mat = 'Glass', transp = 0.55, shadow = false })
	-- a little garden inside
	Kit.post(d, x, 4, z, 30, 1, { 92, 190, 100 })
	for _, p in { { -6, 4 }, { 5, -5 }, { 4, 7 } } do
		Kit.post(d, x + p[1], 5, z + p[2], 1.2, 4, { 140, 100, 76 })
		Kit.ball(d, x + p[1], 11, z + p[2], 6, { 110, 214, 110 })
	end
	Kit.post(d, x, 20.5, z, 1, 6, HULL)
	Kit.ball(d, x, 27, z, 2.4, RED, { mat = 'Neon' })
end

local function dish(m: any, x: number, z: number)
	Kit.post(m, x, 0, z, 2.4, 14, DARK)
	local c = CF.lookAt(V3.new(x, 17, z), V3.new(x * 0.3, 42, z - 40)) * CF.Angles(0, math.pi / 2, 0)
	Kit.part(m, V3.new(1.6, 16, 16), c, HULL, { shape = 'Cylinder', shadow = true })
	Kit.part(m, V3.new(1.8, 11, 11), c * CF.new(0.3, 0, 0), ROCK, { shape = 'Cylinder' })
	Kit.part(m, V3.new(8, 0.6, 0.6), c * CF.new(4, 0, 0), DARK)
	Kit.part(m, V3.new(1.8, 1.8, 1.8), c * CF.new(8, 0, 0), RED, { shape = 'Ball', mat = 'Neon' })
end

-- the Earth, far behind the end of the road
local function earth(m: any, x: number, y: number, z: number, d: number)
	local e = Kit.model(m, 'Earth')
	Kit.ball(e, x, y, z, d, { 62, 140, 236 }, { shadow = false })
	local r = d / 2
	for _, p in
		{
			{ -0.4, 0.35, 0.5 },
			{ -0.15, 0.1, 0.42 },
			{ 0.42, -0.2, 0.55 },
			{ 0.3, -0.5, 0.3 },
			{ 0.35, 0.55, 0.3 },
			{ -0.6, -0.3, 0.3 },
		}
	do
		local dir = V3.new(p[1], p[2], -math.sqrt(math.max(0, 1 - p[1] * p[1] - p[2] * p[2])))
		local pd = d * p[3]
		local pos = V3.new(x, y, z) + dir * (r - pd / 2 + 1.2)
		Kit.ball(e, pos.X, pos.Y, pos.Z, pd, { 108, 204, 92 }, { shadow = false })
	end
end

-- a saucer hovering over the end of the road
local function ufo(m: any, x: number, y: number, z: number)
	local u = Kit.model(m, 'Ufo')
	Kit.post(u, x, y, z, 24, 2.4, HULL, { shadow = true })
	Kit.post(u, x, y - 1.6, z, 14, 1.6, DARK)
	Kit.ball(u, x, y + 2.4, z, 12, { 130, 240, 150 }, { mat = 'Glass', transp = 0.3 })
	for k = 0, 5 do
		local a = k / 6 * math.pi * 2
		Kit.ball(u, x + math.cos(a) * 11, y + 1.2, z + math.sin(a) * 11, 2.4, { 255, 226, 90 }, { mat = 'Neon' })
	end
	Kit.post(u, x, 0.5, z, 9, y - 2, GLOW, { transp = 0.8, shadow = false })
end

-- upright crystals with a cut tip
local function glowRock(m: any, x: number, z: number, h: number, color: Kit.Color)
	for _, p in { { 0, 0, 1, 0.06 }, { 1.7, 0.6, 0.6, -0.22 } } do
		local height = h * p[3]
		local w = h * 0.26 * (0.6 + p[3] * 0.4)
		local cf = CF.new(x + p[1], height / 2 - 0.3, z + p[2]) * CF.Angles(0, 0.6, p[4])
		Kit.part(m, V3.new(w, height, w), cf, color, { mat = 'Neon' })
		Kit.part(
			m,
			V3.new(w * 0.7, w * 0.7, w * 0.7),
			cf * CF.new(0, height / 2, 0) * CF.Angles(math.pi / 4, 0, math.pi / 4),
			Kit.shade(color, 0.35),
			{ mat = 'Neon' }
		)
	end
end

return function(m: any, z0: number, z1: number, rng: Kit.Rng)
	ufo(m, 0, 24, z1 + 24)
	glowRock(m, -54, z0 + 26, 8, { 196, 120, 255 })
	glowRock(m, 54, z0 + 48, 7, { 96, 240, 232 })
	glowRock(m, -54, z0 + 76, 6, { 96, 240, 232 })
	glowRock(m, 54, z0 + 10, 6, { 196, 120, 255 })
	rocket(m, 80, z0 + 52)
	dome(m, -82, z0 + 40)
	dish(m, -76, z1 - 14)
	earth(m, -60, 120, z1 + 150, 80)
	for _, p in { { -28, 16, 8 }, { 36, 30, 9 }, { -40, 46, 7 }, { 30, 72, 7 }, { -30, 84, 10 } } do
		crater(m, p[1], z0 + p[2], p[3], false)
	end
	for _, p in { { 94, 14, 9 }, { -90, 74, 8 }, { 76, 88, 7 } } do
		crater(m, p[1], z0 + p[2], p[3], true)
	end
	for _, p in { { -54, 12 }, { 54, 28 }, { -55, 58 }, { 55, 66 }, { -54, 92 }, { 54, 90 }, { 68, 24 }, { -70, 8 } } do
		local d = rng(3, 6)
		Kit.ball(m, p[1], d * 0.25, z0 + p[2], d, ROCK)
		Kit.ball(m, p[1] + 2.4, d * 0.15, z0 + p[2] + 1.6, d * 0.55, Kit.shade(ROCK, -0.12))
	end
	-- light posts
	for k = 0, 3 do
		for _, s in { -1, 1 } do
			local z = z0 + 14 + k * 24
			Kit.post(m, s * 58, 0, z, 0.9, 8, HULL)
			Kit.ball(m, s * 58, 8.8, z, 2.2, GLOW, { mat = 'Neon' })
		end
	end
	-- stars all around
	for k = 1, 14 do
		local s = if k % 2 == 0 then 1 else -1
		Kit.ball(
			m,
			s * rng(70, 190),
			rng(30, 130),
			rng(z0, z1 + 120),
			rng(0.8, 2),
			{ 255, 240, 160 },
			{ mat = 'Neon', shadow = false }
		)
	end
end

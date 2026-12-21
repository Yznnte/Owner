--!strict
--[=[
    @class blueprint ToyTown
    @description: Zone 2: giant building blocks, a toy castle, stacking rings and balls.
]=]

local Kit = require('./Kit')

local V3, CF = Kit.Vector3, Kit.CFrame

local RED = { 240, 80, 76 }
local BLUE = { 62, 120, 232 }
local YELLOW = { 255, 204, 54 }
local GREEN = { 80, 200, 104 }
local PURPLE = { 164, 104, 232 }
local CREAM = { 250, 240, 214 }

-- letter block: coloured cube with cream faces and a simple shape on each
local function block(m: any, x: number, y: number, z: number, s: number, color: Kit.Color, yaw: number)
	local base = CF.new(x, y + s / 2, z) * CF.Angles(0, yaw, 0)
	Kit.part(m, V3.new(s, s, s), base, color, { shadow = true })
	-- the front and the side that looks at the road
	for _, face in { 0, if x > 0 then math.pi / 2 else -math.pi / 2 } do
		local f = base * CF.Angles(0, face, 0)
		Kit.part(m, V3.new(s * 0.74, s * 0.74, 0.3), f * CF.new(0, 0, -s / 2 - 0.05), CREAM)
		-- a big letter A
		local h = s * 0.5
		for _, side in { -1, 1 } do
			Kit.part(
				m,
				V3.new(s * 0.11, h, 0.3),
				f * CF.new(side * s * 0.11, 0, -s / 2 - 0.22) * CF.Angles(0, 0, side * math.rad(20)),
				color
			)
		end
		Kit.part(m, V3.new(s * 0.24, s * 0.09, 0.3), f * CF.new(0, -s * 0.06, -s / 2 - 0.24), color)
	end
end

local function tower(m: any, x: number, z: number, h: number, roof: Kit.Color)
	Kit.post(m, x, 0, z, 10, h, CREAM)
	Kit.post(m, x, h, z, 12, 2, roof)
	Kit.cone(m, x, h + 2, z, 6, 11, 4, roof)
	Kit.box(m, x, h - 5, z - 4.9, 2.2, 3.6, 0.6, BLUE)
	Kit.post(m, x, h + 13, z, 0.5, 4, CREAM)
	Kit.box(m, x + 2, h + 16, z, 3.6, 2, 0.3, YELLOW)
end

local function castle(m: any, x: number, z: number)
	local c = Kit.model(m, 'Castle')
	for _, dx in { -13, 13 } do
		tower(c, x + dx, z - 11, 22, RED)
		tower(c, x + dx, z + 11, 22, BLUE)
	end
	Kit.box(c, x, 8, z - 11, 18, 16, 4, { 244, 226, 190 })
	Kit.box(c, x, 8, z + 11, 18, 16, 4, { 244, 226, 190 })
	Kit.box(c, x - 13, 8, z, 4, 16, 16, { 244, 226, 190 })
	Kit.box(c, x + 13, 8, z, 4, 16, 16, { 244, 226, 190 })
	for k = -2, 2 do
		Kit.box(c, x + k * 3.8, 17.2, z - 11, 2.2, 2.4, 4.2, CREAM)
		Kit.box(c, x + 13, 17.2, z + k * 3.5, 4.2, 2.4, 2, CREAM)
	end
	Kit.box(c, x, 4.5, z - 13.2, 8, 9, 0.6, { 150, 96, 66 })
	Kit.post(c, x, 0, z, 9, 30, CREAM)
	Kit.cone(c, x, 30, z, 7, 14, 6, PURPLE)
end

-- the classic stacking toy
local function rings(m: any, x: number, z: number)
	local colors = { RED, { 255, 140, 50 }, YELLOW, GREEN, BLUE, PURPLE }
	Kit.post(m, x, 0, z, 17, 1.5, CREAM)
	for i, color in colors do
		local d = 16 - i * 1.7
		Kit.post(m, x, 1.5 + (i - 1) * 4, z, d, 3.4, color, { shadow = true })
	end
	Kit.ball(m, x, 28, z, 6, RED, { shadow = true })
end

local function toyBall(m: any, x: number, z: number, d: number, a: Kit.Color, b: Kit.Color)
	Kit.ball(m, x, d / 2, z, d, a, { shadow = d > 4 })
	Kit.part(
		m,
		V3.new(d * 0.22, d * 1.01, d * 1.01),
		CF.new(x, d / 2, z) * CF.Angles(0, 0.5, 0),
		b,
		{ shape = 'Cylinder' }
	)
end

return function(m: any, z0: number, z1: number, rng: Kit.Rng)
	-- giant block tower on the right, seen from far
	block(m, 80, 0, z0 + 40, 17, RED, 0.15)
	block(m, 80, 17, z0 + 40, 14, BLUE, -0.25)
	block(m, 80.5, 31, z0 + 40, 11, GREEN, 0.3)
	block(m, 80, 42, z0 + 40, 8, YELLOW, -0.1)
	block(m, 94, 0, z0 + 62, 13, PURPLE, -0.4)
	block(m, 74, 0, z0 + 68, 9, YELLOW, 0.5)
	castle(m, -82, z0 + 58)
	rings(m, -74, z0 + 18)
	rings(m, 76, z1 - 10)
	toyBall(m, 96, z0 + 18, 14, RED, CREAM)
	toyBall(m, -96, z1 - 8, 12, GREEN, YELLOW)
	-- puzzle tiles on the floor
	local colors = { { 120, 196, 250 }, { 100, 178, 246 } }
	for k = 0, 9 do
		for _, s in { -1, 1 } do
			Kit.box(
				m,
				s * (27 + (k % 2) * 22),
				-0.01,
				z0 + 5 + k * 10,
				10,
				0.1,
				10,
				colors[k % 2 + 1],
				{ shadow = false }
			)
		end
	end
	for _, p in { { -54, 10 }, { 54, 26 }, { -54, 56 }, { 54, 86 } } do
		block(m, p[1], 0, z0 + p[2], 5, if p[2] % 4 == 2 then RED else YELLOW, rng(-0.6, 0.6))
	end
	block(m, 54.5, 5, z0 + 26, 3.6, GREEN, 0.4)
	toyBall(m, 54, z0 + 56, 5, BLUE, YELLOW)
	toyBall(m, -54, z0 + 76, 4, RED, CREAM)
	toyBall(m, -53, z0 + 32, 3, YELLOW, PURPLE)
end

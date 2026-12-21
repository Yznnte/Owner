--!strict
--[=[
    @class blueprint CandyLand
    @description: Zone 3: giant lollipops, a birthday cake, candy canes, gumdrops and donuts.
]=]

local Kit = require('./Kit')

local V3, CF = Kit.Vector3, Kit.CFrame

local WHITE = { 248, 242, 236 }
local RED = { 236, 62, 92 }
local PINK = { 255, 120, 184 }
local MINT = { 108, 224, 184 }
local LEMON = { 255, 214, 66 }
local GRAPE = { 172, 108, 232 }
local CHOC = { 128, 76, 52 }

local function lollipop(m: any, x: number, z: number, h: number, d: number, color: Kit.Color)
	Kit.post(m, x, 0, z, d * 0.11, h, WHITE, { shadow = true })
	local y = h + d * 0.4
	local axis = CF.Angles(0, math.pi / 2, 0) -- disc faces down the road
	local rings = { color, WHITE, color, WHITE }
	for i, c in rings do
		local r = d * (1 - (i - 1) * 0.24)
		local thick = d * 0.18 + i * 0.3
		Kit.part(m, V3.new(thick, r, r), CF.new(x, y, z) * axis, c, { shape = 'Cylinder', shadow = i == 1 })
	end
end

local function cane(m: any, x: number, z: number, h: number, dir: number)
	local n = math.floor(h / 3)
	for i = 0, n - 1 do
		Kit.post(m, x, i * 3, z, 3, 3, if i % 2 == 0 then RED else WHITE)
	end
	local top = n * 3
	for k = 1, 4 do
		local a = k / 4 * math.pi
		local px = x + dir * (1 - math.cos(a)) * 4
		local py = top + math.sin(a) * 4
		Kit.ball(m, px, py, z, 3.4, if k % 2 == 0 then RED else WHITE)
	end
	Kit.post(m, x + dir * 8, top - 3, z, 3, 3, RED)
end

local function cake(m: any, x: number, z: number)
	local c = Kit.model(m, 'Cake')
	local tiers = { { 32, 10, PINK }, { 24, 9, WHITE }, { 16, 8, MINT } }
	local y = 0
	for _, t in tiers do
		local d, h, color = t[1] :: number, t[2] :: number, t[3] :: Kit.Color
		Kit.post(c, x, y, z, d, h, color, { shadow = true })
		Kit.post(c, x, y + h, z, d + 1.4, 1.4, CHOC)
		for k = 0, 5 do
			local a = k / 6 * math.pi * 2
			Kit.ball(c, x + math.cos(a) * d / 2, y + h - 0.4, z + math.sin(a) * d / 2, 2.6, CHOC)
		end
		y += h + 1.4
		for k = 0, 3 do
			local a = k / 4 * math.pi * 2 + y
			Kit.ball(c, x + math.cos(a) * (d / 2 - 2.6), y + 1, z + math.sin(a) * (d / 2 - 2.6), 2.4, RED)
		end
	end
	Kit.post(c, x, y, z, 2, 8, LEMON)
	Kit.ball(c, x, y + 9.6, z, 3, { 255, 140, 40 }, { mat = 'Neon' })
end

local function gumdrop(m: any, x: number, z: number, d: number, color: Kit.Color)
	Kit.ball(m, x, d * 0.12, z, d, color, { shadow = d > 6 })
end

local function donut(m: any, x: number, y: number, z: number, r: number, icing: Kit.Color)
	for k = 0, 6 do
		local a = k / 7 * math.pi * 2
		local px, py = x + math.cos(a) * r, y + math.sin(a) * r
		Kit.ball(m, px, py, z, r * 1, { 222, 158, 88 })
		Kit.ball(m, px, py, z - r * 0.12, r * 0.9, icing)
	end
end

return function(m: any, z0: number, z1: number, rng: Kit.Rng)
	cake(m, -84, z0 + 52)
	lollipop(m, 74, z0 + 22, 24, 20, PINK)
	lollipop(m, 92, z0 + 52, 36, 26, GRAPE)
	lollipop(m, 72, z0 + 80, 18, 16, MINT)
	lollipop(m, -70, z0 + 16, 16, 13, LEMON)
	lollipop(m, -96, z1 - 12, 28, 18, RED)
	cane(m, -66, z1 - 14, 21, 1)
	cane(m, 66, z0 + 2, 18, -1)
	cane(m, 68, z1 - 4, 24, -1)
	donut(m, 86, 10, z1 - 16, 8, PINK)
	for _, p in { { -68, 34, 9 }, { -100, 24, 12 }, { 66, 40, 7 }, { 100, 80, 14 }, { -68, 82, 8 }, { 68, 62, 6 } } do
		local colors = { MINT, LEMON, GRAPE, RED }
		gumdrop(m, p[1], z0 + p[2], p[3], colors[(p[2] % #colors) + 1])
	end
	local colors = { MINT, LEMON, GRAPE, RED, PINK }
	for k = 1, 10 do
		local s = if k % 2 == 0 then 1 else -1
		gumdrop(m, s * rng(51, 56), z0 + k * 9, rng(2.4, 4.4), colors[k % #colors + 1])
	end
	lollipop(m, -55, z0 + 30, 7, 5.5, PINK)
	lollipop(m, 55, z0 + 72, 8, 6, MINT)
	-- sprinkles on the floor
	for k = 1, 14 do
		local s = if k % 2 == 0 then 1 else -1
		Kit.part(
			m,
			V3.new(0.6, 0.12, 2.4),
			CF.new(s * rng(20, 56), 0.02, rng(z0 + 3, z1 - 3)) * CF.Angles(0, rng(0, 3.14), 0),
			colors[k % #colors + 1],
			{ shadow = false }
		)
	end
end

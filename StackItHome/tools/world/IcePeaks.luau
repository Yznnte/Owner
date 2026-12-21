--!strict
--[=[
    @class blueprint IcePeaks
    @description: Zone 4: snowy mountains, icebergs, an igloo, frosted pines and a snowman.
]=]

local Kit = require('./Kit')

local V3, CF = Kit.Vector3, Kit.CFrame

local SNOW = { 236, 246, 253 }
local ICE = { 140, 208, 244 }
local DEEP = { 92, 164, 222 }
local PINE = { 46, 136, 126 }

-- four wedge ridges make a pointed peak, the snow cap is the same shape on top
local function peak(m: any, x: number, z: number, w: number, h: number, color: Kit.Color, yaw: number)
	Kit.roof(m, x, 0, z, w * 0.62, h, w, color, yaw, { shadow = true })
	Kit.roof(m, x, 0, z, w * 0.62, h * 0.86, w * 0.96, Kit.shade(color, -0.1), yaw + math.pi / 2, { shadow = true })
	Kit.roof(m, x, h * 0.62, z, w * 0.64, h * 0.385, w * 0.385, SNOW, yaw)
end

local function crystal(m: any, x: number, z: number, h: number, lean: number)
	local cf = CF.new(x, h * 0.4, z) * CF.Angles(lean, lean * 2.3, -lean)
	Kit.part(m, V3.new(h * 0.26, h, h * 0.26), cf, ICE, { mat = 'Glass', transp = 0.15, shadow = false })
	Kit.part(
		m,
		V3.new(h * 0.18, h * 0.18, h * 0.18),
		cf * CF.new(0, h / 2, 0) * CF.Angles(math.pi / 4, 0, math.pi / 4),
		SNOW
	)
end

local function pine(m: any, x: number, z: number, s: number)
	Kit.post(m, x, 0, z, 1.6 * s, 3 * s, { 140, 100, 76 })
	for i = 0, 2 do
		local d = (9 - i * 2.4) * s
		Kit.post(m, x, (2.4 + i * 3) * s, z, d, 2.4 * s, PINE, { shadow = i == 0 })
		Kit.post(m, x, (4.8 + i * 3) * s, z, d * 0.72, 0.7 * s, SNOW)
	end
	Kit.ball(m, x, 12.4 * s, z, 1.8 * s, SNOW)
end

local function igloo(m: any, x: number, z: number)
	local g = Kit.model(m, 'Igloo')
	Kit.ball(g, x, 0, z, 26, SNOW, { shadow = true })
	for _, y in { 4, 8 } do
		Kit.post(g, x, y, z, 2 * math.sqrt(13 * 13 - y * y) + 0.4, 0.35, ICE)
	end
	-- entrance towards the road
	Kit.part(g, V3.new(8, 9, 9), CF.new(x - 13, 0, z), SNOW, { shape = 'Cylinder' })
	Kit.part(g, V3.new(0.5, 6, 6), CF.new(x - 17.1, 0, z), { 58, 84, 130 }, { shape = 'Cylinder' })
end

local function snowman(m: any, x: number, z: number, s: number)
	Kit.ball(m, x, 2.4 * s, z, 5.4 * s, SNOW, { shadow = true })
	Kit.ball(m, x, 6 * s, z, 3.8 * s, SNOW)
	Kit.ball(m, x, 8.8 * s, z, 2.8 * s, SNOW)
	Kit.part(m, V3.new(0.5 * s, 0.5 * s, 1.8 * s), CF.new(x, 8.8 * s, z - 1.9 * s), { 255, 140, 40 })
	for _, dx in { -0.5, 0.5 } do
		Kit.ball(m, x + dx * s, 9.4 * s, z - 1.25 * s, 0.45 * s, { 40, 44, 60 })
	end
	Kit.post(m, x, 9.9 * s, z, 2.8 * s, 0.4 * s, { 230, 70, 80 })
	Kit.post(m, x, 10.3 * s, z, 1.9 * s, 1.8 * s, { 230, 70, 80 })
	Kit.post(m, x, 7.2 * s, z, 3 * s, 0.7 * s, { 230, 70, 80 })
end

return function(m: any, z0: number, z1: number, rng: Kit.Rng)
	peak(m, -92, z0 + 62, 38, 58, DEEP, 0.3)
	peak(m, -74, z0 + 32, 24, 34, ICE, -0.2)
	peak(m, -88, z1 - 6, 24, 40, ICE, 0.6)
	peak(m, 94, z0 + 36, 34, 50, DEEP, -0.4)
	peak(m, 80, z0 + 14, 20, 28, ICE, 0.2)
	peak(m, 96, z1 - 8, 26, 36, ICE, 0)
	igloo(m, 80, z0 + 68)
	snowman(m, -68, z0 + 12, 1.3)
	snowman(m, -55, z0 + 70, 0.55)
	for _, p in { { -66, 58 }, { -68, 82 }, { 68, 44 }, { 66, 90 }, { 100, 86 }, { -100, 20 } } do
		pine(m, p[1], z0 + p[2], rng(1.2, 1.7))
	end
	for _, p in { { -54, 14 }, { 54, 22 }, { -55, 46 }, { 55, 54 }, { -54, 90 }, { 54, 86 } } do
		crystal(m, p[1], z0 + p[2], rng(6, 9), rng(-0.18, 0.18))
		crystal(m, p[1] + 2, z0 + p[2] + 3, rng(3, 5), rng(-0.35, 0.35))
	end
	for k = 1, 8 do
		local s = if k % 2 == 0 then 1 else -1
		Kit.ball(m, s * rng(54, 59), 0.1, z0 + k * 11, rng(3, 6), SNOW)
	end
end

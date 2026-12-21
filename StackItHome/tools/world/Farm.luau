--!strict
--[=[
    @class blueprint Farm
    @description: Zone 1: red barn with silo, a big windmill, pumpkin field, hay.
]=]

local Kit = require('./Kit')

local V3, CF = Kit.Vector3, Kit.CFrame

local RED = { 224, 70, 56 }
local TRIM = { 250, 240, 220 }
local ROOF = { 116, 70, 60 }
local HAY = { 244, 200, 70 }
local LEAF = { 76, 180, 70 }

local function barn(m: any, x: number, z: number)
	local b = Kit.model(m, 'Barn')
	-- front faces -X (towards the road on the +X side) and the gable looks down the road
	Kit.box(b, x, 8, z, 24, 16, 26, RED)
	Kit.roof(b, x, 16, z, 28.4, 9, 27, ROOF, math.pi / 2)
	Kit.box(b, x, 19.5, z - 14.25, 5, 4, 0.3, TRIM)
	Kit.box(b, x, 25.4, z, 2.4, 1.2, 28.6, TRIM)
	-- door and windows on the two visible faces
	Kit.box(b, x, 5.5, z - 13.1, 11, 11, 0.4, TRIM)
	Kit.box(b, x, 5.2, z - 13.3, 9.4, 10, 0.4, { 160, 48, 40 })
	for _, a in { -1, 1 } do
		Kit.part(b, V3.new(0.9, 13.4, 0.3), CF.new(x, 5.2, z - 13.55) * CF.Angles(0, 0, a * math.rad(43)), TRIM)
	end
	Kit.box(b, x, 13.5, z - 13.2, 6, 4, 0.4, TRIM)
	Kit.box(b, x - 12.1, 5, z, 0.4, 10, 9, TRIM)
	Kit.box(b, x - 12.3, 4.6, z, 0.4, 9.2, 7.6, { 160, 48, 40 })
	for _, dz in { -8, 8 } do
		Kit.box(b, x - 12.2, 10, z + dz, 0.4, 4.6, 4.6, TRIM)
		Kit.box(b, x - 12.4, 10, z + dz, 0.3, 3.4, 3.4, { 112, 188, 232 })
	end
	-- silo
	Kit.post(b, x + 2, 0, z + 23, 13, 26, { 196, 208, 220 })
	for _, y in { 6, 13, 20 } do
		Kit.post(b, x + 2, y, z + 23, 13.6, 1, RED)
	end
	Kit.ball(b, x + 2, 26, z + 23, 13, RED, { shadow = true })
end

local function windmill(m: any, x: number, z: number)
	local w = Kit.model(m, 'Windmill')
	for i = 0, 4 do
		local d = 18 - i * 2
		Kit.post(w, x, i * 7, z, d, 7, if i % 2 == 0 then TRIM else { 238, 222, 190 })
	end
	Kit.cone(w, x, 35, z, 7.6, 10, 5, RED)
	Kit.box(w, x, 4, z - 9, 5, 8, 0.6, ROOF)
	-- the wheel faces the players coming up the road
	local hub = V3.new(x - 2, 34, z - 9)
	Kit.rod(w, V3.new(x - 2, 34, z - 4), hub - V3.new(0, 0, 1), 2.4, ROOF)
	for i = 0, 3 do
		local arm = CF.new(hub) * CF.Angles(0, 0, math.rad(20 + i * 90))
		Kit.spin(Kit.part(w, V3.new(0.9, 22, 0.6), arm * CF.new(0, 11, -0.6), ROOF), hub, 0.6)
		Kit.spin(Kit.part(w, V3.new(5.4, 16, 0.3), arm * CF.new(2.8, 12.5, -0.5), TRIM), hub, 0.6)
		for k = 0, 2 do
			Kit.spin(Kit.part(w, V3.new(5.4, 0.5, 0.4), arm * CF.new(2.8, 7 + k * 5.5, -0.6), RED), hub, 0.6)
		end
	end
	Kit.ball(w, hub.X, hub.Y, hub.Z - 1.2, 3.4, RED)
end

local function hay(m: any, x: number, z: number, yaw: number)
	local base = CF.new(x, 2, z) * CF.Angles(0, yaw, 0)
	Kit.part(m, V3.new(6, 4, 4), base, HAY, { collide = true, shadow = true })
	for _, dx in { -1.6, 1.6 } do
		Kit.part(m, V3.new(0.5, 4.1, 4.1), base * CF.new(dx, 0, 0), { 204, 124, 60 })
	end
end

local function pumpkin(m: any, x: number, z: number, d: number)
	Kit.ball(m, x, d * 0.42, z, d, { 252, 138, 36 }, { shadow = false })
	Kit.post(m, x, d * 0.8, z, d * 0.18, d * 0.34, LEAF)
end

return function(m: any, z0: number, z1: number, rng: Kit.Rng)
	barn(m, 84, z0 + 46)
	windmill(m, -80, z0 + 58)
	-- fields on the left and right islands
	for k = 0, 3 do
		local x = -66 - k * 8
		Kit.box(m, x, 0.15, z0 + 22, 3, 0.3, 36, { 156, 106, 70 })
		for j = 0, 2 do
			pumpkin(m, x, z0 + 10 + j * 12 + (k % 2) * 3, rng(2.2, 3.2))
		end
	end
	for k = 0, 3 do
		local x = 70 + k * 8
		Kit.box(m, x, 0.15, z1 - 14, 4, 0.3, 26, { 156, 106, 70 })
		Kit.box(m, x, 2, z1 - 14, 2.4, 3.6, 24, HAY)
	end
	for _, p in { { -90, 92 }, { -68, 82 }, { 100, 16 }, { 70, 12 }, { -98, 20 }, { 98, 70 } } do
		Kit.tree(m, p[1], z0 + p[2], rng(1.5, 2.1), LEAF, nil, rng)
	end
	-- along the edges, inside the fence
	hay(m, -54, z0 + 16, 0.2)
	hay(m, -55, z0 + 22, 1.5)
	hay(m, 55, z0 + 82, -0.3)
	hay(m, -55, z0 + 88, 0.1)
	for _, p in { { -55, 40 }, { -51, 43 }, { 55, 24 }, { 54, 64 } } do
		pumpkin(m, p[1], z0 + p[2], rng(2.4, 3.6))
	end
	for k = 1, 6 do
		local s = if k % 2 == 0 then 1 else -1
		local x, z = s * rng(50, 57), z0 + k * 14
		Kit.post(m, x, 0, z, 0.3, 1.2, LEAF)
		Kit.ball(
			m,
			x,
			1.5,
			z,
			1.4,
			if k % 3 == 0 then { 255, 110, 130 } elseif k % 3 == 1 then { 255, 226, 80 } else { 250, 248, 240 }
		)
	end
end

--!strict
--[=[
    @class blueprint Hazards
    @description: What the bumps and winds look like. Each model holds a part 'Area' that covers
    exactly the Config box, so picture and logic cannot drift apart.
]=]

local Kit = require('./Kit')
local Config = require('../../src/shared/Config')

local V3, CF = Kit.Vector3, Kit.CFrame

local Hazards = {}

local function onBridge(z: number): Config.Bridge?
	for _, b in Config.Bridges do
		if z >= b.Z0 and z <= b.Z1 then
			return b
		end
	end
	return nil
end

local function bump(m: any, h: Config.Hazard)
	local cx, cz = (h.X0 + h.X1) / 2, (h.Z0 + h.Z1) / 2
	local w, d = h.X1 - h.X0, h.Z1 - h.Z0
	local n = math.max(3, math.floor(w / 4.8))
	for k = 0, n - 1 do
		Kit.part(
			m,
			V3.new(w / n, d, d),
			CF.new(h.X0 + (k + 0.5) * w / n, -d * 0.18, cz),
			if k % 2 == 0 then { 255, 204, 40 } else { 56, 56, 78 },
			{ shape = 'Cylinder', shadow = false }
		)
	end
	for _, s in { -1, 1 } do
		Kit.ball(m, cx + s * w / 2, 0.3, cz, d * 1.2, { 240, 80, 76 })
	end
end

local function fan(m: any, x: number, y: number, z: number, dir: number)
	Kit.post(m, x, y - 14, z, 1.6, 14, { 92, 100, 132 })
	local head = CF.new(x, y + 2, z)
	Kit.part(
		m,
		V3.new(2, 10, 10),
		head * CF.new(-dir * 0.4, 0, 0),
		{ 60, 140, 224 },
		{ shape = 'Cylinder', shadow = true }
	)
	Kit.part(m, V3.new(0.4, 8.6, 8.6), head * CF.new(dir * 0.75, 0, 0), { 214, 236, 250 }, { shape = 'Cylinder' })
	for k = 0, 2 do
		local b = head * CF.new(dir * 1.1, 0, 0) * CF.Angles(k * math.pi * 2 / 3, 0, 0)
		local blade = Kit.part(m, V3.new(0.3, 3.8, 1.8), b * CF.new(0, 2, 0), { 255, 130, 60 })
		Kit.spin(blade, b.Position, 9 * dir)
	end
	Kit.part(m, V3.new(1, 2.2, 2.2), head * CF.new(dir * 1.3, 0, 0), { 250, 244, 232 }, { shape = 'Ball' })
end

local function wind(m: any, h: Config.Hazard)
	local cz = (h.Z0 + h.Z1) / 2
	local w, d = h.X1 - h.X0, h.Z1 - h.Z0
	local dir = if h.Push > 0 then 1 else -1
	-- arrows on the floor show where the wind pushes
	local n = math.floor(w / 8)
	for k = 0, n - 1 do
		local x = (h.X0 + h.X1) / 2 + (k - (n - 1) / 2) * 7.4
		for _, s in { -1, 1 } do
			Kit.part(
				m,
				V3.new(1.2, 0.1, 5),
				CF.new(x, 0.08, cz + s * 1.75) * CF.Angles(0, dir * s * math.rad(45), 0),
				{ 66, 150, 232 },
				{ shadow = false }
			)
		end
	end
	-- the fan stands upwind, beside the deck or the road
	local bridge = onBridge(cz)
	local reach = if bridge then bridge.Width / 2 + 8 else w / 2 + 7
	fan(m, -dir * reach, if bridge then 2 else 6, cz, dir)
	for k = 1, 3 do
		local x = -dir * reach + dir * (4 + (k * 37 % 19))
		local z = h.Z0 + d * ((k * 0.31) % 1)
		Kit.part(
			m,
			V3.new(5, 0.18, 0.18),
			CF.new(x, 2.4 + (k % 3) * 2.2, z),
			{ 244, 250, 255 },
			{ transp = 0.35, shadow = false }
		)
	end
end

function Hazards.build(folder: any)
	for i, h in Config.Hazards do
		local m = Kit.model(folder, h.Kind .. i)
		m:SetAttribute('Kind', h.Kind)
		m:SetAttribute('Index', i)
		local tint = if h.Kind == 'Wind' then { 160, 214, 255 } else { 255, 214, 90 }
		Kit.box(m, (h.X0 + h.X1) / 2, 0.02, (h.Z0 + h.Z1) / 2, h.X1 - h.X0, 0.08, h.Z1 - h.Z0, tint, {
			name = 'Area',
			transp = if h.Kind == 'Wind' then 0.45 else 0.6,
			shadow = false,
		})
		if h.Kind == 'Wind' then
			wind(m, h)
		else
			bump(m, h)
		end
	end
end

return Hazards

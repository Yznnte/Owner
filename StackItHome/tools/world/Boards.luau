--!strict
--[=[
    @class blueprint Boards
    @description: The two notice boards at the road entrance and the welcome arch of the first zone.
]=]

local Kit = require('./Kit')
local Config = require('../../src/shared/Config')

local V3, CF = Kit.Vector3, Kit.CFrame

local Boards = {}

local function board(folder: any, name: string, x: number, z: number, color: Kit.Color, text: string)
	-- turned towards the middle of the plaza
	local base = CF.lookAt(V3.new(x, 0, z), V3.new(0, 0, 0))
	for _, s in { -1, 1 } do
		Kit.part(folder, V3.new(1.6, 8, 1.6), base * CF.new(s * 8, 4, 0.8), { 150, 100, 70 }, { collide = true })
	end
	Kit.part(folder, V3.new(22, 14, 1.2), base * CF.new(0, 12.5, 0.8), color, { collide = true, shadow = true })
	local p = Kit.part(folder, V3.new(20, 12, 0.4), base * CF.new(0, 12.5, 0), { 46, 52, 86 }, { name = name })
	Kit.gui(p, text, { 255, 240, 170 })
	Kit.roof(
		folder,
		(base * CF.new(0, 0, 0.6)).X,
		19.5,
		(base * CF.new(0, 0, 0.6)).Z,
		24,
		3,
		5,
		Kit.shade(color, -0.2),
		math.atan2(x, z)
	)
end

function Boards.build(world: any)
	local folder = Kit.model(world, 'Boards', 'Folder')
	local x = Config.RoadWidth / 2 + 19
	board(folder, 'Top', x, Config.SafeZ - 8, { 255, 184, 50 }, 'Tallest towers')
	board(folder, 'Wanted', -x, Config.SafeZ - 8, { 236, 84, 90 }, 'Wanted')

	local zone = Config.Zones[1]
	local m = Kit.model(world.Zones.Zone1, 'Arch')
	local half = Config.RoadWidth / 2 + 3
	for _, s in { -1, 1 } do
		Kit.box(m, s * half, 15, zone.Z0 + 1, 3.4, 30, 3.4, { 190, 126, 78 }, { shadow = true })
		Kit.ball(m, s * half, 31.4, zone.Z0 + 1, 5, { 252, 138, 36 }, { shadow = true })
	end
	Kit.box(m, 0, 27, zone.Z0 + 1, half * 2, 6.4, 1.6, { 214, 70, 56 }, { shadow = true })
	local sign = Kit.box(m, 0, 27, zone.Z0, half * 2 - 8, 5, 0.5, { 250, 240, 214 }, { name = 'ArchSign' })
	Kit.gui(sign, zone.Name, { 214, 70, 56 })
	-- bunting
	local flags = { { 255, 204, 54 }, { 74, 150, 236 }, { 246, 118, 176 }, { 80, 200, 104 } }
	for k = -4, 4 do
		Kit.wedge(
			m,
			V3.new(0.3, 2.6, 2.2),
			CF.new(k * 4, 22.6, zone.Z0 + 1) * CF.Angles(math.pi, math.pi / 2, 0),
			flags[k % 4 + 1]
		)
	end
end

return Boards

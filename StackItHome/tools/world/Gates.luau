--!strict
--[=[
    @class blueprint Gates
    @description: The arch with the locked door and the price board in front of each connector.
    Side barriers make sure nobody walks around a closed door.
]=]

local Kit = require('./Kit')
local Themes = require('./Themes')
local Config = require('../../src/shared/Config')

local V3, CF = Kit.Vector3, Kit.CFrame

local Gates = {}

local EDGE = Config.ZoneWidth / 2

local function money(n: number): string
	if n >= 1000000 then
		return (n / 1000000) .. 'M'
	elseif n >= 1000 then
		return (n / 1000) .. 'K'
	end
	return tostring(n)
end

local function barrier(m: any, x0: number, x1: number, z: number, color: Kit.Color)
	Kit.fence(m, x0, z, x1, z, color)
	Kit.wall(m, x0, z, x1, z, 16)
end

function Gates.build(folder: any, i: number, bridge: Config.Bridge?)
	local m = Kit.model(folder, 'Gate' .. i)
	local zone = Config.Zones[i]
	local theme = Themes[i]
	local z = Config.Zones[i - 1].Z1
	local open = if bridge then bridge.Width else Config.RoadWidth
	local half = open / 2
	local color = theme.Gate

	for _, s in { -1, 1 } do
		barrier(m, s * half, s * EDGE, z, theme.Fence)
		if bridge then
			-- the far side of the pit needs the same fence
			barrier(m, s * half, s * EDGE, bridge.Z1, theme.Fence)
		end
		-- pillars are always as far apart as the road, so every arch looks big
		local x = s * (Config.RoadWidth / 2 + 3)
		local pz = z - 2.4
		Kit.box(m, x, 1.5, pz, 7, 3, 4.6, { 250, 240, 220 }, { shadow = true })
		Kit.box(m, x, 13, pz, 4.6, 20, 3.4, color, { shadow = true })
		Kit.box(m, x, 24, pz, 6, 2, 4.6, { 250, 240, 220 })
		Kit.ball(m, x, 28, pz, 6.4, color, { shadow = true })
	end

	local top = z - 2.4
	Kit.box(m, 0, 22, top, Config.RoadWidth + 2, 9.6, 2.4, color, { shadow = true })
	local board = Kit.box(m, 0, 22, top - 1.4, Config.RoadWidth - 4, 8, 0.6, { 46, 52, 86 }, { name = 'Board' })
	Kit.gui(board, zone.Name .. '\n🔒 $' .. money(zone.Cost), { 255, 236, 130 })
	for k = -2, 2 do
		Kit.ball(m, k * 7, 27.2, top, 1.3, if k % 2 == 0 then { 255, 226, 100 } else { 250, 246, 236 })
	end

	local door = Kit.box(m, 0, 8.6, z, open + 1, 17.2, 0.8, color, {
		name = 'Door',
		collide = true,
		query = false,
		transp = 0.7,
		shadow = false,
	})
	m.PrimaryPart = door
end

return Gates

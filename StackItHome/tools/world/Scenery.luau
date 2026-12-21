--!strict
--[=[
    @class blueprint Scenery
    @description: Clouds and the sea far below, so the world floats instead of ending in nothing.
]=]

local Kit = require('./Kit')
local Config = require('../../src/shared/Config')

local Scenery = {}

function Scenery.build(world: any, rng: Kit.Rng)
	local m = Kit.model(world, 'Scenery', 'Folder')
	local endZ = Config.Zones[#Config.Zones].Z1
	-- sea in tiles, a part cannot be longer than 2048
	for _, x in { -512, 512 } do
		for _, z in { -250, 650 } do
			Kit.box(m, x, -42, z, 1024, 2, 900, { 92, 182, 240 }, { name = 'Sea', shadow = false })
		end
	end
	for k = 0, 9 do
		local s = if k % 2 == 0 then 1 else -1
		Kit.cloud(m, s * rng(135, 250), rng(34, 95), -120 + k * (endZ + 180) / 9, rng(14, 26), rng)
	end
	for k = -1, 0 do
		Kit.cloud(m, k * 90 + 45 + rng(-20, 20), rng(45, 80), -250 - rng(0, 40), rng(18, 28), rng)
	end
end

return Scenery

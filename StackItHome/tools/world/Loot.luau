--!strict
--[=[
    @class blueprint Loot
    @description: The server drops no loot where a ray from above hits something higher than 0.6.
    A ray only sees parts with CanQuery, so every prop standing in a loot area gets it.
]=]

local Config = require('../../src/shared/Config')

local Loot = {}

local HIGH = 0.6
local REACH = 5 -- props higher up than this are arches and signs; loot lies under them

local function inArea(x: number, z: number, rx: number, rz: number): boolean
	local dx, dz = math.max(math.abs(x) - rx, 0), math.max(math.abs(z) - rz, 0)
	if math.sqrt(dx * dx + dz * dz) <= Config.PlazaLoot.Radius then
		return true
	end
	if math.abs(x) - rx > Config.LootX then
		return false
	end
	for _, zone in Config.Zones do
		if z + rz >= zone.Z0 + 5 and z - rz <= zone.Z1 - 5 then
			return true
		end
	end
	return false
end

function Loot.keepClear(world: any)
	for _, p in world:GetDescendants() do
		if p:IsA('BasePart') and p.Transparency < 1 and not p.CanQuery then
			-- half extents of the turned box along the world axes
			local r, s = p.CFrame, p.Size / 2
			local x, y, z, a, b, c, d, e, f, g, h, i = r:GetComponents()
			local rx = math.abs(a) * s.X + math.abs(b) * s.Y + math.abs(c) * s.Z
			local ry = math.abs(d) * s.X + math.abs(e) * s.Y + math.abs(f) * s.Z
			local rz = math.abs(g) * s.X + math.abs(h) * s.Y + math.abs(i) * s.Z
			if y + ry > HIGH and y - ry < REACH and inArea(x, z, rx, rz) then
				p.CanQuery = true
			end
		end
	end
end

return Loot

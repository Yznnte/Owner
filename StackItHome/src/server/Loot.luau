--!strict
--[=[
    @class blueprint Loot
    @description: Everything that lies around. The server only keeps numbers (position, item, variant);
    the clients draw it. Changes are collected and sent ten times per second.
]=]

local ReplicatedStorage = game:GetService('ReplicatedStorage')

local Shared = ReplicatedStorage.Stack
local Config = require(Shared.Config)
local Economy = require(Shared.Economy)
local Session = require(script.Parent.Session)

export type Drop = {
	Id: number, K: string, V: string, X: number, Z: number, Zone: number, -- zone the item belongs to (its value)
	Home: number?, -- zone that respawns it; nil = spilled or storm loot
	Owner: number?, OwnerUntil: number, Dies: number?,
}

local Loot = {
	All = {} :: { [number]: Drop },
	Count = 0,
}

local rng = Random.new()
local nextId = 0
local adds: { any } = {}
local removes: { any } = {}
local respawn: { { At: number, Zone: number } } = {}

-- a coarse grid, so that a pick-up only looks at the loot around the player
local CELL = 16
local grid: { [number]: { [number]: Drop } } = {}
local function cellOf(x: number, z: number): number
	return math.floor(x / CELL) * 1000 + math.floor(z / CELL)
end

local function wire(d: Drop, from: Vector3?): { [string]: any }
	local w: { [string]: any } = { I = d.Id, K = d.K, V = d.V, X = d.X, Y = 0, Z = d.Z }
	if from then
		w.FX, w.FY, w.FZ = from.X, from.Y, from.Z
	end
	if d.Owner and d.OwnerUntil > os.clock() then
		w.O = d.Owner
	end
	return w
end

function Loot.add(
	key: string, variant: string, x: number, z: number, from: Vector3?, home: number?, owner: number?, life: number?
): Drop
	nextId += 1
	local d: Drop = {
		Id = nextId, K = key, V = variant, X = x, Z = z, Zone = (Economy.parse(key)), Home = home,
		Owner = owner, OwnerUntil = os.clock() + Config.Spill.OwnerTime, Dies = if life then os.clock() + life else nil,
	}
	Loot.All[d.Id] = d
	Loot.Count += 1
	local c = cellOf(x, z)
	local cell = grid[c]
	if not cell then
		cell = {}
		grid[c] = cell
	end
	cell[d.Id] = d
	table.insert(adds, wire(d, from))
	return d
end

function Loot.remove(d: Drop, takenBy: number?)
	if not Loot.All[d.Id] then
		return
	end
	Loot.All[d.Id] = nil
	Loot.Count -= 1
	local c = cellOf(d.X, d.Z)
	local cell = grid[c]
	if cell then
		cell[d.Id] = nil
		if not next(cell) then
			grid[c] = nil
		end
	end
	table.insert(removes, { I = d.Id, U = takenBy })
	if d.Home then
		table.insert(respawn, { At = os.clock() + Config.RespawnTime, Zone = d.Home })
	end
end

--[=[ @private method spot: a free place on the floor (not inside a tree or a rock); zone 0 = the plaza ]=]
local function spot(zone: number): (number, number)
	local z = Config.Zones[math.max(zone, 1)]
	local x, at = 0, (z.Z0 + z.Z1) / 2
	for _ = 1, 12 do
		if zone == 0 then
			local a, r = rng:NextNumber(0, 2 * math.pi), math.sqrt(rng:NextNumber(0.1, 1)) * Config.PlazaLoot.Radius
			x, at = math.cos(a) * r, math.sin(a) * r
		else
			x = rng:NextNumber(-Config.LootX, Config.LootX)
			at = rng:NextNumber(z.Z0 + 5, z.Z1 - 5)
		end
		local hit = workspace:Raycast(Vector3.new(x, 60, at), Vector3.new(0, -70, 0))
		if not hit or hit.Position.Y < 0.6 then
			break
		end
	end
	return x, at
end

function Loot.spawn(zone: number, luck: number, storm: boolean)
	local x, z = spot(zone)
	local slot, variant = Economy.roll(rng:NextNumber(), rng:NextNumber(), luck)
	local key = Economy.key(math.max(zone, 1), slot)
	if storm then
		Loot.add(key, variant, x, z, Vector3.new(x, rng:NextNumber(70, 130), z), nil, nil, Config.Storm.Length)
	else
		Loot.add(key, variant, x, z, nil, zone)
	end
end

--[=[
    @private method allowed
    @description: loot that lies in a locked zone stays there; treasure a friend dropped or a storm brought may
    come from one zone further. Spilled loot never overloads: the magnet would pull a fallen tower straight back
    up and it would fall again.
]=]
local function allowed(d: Drop, zone: number, userId: number, full: boolean, now: number): boolean
	if d.Home then
		return d.Zone <= zone
	end
	if d.Owner and (full or (d.Owner ~= userId and now < d.OwnerUntil)) then
		return false
	end
	return d.Zone <= zone + 1
end

--[=[ @public method nearest: the closest item inside `radius` this player may take; `full` = the tower is at its safe limit ]=]
function Loot.nearest(x: number, z: number, radius: number, zone: number, userId: number, full: boolean): Drop?
	local best: Drop?, bestD = nil, radius * radius
	local now = os.clock()
	for cx = math.floor((x - radius) / CELL), math.floor((x + radius) / CELL) do
		for cz = math.floor((z - radius) / CELL), math.floor((z + radius) / CELL) do
			local cell = grid[cx * 1000 + cz]
			if cell then
				for _, d in cell do
					local dist = (d.X - x) ^ 2 + (d.Z - z) ^ 2
					if dist < bestD and allowed(d, zone, userId, full, now) then
						best, bestD = d, dist
					end
				end
			end
		end
	end
	return best
end

--[=[ @public method spill: a tower falls; the items roll out in the direction of the fall ]=]
function Loot.spill(entries: { Economy.Entry }, at: Vector3, dirX: number, dirZ: number, owner: number)
	local n = math.min(#entries, Config.Spill.Max)
	for i = 1, n do
		local e = entries[#entries - n + i]
		local h = i / math.max(n, 6) -- the higher it was, the farther it rolls
		local far = 3 + h * Config.Spill.Radius * 1.4
		local side = rng:NextNumber(-1, 1) * (3 + h * 6)
		local x = at.X + dirX * far - dirZ * side
		local z = at.Z + dirZ * far + dirX * side
		x = math.clamp(x, -Config.ZoneWidth / 2 + 3, Config.ZoneWidth / 2 - 3)
		for _, b in Config.Bridges do -- nothing may roll into a pit where nobody can get it
			if z > b.Z0 and z < b.Z1 then
				x = math.clamp(x, -b.Width / 2 + 1, b.Width / 2 - 1)
			end
		end
		Loot.add(e.K, e.V, x, z, at + Vector3.new(0, 4 + i * 1.6, 0), nil, owner, Config.Spill.Life)
	end
end

--[=[ @public method snapshot: everything, for a client that just joined ]=]
function Loot.snapshot(): { any }
	local list = {}
	for _, d in Loot.All do
		table.insert(list, wire(d, nil))
	end
	return list
end

function Loot.start()
	for zone, def in Config.Zones do
		for _ = 1, def.Spawn do
			Loot.spawn(zone, 1, false)
		end
	end
	for _ = 1, Config.PlazaLoot.Count do
		Loot.spawn(0, 1, false)
	end
	table.clear(adds) -- nobody is here yet; players get the snapshot
end

--[=[ @public method step: respawns, throws old loot away, sends the changes (10 times per second) ]=]
function Loot.step(luck: number)
	local now = os.clock()
	for i = #respawn, 1, -1 do
		local r = respawn[i]
		if now >= r.At then
			respawn[i] = respawn[#respawn]
			respawn[#respawn] = nil
			Loot.spawn(r.Zone, luck, false)
		end
	end
	for _, d in Loot.All do
		if d.Dies and now >= d.Dies then
			Loot.remove(d)
		end
	end
	if #adds > 0 or #removes > 0 then
		local a, r = adds, removes
		adds, removes = {}, {}
		Session.sendAll('Loot', a, r)
	end
end

return Loot

--!nocheck
-- lune run tests/world.luau : checks the StackWorld contract of SPEC.md
local roblox = require('@lune/roblox')
local process = require('@lune/process')
local Config = require('../src/shared/Config')
local Items = require('../src/shared/Items')
local build = require('../tools/world/build')

local V3 = roblox.Vector3
local world = build()
local failures, checks = 0, 0

local function check(ok, message)
	checks += 1
	if not ok then
		failures += 1
		print('FAIL ' .. message)
	end
end

local function child(parent, name)
	local c = parent and parent:FindFirstChild(name)
	check(c ~= nil, `missing {name} in {parent and parent.Name}`)
	return c
end

local parts = {}
for _, p in world:GetDescendants() do
	if p:IsA('BasePart') then
		table.insert(parts, p)
	end
end

local function corners(p)
	local half = p.Size / 2
	local out = {}
	for _, x in { -1, 1 } do
		for _, y in { -1, 1 } do
			for _, z in { -1, 1 } do
				table.insert(out, p.CFrame * V3.new(x * half.X, y * half.Y, z * half.Z))
			end
		end
	end
	return out
end

local function aabb(p)
	local lo, hi = V3.new(1e9, 1e9, 1e9), V3.new(-1e9, -1e9, -1e9)
	for _, c in corners(p) do
		lo = V3.new(math.min(lo.X, c.X), math.min(lo.Y, c.Y), math.min(lo.Z, c.Z))
		hi = V3.new(math.max(hi.X, c.X), math.max(hi.Y, c.Y), math.max(hi.Z, c.Z))
	end
	return lo, hi
end

-- reading Instance properties is slow in Lune, so they are read once
local boxes = {}
for _, p in parts do
	local lo, hi = aabb(p)
	table.insert(boxes, {
		part = p,
		lo = lo,
		hi = hi,
		cf = p.CFrame,
		sx = p.Size.X / 2,
		sz = p.Size.Z / 2,
		block = p.ClassName == 'Part' and p.Shape == roblox.Enum.PartType.Block,
		name = p.Name,
		collide = p.CanCollide,
		query = p.CanQuery,
		clear = p.Transparency >= 1,
	})
end

-- is (x, z) inside the footprint of an upright part
local function covers(b, x, z)
	if x < b.lo.X - 1e-3 or x > b.hi.X + 1e-3 or z < b.lo.Z - 1e-3 or z > b.hi.Z + 1e-3 then
		return false
	end
	if b.block then
		local l = b.cf:PointToObjectSpace(V3.new(x, b.cf.Position.Y, z))
		return math.abs(l.X) <= b.sx + 1e-3 and math.abs(l.Z) <= b.sz + 1e-3
	end
	return true
end

-- TOP LEVEL ---------------------------------------------------------------------------------------
check(world.Name == 'StackWorld' and world.ClassName == 'Folder', 'StackWorld folder')
local plots = child(world, 'Plots')
local zones = child(world, 'Zones')
local gates = child(world, 'Gates')
local hazards = child(world, 'Hazards')
local boards = child(world, 'Boards')
check(#parts < 2500, `part count {#parts}`)
for _, p in parts do
	check(p.Anchored, `not anchored: {p:GetFullName()}`)
end
for _, name in { 'Top', 'Wanted' } do
	local b = child(boards, name)
	check(b and b:IsA('BasePart') and b:FindFirstChild('Gui') and b.Gui:FindFirstChild('Label'), `board {name} gui`)
end

-- PLOTS -------------------------------------------------------------------------------------------
check(#Items.Order == 40, '40 items')
local footprints = {}
for i = 1, Config.Plots do
	local plot = child(plots, 'Plot' .. i)
	check(plot.ClassName == 'Model' and plot:GetAttribute('Index') == i, `plot {i} model and Index`)
	local pad, stand = child(plot, 'Pad'), child(plot, 'Stand')
	local sign, spawn = child(plot, 'Sign'), child(plot, 'Spawn')
	check(stand.ClassName == 'Folder', 'Stand is a folder')
	check(sign.Gui.Label.ClassName == 'TextLabel', 'sign label')
	check(spawn.Transparency == 1 and not spawn.CanCollide, 'spawn invisible')
	check(math.abs(math.min(pad.Size.Y, pad.Size.Z) - 18) < 1e-3, 'pad radius 9')
	check(
		math.abs(V3.new(pad.CFrame.Position.X, 0, pad.CFrame.Position.Z).Magnitude - Config.PlotRadius) < 0.01,
		'pad distance'
	)
	local toCentre = V3.new(-pad.CFrame.Position.X, 0, -pad.CFrame.Position.Z).Unit
	check(spawn.CFrame.LookVector:Dot(toCentre) > 0.999, `plot {i} faces the plaza`)

	local shelves = {}
	for _, key in Items.Order do
		local s = plot:FindFirstChild('Shelf_' .. key)
		check(s ~= nil, `plot {i} shelf {key}`)
		if s then
			check(
				s.Anchored and not s.CanCollide and s.Transparency == 1 and math.abs(s.Size.X - 0.2) < 1e-3,
				'shelf part'
			)
			check(s.CFrame.LookVector:Dot(toCentre) > 0.999, 'shelf faces the plaza')
			table.insert(shelves, s)
		end
	end
	check(#shelves == 40, `plot {i} has {#shelves} shelves`)
	-- room for a 4.4 wide exhibit, and higher rows are behind lower ones
	for a = 1, #shelves do
		for b = a + 1, #shelves do
			check((shelves[a].CFrame.Position - shelves[b].CFrame.Position).Magnitude >= 4.4, 'shelves too close')
		end
	end
	local trim = 0
	for _, p in plot:GetDescendants() do
		if p:GetAttribute('Trim') then
			trim += 1
		end
	end
	check(trim > 0, 'trim parts')

	-- footprint in plot space: enough to compare two plots as rectangles
	local frame = spawn.CFrame
	local minx, maxx, minz, maxz = 1e9, -1e9, 1e9, -1e9
	for _, p in plot:GetDescendants() do
		if p:IsA('BasePart') then
			for _, c in corners(p) do
				local l = frame:PointToObjectSpace(c)
				minx, maxx = math.min(minx, l.X), math.max(maxx, l.X)
				minz, maxz = math.min(minz, l.Z), math.max(maxz, l.Z)
			end
		end
	end
	local quad = {}
	for _, c in { { minx, minz }, { maxx, minz }, { maxx, maxz }, { minx, maxz } } do
		table.insert(quad, frame * V3.new(c[1], 0, c[2]))
	end
	footprints[i] = quad
end

-- separating axis test on two convex quads in the ground plane
local function overlap(a, b)
	for _, quad in { a, b } do
		for i = 1, 4 do
			local e = quad[i % 4 + 1] - quad[i]
			local axis = V3.new(-e.Z, 0, e.X)
			local amin, amax, bmin, bmax = 1e9, -1e9, 1e9, -1e9
			for _, p in a do
				amin, amax = math.min(amin, p:Dot(axis)), math.max(amax, p:Dot(axis))
			end
			for _, p in b do
				bmin, bmax = math.min(bmin, p:Dot(axis)), math.max(bmax, p:Dot(axis))
			end
			if amax <= bmin or bmax <= amin then
				return false
			end
		end
	end
	return true
end
local half = Config.RoadWidth / 2
local last = Config.Zones[#Config.Zones].Z1
local road = { V3.new(-half, 0, 29), V3.new(half, 0, 29), V3.new(half, 0, last), V3.new(-half, 0, last) }
for i = 1, Config.Plots do
	check(not overlap(footprints[i], road), `plot {i} on the road`)
	for j = i + 1, Config.Plots do
		check(not overlap(footprints[i], footprints[j]), `plots {i} and {j} overlap`)
	end
end

-- GROUND ------------------------------------------------------------------------------------------
local solid = {}
for _, b in boxes do
	local n = b.name
	if b.collide and n ~= 'Wall' and n ~= 'Door' then
		table.insert(solid, b)
	end
end

local function groundAt(x, z)
	for _, b in solid do
		if math.abs(b.hi.Y) < 1e-4 and covers(b, x, z) then
			return true
		end
	end
	return false
end

local function bumpAbove(x, z)
	for _, b in solid do
		if b.hi.Y > 0.01 and b.lo.Y < 5 and covers(b, x, z) then
			return b.part
		end
	end
	return nil
end

local function flatGround(x, z, where)
	check(groundAt(x, z), `no ground at {where} ({x}, {z})`)
end

-- the road, from the plaza to the end, is solid at y = 0 and nothing stands on it
for z = 0, last - 1, 2 do
	for _, x in { -half + 0.5, -6, 0, 6, half - 0.5 } do
		local bridge
		for _, br in Config.Bridges do
			if z > br.Z0 and z < br.Z1 then
				bridge = br
			end
		end
		if not bridge or math.abs(x) < bridge.Width / 2 then
			flatGround(x, z, 'road')
			local p = bumpAbove(x, z)
			check(not p, `something on the road at ({x}, {z}): {p and p:GetFullName()}`)
		end
	end
end
-- the whole playable area has no holes except the pits
local edge = Config.ZoneWidth / 2
for z = Config.Zones[1].Z0, last, 4 do
	local pit
	for _, br in Config.Bridges do
		if z > br.Z0 and z < br.Z1 then
			pit = br
		end
	end
	for x = -edge, edge, 4 do
		if not pit or math.abs(x) <= pit.Width / 2 then
			flatGround(x, z, 'zone')
		else
			check(not groundAt(x, z), `pit is filled at ({x}, {z}) `)
		end
	end
end
for x = -172, 172, 6 do
	for z = -172, Config.Zones[1].Z0, 6 do
		if x * x + z * z < 172 * 172 and (z < 56 or math.abs(x) < 60) then
			flatGround(x, z, 'hub')
		end
	end
end
for _, br in Config.Bridges do
	for _, b in solid do
		if b.hi.Y > Config.PitY and b.hi.Y < -0.5 and b.lo.Z < br.Z1 - 2 and b.hi.Z > br.Z0 + 2 then
			check(b.name ~= 'PitFloor' and b.name ~= 'River', 'pit floor above PitY')
		end
	end
end

-- at least 75 % of every zone floor is free for loot
for i, zone in Config.Zones do
	local model = child(zones, 'Zone' .. i)
	check(model.ClassName == 'Model', 'zone model')
	local total, busy = 0, 0
	for x = -edge + 1, edge - 1, 2 do
		for z = zone.Z0 + 1, zone.Z1 - 1, 2 do
			total += 1
			for _, b in boxes do
				if b.hi.Y > 0.6 and b.lo.Y < 6 and not b.clear and covers(b, x, z) then
					busy += 1
					break
				end
			end
		end
	end
	print(`zone {i} floor free: {math.floor(100 - busy / total * 100)} %`)
	check(busy / total <= 0.25, `zone {i} too crowded`)
end

-- invisible walls along the sides and the far end
local function walled(x, z)
	for _, b in boxes do
		if b.collide and (b.name == 'Wall' or b.name == 'Door') and b.hi.Y >= 12 and covers(b, x, z) then
			return true
		end
	end
	return false
end
for z = Config.Zones[1].Z0 + 1, last, 3 do
	local inPit = false
	for _, br in Config.Bridges do
		inPit = inPit or (z > br.Z0 and z < br.Z1)
	end
	if not inPit then
		check(walled(-edge - 0.4, z) and walled(edge + 0.4, z), `side wall missing at z {z}`)
	end
end
for x = -edge, edge, 2 do
	check(walled(x, last + 0.5), `end wall missing at x {x}`)
end

-- GATES -------------------------------------------------------------------------------------------
for i = 2, #Config.Zones do
	local gate = child(gates, 'Gate' .. i)
	local door, board = child(gate, 'Door'), child(gate, 'Board')
	local z = Config.Zones[i - 1].Z1
	check(math.abs(door.CFrame.Position.Z - z) < 1e-3, `gate {i} at z {z}`)
	check(door.CanCollide and door.Transparency > 0 and door.Transparency < 1, `gate {i} door`)
	check(board.Gui.Label.ClassName == 'TextLabel', `gate {i} label`)
	for x = -edge, edge, 1 do
		check(walled(x, z), `gate {i} can be walked around at x {x}`)
	end
end

-- HAZARDS -----------------------------------------------------------------------------------------
for i, h in Config.Hazards do
	local m = child(hazards, h.Kind .. i)
	local area = child(m, 'Area')
	local lo, hi = aabb(area)
	check(
		math.abs(lo.X - h.X0) < 0.01
			and math.abs(hi.X - h.X1) < 0.01
			and math.abs(lo.Z - h.Z0) < 0.01
			and math.abs(hi.Z - h.Z1) < 0.01,
		`hazard {i} not at its Config box`
	)
	check(#m:GetChildren() > 1, `hazard {i} has a picture`)
	for _, p in m:GetDescendants() do
		check(not (p:IsA('BasePart') and p.CanCollide), `hazard {i} collides`)
	end
end
for i, br in Config.Bridges do
	local deck = child(child(hazards, 'Bridge' .. i), 'Deck')
	local lo, hi = aabb(deck)
	check(deck.CanCollide and math.abs(hi.Y) < 1e-4, 'deck top at 0')
	check(
		math.abs(hi.X - lo.X - br.Width) < 0.01 and math.abs(lo.Z - br.Z0) < 0.01 and math.abs(hi.Z - br.Z1) < 0.01,
		`bridge {i} size`
	)
	check(child(hazards, 'Pit' .. i) ~= nil, 'pit')
end

-- LOOT SPOTS: the server's ray must see every prop that loot could end up inside
local function lootArea(x, z)
	if math.sqrt(x * x + z * z) <= Config.PlazaLoot.Radius then
		return true
	end
	for _, zone in Config.Zones do
		if math.abs(x) <= Config.LootX and z >= zone.Z0 + 5 and z <= zone.Z1 - 5 then
			return true
		end
	end
	return false
end
for _, b in boxes do
	if not b.clear and not b.query and b.hi.Y > 0.6 and b.lo.Y < 5 then
		local mx, mz = (b.lo.X + b.hi.X) / 2, (b.lo.Z + b.hi.Z) / 2
		check(not lootArea(mx, mz), `loot can lie inside {b.part:GetFullName()}`)
	end
end
-- and the ground itself must not stop loot from spawning
local function free(x, z)
	for _, b in boxes do
		if b.query and b.hi.Y > 0.6 and b.lo.Y < 60 and covers(b, x, z) then
			return false
		end
	end
	return true
end
local open, total = 0, 0
for x = -60, 60, 4 do
	for z = -60, 60, 4 do
		if x * x + z * z <= Config.PlazaLoot.Radius ^ 2 then
			total += 1
			open += if free(x, z) then 1 else 0
		end
	end
end
check(open / total > 0.95, `plaza loot spots free: {open}/{total}`)

-- MOVING PARTS ------------------------------------------------------------------------------------
local spinners = 0
for _, p in parts do
	if p:GetAttribute('Spin') then
		spinners += 1
		local hub = p.CFrame * p.PivotOffset
		check((hub.Position - p.CFrame.Position).Magnitude < 20, 'spin pivot')
	end
end
check(spinners > 0, 'fans spin')
check(world:FindFirstChild('River', true) ~= nil, 'River part')

-- same map every run, and it can be saved
local function fingerprint(w)
	local out = {}
	for _, p in w:GetDescendants() do
		if p:IsA('BasePart') then
			table.insert(out, `{p.Name}|{p.CFrame}|{p.Size}|{p.Color}`)
		end
	end
	return table.concat(out, '\n')
end
check(fingerprint(world) == fingerprint(build()), 'not deterministic')
check(#roblox.serializeModel({ world }) > 1000, 'serialises')

print(`parts: {#parts}, checks: {checks}, failures: {failures}`)
process.exit(if failures == 0 then 0 else 1)

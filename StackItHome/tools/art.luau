--!nocheck
-- Scenes for icon and thumbnails out of the real models: lune run tools/art.luau <out folder>
local fs = require('@lune/fs')
local process = require('@lune/process')
local roblox = require('@lune/roblox')
local CFrame, Vector3, Color3 = roblox.CFrame, roblox.Vector3, roblox.Color3
local serde = require('@lune/serde')
local Items = require('../src/shared/Items')
local out = process.args[1]

local function parts(list, cf, size, color, shape, mat, transp)
	table.insert(list, {
		shape = shape or 'Block', size = { size[1], size[2], size[3] }, cf = { cf:GetComponents() }, color = color,
		mat = mat or 'SmoothPlastic', transp = transp or 0,
	})
end

local GOLD = { 255, 200, 40 }
local function item(list, key, cf, gold)
	for _, d in Items.List[key].Parts do
		local r = d.Rot or { 0, 0, 0 }
		local rot = CFrame.Angles(0, math.rad(r[2]), 0) * CFrame.Angles(math.rad(r[1]), 0, 0) * CFrame.Angles(0, 0, math.rad(r[3]))
		parts(list, cf * CFrame.new(d.Pos[1], d.Pos[2], d.Pos[3]) * rot, d.Size, if gold and d.Tint then GOLD else d.Color, d.Shape, if gold and d.Tint then 'Foil' else d.Material)
	end
end

local SKIN = { 255, 205, 130 }
-- a blocky player seen from the front (looks along -Z), arms up, eyes wide open
local function dummy(list, cf, shirt, pants, scared, sitting)
	parts(list, cf * CFrame.new(0, 3, 0), { 2, 2, 1 }, shirt)
	for _, x in { -0.5, 0.5 } do
		if sitting then
			parts(list, cf * CFrame.new(x, 2.3, -1), { 0.98, 0.98, 2 }, pants)
		else
			parts(list, cf * CFrame.new(x, 1, 0) * CFrame.Angles(math.rad(x * 50), 0, 0), { 0.98, 2, 0.98 }, pants)
		end
		local arm = cf * CFrame.new(x * 3, 3.7, 0) * CFrame.Angles(0, 0, math.rad(x * -50)) * CFrame.new(0, 0.7, 0)
		parts(list, arm, { 0.96, 2, 0.96 }, SKIN)
	end
	local head = cf * CFrame.new(0, 4.65, 0)
	parts(list, head * CFrame.Angles(0, 0, math.pi / 2), { 1.3, 1.5, 1.5 }, SKIN, 'Cylinder')
	for _, x in { -0.3, 0.3 } do
		parts(list, head * CFrame.new(x, 0.17, -0.62), { 0.44, 0.44, 0.44 }, { 255, 255, 255 }, 'Ball')
		parts(list, head * CFrame.new(x * 0.92, 0.17, -0.83), { 0.2, 0.2, 0.2 }, { 20, 20, 30 }, 'Ball')
	end
	parts(list, head * CFrame.new(0, -0.32, -0.7) * CFrame.Angles(0, math.pi / 2, 0), { 0.12, if scared then 0.42 else 0.2, if scared then 0.42 else 0.2 }, { 90, 20, 30 }, 'Cylinder')
end

local function tower(list, base, keys, bend, yaw)
	local at, h, total = base, 0, 0
	for _, k in keys do total += Items.List[k[1] or k].Height end
	for i, k in keys do
		local key, gold = k, false
		if type(k) == 'table' then key, gold = k[1], true end
		local a = bend * (0.25 + 0.75 * h / total) + math.sin(i * 1.7) * 0.05
		local tilt = CFrame.Angles(0, 0, a)
		item(list, key, CFrame.new(at) * tilt * CFrame.Angles(0, yaw + math.sin(i * 2.4) * 0.35, 0), gold)
		at += (tilt * CFrame.new(0, Items.List[key].Height, 0)).Position
		h += Items.List[key].Height
	end
	return CFrame.new(at) * CFrame.Angles(0, 0, bend)
end

local function save(name, list)
	fs.writeFile(out .. '/' .. name .. '.json', serde.encode('json', list))
end

local world = {}
for _, p in require('./world/build')():GetDescendants() do
	if p:IsA('BasePart') and p.Transparency < 1 then
		local shape = if p:IsA('WedgePart') then 'Wedge' elseif p.ClassName == 'Part' then string.match(tostring(p.Shape), '(%w+)$') else 'Block'
		parts(world, p.CFrame, { p.Size.X, p.Size.Y, p.Size.Z }, { p.Color.R * 255, p.Color.G * 255, p.Color.B * 255 }, shape, string.match(tostring(p.Material), '(%w+)$'), p.Transparency)
	end
end

-- ICON: one player, one ridiculous tower
local icon = {}
parts(icon, CFrame.new(0, -0.5, 0), { 400, 1, 400 }, { 122, 214, 92 })
dummy(icon, CFrame.new(0, 0, 0), { 40, 130, 255 }, { 40, 50, 110 }, true)
tower(icon, Vector3.new(0, 5.35, 0), { '1_7', '2_3', '1_4', { '5_5' }, '1_5', '4_2' }, -0.62, 0)
save('icon', icon)

-- THUMBNAIL 1: three towers race home, a friend sits on top
local function keysOf(seed, n)
	local list = {}
	for i = 1, n do
		seed = (seed * 16807) % 2147483647
		list[i] = Items.Order[seed % 40 + 1]
	end
	return list
end
local one = table.clone(world)
dummy(one, CFrame.new(-1, 0, 96) , { 240, 70, 70 }, { 40, 50, 110 }, true)
local top = tower(one, Vector3.new(-1, 5.35, 96), keysOf(11, 9), 0.3, 0)
dummy(one, top * CFrame.new(0, -1.3, 0), { 255, 190, 40 }, { 60, 90, 200 }, true, true)
dummy(one, CFrame.new(17, 0, 106), { 60, 200, 110 }, { 80, 50, 40 }, false)
tower(one, Vector3.new(17, 5.35, 106), keysOf(77, 11), -0.16, 0)
dummy(one, CFrame.new(-19, 0, 110), { 170, 90, 250 }, { 40, 40, 60 }, false)
tower(one, Vector3.new(-19, 5.35, 110), keysOf(5, 7), 0.1, 0)
save('thumb1', one)

-- THUMBNAIL 2: timber!
local two = table.clone(world)
dummy(two, CFrame.new(-9, 0, 92), { 40, 130, 255 }, { 40, 50, 110 }, true)
local s = 41
for i = 1, 22 do
	s = (s * 48271) % 2147483647
	local a, b, c = (s % 997) / 997, (s % 991) / 991, (s % 983) / 983
	local x = -8 + i * 1.35
	item(two, Items.Order[s % 40 + 1], CFrame.new(x, math.max(0.8, 13 - (x + 8) * 0.28 + math.sin(i) * 4), 92 + b * 8) * CFrame.Angles(a * 2 - 1, b * 6, c * 2 - 1), i % 9 == 0)
end
dummy(two, CFrame.new(20, 10.5, 93) * CFrame.Angles(0.5, 0.3, -0.9), { 255, 190, 40 }, { 60, 90, 200 }, true)
save('thumb2', two)

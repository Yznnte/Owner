--!strict
-- run from the project folder: lune run tests/items.luau
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local roblox = require("@lune/roblox") :: any
local Config = require("../src/shared/Config")
local Items = require("../src/shared/Items")

local failures: { string } = {}
local function check(ok: boolean, message: string)
	if not ok then
		table.insert(failures, message)
	end
end

-- world bounds of one PartDef (balls and cylinders are round, so tighter than their box)
local function bounds(def: any): (any, any)
	local rot = def.Rot or { 0, 0, 0 }
	local cf = roblox.CFrame.fromEulerAnglesYXZ(math.rad(rot[1]), math.rad(rot[2]), math.rad(rot[3]))
	local sx, sy, sz = def.Size[1] / 2, def.Size[2] / 2, def.Size[3] / 2
	local axes = { cf.RightVector, cf.UpVector, cf.LookVector }
	local ext = {}
	for i, name in { "X", "Y", "Z" } do
		local a, b, c = (axes[1] :: any)[name], (axes[2] :: any)[name], (axes[3] :: any)[name]
		if def.Shape == "Ball" then
			ext[i] = math.min(sx, sy, sz)
		elseif def.Shape == "Cylinder" then
			ext[i] = math.abs(a) * sx + math.sqrt(b * b + c * c) * math.min(sy, sz)
		else
			ext[i] = math.abs(a) * sx + math.abs(b) * sy + math.abs(c) * sz
		end
	end
	local p = def.Pos
	return { p[1] - ext[1], p[2] - ext[2], p[3] - ext[3] }, { p[1] + ext[1], p[2] + ext[2], p[3] + ext[3] }
end

check(#Items.Order == 40, "Order needs 40 keys, has " .. #Items.Order)
local count = 0
for _ in Items.List do
	count += 1
end
check(count == 40, "List needs 40 items, has " .. count)

for index, key in Items.Order do
	local item = Items.List[key]
	if not item then
		check(false, key .. ": missing in List")
		continue
	end
	local legendary = item.Slot == #Config.Slots
	check(item.Key == key, key .. ": wrong Key")
	check(item.Zone == (index - 1) // 8 + 1 and item.Slot == (index - 1) % 8 + 1, key .. ": wrong zone or slot")
	local _, spaces = string.gsub(item.Name, " ", "")
	check(#item.Name > 0 and spaces <= 1, key .. ": name must be 1-2 words")
	check(item.Height >= 1.2 and item.Height <= (if legendary then 4 else 3.2), `{key}: height {item.Height}`)
	check(#item.Parts >= 3 and #item.Parts <= 9, `{key}: {#item.Parts} parts`)

	local lo, hi = { math.huge, math.huge, math.huge }, { -math.huge, -math.huge, -math.huge }
	local tinted = 0
	for n, def in item.Parts do
		check(table.find({ "Block", "Ball", "Cylinder", "Wedge" }, def.Shape) ~= nil, `{key} part {n}: shape`)
		tinted += if def.Tint then 1 else 0
		local a, b = bounds(def)
		check(
			a[2] >= -0.001 and b[2] <= item.Height + 0.001,
			`{key} part {n}: y {a[2]}..{b[2]} outside 0..{item.Height}`
		)
		for i = 1, 3 do
			lo[i], hi[i] = math.min(lo[i], a[i]), math.max(hi[i], b[i])
		end
	end
	check(tinted >= 1, key .. ": no Tint part")
	-- the next item rests on Height, so something has to reach it and the bottom
	check(lo[2] <= 0.03, `{key}: floats, lowest point {lo[2]}`)
	check(hi[2] >= item.Height - 0.06, `{key}: gap under the next item, top {hi[2]} of {item.Height}`)
	local width = math.max(hi[1] - lo[1], hi[3] - lo[3])
	local minW, maxW = 2, if legendary then 4.45 else 3.45
	check(width >= minW and width <= maxW, `{key}: footprint {width}`)
end

-- ItemModels needs Roblox globals: load it with the ones Lune provides
local env = {
	Instance = roblox.Instance,
	CFrame = roblox.CFrame,
	Vector3 = roblox.Vector3,
	Color3 = roblox.Color3,
	Enum = roblox.Enum,
	require = function()
		return Items
	end,
}
local source = fs.readFile("src/shared/ItemModels.luau")
local ItemModels = luau.load(source, { environment = env, injectGlobals = true })()
for _, key in Items.Order do
	for _, variant in Config.Variants do
		local ok, result = pcall(ItemModels.build, key, variant.Id)
		if not ok then
			check(false, `{key} {variant.Id}: build failed: {result}`)
			continue
		end
		local root = result.PrimaryPart
		check(root ~= nil and root.Transparency == 1 and root.CFrame.Position.Magnitude < 1e-6, key .. ": bad Root")
		for _, part in result:GetChildren() do
			check(
				part.Anchored and not part.CanCollide and not part.CanTouch and not part.CanQuery,
				key .. ": physics flags"
			)
		end
	end
end
check(ItemModels.build("1_5", "N") ~= ItemModels.build("1_5", "N"), "build must return clones")

for _, message in failures do
	print("FAIL " .. message)
end
print(if #failures == 0 then "items: ok" else `items: {#failures} failures`)
process.exit(if #failures == 0 then 0 else 1)

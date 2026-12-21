--!strict
--[=[
	@class blueprint ItemModels
	@description: Turns the PartDefs of Items into anchored, non-colliding Models, with the variant looks.
	Templates are built once per key and variant; callers always get a clone.
]=]

local Items = require("./Items")

local ItemModels = {}

local cache: { [string]: Model } = {}

local GOLD_DARK = Color3.fromRGB(240, 158, 0)
local GOLD_LIGHT = Color3.fromRGB(255, 232, 70)
local RAINBOW = {
	Color3.fromRGB(255, 60, 80),
	Color3.fromRGB(255, 150, 30),
	Color3.fromRGB(255, 232, 40),
	Color3.fromRGB(70, 230, 90),
	Color3.fromRGB(40, 200, 255),
	Color3.fromRGB(110, 100, 255),
	Color3.fromRGB(235, 80, 240),
}
-- where the sparkles sit: fraction of the half width, of the height, of the half depth
local SPARKLES = {
	{ -1, 0.85, -0.8 },
	{ 1, 0.55, -0.9 },
	{ -0.95, 0.25, 0.7 },
	{ 0.9, 0.9, 0.8 },
	{ 0.35, 0.2, -1 },
}

local function setup(part: BasePart, name: string, size: Vector3, cf: CFrame)
	part.Name = name
	part.Size = size
	part.CFrame = cf
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.Massless = true
	part.CastShadow = math.max(size.X, size.Y, size.Z) >= 1
end

local function make(def: any): BasePart
	local part: BasePart
	if def.Shape == "Wedge" then
		part = Instance.new("WedgePart")
	else
		local block = Instance.new("Part")
		-- the shape has to come before the size, Roblox resizes balls on change
		if def.Shape == "Ball" then
			block.Shape = Enum.PartType.Ball
		elseif def.Shape == "Cylinder" then
			block.Shape = Enum.PartType.Cylinder
		end
		part = block
	end
	local rot = def.Rot or { 0, 0, 0 }
	local cf = CFrame.new(def.Pos[1], def.Pos[2], def.Pos[3])
		* CFrame.fromEulerAnglesYXZ(math.rad(rot[1]), math.rad(rot[2]), math.rad(rot[3]))
	setup(part, def.Shape, Vector3.new(def.Size[1], def.Size[2], def.Size[3]), cf)
	part.Color = Color3.fromRGB(def.Color[1], def.Color[2], def.Color[3])
	part.Material = (Enum.Material :: any)[def.Material or "SmoothPlastic"]
	return part
end

local function recolour(part: BasePart, variant: string, index: number)
	local c = part.Color
	if variant == "S" then
		part.Color = c:Lerp(Color3.new(1, 1, 1), 0.28)
		part.Reflectance = 0.12
	elseif variant == "G" then
		-- keep light and dark parts apart, or the shape turns into one gold lump
		local light = 0.3 * c.R + 0.6 * c.G + 0.1 * c.B
		part.Color = GOLD_DARK:Lerp(GOLD_LIGHT, math.clamp((light - 0.25) * 1.5, 0, 1))
		part.Material = Enum.Material.Foil
		part.Reflectance = 0.25
	elseif variant == "R" then
		part.Color = RAINBOW[(index - 1) % #RAINBOW + 1]
		local size = part.Size
		-- big neon surfaces glare and swallow the face, so only the smaller parts glow
		part.Material = if size.X * size.Y * size.Z < 3 then Enum.Material.Neon else Enum.Material.SmoothPlastic
	end
end

local function addSparkles(model: Model, item: any, variant: string)
	local halfX, halfZ = 0, 0
	for _, def in item.Parts do
		halfX = math.max(halfX, math.abs(def.Pos[1]) + def.Size[1] / 4)
		halfZ = math.max(halfZ, math.abs(def.Pos[3]) + def.Size[3] / 4)
	end
	halfX = math.clamp(halfX, 1.2, 2.2)
	halfZ = math.clamp(halfZ, 1.2, 1.8)
	for i, spot in SPARKLES do
		local part = Instance.new("Part")
		local y = math.clamp(spot[2] * item.Height, 0.25, item.Height - 0.25)
		local cf = CFrame.new(spot[1] * halfX, y, spot[3] * halfZ)
			* CFrame.fromEulerAnglesYXZ(math.rad(45), 0, math.rad(45))
		local side = if i % 2 == 0 then 0.2 else 0.26
		setup(part, "Sparkle", Vector3.new(side, side, side), cf)
		part.Material = Enum.Material.Neon
		if variant == "R" then
			part.Color = RAINBOW[(i * 2 - 1) % #RAINBOW + 1]
		elseif variant == "G" then
			part.Color = Color3.fromRGB(255, 244, 150)
		else
			part.Color = Color3.fromRGB(255, 255, 255)
		end
		part.Parent = model
	end
end

local function template(key: string, variant: string): Model
	local id = key .. ":" .. variant
	local found = cache[id]
	if found then
		return found
	end
	local item = Items.List[key]
	assert(item, "unknown item: " .. key)
	local model = Instance.new("Model")
	model.Name = key

	local root = Instance.new("Part")
	setup(root, "Root", Vector3.new(0.2, 0.2, 0.2), CFrame.identity)
	root.Transparency = 1
	root.Parent = model
	model.PrimaryPart = root
	model.WorldPivot = CFrame.identity

	local tinted = 0
	for _, def in item.Parts do
		local part = make(def)
		if def.Tint then
			tinted += 1
			recolour(part, variant, tinted)
		end
		part.Parent = model
	end
	if variant ~= "N" then
		addSparkles(model, item, variant)
	end
	cache[id] = model
	return model
end

--[=[ @public method build: a fresh Model of an item; variant 'N', 'S', 'G' or 'R' (Config.Variants) ]=]
function ItemModels.build(key: string, variant: string?, scale: number?): Model
	local v = if variant == "S" or variant == "G" or variant == "R" then variant else "N"
	local model = template(key, v):Clone()
	if scale and scale ~= 1 then
		model:ScaleTo(scale)
	end
	return model
end

return ItemModels

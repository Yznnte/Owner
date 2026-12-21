--!strict
--[=[
	@class blueprint ItemKit
	@description: Small constructors for the PartDef tables of the loot. Pure data helpers.

	Front of an item is -Z. Blocks and discs are placed by their BOTTOM (y0) so stacking maths stays easy,
	balls and lying rods by their centre.
]=]

local ItemKit = {}

export type Vec = { number }
export type PartDef = {
	Shape: string,
	Size: Vec,
	Pos: Vec,
	Rot: Vec?,
	Color: Vec,
	Material: string?,
	Tint: boolean?,
}
export type Item = { Key: string, Name: string, Zone: number, Slot: number, Height: number, Parts: { PartDef } }
export type Draft = { Key: string, Name: string, Height: number, Parts: { PartDef } }
-- 'T' marks a main-colour part (recoloured by the variants), any other text is a material
export type Flag = string?

local function part(shape: string, size: Vec, pos: Vec, color: Vec, flag: Flag, rot: Vec?): PartDef
	local tint = flag ~= nil and string.sub(flag, 1, 1) == "T"
	local material = flag
	if tint and flag then
		material = string.sub(flag, 2)
	end
	return {
		Shape = shape,
		Size = size,
		Pos = pos,
		Rot = rot,
		Color = color,
		Material = if material ~= "" then material else nil,
		Tint = if tint then true else nil,
	}
end

function ItemKit.box(
	x: number,
	y0: number,
	z: number,
	w: number,
	h: number,
	d: number,
	color: Vec,
	flag: Flag,
	rot: Vec?
): PartDef
	return part("Block", { w, h, d }, { x, y0 + h / 2, z }, color, flag, rot)
end

-- a standing cylinder
function ItemKit.disc(x: number, y0: number, z: number, diameter: number, h: number, color: Vec, flag: Flag): PartDef
	return part("Cylinder", { h, diameter, diameter }, { x, y0 + h / 2, z }, color, flag, { 0, 0, 90 })
end

-- a lying cylinder along the X or Z axis
function ItemKit.rod(
	axis: string,
	x: number,
	y: number,
	z: number,
	len: number,
	diameter: number,
	color: Vec,
	flag: Flag
): PartDef
	local rot = if axis == "z" then { 0, 90, 0 } else nil
	return part("Cylinder", { len, diameter, diameter }, { x, y, z }, color, flag, rot)
end

function ItemKit.ball(x: number, y: number, z: number, d: number, color: Vec, flag: Flag): PartDef
	return part("Ball", { d, d, d }, { x, y, z }, color, flag, nil)
end

-- w/h/d are local: the slope falls towards local -Z, yaw turns it
function ItemKit.wedge(
	x: number,
	y0: number,
	z: number,
	w: number,
	h: number,
	d: number,
	yaw: number,
	color: Vec,
	flag: Flag
): PartDef
	return part("Wedge", { w, h, d }, { x, y0 + h / 2, z }, color, flag, { 0, yaw, 0 })
end

-- big cute eyes (white + pupil) on a face whose front plane is z
function ItemKit.eyes(dx: number, y: number, z: number, d: number): { PartDef }
	local list = {}
	for _, side in { -1, 1 } do
		table.insert(list, ItemKit.ball(side * dx, y, z, d, { 255, 255, 255 }))
		table.insert(list, ItemKit.ball(side * dx * 0.93, y - d * 0.04, z - d * 0.34, d * 0.62, { 25, 25, 35 }))
	end
	return list
end

-- beady black eyes for faces that are light (two parts instead of four)
function ItemKit.dots(dx: number, y: number, z: number, d: number): { PartDef }
	return {
		ItemKit.ball(-dx, y, z, d, { 25, 25, 35 }),
		ItemKit.ball(dx, y, z, d, { 25, 25, 35 }),
	}
end

-- entries may be single parts or lists of parts (eyes)
function ItemKit.item(key: string, name: string, height: number, entries: { any }): Draft
	local parts: { PartDef } = {}
	for _, entry in entries do
		if entry.Shape then
			table.insert(parts, entry)
		else
			for _, p in entry do
				table.insert(parts, p)
			end
		end
	end
	return { Key = key, Name = name, Height = height, Parts = parts }
end

return ItemKit

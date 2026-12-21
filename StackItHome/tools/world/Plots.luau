--!strict
--[=[
    @class blueprint Plots
    @description: Eight homes on an arc: a pad, and behind it a trophy stand with one step per zone.
]=]

local Kit = require('./Kit')
local Plaza = require('./Plaza')
local Config = require('../../src/shared/Config')
local Items = require('../../src/shared/Items')

local V3, CF = Kit.Vector3, Kit.CFrame

local Plots = {}

local PAD_RADIUS = 9
local FRONT = 12 -- distance pad centre -> front of the first step
local DEPTH = 4.6
local RISE = 3.2
local SPACING = 4.5
local SLOTS = #Config.Slots

-- step colour = colour of its zone, so the stand tells the journey
local ROW = {
	{ 110, 190, 80 },
	{ 74, 150, 236 },
	{ 246, 118, 176 },
	{ 120, 206, 236 },
	{ 136, 112, 200 },
}
local PLAYER = {
	{ 240, 84, 84 },
	{ 255, 150, 50 },
	{ 250, 204, 50 },
	{ 80, 196, 90 },
	{ 50, 190, 200 },
	{ 74, 128, 236 },
	{ 156, 100, 230 },
	{ 240, 100, 180 },
}

local function build(folder: any, index: number)
	local m = Kit.model(folder, 'Plot' .. index)
	m:SetAttribute('Index', index)
	local color = PLAYER[(index - 1) % #PLAYER + 1]
	local x, z = Plaza.polar(Plaza.plotAngle(index), Config.PlotRadius)
	-- local space: -Z looks at the plaza, +Z goes back into the stand, +X is the viewer's left
	local base = CF.lookAt(V3.new(x, 0, z), V3.new(0, 0, 0))

	local function box(
		parent: any,
		lx: number,
		ly: number,
		lz: number,
		sx: number,
		sy: number,
		sz: number,
		c: Kit.Color,
		o: Kit.Opts?
	): any
		return Kit.part(parent, V3.new(sx, sy, sz), base * CF.new(lx, ly, lz), c, o)
	end

	local pad = Kit.disc(
		m,
		x,
		0.5,
		z,
		PAD_RADIUS,
		0.6,
		{ 250, 236, 190 },
		{ name = 'Pad', touch = true, query = true, shadow = false }
	)
	pad.CanCollide = false
	Kit.disc(m, x, 0.4, z, PAD_RADIUS + 1.4, 0.4, color, { name = 'Ring', trim = true, shadow = false })

	local stand = Kit.model(m, 'Stand', 'Folder')
	local width = SPACING * SLOTS + 2
	local rows = #Config.Zones
	for r = 1, rows do
		local top = 1 + (r - 1) * RISE
		local lz = FRONT + (r - 0.5) * DEPTH
		local row = ROW[(r - 1) % #ROW + 1]
		box(stand, 0, top / 2, lz, width, top, DEPTH, row, { name = 'Step' .. r, collide = true, shadow = true })
		for s = 1, SLOTS do
			local lx = width / 2 - 1 - (s - 0.5) * SPACING
			box(stand, lx, top + 0.2, lz, 3.6, 0.4, 3.6, Kit.shade(row, 0.55), { name = 'Pedestal' })
			Kit.part(m, V3.new(0.2, 0.2, 0.2), base * CF.new(lx, top + 0.4, lz), color, {
				name = 'Shelf_' .. Items.Order[(r - 1) * SLOTS + s],
				transp = 1,
				shadow = false,
			})
		end
	end

	local back = FRONT + rows * DEPTH
	local height = 1 + (rows - 1) * RISE
	-- side walls climb with the steps
	for _, s in { -1, 1 } do
		local sx = s * (width / 2 + 0.6)
		Kit.wedge(
			stand,
			V3.new(1.2, height + 1.2, rows * DEPTH),
			base * CF.new(sx, height / 2 + 0.6, FRONT + rows * DEPTH / 2),
			color,
			{ name = 'Side', trim = true, collide = true }
		)
		box(stand, sx, (height + 11) / 2, back + 0.6, 1.4, height + 11, 1.4, { 250, 240, 220 }, { name = 'Pole' })
	end
	box(
		stand,
		0,
		height / 2 + 0.5,
		back + 0.6,
		width,
		height + 1,
		1.2,
		Kit.shade(color, -0.12),
		{ name = 'Back', trim = true, collide = true }
	)

	local signY = height + 8.6
	box(m, 0, signY, back + 0.6, 24, 6, 0.8, color, { name = 'SignFrame', trim = true })
	local sign = box(m, 0, signY, back, 22.6, 4.8, 0.6, { 52, 60, 92 }, { name = 'Sign' })
	Kit.gui(sign, 'Free plot', { 255, 244, 200 })

	Kit.part(m, V3.new(6, 1, 6), base * CF.new(0, 3.5, 0), color, { name = 'Spawn', transp = 1, shadow = false })

	m.PrimaryPart = pad
end

function Plots.build(world: any)
	local folder = Kit.model(world, 'Plots', 'Folder')
	for i = 1, Config.Plots do
		build(folder, i)
	end
end

return Plots

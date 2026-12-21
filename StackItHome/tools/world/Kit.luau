--!strict
--[=[
    @class blueprint Kit
    @description: Small helpers that make parts. Everything is anchored; decoration does not collide
    unless asked, so nothing snags a player.
]=]

local roblox = require('@lune/roblox')

local Instance = roblox.Instance
local Vector3 = roblox.Vector3
local CFrame = roblox.CFrame
local Color3 = roblox.Color3
local Enum = roblox.Enum
local UDim2 = roblox.UDim2

local Kit = {}
Kit.Instance, Kit.Vector3, Kit.CFrame, Kit.Color3, Kit.Enum = Instance, Vector3, CFrame, Color3, Enum

export type Color = { number }
export type Opts = {
	name: string?,
	mat: string?,
	collide: boolean?,
	shadow: boolean?,
	transp: number?,
	query: boolean?,
	touch: boolean?,
	class: string?,
	shape: string?,
	trim: boolean?,
}

function Kit.rgb(c: Color): any
	return Color3.fromRGB(
		math.clamp(math.floor(c[1] + 0.5), 0, 255),
		math.clamp(math.floor(c[2] + 0.5), 0, 255),
		math.clamp(math.floor(c[3] + 0.5), 0, 255)
	)
end

-- lighter (k > 0) or darker (k < 0)
function Kit.shade(c: Color, k: number): Color
	local t = if k > 0 then 255 else 0
	local a = math.abs(k)
	return { c[1] + (t - c[1]) * a, c[2] + (t - c[2]) * a, c[3] + (t - c[3]) * a }
end

function Kit.model(parent: any, name: string, class: string?): any
	local m = Instance.new(class or 'Model')
	m.Name = name
	m.Parent = parent
	return m
end

function Kit.part(parent: any, size: any, cf: any, color: Color, o: Opts?): any
	local opt: Opts = o or {}
	local p = Instance.new(opt.class or 'Part')
	p.Name = opt.name or 'Part'
	if opt.shape then
		p.Shape = (Enum.PartType :: any)[opt.shape]
	end
	p.Anchored = true
	p.Size = size
	p.CFrame = cf
	p.Color = Kit.rgb(color)
	p.Material = (Enum.Material :: any)[opt.mat or 'SmoothPlastic']
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	local collide = opt.collide == true
	p.CanCollide = collide
	p.CanTouch = opt.touch == true
	p.CanQuery = if opt.query ~= nil then opt.query else collide
	local big = math.max(size.X, size.Y, size.Z) >= 6
	p.CastShadow = if opt.shadow ~= nil then opt.shadow else big
	p.Transparency = opt.transp or 0
	if opt.trim then
		p:SetAttribute('Trim', true)
	end
	p.Parent = parent
	return p
end

function Kit.box(
	parent: any,
	x: number,
	y: number,
	z: number,
	sx: number,
	sy: number,
	sz: number,
	color: Color,
	o: Opts?
): any
	return Kit.part(parent, Vector3.new(sx, sy, sz), CFrame.new(x, y, z), color, o)
end

-- box given by its ground rectangle and heights, handy for floors
function Kit.slab(
	parent: any,
	x0: number,
	x1: number,
	z0: number,
	z1: number,
	y0: number,
	y1: number,
	color: Color,
	o: Opts?
): any
	return Kit.box(parent, (x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2, x1 - x0, y1 - y0, z1 - z0, color, o)
end

local function copy(o: Opts?, shape: string): Opts
	local r: any = if o then table.clone(o) else {}
	r.shape = shape
	return r
end

-- upright cylinder whose lowest point is at y
function Kit.post(
	parent: any,
	x: number,
	y: number,
	z: number,
	diameter: number,
	height: number,
	color: Color,
	o: Opts?
): any
	return Kit.part(
		parent,
		Vector3.new(height, diameter, diameter),
		CFrame.new(x, y + height / 2, z) * CFrame.Angles(0, 0, math.pi / 2),
		color,
		copy(o, 'Cylinder')
	)
end

-- flat disc whose top is at yTop
function Kit.disc(
	parent: any,
	x: number,
	yTop: number,
	z: number,
	radius: number,
	thick: number,
	color: Color,
	o: Opts?
): any
	return Kit.post(parent, x, yTop - thick, z, radius * 2, thick, color, o)
end

-- cylinder between two points
function Kit.rod(parent: any, a: any, b: any, diameter: number, color: Color, o: Opts?): any
	local d = b - a
	local cf = CFrame.lookAt((a + b) / 2, b) * CFrame.Angles(0, math.pi / 2, 0)
	return Kit.part(parent, Vector3.new(d.Magnitude, diameter, diameter), cf, color, copy(o, 'Cylinder'))
end

function Kit.ball(parent: any, x: number, y: number, z: number, diameter: number, color: Color, o: Opts?): any
	return Kit.part(parent, Vector3.new(diameter, diameter, diameter), CFrame.new(x, y, z), color, copy(o, 'Ball'))
end

function Kit.wedge(parent: any, size: any, cf: any, color: Color, o: Opts?): any
	local r: any = if o then table.clone(o) else {}
	r.class = 'WedgePart'
	return Kit.part(parent, size, cf, color, r)
end

-- a ridge (two wedges back to back): base w x d centred at (x, y, z), ridge runs along X before yaw
function Kit.roof(
	parent: any,
	x: number,
	y: number,
	z: number,
	w: number,
	h: number,
	d: number,
	color: Color,
	yaw: number?,
	o: Opts?
)
	local base = CFrame.new(x, y, z) * CFrame.Angles(0, yaw or 0, 0)
	Kit.wedge(parent, Vector3.new(w, h, d / 2), base * CFrame.new(0, h / 2, -d / 4), color, o)
	Kit.wedge(
		parent,
		Vector3.new(w, h, d / 2),
		base * CFrame.new(0, h / 2, d / 4) * CFrame.Angles(0, math.pi, 0),
		color,
		o
	)
end

-- stepped cone made of discs, reads well from far away
function Kit.cone(
	parent: any,
	x: number,
	y: number,
	z: number,
	radius: number,
	height: number,
	steps: number,
	color: Color,
	o: Opts?
)
	local h = height / steps
	for i = 1, steps do
		local r = radius * (1 - (i - 1) / steps)
		Kit.post(parent, x, y + (i - 1) * h, z, r * 2, h, Kit.shade(color, if i % 2 == 0 then 0.08 else 0), o)
	end
end

-- invisible wall standing on the ground between two points
function Kit.wall(parent: any, x0: number, z0: number, x1: number, z1: number, height: number): any
	local a, b = Vector3.new(x0, height / 2, z0), Vector3.new(x1, height / 2, z1)
	local len = (b - a).Magnitude
	return Kit.part(parent, Vector3.new(1, height, len), CFrame.lookAt((a + b) / 2, b), { 200, 220, 240 }, {
		name = 'Wall',
		collide = true,
		query = false,
		transp = 1,
		shadow = false,
	})
end

-- picket fence from a to b
function Kit.fence(parent: any, x0: number, z0: number, x1: number, z1: number, color: Color)
	local a, b = Vector3.new(x0, 0, z0), Vector3.new(x1, 0, z1)
	local len = (b - a).Magnitude
	local n = math.max(1, math.floor(len / 16 + 0.5))
	for i = 0, n do
		local p = a:Lerp(b, i / n)
		Kit.box(parent, p.X, 1.9, p.Z, 1.4, 3.8, 1.4, Kit.shade(color, 0.22))
	end
	for _, y in { 1.3, 2.7 } do
		local up = Vector3.new(0, y, 0)
		Kit.part(parent, Vector3.new(0.4, 0.6, len), CFrame.lookAt((a + b) / 2 + up, b + up), color)
	end
end

-- own generator so the map is the same on every machine
export type Rng = (number?, number?) -> number
function Kit.rng(seed: number): Rng
	local s = seed % 2147483647
	if s == 0 then
		s = 1
	end
	return function(a: number?, b: number?): number
		s = (s * 48271) % 2147483647
		local r = s / 2147483647
		if a then
			return a + r * ((b :: number) - a)
		end
		return r
	end
end

-- chunky low-poly tree
function Kit.tree(parent: any, x: number, z: number, scale: number, leaf: Color, trunk: Color?, rng: Rng)
	local m = Kit.model(parent, 'Tree')
	local h = 4.5 * scale
	Kit.post(m, x, 0, z, 1.5 * scale, h, trunk or { 150, 105, 70 })
	Kit.ball(m, x, h + 1.8 * scale, z, 6 * scale, leaf, { shadow = true })
	Kit.ball(
		m,
		x + rng(-1.8, 1.8) * scale,
		h + 3.8 * scale,
		z + rng(-1.5, 1.5) * scale,
		4.4 * scale,
		Kit.shade(leaf, 0.14),
		{ shadow = true }
	)
end

function Kit.cloud(parent: any, x: number, y: number, z: number, s: number, rng: Rng)
	local m = Kit.model(parent, 'Cloud')
	local c = { 244, 248, 253 }
	local o: Opts = { shadow = false }
	Kit.ball(m, x, y, z, s, c, o)
	Kit.ball(m, x + s * 0.55, y - s * 0.12, z + rng(-2, 2), s * 0.72, c, o)
	Kit.ball(m, x - s * 0.55, y - s * 0.16, z + rng(-2, 2), s * 0.64, c, o)
end

-- the client turns parts with `Spin` around their pivot: put the pivot on the hub
function Kit.spin(part: any, hub: any, speed: number)
	part:SetAttribute('Spin', speed)
	part.PivotOffset = CFrame.new(part.CFrame:PointToObjectSpace(hub))
end

-- SurfaceGui named Gui with one TextLabel named Label
function Kit.gui(part: any, text: string, color: Color, face: string?): any
	local gui = Instance.new('SurfaceGui')
	gui.Name = 'Gui'
	gui.Face = (Enum.NormalId :: any)[face or 'Front']
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 40
	gui.LightInfluence = 0
	local label = Instance.new('TextLabel')
	label.Name = 'Label'
	label.Size = UDim2.fromScale(0.94, 0.9)
	label.Position = UDim2.fromScale(0.03, 0.05)
	label.BackgroundTransparency = 1
	label.FontFace = roblox.Font.fromEnum(Enum.Font.FredokaOne)
	label.TextScaled = true
	label.TextColor3 = Kit.rgb(color)
	label.TextStrokeTransparency = 0
	label.Text = text
	label.Parent = gui
	gui.Parent = part
	return label
end

return Kit

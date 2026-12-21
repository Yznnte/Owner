--!nocheck
-- workspace.StackWorld: the real one from tools/world, else a stub that satisfies SPEC.md.
local fs = require('@lune/fs')
local luau = require('@lune/luau')
local api = require('./api')
local T = require('./types')
local S = require('./scheduler')
local Core = require('./instance')
local roblox = require('@lune/roblox')

local Vector3, CFrame = roblox.Vector3, roblox.CFrame

local W = {}
W.source = 'none'

-- IMPORT of an instance tree made with @lune/roblox ------------------------------------------------
local SKIP = {
	Parent = true, Name = true, Position = true, Orientation = true, Rotation = true, BrickColor = true,
	Velocity = true, RotVelocity = true, Origin = true, WorldPivot = true, Archivable = true,
}

local writable = {}
local function properties(class: string)
	local list = writable[class]
	if not list then
		list = {}
		local at = api.classes[class]
		while at do
			for key, m in at.own do
				local rotationOk = key == 'Rotation' and api.isA(class, 'GuiObject')
				local positionOk = key == 'Position' and api.isA(class, 'GuiObject')
				if m.kind == 'P' and m.mode == 'w' and (not SKIP[key] or rotationOk or positionOk) then
					table.insert(list, { key, m })
				end
			end
			at = at.super and api.classes[at.super]
		end
		table.sort(list, function(a, b)
			return a[1] < b[1]
		end)
		writable[class] = list
	end
	return list
end

function W.import(ctx, source, parent)
	local map, refs = {}, {}
	local function one(li, into)
		local d = Core.create(li.ClassName, ctx)
		d.name = li.Name
		for _, pm in properties(li.ClassName) do
			local key, m = pm[1], pm[2]
			local ok, v = pcall(function()
				return li[key]
			end)
			if ok and v ~= nil then
				if string.sub(m.type, 1, 1) == 'I' then
					table.insert(refs, { d, key, v })
				else
					local v2 = T.fromLune(v)
					if typeof(v2) == 'number' or typeof(v2) == 'boolean' or typeof(v2) == 'string'
						or T.typeof(v2) == 'EnumItem' or T.typeof(v2) == string.sub(m.type, 2)
					then
						d.props[key] = v2
					end
				end
			end
		end
		for k, v in li:GetAttributes() do
			d.attrs[k] = T.fromLune(v)
		end
		for _, tag in li:GetTags() do
			d.tags[tag] = true
		end
		map[#map + 1] = { li, d }
		for _, c in li:GetChildren() do
			one(c, d)
		end
		if into then
			Core.setParent(d, into)
		end
		return d
	end
	local root = one(source, nil)
	for _, r in refs do
		for _, pair in map do
			if pair[1] == r[3] then
				r[1].props[r[2]] = pair[2].proxy
				break
			end
		end
	end
	Core.setParent(root, parent)
	return root
end

-- STUB --------------------------------------------------------------------------------------------
local function loadPure(path: string, requires)
	local env = {
		require = function(p)
			return requires[p] or error('stub world: unexpected require ' .. p)
		end,
	}
	return luau.load(fs.readFile(path), { debugName = '@' .. path, environment = env, injectGlobals = true })()
end

local function make(ctx, class: string, name: string, parent, props)
	local d = Core.create(class, ctx)
	d.name = name
	for k, v in props or {} do
		d.props[k] = v
	end
	Core.setParent(d, parent)
	return d
end

local function part(ctx, name, parent, size, cf, props)
	local p = { Size = size, CFrame = cf, Anchored = true }
	for k, v in props or {} do
		p[k] = v
	end
	return make(ctx, 'Part', name, parent, p)
end

local function board(ctx, p)
	local gui = make(ctx, 'SurfaceGui', 'Gui', p)
	make(ctx, 'TextLabel', 'Label', gui, { Text = '' })
end

function W.stub(ctx, workspace, src: string)
	local Config = loadPure(src .. '/shared/Config.luau', {})
	local world = make(ctx, 'Folder', 'StackWorld', workspace)
	local plots = make(ctx, 'Folder', 'Plots', world)
	for i = 1, Config.Plots do
		local a = math.rad(-Config.PlotArc / 2 + (i - 1) * Config.PlotArc / (Config.Plots - 1))
		local at = Vector3.new(math.sin(a) * Config.PlotRadius, 0, -math.cos(a) * Config.PlotRadius)
		local face = CFrame.lookAt(at, Vector3.zero)
		local plot = make(ctx, 'Model', 'Plot' .. i, plots)
		plot.attrs.Index = i
		part(ctx, 'Pad', plot, Vector3.new(1, 18, 18), CFrame.new(at) * CFrame.Angles(0, 0, math.pi / 2), {
			Shape = T.Enum.PartType.Cylinder, CanCollide = false,
		})
		local stand = make(ctx, 'Folder', 'Stand', plot)
		part(ctx, 'Step', stand, Vector3.new(30, 2, 6), face * CFrame.new(0, 1, 16))
		for zone = 1, 5 do
			for slot = 1, 8 do
				part(ctx, 'Shelf_' .. zone .. '_' .. slot, plot, Vector3.new(0.2, 0.2, 0.2),
					face * CFrame.new((slot - 4.5) * 3, zone * 2, 14 + zone * 2), { Transparency = 1, CanCollide = false })
			end
		end
		board(ctx, part(ctx, 'Sign', plot, Vector3.new(8, 3, 0.5), face * CFrame.new(10, 4, 4)))
		part(ctx, 'Spawn', plot, Vector3.new(4, 1, 4), face * CFrame.new(0, 0.5, 0), { Transparency = 1, CanCollide = false })
	end
	local zones = make(ctx, 'Folder', 'Zones', world)
	for i, z in Config.Zones do
		local m = make(ctx, 'Model', 'Zone' .. i, zones)
		part(ctx, 'Ground', m, Vector3.new(Config.ZoneWidth, 2, z.Z1 - z.Z0), CFrame.new(0, -1, (z.Z0 + z.Z1) / 2))
	end
	local gates = make(ctx, 'Folder', 'Gates', world)
	for i = 2, 5 do
		local z = Config.Zones[i - 1].Z1
		local m = make(ctx, 'Model', 'Gate' .. i, gates)
		part(ctx, 'Door', m, Vector3.new(34, 16, 1), CFrame.new(0, 8, z), { Transparency = 0.5 })
		board(ctx, part(ctx, 'Board', m, Vector3.new(12, 4, 0.5), CFrame.new(0, 18, z)))
	end
	make(ctx, 'Folder', 'Hazards', world)
	local boards = make(ctx, 'Folder', 'Boards', world)
	board(ctx, part(ctx, 'Top', boards, Vector3.new(14, 8, 1), CFrame.new(-30, 8, 40)))
	board(ctx, part(ctx, 'Wanted', boards, Vector3.new(14, 8, 1), CFrame.new(30, 8, 40)))
end

-- beside a bridge there is no floor
function W.pits(src: string)
	local Config = loadPure(src .. '/shared/Config.luau', {})
	return function(x: number, z: number): number?
		for _, b in Config.Bridges or {} do
			if z > b.Z0 and z < b.Z1 and math.abs(x) > b.Width / 2 then
				return nil
			end
		end
		return 0
	end
end

-- returns 'real' or 'stub'
function W.build(ctx, workspace, root: string, which: string?)
	if which ~= 'stub' and fs.isFile(root .. '/tools/world/build.luau') then
		local ok, err = pcall(function()
			local build = require('../../tools/world/build')
			W.import(ctx, build(), workspace)
		end)
		if ok then
			W.source = 'real'
			return
		end
		S.report('error', 'tools/world/build failed: ' .. tostring(err), debug.traceback(), ctx)
	end
	W.stub(ctx, workspace, root .. '/src')
	W.source = 'stub'
end

return W

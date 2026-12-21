--!strict
--[=[
    @class blueprint LootView
    @description: Shows State.Loot. Only near items get a (pooled) model; one loop bobs, turns and throws
    them with BulkMoveTo. A taken item is handed over with State.fire('LootTaken', userId, lootId, model):
    the receiver owns the live model and destroys it.
]=]

local ReplicatedStorage = game:GetService('ReplicatedStorage')
local RunService = game:GetService('RunService')

local Shared = ReplicatedStorage:WaitForChild('Stack', 30)
local ItemModels = require(Shared.ItemModels)
local Items = require(Shared.Items)
local State = require('./State')
local VisualMath = require('./VisualMath')

local SHOW, SLACK = 260, 20
local ANIMATE = 130 -- farther items stand still: nobody sees a bob there
local BUILDS = 10 -- new models per check, so arriving in a zone does not hitch
local POOL_EACH, POOL_ALL = 6, 120
local CHECK = 0.15
local BOUNCE = 0.28
local SHRINK = 0.22
local SPARKLE = 'rbxasset://textures/particles/sparkles_main.dds'
local GLOW: { [string]: Color3 } = {
	S = Color3.fromRGB(190, 235, 255), G = Color3.fromRGB(255, 200, 40), R = Color3.fromRGB(255, 80, 220),
	Legend = Color3.fromRGB(255, 130, 40),
}

type Rec = {
	item: State.LootItem, pos: Vector3, height: number,
	from: Vector3?, born: number, flight: number, apex: number, tumble: Vector3,
	model: Model?, parts: { BasePart }, offsets: { CFrame }, root: CFrame, dirty: boolean,
	pillar: Part?, sparkle: ParticleEmitter?, star: BillboardGui?,
}

local LootView = {}

local records: { [number]: Rec } = {}
local shrinking: { { model: Model, age: number } } = {}
local pool: { [string]: { Model } } = {}
local pooled = 0
local folder: Folder
local moveParts: { BasePart } = {}
local moveCFrames: { CFrame } = {}
local synced = false
local rng = Random.new()

local function glowOf(item: State.LootItem): Color3?
	local def = Items.List[item.K]
	return GLOW[item.V] or (if def and def.Slot == 8 then GLOW.Legend else nil)
end

-- the pillar lives apart from the model: it has to be seen from far beyond the culling range
local function makePillar(pos: Vector3, color: Color3): Part
	local p = Instance.new('Part')
	p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = true, false, false, false, false
	p.Shape = Enum.PartType.Cylinder
	p.Material = Enum.Material.Neon
	p.Color = color
	p.Transparency = 0.65
	p.Size = Vector3.new(40, 0.7, 0.7)
	p.CFrame = CFrame.new(pos + Vector3.new(0, 20, 0)) * CFrame.Angles(0, 0, math.pi / 2)
	p.Parent = folder
	return p
end

local function makeStar(root: BasePart, height: number): BillboardGui
	local gui = Instance.new('BillboardGui')
	gui.Size = UDim2.fromScale(2.2, 2.2)
	gui.StudsOffsetWorldSpace = Vector3.new(0, height + 2.2, 0)
	gui.MaxDistance = SHOW
	gui.LightInfluence = 0
	local label = Instance.new('TextLabel')
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.TextScaled = true
	label.Font = Enum.Font.FredokaOne
	label.Text = '★'
	label.TextColor3 = Color3.fromRGB(255, 215, 40)
	local stroke = Instance.new('UIStroke')
	stroke.Thickness = 2
	stroke.Parent = label
	label.Parent = gui
	gui.Parent = root
	return gui
end

local function makeSparkle(root: BasePart, color: Color3): ParticleEmitter
	local e = Instance.new('ParticleEmitter')
	e.Texture = SPARKLE
	e.Color = ColorSequence.new(color)
	e.Rate = 5
	e.Lifetime = NumberRange.new(0.6, 1)
	e.Speed = NumberRange.new(2, 4)
	e.SpreadAngle = Vector2.new(60, 60)
	e.Size = NumberSequence.new(0.8, 0)
	e.LightEmission = 0.8
	e.Parent = root
	return e
end

local function strip(r: Rec)
	if r.sparkle then
		r.sparkle:Destroy()
		r.sparkle = nil
	end
	if r.star then
		r.star:Destroy()
		r.star = nil
	end
end

local function release(r: Rec)
	local model = r.model
	if not model then
		return
	end
	strip(r)
	r.model = nil
	table.clear(r.parts)
	table.clear(r.offsets)
	local id = r.item.K .. r.item.V
	local list = pool[id] or {}
	pool[id] = list
	if #list < POOL_EACH and pooled < POOL_ALL then
		model.Parent = nil
		table.insert(list, model)
		pooled += 1
	else
		model:Destroy()
	end
end

local function show(r: Rec)
	local list = pool[r.item.K .. r.item.V]
	local model = list and table.remove(list)
	if model then
		pooled -= 1
	else
		model = ItemModels.build(r.item.K, r.item.V)
	end
	local m = model :: Model
	local pivot = m:GetPivot()
	for _, d in m:GetDescendants() do
		if d:IsA('BasePart') then
			table.insert(r.parts, d)
			local offset: CFrame = pivot:ToObjectSpace(d.CFrame)
			table.insert(r.offsets, offset)
		end
	end
	r.model = m
	r.dirty = true
	local root = m.PrimaryPart
	local glow = glowOf(r.item)
	if root and glow then
		r.sparkle = makeSparkle(root, glow)
	end
	m.Parent = folder
end

--[=[ Root CFrame now; `moving` is false once the throw is over ]=]
local function pose(r: Rec, now: number): (CFrame, boolean)
	local yaw = CFrame.Angles(0, now * 0.9 + r.item.I, 0)
	local age = now - r.born
	local from = r.from
	if from and age < r.flight then
		local t = math.max(0, age / r.flight)
		local p = from:Lerp(r.pos, t)
		local y = VisualMath.arcY(from.Y, r.pos.Y, r.apex, t)
		local half = Vector3.new(0, r.height / 2, 0)
		local a = r.tumble * (1 - t)
		-- tumble around the middle of the item, not around its feet
		return CFrame.new(Vector3.new(p.X, y, p.Z) + half) * CFrame.Angles(a.X, a.Y, a.Z) * yaw * CFrame.new(-half), true
	end
	local lift = 0
	local landed = age - r.flight
	if from and landed < BOUNCE then
		lift = VisualMath.arcY(0, 0, 1.2, landed / BOUNCE)
	else
		local since = if from then landed - BOUNCE else landed
		lift = (1 - math.cos(since * 2.4)) * 0.3
	end
	return CFrame.new(r.pos + Vector3.new(0, lift, 0)) * yaw, from ~= nil and landed < BOUNCE
end

local function add(item: State.LootItem, now: number)
	local def = Items.List[item.K]
	if not def then
		return
	end
	local pos = Vector3.new(item.X, item.Y, item.Z)
	local r: Rec = {
		item = item, pos = pos, height = def.Height, from = nil, born = now, flight = 0, apex = 0,
		tumble = Vector3.zero, model = nil, parts = {}, offsets = {}, root = CFrame.new(pos), dirty = true,
	}
	local fx, fy, fz = item.FX, item.FY, item.FZ
	if fx and fy and fz then
		local from = Vector3.new(fx, fy, fz)
		local dist = (pos - from).Magnitude
		r.from, r.flight, r.apex = from, VisualMath.flightTime(dist), VisualMath.apexFor(dist)
		r.tumble = Vector3.new(rng:NextNumber(-7, 7), 0, rng:NextNumber(-7, 7))
	elseif synced and State.StormEnds > workspace:GetServerTimeNow() then
		r.from = pos + Vector3.new(0, 70, 0)
		r.flight = rng:NextNumber(0.9, 1.4)
		r.tumble = Vector3.new(rng:NextNumber(-5, 5), 0, rng:NextNumber(-5, 5))
	end
	local glow = glowOf(item)
	if glow then
		r.pillar = makePillar(pos, glow)
	end
	records[item.I] = r
end

local function remove(id: number, userId: number?)
	local r = records[id]
	if not r then
		return
	end
	records[id] = nil
	if r.pillar then
		r.pillar:Destroy()
	end
	local model = r.model
	if not model then
		return
	end
	if userId then
		strip(r)
		r.model = nil
		State.fire('LootTaken', userId, id, model)
	else
		strip(r)
		table.insert(shrinking, { model = model, age = 0 })
	end
end

local function check(at: Vector3)
	local builds = 0
	local wanted = if State.WantedEnds > workspace:GetServerTimeNow() then State.WantedKey else nil
	for _, r in records do
		local dx, dz = r.pos.X - at.X, r.pos.Z - at.Z
		local near = VisualMath.inRange(r.model ~= nil, dx * dx + dz * dz, SHOW, SLACK)
		if not near then
			release(r)
			continue
		end
		if not r.model and builds < BUILDS then
			builds += 1
			show(r)
		end
		local root = r.model and r.model.PrimaryPart
		if root then
			local want = r.item.K == wanted
			if want and not r.star then
				r.star = makeStar(root, r.height)
			elseif not want and r.star then
				r.star:Destroy()
				r.star = nil
			end
		end
	end
end

local function move(now: number, at: Vector3)
	table.clear(moveParts)
	table.clear(moveCFrames)
	local n = 0
	for _, r in records do
		if not r.model then
			continue
		end
		local flying = r.from ~= nil and now - r.born < r.flight + BOUNCE
		local dx, dz = r.pos.X - at.X, r.pos.Z - at.Z
		if not (r.dirty or flying or dx * dx + dz * dz < ANIMATE * ANIMATE) then
			continue
		end
		r.dirty = false
		r.root = pose(r, now)
		for i, part in r.parts do
			n += 1
			moveParts[n] = part
			moveCFrames[n] = r.root * r.offsets[i]
		end
	end
	if n > 0 then
		workspace:BulkMoveTo(moveParts, moveCFrames, Enum.BulkMoveMode.FireCFrameChanged)
	end
end

local function shrink(dt: number)
	for i = #shrinking, 1, -1 do
		local s = shrinking[i]
		s.age += dt
		if s.age >= SHRINK then
			s.model:Destroy()
			table.remove(shrinking, i)
		else
			s.model:ScaleTo(math.max(0.05, 1 - s.age / SHRINK))
		end
	end
end

function LootView.start()
	folder = Instance.new('Folder')
	folder.Name = 'StackLoot'
	folder.Parent = workspace
	State.on('Loot', function(adds: { State.LootItem }, removes: { { I: number, U: number? } })
		local now = os.clock()
		for _, item in adds do
			remove(item.I, nil)
			add(item, now)
		end
		for _, gone in removes do -- after the adds: something may appear and be taken in the same message
			remove(gone.I, gone.U)
		end
		synced = true
	end)
	State.on('Push', function(_, lootId: number)
		-- the tower already shows it, the 'Loot' message about it comes a moment later
		local r = records[lootId]
		if r then
			records[lootId] = nil
			if r.pillar then
				r.pillar:Destroy()
			end
			release(r)
		end
	end)
	local since = CHECK
	RunService.RenderStepped:Connect(function(dt: number)
		local camera = workspace.CurrentCamera
		if not camera then
			return
		end
		local at = camera.Focus.Position
		since += dt
		if since >= CHECK then
			since = 0
			check(at)
		end
		move(os.clock(), at)
		shrink(dt)
	end)
end

return LootView

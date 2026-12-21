--!strict
--[=[
    @class blueprint Fx
    @description: Juice: bursts, floating text, camera shake, coins, confetti and flying models.
    Everything is pooled and capped; one RenderStepped loop moves what is alive.
]=]

local RunService = game:GetService('RunService')

local VisualMath = require('./VisualMath')

local Fx = {}

local MAX_BITS = 140
local GRAVITY = 70
local SPARKLE = 'rbxasset://textures/particles/sparkles_main.dds'
local CONFETTI = {
	Color3.fromRGB(255, 80, 90), Color3.fromRGB(255, 200, 40), Color3.fromRGB(70, 200, 90),
	Color3.fromRGB(60, 150, 255), Color3.fromRGB(190, 90, 255),
}
local GOLD = Color3.fromRGB(255, 205, 50)

type Bit = { part: Part, vel: Vector3, spin: Vector3, pos: Vector3, age: number, life: number, coin: boolean }
type Text = { gui: BillboardGui, label: TextLabel, stroke: UIStroke, anchor: Part, pos: Vector3, age: number }
type Flight = {
	model: Model, from: Vector3, rot: CFrame, target: () -> Vector3, age: number, time: number,
	done: ((Model) -> ())?,
}

local folder: Folder
local bits: { Bit } = {}
local freeBits: { Part } = {}
local texts: { Text } = {}
local freeTexts: { Text } = {}
local flights: { Flight } = {}
local emitters: { { part: Part, emitter: ParticleEmitter } } = {}
local emitterAt = 0
local shakePower = 0
local moveParts: { BasePart } = {}
local moveCFrames: { CFrame } = {}
local rng = Random.new()

local function ghost(size: Vector3): Part
	local p = Instance.new('Part')
	p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = true, false, false, false, false
	p.Size = size
	return p
end

local function getFolder(): Folder
	if not folder then
		folder = Instance.new('Folder')
		folder.Name = 'StackFx'
		folder.Parent = workspace
	end
	return folder
end

function Fx.burst(pos: Vector3, color: Color3, amount: number)
	emitterAt = emitterAt % 8 + 1
	local e = emitters[emitterAt]
	if not e then
		local part = ghost(Vector3.new(1, 1, 1))
		part.Transparency = 1
		local emitter = Instance.new('ParticleEmitter')
		emitter.Texture = SPARKLE
		emitter.Enabled = false
		emitter.Lifetime = NumberRange.new(0.3, 0.7)
		emitter.Speed = NumberRange.new(8, 18)
		emitter.SpreadAngle = Vector2.new(180, 180)
		emitter.Drag = 4
		emitter.LightEmission = 0.6
		emitter.Size = NumberSequence.new(1.2, 0)
		emitter.Parent = part
		part.Parent = getFolder()
		e = { part = part, emitter = emitter }
		emitters[emitterAt] = e
	end
	e.part.Position = pos
	e.emitter.Color = ColorSequence.new(color)
	e.emitter:Emit(math.clamp(amount, 1, 60))
end

local function spawnBit(pos: Vector3, vel: Vector3, color: Color3, coin: boolean, life: number)
	if #bits >= MAX_BITS then
		return
	end
	local part = table.remove(freeBits) or ghost(Vector3.one)
	part.Shape = if coin then Enum.PartType.Cylinder else Enum.PartType.Block
	part.Size = if coin then Vector3.new(0.2, 1.1, 1.1) else Vector3.new(0.6, 0.1, 0.35)
	part.Material = if coin then Enum.Material.Neon else Enum.Material.SmoothPlastic
	part.Color = color
	part.CFrame = CFrame.new(pos)
	part.Parent = getFolder()
	local spin = Vector3.new(rng:NextNumber(-9, 9), rng:NextNumber(-9, 9), rng:NextNumber(-9, 9))
	table.insert(bits, { part = part, vel = vel, spin = spin, pos = pos, age = 0, life = life, coin = coin })
end

local function spray(pos: Vector3, amount: number, coin: boolean)
	for i = 1, amount do
		local a, out = rng:NextNumber(0, math.pi * 2), rng:NextNumber(4, 14)
		local vel = Vector3.new(math.cos(a) * out, rng:NextNumber(22, 38), math.sin(a) * out)
		local color = if coin then GOLD else CONFETTI[i % #CONFETTI + 1]
		spawnBit(pos, vel, color, coin, if coin then rng:NextNumber(0.8, 1.2) else rng:NextNumber(1.2, 2))
	end
end

function Fx.coins(pos: Vector3, amount: number)
	spray(pos, math.clamp(amount, 1, 50), true)
end

function Fx.confetti(pos: Vector3)
	spray(pos, 70, false)
end

local function newText(): Text
	local anchor = ghost(Vector3.new(0.2, 0.2, 0.2))
	anchor.Transparency = 1
	local gui = Instance.new('BillboardGui')
	gui.Size = UDim2.fromOffset(260, 44)
	gui.AlwaysOnTop = true
	gui.MaxDistance = 200
	gui.Adornee = anchor
	local label = Instance.new('TextLabel')
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.Font = Enum.Font.FredokaOne
	label.TextScaled = true
	local stroke = Instance.new('UIStroke')
	stroke.Thickness = 2.5
	stroke.Color = Color3.fromRGB(30, 25, 45)
	stroke.Parent = label
	label.Parent = gui
	gui.Parent = anchor
	return { gui = gui, label = label, stroke = stroke, anchor = anchor, pos = Vector3.zero, age = 0 }
end

function Fx.floatText(pos: Vector3, text: string, color: Color3)
	local t: Text
	if #freeTexts > 0 then
		t = table.remove(freeTexts) :: Text
	elseif #texts >= 12 then
		t = table.remove(texts, 1) :: Text -- reuse the oldest
	else
		t = newText()
	end
	t.pos, t.age = pos, 0
	t.label.Text = text
	t.label.TextColor3 = color
	t.anchor.Position = pos
	t.anchor.Parent = getFolder()
	table.insert(texts, t)
end

--[=[ @public method shake: power about 0..1.5; fades out by itself ]=]
function Fx.shake(power: number)
	shakePower = math.min(1.5, math.max(shakePower, power))
end

--[=[ @public method fly: arcs a model to a moving target; the caller destroys it (in onDone) ]=]
function Fx.fly(model: Model, from: Vector3, getTarget: () -> Vector3, time: number, onDone: ((Model) -> ())?)
	local rot = model:GetPivot().Rotation
	model:PivotTo(CFrame.new(from) * rot)
	if not model.Parent then
		model.Parent = getFolder()
	end
	table.insert(flights, {
		model = model, from = from, rot = rot, target = getTarget, age = 0, time = math.max(0.05, time), done = onDone,
	})
end

local function stepFlights(dt: number)
	for i = #flights, 1, -1 do
		local f = flights[i]
		f.age += dt
		local t = math.min(1, f.age / f.time)
		local ok, to = pcall(f.target)
		if ok and f.model.Parent then
			local p = f.from:Lerp(to, t)
			local y = VisualMath.arcY(f.from.Y, to.Y, VisualMath.apexFor((to - f.from).Magnitude), t)
			local turn = CFrame.Angles(0, (1 - t) * math.pi * 2, 0)
			f.model:PivotTo(CFrame.new(p.X, y, p.Z) * turn * f.rot)
		end
		if t >= 1 or not ok or not f.model.Parent then
			table.remove(flights, i)
			if f.done then
				task.spawn(f.done, f.model)
			end
		end
	end
end

local function stepBits(dt: number, camera: Camera)
	table.clear(moveParts)
	table.clear(moveCFrames)
	local home = camera.Focus.Position
	for i = #bits, 1, -1 do
		local b = bits[i]
		b.age += dt
		if b.age >= b.life then
			b.part.Parent = nil
			table.insert(freeBits, b.part)
			table.remove(bits, i)
			continue
		end
		if b.coin and b.age > 0.45 then -- coins turn back and rush to the player
			b.pos = b.pos:Lerp(home, math.min(1, dt * 9))
		else
			local drag = if b.coin then 1 else math.exp(-dt * 1.8)
			b.vel = Vector3.new(b.vel.X * drag, b.vel.Y * drag - GRAVITY * dt, b.vel.Z * drag)
			b.pos += b.vel * dt
		end
		local r = b.spin * b.age
		table.insert(moveParts, b.part)
		table.insert(moveCFrames, CFrame.new(b.pos) * CFrame.Angles(r.X, r.Y, r.Z))
	end
	if #moveParts > 0 then
		workspace:BulkMoveTo(moveParts, moveCFrames, Enum.BulkMoveMode.FireCFrameChanged)
	end
end

local function stepTexts(dt: number)
	for i = #texts, 1, -1 do
		local t = texts[i]
		t.age += dt
		if t.age >= 1.3 then
			t.anchor.Parent = nil
			table.remove(texts, i)
			table.insert(freeTexts, t)
			continue
		end
		t.anchor.Position = t.pos + Vector3.new(0, math.sqrt(t.age) * 4, 0)
		local pop = if t.age < 0.15 then 0.5 + t.age / 0.15 * 0.7 else math.max(1, 1.2 - (t.age - 0.15))
		t.gui.Size = UDim2.fromOffset(260 * pop, 44 * pop)
		local fade = math.clamp((t.age - 0.9) / 0.4, 0, 1)
		t.label.TextTransparency = fade
		t.stroke.Transparency = fade
	end
end

function Fx.start()
	getFolder()
	RunService.RenderStepped:Connect(function(dt: number)
		local camera = workspace.CurrentCamera
		if camera then
			stepFlights(dt)
			stepBits(dt, camera)
			stepTexts(dt)
		end
	end)
	-- after the camera scripts have set this frame's CFrame, so the shake never adds up
	RunService:BindToRenderStep('StackShake', Enum.RenderPriority.Camera.Value + 1, function(dt: number)
		local camera = workspace.CurrentCamera
		if shakePower > 0.01 and camera then
			local s = shakePower * shakePower
			camera.CFrame *= CFrame.new(rng:NextNumber(-s, s) * 0.6, rng:NextNumber(-s, s) * 0.6, 0)
				* CFrame.Angles(0, 0, rng:NextNumber(-s, s) * 0.04)
			shakePower *= math.exp(-dt * 6)
		end
	end)
end

return Fx

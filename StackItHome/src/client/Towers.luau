--!strict
--[=[
    @class blueprint Towers
    @description: Draws the tower on every head and runs the pendulum. The own tower is the real one: when it
    falls here, the server is told. Other players' towers sway by the same rules, but only for the eye.
]=]

local Players = game:GetService('Players')
local ReplicatedStorage = game:GetService('ReplicatedStorage')
local RunService = game:GetService('RunService')

local Shared = ReplicatedStorage:WaitForChild('Stack', 30)
local Config = require(Shared.Config)
local Balance = require(Shared.Balance)
local Items = require(Shared.Items)
local ItemModels = require(Shared.ItemModels)
local State = require(script.Parent.State)
local Fx = require(script.Parent.Fx)
local Sound = require(script.Parent.Sound)

local OTHERS_MAX = 40 -- items drawn on somebody else's head
local SEE = 320 -- studs; farther away nothing is drawn
local NEAR = 90 -- studs; towers farther away move less often, which nobody sees and phones like
local FLY = 0.24 -- s from the ground onto the tower

type Item = {
	Model: Model, Parts: { BasePart }, Offsets: { CFrame }, Height: number,
	From: Vector3?, T: number, -- flight from the ground, T = 0..1
}
type Tower = {
	UserId: number, Items: { Item }, Height: number, Count: number, -- Count includes items not drawn
	Sim: Balance.State, Top: CFrame?, Falling: number, HeadY: number,
	Shown: boolean, Wait: number, -- in the world right now; seconds since the last pose
}

local Towers = {}

local towers: { [number]: Tower } = {}
local folder = Instance.new('Folder')
folder.Name = 'StackTowers'
folder.Parent = workspace

local warned = false
local moveParts: { BasePart } = {}
local moveFrames: { CFrame } = {}

local function get(userId: number): Tower
	local old = towers[userId]
	if old then
		return old
	end
	local t: Tower = {
		UserId = userId, Items = {}, Height = 0, Count = 0, Sim = Balance.new(userId % 100), Top = nil, Falling = 0,
		HeadY = 2.1, Shown = false, Wait = 0,
	}
	towers[userId] = t
	return t
end

local function add(t: Tower, entry: State.Entry, from: Vector3?)
	t.Count += 1
	if t.UserId ~= State.Me.UserId and #t.Items >= OTHERS_MAX then
		return
	end
	local def = Items.List[entry.K]
	if not def then
		return
	end
	local model = ItemModels.build(entry.K, entry.V)
	local root = model.PrimaryPart :: BasePart
	local parts: { BasePart } = {}
	local offsets: { CFrame } = {}
	for _, p in model:GetDescendants() do
		if p:IsA('BasePart') then
			table.insert(parts, p)
			local offset: CFrame = root.CFrame:ToObjectSpace(p.CFrame)
			table.insert(offsets, offset)
		end
	end
	table.insert(t.Items, { Model = model, Parts = parts, Offsets = offsets, Height = def.Height, From = from, T = if from then 0 else 1 })
	t.Height += def.Height
end

-- a tower is only in the world while it is being posed: models are born at the world's origin
local function show(t: Tower, on: boolean)
	if on ~= t.Shown then
		t.Shown = on
		if not on then
			t.Top = nil
		end
	end
	for _, item in t.Items do
		local parent = if on then folder else nil
		if item.Model.Parent ~= parent then
			item.Model.Parent = parent
		end
	end
end

local function clear(t: Tower)
	for _, item in t.Items do
		item.Model:Destroy()
	end
	table.clear(t.Items)
	t.Height, t.Count, t.Top = 0, 0, nil
	Balance.reset(t.Sim)
end

-- READING ------------------------------------------------------------------------------------------
function Towers.top(userId: number): CFrame?
	local t = towers[userId]
	return if t then t.Top else nil
end

function Towers.lean(): number
	local t = towers[State.Me.UserId]
	return if t then math.min(1, Balance.lean(t.Sim)) else 0
end

function Towers.height(userId: number): number
	local t = towers[userId]
	return if t then t.Height else 0
end

--[=[ @public method load: items / balance of the own tower ]=]
function Towers.load(): number
	local view = State.View
	local n = #State.myStack()
	if not view or n == 0 then
		return 0
	end
	for _, carrier in State.Riders do
		if carrier == State.Me.UserId then
			n += Config.Ride.Weight
		end
	end
	return Balance.load(n, view.Capacity)
end

-- DRAWING ------------------------------------------------------------------------------------------
--[=[ @private method pose: puts the items on top of each other along a bent line ]=]
local function pose(t: Tower, root: BasePart, head: BasePart?, dt: number)
	local headY = if head then head.Position.Y + head.Size.Y * 0.5 - root.Position.Y else 2.1
	t.HeadY += (headY - t.HeadY) * math.min(1, dt * 12)
	local lean = Balance.lean(t.Sim)
	local axis = Vector3.xAxis
	if lean > 1e-3 then
		axis = Vector3.new(t.Sim.z, 0, -t.Sim.x).Unit -- turning around it tips the tower towards (x, z)
	end
	local maxAngle = math.clamp(0.8 - t.Height / 180, 0.38, 0.8)
	local _, yaw = root.CFrame:ToOrientation()
	local facing = CFrame.Angles(0, yaw, 0)
	local at = root.Position + Vector3.new(0, t.HeadY, 0)
	local total = math.max(t.Height, 1)
	local h = 0
	local time = os.clock()
	for i, item in t.Items do
		local angle = lean * maxAngle * (0.35 + 0.65 * (h / total)) + math.sin(time * 5 + i * 0.7) * 0.012
		local tilt = CFrame.fromAxisAngle(axis, angle)
		-- faces look back at the player's camera, every item turned a little differently
		local cf = CFrame.new(at) * tilt * facing * CFrame.Angles(0, math.pi + math.sin(i * 2.4) * 0.45, 0)
		at += tilt.UpVector * item.Height
		h += item.Height
		if item.From and item.T < 1 then
			item.T = math.min(1, item.T + dt / FLY)
			local k = item.T
			local p = item.From:Lerp(cf.Position, k * k) + Vector3.new(0, math.sin(k * math.pi) * 3, 0)
			cf = CFrame.new(p) * (cf - cf.Position) * CFrame.Angles((1 - k) * 4, 0, 0)
		end
		for j, part in item.Parts do
			table.insert(moveParts, part)
			table.insert(moveFrames, cf * item.Offsets[j])
		end
	end
	t.Top = CFrame.new(at) * CFrame.fromAxisAngle(axis, lean * maxAngle) * facing
end

local function simulateOwn(t: Tower, root: BasePart, dt: number)
	local view = State.View
	if not view then
		return
	end
	local v = root.AssemblyLinearVelocity
	local pace = Balance.pace(view.Speed)
	local pos = root.Position
	local load = Towers.load()
	local fell = Balance.step(t.Sim, dt, v.X * pace, v.Z * pace, load, pos.X, pos.Z)
	if fell and os.clock() > t.Falling then
		t.Falling = os.clock() + 1 -- wait for the server's answer
		State.send('Topple', t.Sim.x, t.Sim.z)
	end
	local lean = Balance.lean(t.Sim)
	local warn = lean > (if warned then 0.45 else 0.6)
	if warn ~= warned then
		warned = warn
		State.fire('LeanWarn', warn)
	end
end

local function simulateOther(t: Tower, root: BasePart, dt: number)
	local v = root.AssemblyLinearVelocity
	local pos = root.Position
	Balance.step(t.Sim, dt, v.X * 0.8, v.Z * 0.8, math.clamp(t.Count / 25, 0.4, 1.1), pos.X, pos.Z, math.huge)
	local lean = Balance.lean(t.Sim)
	if lean > 0.9 then
		local k = 0.9 / lean
		t.Sim.x *= k
		t.Sim.z *= k
	end
end

local function render(dt: number)
	table.clear(moveParts)
	table.clear(moveFrames)
	local camera = workspace.CurrentCamera
	local eye = if camera then camera.CFrame.Position else Vector3.zero
	for userId, t in towers do
		if t.Count > 0 then
			local player = Players:GetPlayerByUserId(userId)
			local char = player and player.Character
			local root = char and char:FindFirstChild('HumanoidRootPart') :: BasePart?
			if not root then
				show(t, false)
				continue
			end
			local own = userId == State.Me.UserId
			if own then
				simulateOwn(t, root, dt)
			else
				simulateOther(t, root, dt)
			end
			local far = if own then 0 else (root.Position - eye).Magnitude
			if far >= SEE then
				show(t, false)
				continue
			end
			t.Wait += dt
			if far < NEAR or t.Wait >= far / NEAR / 45 or not t.Shown then
				pose(t, root, (char :: Model):FindFirstChild('Head') :: BasePart?, t.Wait)
				t.Wait = 0
				show(t, true)
			end
		end
	end
	if #moveParts > 0 then
		workspace:BulkMoveTo(moveParts, moveFrames, Enum.BulkMoveMode.FireCFrameChanged)
	end
	if warned and Towers.load() == 0 then
		warned = false
		State.fire('LeanWarn', false)
	end
end

-- EVENTS -------------------------------------------------------------------------------------------
function Towers.start()
	State.on('Stack', function(userId: number, entries: { State.Entry })
		local t = get(userId)
		clear(t)
		for _, e in entries do
			add(t, e, nil)
		end
	end)
	State.on('Push', function(userId: number, lootId: number, entry: State.Entry)
		local loot = State.Loot[lootId]
		local t = get(userId)
		add(t, entry, if loot then Vector3.new(loot.X, loot.Y + 1, loot.Z) else nil)
		if userId == State.Me.UserId then
			Sound.play('Pop')
		end
	end)
	State.on('LootTaken', function(_, _, model: Model)
		model:Destroy() -- the tower draws its own copy
	end)
	State.on('Topple', function(userId: number, dirX: number, dirZ: number, count: number)
		local t = get(userId)
		local top = t.Top
		clear(t)
		t.Falling = 0
		if top then
			Fx.burst(top.Position, Color3.fromRGB(255, 214, 90), math.min(10 + count, 40))
		end
		if userId == State.Me.UserId then
			Fx.shake(math.clamp(count / 25, 0.3, 1))
			Sound.play('Topple')
		elseif top and State.Me:DistanceFromCharacter(top.Position) < 90 then
			Sound.play('Topple', 1.15)
		end
	end)
	State.on('Bank', function(userId: number, entries: { State.Entry }, pay: any)
		local t = get(userId)
		local top = t.Top
		clear(t)
		if top and pay then
			Fx.coins(top.Position, math.min(12 + #entries, 50))
			Fx.confetti(top.Position)
		end
	end)
	State.on('Kick', function(dx: number, dz: number, power: number)
		Balance.kick(get(State.Me.UserId).Sim, dx, dz, power, Towers.load())
		Fx.shake(0.35)
	end)
	State.on('Bonk', function(_, targetId: number)
		local top = Towers.top(targetId)
		if targetId ~= State.Me.UserId then
			local t = get(targetId)
			Balance.kick(t.Sim, math.random() - 0.5, math.random() - 0.5, 1, 1)
		end
		if top then
			Fx.floatText(top.Position, 'BONK!', Color3.fromRGB(255, 120, 200))
			Sound.play('Bonk')
		end
	end)
	Players.PlayerRemoving:Connect(function(p)
		local t = towers[p.UserId]
		if t then
			clear(t)
			towers[p.UserId] = nil
		end
	end)
	-- after the character has moved, before the picture is drawn
	RunService:BindToRenderStep('StackTowers', Enum.RenderPriority.Character.Value + 1, render)
end

return Towers

--!strict
--[=[
    @class blueprint Hazards
    @description: Life for the static hazards (looks only, the rules come from Config) and the zone gates
    as this player sees them: open for unlocked zones, priced for the rest.
]=]

local ReplicatedStorage = game:GetService('ReplicatedStorage')
local RunService = game:GetService('RunService')

local Shared = ReplicatedStorage:WaitForChild('Stack', 30)
local Config = require(Shared.Config)
local State = require('./State')
local VisualMath = require('./VisualMath')

local RANGE = 220
local STREAKS, BUBBLES = 12, 16
local RIVER_Y = -9 -- used when the world has no part named River

type Spinner = { part: BasePart, base: CFrame, offset: CFrame, axis: Vector3, speed: number, sway: boolean }
type Streak = { part: Part, box: Config.Hazard, y: number, z: number, speed: number, phase: number }
type Bubble = { part: Part, x: number, z: number, y: number, size: number, phase: number, period: number }

local Hazards = {}

local movers: { Spinner } = {}
local known: { [Instance]: boolean } = {}
local streaks: { Streak } = {}
local bubbles: { Bubble } = {}
local folder: Folder
local moveParts: { BasePart } = {}
local moveCFrames: { CFrame } = {}
local rng = Random.new()

local function ghost(size: Vector3, color: Color3, transparency: number): Part
	local p = Instance.new('Part')
	p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = true, false, false, false, false
	p.Material = Enum.Material.Neon
	p.Color = color
	p.Transparency = transparency
	p.Size = size
	p.Parent = folder
	return p
end

-- a fan turns around the thinnest side of its blade; PivotOffset moves the centre to a hub
local function thinAxis(size: Vector3): Vector3
	if size.X <= size.Y and size.X <= size.Z then
		return Vector3.xAxis
	end
	return if size.Y <= size.Z then Vector3.yAxis else Vector3.zAxis
end

local function adopt(d: Instance)
	if known[d] or not d:IsA('BasePart') then
		return
	end
	local spin = d:GetAttribute('Spin')
	local sway = d:GetAttribute('Sway') ~= nil or (not d.CanCollide and string.find(d.Name, 'Rope') ~= nil)
	if not spin and not sway then
		return
	end
	known[d] = true
	table.insert(movers, {
		part = d, base = d:GetPivot(), offset = d.PivotOffset:Inverse(), axis = thinAxis(d.Size),
		speed = if type(spin) == 'number' then spin else 4, sway = not spin,
	})
end

local function makeStreaks()
	for _, box in Config.Hazards do
		if box.Kind ~= 'Wind' then
			continue
		end
		for _ = 1, STREAKS do
			local part = ghost(Vector3.new(rng:NextNumber(3, 6), 0.12, 0.12), Color3.new(1, 1, 1), 0.55)
			table.insert(streaks, {
				part = part, box = box, y = rng:NextNumber(3, 16), z = rng:NextNumber(box.Z0, box.Z1),
				speed = rng:NextNumber(0.5, 0.9), phase = rng:NextNumber(),
			})
		end
	end
end

local function makeBubbles(world: Instance)
	local bridge = Config.Bridges[1]
	local x0, x1, z0, z1, y = -Config.RoadWidth / 2, Config.RoadWidth / 2, bridge.Z0, bridge.Z1, RIVER_Y
	local river = world:FindFirstChild('River', true)
	if river and river:IsA('BasePart') then
		local p, s = river.Position, river.Size
		x0, x1, z0, z1, y = p.X - s.X / 2, p.X + s.X / 2, p.Z - s.Z / 2, p.Z + s.Z / 2, p.Y + s.Y / 2
	end
	for _ = 1, BUBBLES do
		local part = ghost(Vector3.one, Color3.fromRGB(255, 170, 215), 0.25)
		part.Shape = Enum.PartType.Ball
		part.Material = Enum.Material.SmoothPlastic
		table.insert(bubbles, {
			part = part, x = rng:NextNumber(x0, x1), z = rng:NextNumber(z0, z1), y = y,
			size = rng:NextNumber(0.8, 2), phase = rng:NextNumber(), period = rng:NextNumber(1.6, 3),
		})
	end
end

local function push(part: BasePart, cf: CFrame)
	table.insert(moveParts, part)
	table.insert(moveCFrames, cf)
end

local function move(now: number, at: Vector3)
	table.clear(moveParts)
	table.clear(moveCFrames)
	for _, m in movers do
		if math.abs(m.base.Z - at.Z) > RANGE then
			continue
		end
		if m.sway then
			local a = math.sin(now * 1.6 + m.base.Z * 0.2) * 0.04
			push(m.part, m.base * CFrame.Angles(a, 0, a) * m.offset)
		else
			push(m.part, m.base * CFrame.fromAxisAngle(m.axis, now * m.speed) * m.offset)
		end
	end
	for _, s in streaks do
		local box = s.box
		if math.abs(s.z - at.Z) < RANGE then
			local along = (now * s.speed + s.phase) % 1
			local x = if box.Push > 0 then box.X0 + (box.X1 - box.X0) * along else box.X1 - (box.X1 - box.X0) * along
			push(s.part, CFrame.new(x, s.y + math.sin(now * 3 + s.phase * 6) * 0.4, s.z))
		end
	end
	for _, b in bubbles do
		if math.abs(b.z - at.Z) < RANGE then
			local t = (now / b.period + b.phase) % 1
			local size = b.size * math.sin(t * math.pi) -- grows, rises, pops
			b.part.Size = Vector3.one * math.max(0.05, size)
			push(b.part, CFrame.new(b.x, b.y + t * 1.5, b.z))
		end
	end
	if #moveParts > 0 then
		workspace:BulkMoveTo(moveParts, moveCFrames, Enum.BulkMoveMode.FireCFrameChanged)
	end
end

local locked: { BasePart } = {}

-- a locked gate only stops you on the way in: whoever rode in on a friend's tower can walk home again
local function doors()
	local char = State.Me.Character
	local root = char and char:FindFirstChild('HumanoidRootPart') :: BasePart?
	if root then
		for _, door in locked do
			door.CanCollide = root.Position.Z < door.Position.Z
		end
	end
end

local function gates(world: Instance)
	local list = world:FindFirstChild('Gates')
	local view = State.View
	if not list or not view then
		return
	end
	table.clear(locked)
	for zone = 2, #Config.Zones do
		local gate = list:FindFirstChild('Gate' .. zone)
		if not gate then
			continue
		end
		local open = view.Zone >= zone
		local door = gate:FindFirstChild('Door')
		if door and door:IsA('BasePart') then
			local shut = door:GetAttribute('Shut')
			if shut == nil then
				shut = door.Transparency
				door:SetAttribute('Shut', shut)
			end
			door.Transparency = if open then 1 else shut :: number
			if open then
				door.CanCollide = false
			else
				table.insert(locked, door)
			end
		end
		local board = gate:FindFirstChild('Board')
		local gui = board and board:FindFirstChild('Gui')
		if board and board:IsA('BasePart') and gui and gui:IsA('SurfaceGui') then
			board.LocalTransparencyModifier = if open then 1 else 0
			gui.Enabled = not open
			local label = gui:FindFirstChild('Label')
			if label and label:IsA('TextLabel') then
				local info = Config.Zones[zone]
				label.Text = `{info.Name}\n${VisualMath.short(info.Cost)}`
			end
		end
	end
end

function Hazards.start()
	folder = Instance.new('Folder')
	folder.Name = 'StackHazardFx'
	folder.Parent = workspace
	task.spawn(function()
		local world = workspace:WaitForChild('StackWorld', 30)
		if not world then
			return
		end
		world.DescendantAdded:Connect(adopt)
		for _, d in world:GetDescendants() do
			adopt(d)
		end
		makeStreaks()
		makeBubbles(world)
		RunService.RenderStepped:Connect(function()
			local camera = workspace.CurrentCamera
			if camera then
				move(os.clock(), camera.Focus.Position)
			end
			doors()
		end)
		while world.Parent do
			gates(world) -- polled: cheap, and covers parts that stream in late
			task.wait(0.4)
		end
	end)
end

return Hazards

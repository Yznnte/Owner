--!strict
--[=[
    @class blueprint Guide
    @description: The first minute: one short sentence, an arrow and a trail to the next thing to do.
    Later only a small arrow home while the player carries something.
]=]

local ReplicatedStorage = game:GetService('ReplicatedStorage')
local RunService = game:GetService('RunService')

local Shared = ReplicatedStorage:WaitForChild('Stack', 30)
local Economy = require(Shared.Economy)
local State = require('./State')

local HOME_AT = 5 -- items before the arrow turns home
local DOTS, SPACING = 14, 4
local RETARGET = 0.25
local COLOR = Color3.fromRGB(255, 214, 40)

-- names the server accepts for 'Step'; View.Steps remembers them
local STEP = { Loot = 'GuideLoot', Home = 'GuideHome', Upgrade = 'GuideUpgrade', Done = 'GuideDone' }

local Guide = {}

local sent: { [string]: boolean } = {}
local folder: Folder
local arrow: { BasePart } = {}
local arrowOffsets: { CFrame } = {}
local dots: { Part } = {}
local moveParts: { BasePart } = {}
local moveCFrames: { CFrame } = {}
local target: Vector3? = nil
local small = false -- the later, quiet arrow home
local shownText: string? = nil
local pill: TextLabel
local praiseUntil = 0

local function done(name: string): boolean
	local view = State.View
	return sent[name] == true or (view ~= nil and view.Steps[name] == true)
end

local function report(name: string)
	if not done(name) then
		sent[name] = true
		State.send('Step', name)
	end
end

local function ghost(class: string, size: Vector3): BasePart
	local p = Instance.new(class) :: BasePart
	p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = true, false, false, false, false
	p.Material = Enum.Material.Neon
	p.Color = COLOR
	p.Size = size
	return p
end

local function build()
	folder = Instance.new('Folder')
	folder.Name = 'StackGuide'
	-- a fat arrow pointing down: a shaft and a head made of two wedges, tip at the origin
	local shaft = ghost('Part', Vector3.new(1.4, 2.4, 0.8))
	local right = ghost('WedgePart', Vector3.new(0.8, 1.8, 1.8))
	local left = ghost('WedgePart', Vector3.new(0.8, 1.8, 1.8))
	arrow = { shaft, right, left }
	arrowOffsets = {
		CFrame.new(0, 3, 0),
		CFrame.new(0.9, 0.9, 0) * CFrame.Angles(0, -math.pi / 2, 0) * CFrame.Angles(0, 0, math.pi),
		CFrame.new(-0.9, 0.9, 0) * CFrame.Angles(0, math.pi / 2, 0) * CFrame.Angles(0, 0, math.pi),
	}
	for _, p in arrow do
		p.Parent = folder
	end
	for i = 1, DOTS do
		local d = ghost('Part', Vector3.new(1.3, 0.15, 1.3)) :: Part
		d.Transparency = 0.2
		d.Parent = folder
		dots[i] = d
	end

	local gui = Instance.new('ScreenGui')
	gui.Name = 'StackGuide'
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 4
	pill = Instance.new('TextLabel')
	pill.AnchorPoint = Vector2.new(0.5, 0)
	pill.Position = UDim2.new(0.5, 0, 0, 90)
	pill.Size = UDim2.fromOffset(0, 40)
	pill.AutomaticSize = Enum.AutomaticSize.X
	pill.BackgroundColor3 = Color3.fromRGB(35, 30, 55)
	pill.BackgroundTransparency = 0.15
	pill.Font = Enum.Font.FredokaOne
	pill.TextSize = 22
	pill.TextColor3 = Color3.new(1, 1, 1)
	pill.Visible = false
	local corner = Instance.new('UICorner')
	corner.CornerRadius = UDim.new(1, 0)
	corner.Parent = pill
	local padding = Instance.new('UIPadding')
	padding.PaddingLeft, padding.PaddingRight = UDim.new(0, 20), UDim.new(0, 20)
	padding.Parent = pill
	local stroke = Instance.new('UIStroke')
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Color = COLOR
	stroke.Thickness = 2.5
	stroke.Parent = pill
	pill.Parent = gui
	gui.Parent = State.Me:WaitForChild('PlayerGui', 30)
end

local function say(text: string?)
	if text == shownText then
		return
	end
	shownText = text
	pill.Text = text or ''
	pill.Visible = text ~= nil
	State.fire('GuideText', text)
end

local function rootPosition(): Vector3?
	local character = (State.Me :: Player).Character
	local root = character and character:FindFirstChild('HumanoidRootPart')
	return if root and root:IsA('BasePart') then root.Position else nil
end

local function padPosition(): Vector3?
	local info = State.myPlot()
	local world = workspace:FindFirstChild('StackWorld')
	local list = world and world:FindFirstChild('Plots')
	local plot = info and list and list:FindFirstChild('Plot' .. info.Index)
	local pad = plot and plot:FindFirstChild('Pad')
	return if pad and pad:IsA('BasePart') then pad.Position else nil
end

local function nearestLoot(at: Vector3, zone: number): Vector3?
	local best, bestDist: number = nil :: Vector3?, math.huge
	for _, item in State.Loot do
		if Economy.parse(item.K) <= zone and (item.O == nil or item.O == State.Me.UserId) then
			local dx, dz = item.X - at.X, item.Z - at.Z
			local d = dx * dx + dz * dz
			if d < bestDist then
				best, bestDist = Vector3.new(item.X, item.Y, item.Z), d
			end
		end
	end
	return best
end

--[=[ Decides the sentence and where to point, from what the client knows ]=]
local function think()
	target, small = nil, false
	local view = State.View
	local at = rootPosition()
	if not view or not at then
		say(nil)
		return
	end
	local carried = #State.myStack()
	if os.clock() < praiseUntil then
		say('Higher towers pay more!')
		report(STEP.Done)
		return
	end
	if done(STEP.Upgrade) or done(STEP.Done) or view.Rebirths > 0 then
		say(nil)
		if carried > 0 then
			target, small = padPosition(), true
		end
		return
	end
	if view.Delivered == 0 and not done(STEP.Home) then
		if carried >= math.max(1, math.min(HOME_AT, view.Capacity)) then
			report(STEP.Loot)
			say('Bring it home!')
			target = padPosition()
		else
			say('Walk into the loot!')
			target = nearestLoot(at, view.Zone)
		end
		return
	end
	report(STEP.Home)
	if (view.Up.Balance or 0) > 0 then
		report(STEP.Upgrade)
		praiseUntil = os.clock() + 4
		return
	end
	local cost = Economy.upgradeCost('Balance', 0)
	if cost and view.Cash >= cost then
		say('Buy Balance!')
		State.fire('Hint', 'Balance')
	elseif carried >= HOME_AT then
		say('Bring it home!')
		target = padPosition()
	else
		say('Grab more loot!')
		target = nearestLoot(at, view.Zone)
	end
end

local function draw(now: number)
	local at = rootPosition()
	local goal = target
	if not goal or not at then
		folder.Parent = nil
		return
	end
	local flat = Vector3.new(goal.X - at.X, 0, goal.Z - at.Z)
	local dist = flat.Magnitude
	if dist < 5 then
		folder.Parent = nil
		return
	end
	folder.Parent = workspace
	local dir = flat / dist
	table.clear(moveParts)
	table.clear(moveCFrames)
	local bob = math.abs(math.sin(now * 4)) * 1.2
	local base = CFrame.new(goal.X, 6 + bob, goal.Z) * CFrame.Angles(0, now * 2, 0)
	for i, part in arrow do
		part.Transparency = if small then 1 else 0
		table.insert(moveParts, part)
		table.insert(moveCFrames, base * arrowOffsets[i])
	end
	local count = if small then 3 else DOTS
	local run = (now * 9) % SPACING
	for i, dot in dots do
		local d = 3 + (i - 1) * SPACING + run
		local visible = i <= count and d < dist - 2
		dot.Transparency = if visible then 0.2 else 1
		local pos = Vector3.new(at.X, 0.12, at.Z) + dir * d
		table.insert(moveParts, dot)
		table.insert(moveCFrames, CFrame.lookAlong(pos, dir) * CFrame.Angles(0, math.pi / 4, 0))
	end
	workspace:BulkMoveTo(moveParts, moveCFrames, Enum.BulkMoveMode.FireCFrameChanged)
end

function Guide.start()
	build()
	local since = RETARGET
	RunService.RenderStepped:Connect(function(dt: number)
		since += dt
		if since >= RETARGET then
			since = 0
			think()
		end
		draw(os.clock())
	end)
end

return Guide

--!strict
--[=[
    @class blueprint Stands
    @description: Every plot's museum: exhibits on the shelves, the sign and the trim colours.
    Only differences are applied, a few per frame.
]=]

local ReplicatedStorage = game:GetService('ReplicatedStorage')
local RunService = game:GetService('RunService')

local Shared = ReplicatedStorage:WaitForChild('Stack', 30)
local Config = require(Shared.Config)
local ItemModels = require(Shared.ItemModels)
local Items = require(Shared.Items)
local State = require('./State')
local Fx = require('./Fx')
local Sound = require('./Sound')
local VisualMath = require('./VisualMath')

local FIT = 3.6
local SPARK = Color3.fromRGB(255, 220, 90)
local PER_FRAME = 3
local FLY_GAP = 0.09 -- one exhibit after the other, so the player can watch them land

type Look = { Color: Color3, Material: Enum.Material }
local TRIM: { Look } = { -- 1..5 by rebirths, 6 = VIP
	{ Color = Color3.fromRGB(176, 118, 70), Material = Enum.Material.Wood },
	{ Color = Color3.fromRGB(240, 240, 245), Material = Enum.Material.SmoothPlastic },
	{ Color = Color3.fromRGB(70, 160, 255), Material = Enum.Material.SmoothPlastic },
	{ Color = Color3.fromRGB(165, 90, 255), Material = Enum.Material.SmoothPlastic },
	{ Color = Color3.fromRGB(255, 70, 130), Material = Enum.Material.Neon },
	{ Color = Color3.fromRGB(255, 196, 40), Material = Enum.Material.Foil },
}

type Exhibit = { v: string, model: Model }
type Plot = {
	userId: number, exhibits: { [string]: Exhibit? }, queue: { string },
	fly: { [string]: boolean? }, -- decided when the key is first queued
	trim: { BasePart }?, look: number, wait: number,
}

local Stands = {}

local plots: { [number]: Plot } = {}
local dirty: { [number]: boolean } = {}
local folder: Folder

local function worldPlot(index: number): Instance?
	local world = workspace:FindFirstChild('StackWorld')
	local list = world and world:FindFirstChild('Plots')
	return list and list:FindFirstChild('Plot' .. index)
end

local function clear(p: Plot)
	for _, e in p.exhibits do
		(e :: Exhibit).model:Destroy()
	end
	table.clear(p.exhibits)
	table.clear(p.queue)
	table.clear(p.fly)
end

local function paint(p: Plot, model: Instance, look: number)
	local trim = p.trim
	if not trim then
		local found: { BasePart } = {}
		for _, d in model:GetDescendants() do
			if d:IsA('BasePart') and d:GetAttribute('Trim') then
				table.insert(found, d)
			end
		end
		if #found == 0 then
			return
		end
		p.trim, trim = found, found
	end
	if p.look == look then
		return
	end
	p.look = look
	for _, part in trim :: { BasePart } do
		part.Color = TRIM[look].Color
		part.Material = TRIM[look].Material
	end
end

local function sign(model: Instance, text: string)
	local part = model:FindFirstChild('Sign')
	local gui = part and part:FindFirstChild('Gui')
	local label = gui and gui:FindFirstChild('Label')
	if label and label:IsA('TextLabel') then
		label.Text = text
	end
end

--[=[ Brings sign, trim and queue up to date; false while the plot has not streamed in yet ]=]
local function refresh(index: number): boolean
	local info = State.Plots[index]
	local model = worldPlot(index)
	if not info or not model then
		return info == nil
	end
	local p: Plot = plots[index]
		or { userId = 0, exhibits = {}, queue = {}, fly = {}, trim = nil, look = 0, wait = 0 }
	plots[index] = p
	local same = p.userId == info.UserId
	if not same then
		clear(p)
		p.userId = info.UserId
	end
	-- only new things of a plot we already watched fly in, not the museum brought from last time
	local fly = same and info.UserId == State.Me.UserId
	local museum = if info.UserId ~= 0 then info.Museum else {}
	for key, e in p.exhibits do
		if not museum[key] then
			(e :: Exhibit).model:Destroy()
			p.exhibits[key] = nil
		end
	end
	table.clear(p.queue)
	local count = 0
	for _, key in Items.Order do
		local shelf = museum[key]
		if shelf then
			count += 1
			local e = p.exhibits[key]
			if not e or e.v ~= shelf.V then
				table.insert(p.queue, key)
				if p.fly[key] == nil then
					p.fly[key] = fly
				end
			end
		end
	end
	if info.UserId == 0 then
		sign(model, 'Free home')
		paint(p, model, 1)
	else
		sign(model, `{info.Name}'s Museum\n{count}/{#Items.Order}`)
		paint(p, model, VisualMath.trimIndex(info.Rebirths, info.Vip))
	end
	return true
end

local function land(model: Model, home: CFrame)
	if not model.Parent then
		return
	end
	Fx.burst(home.Position + Vector3.new(0, 1.5, 0), SPARK, 14)
	Sound.play('New')
	task.spawn(function()
		local t = 0
		while t < 0.3 and model.Parent do
			t += RunService.RenderStepped:Wait()
			model:PivotTo(home + Vector3.new(0, VisualMath.arcY(0, 0, 1, math.min(1, t / 0.3)), 0))
		end
	end)
end

--[=[ Places the next queued exhibit of a plot; returns false if nothing could be done ]=]
local function place(index: number, p: Plot): boolean
	local info = State.Plots[index]
	local model = worldPlot(index)
	local key = p.queue[1]
	if not info or not model or not key then
		return false
	end
	local shelf = model:FindFirstChild('Shelf_' .. key)
	local owned = info.Museum[key]
	if not shelf or not shelf:IsA('BasePart') or not owned then
		table.remove(p.queue, 1)
		return true
	end
	table.remove(p.queue, 1)
	local fly = p.fly[key]
	p.fly[key] = nil
	local old = p.exhibits[key]
	if old then
		old.model:Destroy()
	end
	local item = ItemModels.build(key, owned.V)
	local size = item:GetExtentsSize()
	item:ScaleTo(VisualMath.fitScale(size.X, size.Y, size.Z, FIT, 1.6))
	local home = shelf.CFrame
	item:PivotTo(home)
	p.exhibits[key] = { v = owned.V, model = item }
	local pad = model:FindFirstChild('Pad')
	if fly and pad and pad:IsA('BasePart') then
		p.wait = FLY_GAP
		item.Parent = folder
		Fx.fly(item, pad.Position + Vector3.new(0, 3, 0), function()
			return home.Position
		end, 0.6, function(m)
			land(m, home)
		end)
	else
		item.Parent = folder
	end
	return true
end

local function step(dt: number)
	for index in dirty do
		if refresh(index) then
			dirty[index] = nil
		end
	end
	local budget = PER_FRAME
	for index, p in plots do
		p.wait = math.max(0, p.wait - dt)
		while budget > 0 and p.wait <= 0 and place(index, p) do
			budget -= 1
		end
	end
end

function Stands.start()
	folder = Instance.new('Folder')
	folder.Name = 'StackStands'
	folder.Parent = workspace
	State.on('Plot', function(index: number)
		dirty[index] = true
	end)
	for index = 1, Config.Plots do
		if State.Plots[index] then
			dirty[index] = true
		end
	end
	RunService.Heartbeat:Connect(step)
end

return Stands

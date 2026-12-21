--!strict
--[=[
    @class blueprint Kit
    @description: Shared look of the whole UI: white rounded cards, thick dark outlines, chunky buttons.
    All sizes are design units; UI/init scales them to the screen.
]=]

local ReplicatedStorage = game:GetService('ReplicatedStorage')
local TweenService = game:GetService('TweenService')

local Shared = ReplicatedStorage:WaitForChild('Stack', 30)
local Economy = require(Shared.Economy)
local ItemModels = require(Shared.ItemModels)

local Kit = {}

export type Ctx = {
	layer: (name: string, order: number) -> Frame, -- a scaled full-screen canvas
	size: () -> Vector2, -- canvas size in design units
	onResize: (fn: () -> ()) -> (),
}

Kit.Ink = Color3.fromRGB(34, 32, 54)
Kit.White = Color3.fromRGB(255, 255, 255)
Kit.Soft = Color3.fromRGB(235, 237, 246)
Kit.Grey = Color3.fromRGB(150, 154, 172)
Kit.Cash = Color3.fromRGB(38, 178, 82)
Kit.Balance = Color3.fromRGB(52, 144, 255)
Kit.Boots = Color3.fromRGB(255, 140, 30)
Kit.Magnet = Color3.fromRGB(160, 92, 240)
Kit.Museum = Color3.fromRGB(255, 186, 26)
Kit.Rebirth = Color3.fromRGB(235, 74, 160)
Kit.Gift = Color3.fromRGB(240, 70, 84)
Kit.Shop = Color3.fromRGB(30, 180, 150)
Kit.Settings = Color3.fromRGB(110, 118, 150)
Kit.Yellow = Color3.fromRGB(255, 210, 40)
Kit.Red = Color3.fromRGB(236, 62, 62)

Kit.Head = Enum.Font.FredokaOne
Kit.Body = Enum.Font.GothamBold

function Kit.new(className: string, props: { [string]: any }, parent: Instance?): any
	local inst: any = Instance.new(className)
	for k, v in props do
		inst[k] = v
	end
	inst.Parent = parent
	return inst
end

function Kit.corner(parent: Instance, radius: number?)
	Kit.new('UICorner', { CornerRadius = UDim.new(0, radius or 14) }, parent)
end

function Kit.stroke(parent: Instance, thickness: number?, color: Color3?): UIStroke
	return Kit.new('UIStroke', {
		Thickness = thickness or 3, Color = color or Kit.Ink, ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		LineJoinMode = Enum.LineJoinMode.Round,
	}, parent)
end

--[=[ @public method pad: the same padding on all sides (or x, y) ]=]
function Kit.pad(parent: Instance, x: number, y: number?)
	local v = UDim.new(0, y or x)
	local h = UDim.new(0, x)
	Kit.new('UIPadding', { PaddingLeft = h, PaddingRight = h, PaddingTop = v, PaddingBottom = v }, parent)
end

function Kit.list(parent: Instance, horizontal: boolean, gap: number, props: { [string]: any }?): UIListLayout
	local layout = Kit.new('UIListLayout', {
		FillDirection = if horizontal then Enum.FillDirection.Horizontal else Enum.FillDirection.Vertical,
		Padding = UDim.new(0, gap), SortOrder = Enum.SortOrder.LayoutOrder,
	}, parent)
	for k, v in props or {} do
		(layout :: any)[k] = v
	end
	return layout
end

local function base(props: { [string]: any }, defaults: { [string]: any }): { [string]: any }
	for k, v in props do
		defaults[k] = v
	end
	return defaults
end

function Kit.frame(parent: Instance, props: { [string]: any }): Frame
	return Kit.new('Frame', base(props, { BackgroundTransparency = 1, BorderSizePixel = 0 }), parent)
end

--[=[ @public method card: white rounded box with the thick dark outline ]=]
function Kit.card(parent: Instance, props: { [string]: any }, radius: number?): Frame
	local f = Kit.new('Frame', base(props, { BackgroundColor3 = Kit.White, BorderSizePixel = 0 }), parent)
	Kit.corner(f, radius or 16)
	Kit.stroke(f, 3)
	return f
end

--[=[
    @public method label
    @description: text that shrinks to fit (translations get longer). `max` is the text size in design units,
    `outline` puts a dark rim around the letters.
]=]
function Kit.label(parent: Instance, text: string, max: number, props: { [string]: any }, outline: number?): TextLabel
	local l = Kit.new('TextLabel', base(props, {
		BackgroundTransparency = 1, BorderSizePixel = 0, Text = text, TextColor3 = Kit.Ink, Font = Kit.Head,
		TextScaled = true, TextWrapped = true, Size = UDim2.fromScale(1, 1),
	}), parent)
	Kit.new('UITextSizeConstraint', { MaxTextSize = max, MinTextSize = 6 }, l)
	if outline then
		Kit.new('UIStroke', { Thickness = outline, Color = Kit.Ink, LineJoinMode = Enum.LineJoinMode.Round }, l)
	end
	return l
end

-- only one UIScale per object works, so press and pop share it
local function scaler(obj: GuiObject): UIScale
	local s = obj:FindFirstChild('Scale') :: UIScale?
	return s or Kit.new('UIScale', { Name = 'Scale' }, obj)
end

--[=[ @public method pop: one bounce, or a pop-in from `from` ]=]
function Kit.pop(obj: GuiObject, from: number?)
	local s = scaler(obj)
	s.Scale = from or 1.18
	local style = if from and from < 1 then Enum.EasingStyle.Back else Enum.EasingStyle.Elastic
	TweenService:Create(s, TweenInfo.new(if from then 0.3 else 0.5, style, Enum.EasingDirection.Out), { Scale = 1 }):Play()
end

--[=[ @public method button: a chunky button. Put labels inside; `onTap` runs on tap, click or gamepad A ]=]
function Kit.button(parent: Instance, color: Color3, props: { [string]: any }, onTap: () -> ()): TextButton
	local b: TextButton = Kit.new('TextButton', base(props, {
		BackgroundColor3 = color, BorderSizePixel = 0, AutoButtonColor = false, Text = '',
	}), parent)
	Kit.corner(b, 14)
	Kit.stroke(b, 3)
	local press = scaler(b)
	b.MouseButton1Down:Connect(function()
		press.Scale = 0.93
	end)
	local function up()
		press.Scale = 1
	end
	b.MouseButton1Up:Connect(up)
	b.MouseLeave:Connect(up)
	b.Activated:Connect(function()
		onTap()
	end)
	return b
end

--[=[ @public method textButton: a button with one line of white outlined text ]=]
function Kit.textButton(
	parent: Instance, color: Color3, text: string, max: number, props: { [string]: any }, onTap: () -> ()
): (TextButton, TextLabel)
	local b = Kit.button(parent, color, props, onTap)
	local l = Kit.label(b, text, max, {
		Position = UDim2.new(0, 8, 0, 4), Size = UDim2.new(1, -16, 1, -8), TextColor3 = Kit.White,
	}, 2)
	return b, l
end

function Kit.money(n: number): string
	return '$' .. Economy.short(n)
end

function Kit.clock(seconds: number): string
	local s = math.max(0, math.ceil(seconds))
	return string.format('%d:%02d', s // 60, s % 60)
end

local VARIANT: { [string]: Color3 } = {
	N = Color3.fromRGB(255, 255, 255),
	S = Color3.fromRGB(176, 232, 255),
	G = Color3.fromRGB(255, 214, 66),
	R = Color3.fromRGB(255, 255, 255),
}

--[=[ @public method paint: the card colour of a variant (Rainbow gets a gradient) ]=]
function Kit.paint(obj: GuiObject, variant: string)
	obj.BackgroundColor3 = VARIANT[variant] or VARIANT.N
	if variant == 'R' then
		local keys = {}
		for i = 0, 5 do
			table.insert(keys, ColorSequenceKeypoint.new(i / 5, Color3.fromHSV(i / 6, 0.45, 1)))
		end
		Kit.new('UIGradient', { Color = ColorSequence.new(keys), Rotation = 35 }, obj)
	end
end

--[=[ @public method picture: an item in a ViewportFrame, the camera fitted to its size ]=]
function Kit.picture(parent: Instance, key: string, variant: string, props: { [string]: any }): ViewportFrame
	local view: ViewportFrame = Kit.new('ViewportFrame', base(props, {
		BackgroundTransparency = 1, Ambient = Color3.fromRGB(190, 190, 200), LightColor = Color3.fromRGB(255, 255, 255),
		LightDirection = Vector3.new(-1, -2, -1),
	}), parent)
	local model = ItemModels.build(key, variant)
	model.Parent = view
	local box, size = model:GetBoundingBox()
	local camera = Instance.new('Camera')
	camera.FieldOfView = 30
	local radius = math.max(size.Magnitude / 2, 0.5)
	local distance = radius / math.sin(math.rad(camera.FieldOfView / 2)) * 0.95
	local from = Vector3.new(0.6, 0.45, -1).Unit
	camera.CFrame = CFrame.lookAt(box.Position + from * distance, box.Position)
	camera.Parent = view
	view.CurrentCamera = camera
	return view
end

return Kit

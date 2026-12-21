--!strict
--[=[
    @class blueprint Panels
    @description: The modal panels. Only one is open. It closes by X, by a tap outside, by its
    button again or by gamepad B. Nothing opens by itself.
]=]

local UserInputService = game:GetService('UserInputService')

local Kit = require(script.Parent.Kit)
local State = require(script.Parent.Parent.State)
local Sound = require(script.Parent.Parent.Sound)

export type Def = {
	Name: string,
	Title: string,
	Color: Color3,
	Height: number, -- wanted height; less if the screen is smaller
	Build: (body: ScrollingFrame, width: number) -> (), -- fills the body from nothing
	Stamp: () -> string, -- changes when the content would change
}

local Panels = {}

local WIDTH = 640
local current: string? = nil
local defs: { [string]: Def } = {}
local dim: ScreenGui
local window: TextButton
local header: Frame
local title: TextLabel
local body: ScrollingFrame
local ctx: Kit.Ctx
local changed: { () -> () } = {}
local stamp = ''

function Panels.current(): string?
	return current
end

function Panels.add(def: Def)
	defs[def.Name] = def
end

--[=[ @public method onChange: runs after a panel opened or closed ]=]
function Panels.onChange(fn: () -> ())
	table.insert(changed, fn)
end

--[=[ @public method overlaps: does the open panel reach into the column that starts at x? ]=]
function Panels.overlaps(x: number): boolean
	if not current then
		return false
	end
	return (ctx.size().X + window.Size.X.Offset) / 2 > x - 4
end

local function announce()
	for _, fn in changed do
		fn()
	end
	State.fire('Open', current)
end

local function draw(keepScroll: boolean)
	local def = current and defs[current]
	if not def then
		return
	end
	local screen = ctx.size()
	local w = math.min(WIDTH, screen.X - 24)
	local h = math.min(def.Height, screen.Y - 20)
	window.Size = UDim2.fromOffset(w, h)
	header.BackgroundColor3 = def.Color
	title.Text = def.Title
	stamp = def.Stamp()
	body.Size = UDim2.fromOffset(w - 20, h - 74)
	local at = body.CanvasPosition
	for _, child in body:GetChildren() do
		child:Destroy()
	end
	def.Build(body, w - 20 - 12) -- 12 for the scroll bar
	body.CanvasPosition = if keepScroll then at else Vector2.zero
end

function Panels.close()
	if not current then
		return
	end
	current = nil
	window.Visible = false
	dim.Enabled = false
	for _, child in body:GetChildren() do
		child:Destroy()
	end
	announce()
end

function Panels.toggle(name: string)
	Sound.play('Click')
	if current == name then
		Panels.close()
		return
	end
	current = name
	window.Visible = true
	dim.Enabled = true
	draw(false)
	Kit.pop(window, 0.85)
	announce()
end

--[=[
    @public method refresh: redraws this panel if it is open and shows something new. Not on every
    Sync: a redraw destroys the button under the thumb.
]=]
function Panels.refresh(name: string)
	if current == name and defs[name].Stamp() ~= stamp then
		draw(true)
	end
end

function Panels.start(context: Kit.Ctx)
	ctx = context
	local root = context.layer('Panel', 40)

	dim = Kit.new('ScreenGui', {
		Name = 'StackDim', DisplayOrder = 20, ResetOnSpawn = false, Enabled = false,
		ScreenInsets = Enum.ScreenInsets.None,
	}, (root.Parent :: Instance).Parent)
	Kit.new('TextButton', {
		Size = UDim2.fromScale(1, 1), BackgroundColor3 = Kit.Ink, BackgroundTransparency = 0.45,
		Text = '', AutoButtonColor = false, Selectable = false,
	}, dim).Activated:Connect(Panels.close)

	-- a button, so that taps on the panel never reach the dim layer
	window = Kit.new('TextButton', {
		Name = 'Window', AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
		BackgroundColor3 = Kit.White, Text = '', AutoButtonColor = false, Selectable = false, Visible = false,
	}, root)
	Kit.corner(window, 20)
	Kit.stroke(window, 4)

	header = Kit.card(window, { Position = UDim2.fromOffset(10, 10), Size = UDim2.new(1, -74, 0, 46) }, 14)
	title = Kit.label(header, '', 30, {
		Position = UDim2.fromOffset(10, 4), Size = UDim2.new(1, -20, 1, -8), TextColor3 = Kit.White,
	}, 2)
	Kit.textButton(window, Kit.Red, 'X', 30, {
		Name = 'Close', Position = UDim2.new(1, -56, 0, 10), Size = UDim2.fromOffset(46, 46),
	}, Panels.close)

	body = Kit.new('ScrollingFrame', {
		Position = UDim2.fromOffset(10, 64), BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 8,
		ScrollBarImageColor3 = Kit.Grey, CanvasSize = UDim2.fromOffset(0, 0),
		AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollingDirection = Enum.ScrollingDirection.Y,
	}, window)

	context.onResize(function()
		draw(true)
	end)
	UserInputService.InputBegan:Connect(function(input)
		if input.KeyCode == Enum.KeyCode.ButtonB then
			Panels.close()
		end
	end)
end

return Panels

--!nocheck
-- GUI layout (rough), UserInputService, ContextActionService, GuiService and clicking.
local api = require('./api')
local T = require('./types')
local Core = require('./instance')
local Services = require('./services')
local roblox = require('@lune/roblox')

local Vector2, Vector3, UDim2, Rect = roblox.Vector2, roblox.Vector3, roblox.UDim2, roblox.Rect
local data, DATA = Core.data, Core.DATA

local Gui = {}

local function prop(d, key)
	return Core.read(d, key)
end

local function rect(d): (any, any)
	if not d then
		return Vector2.zero, Vector2.zero
	end
	if d.class == 'ScreenGui' then
		return Vector2.zero, d.ctx.viewport or Vector2.new(844, 390)
	elseif d.class == 'SurfaceGui' then
		return Vector2.zero, prop(d, 'CanvasSize')
	elseif d.class == 'BillboardGui' then
		local s = prop(d, 'Size')
		return Vector2.zero, Vector2.new(s.X.Scale * 50 + s.X.Offset, s.Y.Scale * 50 + s.Y.Offset)
	elseif not api.isA(d.class, 'GuiObject') then
		return rect(d.parent)
	end
	local at, within = rect(d.parent)
	local s, p, a = prop(d, 'Size'), prop(d, 'Position'), prop(d, 'AnchorPoint')
	local size = Vector2.new(within.X * s.X.Scale + s.X.Offset, within.Y * s.Y.Scale + s.Y.Offset)
	local pos = at + Vector2.new(within.X * p.X.Scale + p.X.Offset, within.Y * p.Y.Scale + p.Y.Offset) - a * size
	return pos, size
end
Gui.rect = rect

local function absolute(class)
	Core.def(class, {
		get = {
			AbsolutePosition = function(d)
				return (rect(d))
			end,
			AbsoluteSize = function(d)
				local _, s = rect(d)
				return s
			end,
			AbsoluteRotation = function(d)
				return d.props.Rotation or 0
			end,
		},
	})
end
absolute('GuiBase2d')

local function bounds(d)
	local _, s = rect(d)
	local width = prop(d, 'TextWrapped') and s.X or 0
	local size = prop(d, 'TextSize')
	if prop(d, 'TextScaled') then
		local len = math.max(1, #prop(d, 'Text'))
		size = math.min(s.Y, s.X / (len * 0.5))
	end
	return Services.textSize(prop(d, 'Text'), size, width)
end

for _, class in { 'TextLabel', 'TextButton', 'TextBox' } do
	Core.def(class, {
		get = {
			TextBounds = bounds,
			TextFits = function(d)
				local b, _, s = bounds(d), rect(d)
				return b.X <= s.X and b.Y <= s.Y
			end,
			ContentText = function(d)
				return (string.gsub(prop(d, 'Text'), '<[^>]->', ''))
			end,
			LocalizedText = function(d)
				return prop(d, 'Text')
			end,
		},
	})
end
Core.def('TextBox', {
	events = { 'Focused', 'FocusLost', 'ReturnPressedFromOnScreenKeyboard' },
	methods = { CaptureFocus = function() end, ReleaseFocus = function() end },
})

local function contentSize(d)
	local x, y, n = 0, 0, 0
	local down = prop(d, 'FillDirection') == T.Enum.FillDirection.Vertical
	local _, within = rect(d.parent)
	for _, c in d.parent and d.parent.children or {} do
		if api.isA(c.class, 'GuiObject') and c.props.Visible ~= false then
			local _, s = rect(c)
			n += 1
			if down then
				x, y = math.max(x, s.X), y + s.Y
			else
				x, y = x + s.X, math.max(y, s.Y)
			end
		end
	end
	local pad = prop(d, 'Padding')
	local gap = math.max(0, n - 1) * (pad.Scale * (down and within.Y or within.X) + pad.Offset)
	return down and Vector2.new(x, y + gap) or Vector2.new(x + gap, y)
end
Core.def('UIListLayout', { get = { AbsoluteContentSize = contentSize }, methods = { ApplyLayout = function() end } })
Core.def('UIGridStyleLayout', { get = { AbsoluteContentSize = contentSize }, methods = { ApplyLayout = function() end } })

Core.def('GuiObject', {
	events = {
		'InputBegan', 'InputChanged', 'InputEnded', 'MouseEnter', 'MouseLeave', 'MouseMoved', 'MouseWheelForward',
		'MouseWheelBackward', 'SelectionGained', 'SelectionLost', 'TouchTap', 'TouchPan', 'TouchPinch', 'TouchLongPress',
		'TouchSwipe', 'TouchRotate',
	},
})
Core.def('GuiButton', {
	events = {
		'Activated', 'MouseButton1Click', 'MouseButton1Down', 'MouseButton1Up', 'MouseButton2Click',
		'MouseButton2Down', 'MouseButton2Up', 'SecondaryActivated',
	},
})

-- INPUT ------------------------------------------------------------------------------------------
function Gui.input(kind, state, key, position)
	local o = {
		UserInputType = T.Enum.UserInputType[kind], UserInputState = T.Enum.UserInputState[state],
		KeyCode = T.Enum.KeyCode[key or 'Unknown'], Position = position or Vector3.zero, Delta = Vector3.zero,
	}
	local p = newproxy(true)
	T.TYPES[p] = 'Instance'
	local mt = getmetatable(p)
	mt.__index = function(_, k)
		if k == 'IsA' then
			return function(_, c)
				return c == 'InputObject'
			end
		end
		return o[k] == nil and error(tostring(k) .. ' is not a valid member of InputObject', 2) or o[k]
	end
	return p
end

Core.def('UserInputService', {
	events = {
		'InputBegan', 'InputChanged', 'InputEnded', 'JumpRequest', 'TouchTap', 'TouchTapInWorld', 'TouchStarted',
		'TouchMoved', 'TouchEnded', 'TouchPan', 'TouchPinch', 'TouchSwipe', 'TouchLongPress', 'TouchRotate',
		'LastInputTypeChanged', 'WindowFocused', 'WindowFocusReleased', 'TextBoxFocused', 'TextBoxFocusReleased',
		'GamepadConnected', 'GamepadDisconnected', 'PointerAction',
	},
	methods = {
		IsKeyDown = function(self, key)
			return (data(self).ext.down or {})[key.Name] == true
		end,
		IsMouseButtonPressed = function()
			return false
		end,
		IsGamepadButtonDown = function()
			return false
		end,
		GetKeysPressed = function()
			return {}
		end,
		GetLastInputType = function()
			return T.Enum.UserInputType.Touch
		end,
		GetMouseLocation = function()
			return Vector2.zero
		end,
		GetConnectedGamepads = function()
			return {}
		end,
		GetFocusedTextBox = function()
			return nil
		end,
	},
})

local function bind(self, name, fn, button, ...)
	local d = data(self)
	if d.ctx.isServer then
		error('ContextActionService can only be used on the client', 3)
	end
	d.ext.actions = d.ext.actions or {}
	d.ext.actions[name] = { fn = fn, inputs = { ... }, button = button }
end

Core.def('ContextActionService', {
	events = { 'LocalToolEquipped', 'LocalToolUnequipped' },
	methods = {
		BindAction = bind,
		BindActionAtPriority = function(self, name, fn, button, _, ...)
			bind(self, name, fn, button, ...)
		end,
		UnbindAction = function(self, name)
			local d = data(self)
			local a = d.ext.actions and d.ext.actions[name]
			if a then
				if a.gui then
					Core.destroy(a.gui)
				end
				d.ext.actions[name] = nil
			end
		end,
		GetButton = function(self, name)
			local d = data(self)
			local a = d.ext.actions and d.ext.actions[name]
			if not a or not a.button then
				return nil
			end
			if not a.gui then
				local b = Core.create('ImageButton', d.ctx)
				b.name = 'ContextActionButton'
				b.props.Size = UDim2.fromOffset(45, 45)
				a.gui = b
			end
			return a.gui.proxy
		end,
		SetTitle = function() end,
		SetImage = function() end,
		SetPosition = function() end,
		SetDescription = function() end,
	},
})

Core.def('GuiService', {
	events = { 'MenuOpened', 'MenuClosed' },
	get = {
		TopbarInset = function()
			return Rect.new(Vector2.new(120, 0), Vector2.new(720, 58))
		end,
		MenuIsOpen = function()
			return false
		end,
		ReducedMotionEnabled = function()
			return false
		end,
		PreferredTransparency = function()
			return 1
		end,
	},
	methods = {
		GetGuiInset = function()
			return Vector2.new(0, 58), Vector2.new(0, 0)
		end,
		IsTenFootInterface = function()
			return false
		end,
	},
})

-- why a player could not press this, or nil
function Gui.blocked(button, playerTwin): string?
	local d = DATA[button]
	if not d or not api.isA(d.class, 'GuiButton') then
		return 'not a GuiButton'
	end
	local a = d
	while a and a ~= playerTwin do
		if api.isA(a.class, 'GuiObject') and a.props.Visible == false then
			return Core.fullName(a) .. ' is not Visible'
		elseif api.isA(a.class, 'LayerCollector') and a.props.Enabled == false then
			return Core.fullName(a) .. ' is not Enabled'
		end
		a = a.parent
	end
	if not a then
		return 'it is not under this player\'s PlayerGui'
	end
	if d.props.Interactable == false then
		return 'it is not Interactable'
	end
	local pos, size = rect(d)
	local view = d.ctx.viewport or Vector2.new(844, 390)
	if size.X > 0 and size.Y > 0 then
		local c = pos + size / 2
		-- only buttons on the screen GUI have a screen position
		local screen = d.parent
		while screen and not api.isA(screen.class, 'LayerCollector') do
			screen = screen.parent
		end
		if screen and screen.class == 'ScreenGui' and (c.X < 0 or c.Y < 0 or c.X > view.X or c.Y > view.Y) then
			return string.format('its centre is off screen (%d, %d)', c.X, c.Y)
		end
	end
	return nil
end

function Gui.click(button)
	local d = DATA[button]
	local pos, size = rect(d)
	local at = Vector3.new(pos.X + size.X / 2, pos.Y + size.Y / 2, 0)
	local began, ended = Gui.input('Touch', 'Begin', nil, at), Gui.input('Touch', 'End', nil, at)
	Core.fire(d, 'InputBegan', began)
	Core.fire(d, 'MouseButton1Down', at.X, at.Y)
	Core.fire(d, 'MouseButton1Up', at.X, at.Y)
	Core.fire(d, 'InputEnded', ended)
	Core.fire(d, 'Activated', ended, 1)
	Core.fire(d, 'MouseButton1Click')
end

-- kind: 'Jump', 'Screen', a KeyCode name, or the name of a bound action
function Gui.tap(ctx, kind: string)
	local uis = Services.get(ctx, 'UserInputService')
	local cas = Services.get(ctx, 'ContextActionService')
	local actions = cas.ext.actions or {}
	local function run(a, name, key, type_)
		for _, state in { 'Begin', 'End' } do
			require('./scheduler').fire(ctx, a.fn, name, T.Enum.UserInputState[state], Gui.input(type_, state, key))
		end
	end
	if actions[kind] then
		run(actions[kind], kind, nil, 'Touch')
		return
	end
	if kind == 'Screen' then
		local at = Vector3.new(422, 195, 0)
		Core.fire(uis, 'InputBegan', Gui.input('Touch', 'Begin', nil, at), false)
		Core.fire(uis, 'TouchTap', { Vector2.new(at.X, at.Y) }, false)
		Core.fire(uis, 'TouchTapInWorld', Vector2.new(at.X, at.Y), false)
		Core.fire(uis, 'InputEnded', Gui.input('Touch', 'End', nil, at), false)
		return
	end
	if kind == 'Jump' then
		kind = 'Space'
		Core.fire(uis, 'JumpRequest')
	end
	local ok = pcall(function()
		return T.Enum.KeyCode[kind]
	end)
	assert(ok, 'tap: unknown kind "' .. kind .. '" (Jump, Screen, a KeyCode name or a bound action)')
	local key = T.Enum.KeyCode[kind]
	uis.ext.down = { [kind] = true }
	Core.fire(uis, 'InputBegan', Gui.input('Keyboard', 'Begin', kind), false)
	uis.ext.down = {}
	Core.fire(uis, 'InputEnded', Gui.input('Keyboard', 'End', kind), false)
	for name, a in actions do
		if table.find(a.inputs, key) then
			run(a, name, kind, 'Keyboard')
		end
	end
end

return Gui

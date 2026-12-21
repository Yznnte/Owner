--!strict
--[=[
    @class blueprint UI
    @description: Builds the screen layers, scales them to the device and starts every piece.
    Design size is at least 900 x 430 units, so phones, tablets and monitors share one layout.
]=]

local Players = game:GetService('Players')
local StarterGui = game:GetService('StarterGui')
local TextChatService = game:GetService('TextChatService')
local UserInputService = game:GetService('UserInputService')

local Kit = require(script.Kit)
local Panels = require(script.Panels)
local Hud = require(script.Hud)
local Timers = require(script.Timers)
local Upgrades = require(script.Upgrades)
local Side = require(script.Side)
local Museum = require(script.Museum)
local Rebirth = require(script.Rebirth)
local Shop = require(script.Shop)
local Settings = require(script.Settings)
local Banner = require(script.Banner)
local Messages = require(script.Messages)
local Context = require(script.Context)

local UI = {}

local function build(): Kit.Ctx
	local player = Players.LocalPlayer :: Player
	local gui = player:WaitForChild('PlayerGui', 30) :: Instance
	local canvases: { { root: ScreenGui, frame: Frame, scale: UIScale } } = {}
	local listeners: { () -> () } = {}
	local factor, size = 1, Vector2.new(900, 430)

	local function apply(c: { root: ScreenGui, frame: Frame, scale: UIScale })
		c.scale.Scale = factor
		c.frame.Size = UDim2.fromOffset(size.X, size.Y)
	end

	local function measure(screen: Vector2)
		if screen.X < 1 or screen.Y < 1 then
			return
		end
		factor = math.clamp(math.min(screen.X / 900, screen.Y / 430), 0.6, 1.7)
		size = screen / factor
		for _, c in canvases do
			apply(c)
		end
		for _, fn in listeners do
			fn()
		end
	end

	local function layer(name: string, order: number): Frame
		local root: ScreenGui = Kit.new('ScreenGui', {
			Name = 'Stack' .. name, DisplayOrder = order, ResetOnSpawn = false,
			ZIndexBehavior = Enum.ZIndexBehavior.Sibling, ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets,
		}, gui)
		local frame = Kit.frame(root, { Name = 'Canvas' })
		local scale: UIScale = Kit.new('UIScale', {}, frame)
		local c = { root = root, frame = frame, scale = scale }
		table.insert(canvases, c)
		if #canvases == 1 then
			-- the first layer tells us how big the safe screen is
			root:GetPropertyChangedSignal('AbsoluteSize'):Connect(function()
				measure(root.AbsoluteSize)
			end)
		end
		measure(canvases[1].root.AbsoluteSize)
		apply(c)
		return frame
	end

	return {
		layer = layer,
		size = function()
			return size
		end,
		onResize = function(fn)
			table.insert(listeners, fn)
			fn()
		end,
	}
end

--[=[ @public method start ]=]
function UI.start()
	-- the player list and a top chat window would lie on top of the cash and the upgrade buttons
	pcall(function()
		StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.PlayerList, false)
	end)
	if not UserInputService.TouchEnabled then
		local chat = TextChatService:FindFirstChildOfClass('ChatWindowConfiguration')
		if chat then
			chat.VerticalAlignment = Enum.VerticalAlignment.Bottom
		end
	end

	local ctx = build()
	Hud.start(ctx)
	Timers.start(ctx)
	Upgrades.start(ctx)
	Context.start(ctx)
	Panels.start(ctx)
	local entries: { Side.Entry } = {
		{ Name = 'Museum', Icon = '🏛️', Color = Kit.Museum, Def = Museum.def },
		{ Name = 'Rebirth', Icon = '🔄', Color = Kit.Rebirth, Def = Rebirth.def },
		{ Name = 'Shop', Icon = '🛒', Color = Kit.Shop, Def = Shop.def, Available = Shop.available },
		{ Name = 'Settings', Icon = '⚙️', Color = Kit.Settings, Def = Settings.def },
	}
	Side.start(ctx, entries)
	Banner.start(ctx)
	Messages.start(ctx)
end

return UI

--!strict
--[=[
    @class blueprint Side
    @description: The small buttons left of the upgrades (after the second delivery): the panels and
    the daily gift, which only shows while it is ready.
]=]

local RunService = game:GetService('RunService')

local Kit = require(script.Parent.Kit)
local Panels = require(script.Parent.Panels)
local Progress = require(script.Parent.Progress)
local State = require(script.Parent.Parent.State)
local Sound = require(script.Parent.Parent.Sound)

export type Entry = { Name: string, Icon: string, Color: Color3, Def: Panels.Def, Available: (() -> boolean)? }

local Side = {}

local SIZE, GAP = 60, 6

local function iconButton(parent: Instance, name: string, icon: string, color: Color3, order: number, onTap: () -> ())
	local b = Kit.button(parent, color, { Name = name, LayoutOrder = order, Size = UDim2.fromOffset(SIZE, SIZE) }, onTap)
	Kit.label(b, icon, 30, { Position = UDim2.fromOffset(4, 3), Size = UDim2.new(1, -8, 0, 36) })
	Kit.label(b, name, 13, {
		Position = UDim2.new(0, 2, 1, -20), Size = UDim2.new(1, -4, 0, 17), TextColor3 = Kit.White,
	}, 1.5)
	return b
end

function Side.start(ctx: Kit.Ctx, entries: { Entry })
	local root = ctx.layer('Side', 30)
	local gui = root.Parent :: ScreenGui
	local column = Kit.frame(root, {
		AnchorPoint = Vector2.new(1, 0), Size = UDim2.fromOffset(SIZE, 5 * SIZE + 4 * GAP), Visible = false,
	})
	Kit.list(column, false, GAP)

	local function fit()
		local screen = ctx.size()
		column.Position = UDim2.new(1, -176, 0, Progress.columnTop(screen.Y))
		gui.Enabled = not Panels.overlaps(screen.X - 176 - SIZE)
	end
	ctx.onResize(fit)
	Panels.onChange(fit)

	local buttons: { [string]: TextButton } = {}
	for i, e in entries do
		Panels.add(e.Def)
		buttons[e.Name] = iconButton(column, e.Name, e.Icon, e.Color, i, function()
			Panels.toggle(e.Name)
		end)
	end

	local claimed = -1 -- DailyAt that was already tapped (0 = a new player's first gift)
	local gift: TextButton
	gift = iconButton(column, 'Gift', '🎁', Kit.Gift, 0, function()
		claimed = State.View and State.View.DailyAt or 0
		gift.Visible = false
		Sound.play('Click')
		State.send('Daily')
	end)
	gift.Visible = false

	local function refresh()
		column.Visible = Progress.deliveries() >= 2
		for _, e in entries do
			local available = e.Available
			buttons[e.Name].Visible = available == nil or available()
		end
	end
	State.on('Sync', function()
		refresh()
		for _, e in entries do
			Panels.refresh(e.Name)
		end
	end)
	Progress.onChange(refresh)

	local wait = 0
	RunService.Heartbeat:Connect(function(dt)
		wait -= dt
		if wait > 0 then
			return
		end
		wait = 0.5
		local view = State.View
		local ready = view ~= nil and view.DailyAt <= workspace:GetServerTimeNow() and view.DailyAt ~= claimed
		if ready and not gift.Visible and column.Visible then
			Kit.pop(gift, 1.2)
		end
		gift.Visible = ready
	end)
end

return Side

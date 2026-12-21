--!strict
--[=[
    @class blueprint Upgrades
    @description: Right edge: three big buttons. One tap buys. They show up after the first delivery,
    are bright when you can pay and bounce once when that becomes true.
]=]

local ReplicatedStorage = game:GetService('ReplicatedStorage')
local TweenService = game:GetService('TweenService')

local Shared = ReplicatedStorage:WaitForChild('Stack', 30)
local Config = require(Shared.Config)
local Economy = require(Shared.Economy)

local Kit = require(script.Parent.Kit)
local Progress = require(script.Parent.Progress)
local State = require(script.Parent.Parent.State)
local Sound = require(script.Parent.Parent.Sound)

local Upgrades = {}

local COLORS: { [string]: Color3 } = { Balance = Kit.Balance, Boots = Kit.Boots, Magnet = Kit.Magnet }
local W, H, GAP = 156, 80, 10

type Button = {
	button: TextButton, name: TextLabel, level: TextLabel, price: TextLabel, tag: Frame,
	affordable: boolean, known: number?, hint: UIScale,
}

function Upgrades.start(ctx: Kit.Ctx)
	local root = ctx.layer('Upgrades', 12)
	local column = Kit.frame(root, {
		AnchorPoint = Vector2.new(1, 0), Size = UDim2.fromOffset(W, 3 * H + 2 * GAP), Visible = false,
	})
	Kit.list(column, false, GAP)
	ctx.onResize(function()
		column.Position = UDim2.new(1, -10, 0, Progress.columnTop(ctx.size().Y))
	end)

	local buttons: { [string]: Button } = {}

	local function tap(track: string)
		local view = State.View
		local b = buttons[track]
		if not view then
			return
		end
		local cost = Economy.upgradeCost(track, view.Up[track] or 0)
		if cost and view.Cash >= cost then
			Sound.play('Click')
			State.send('Buy', track)
		else
			Sound.play('Error')
		end
		Kit.pop(b.button, 0.92)
	end

	for i, track in Config.UpgradeOrder do
		local info = Config.Upgrades[track]
		local slot = Kit.frame(column, { LayoutOrder = i, Size = UDim2.fromOffset(W, H) })
		local holder = Kit.frame(slot, {
			AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 1),
		})
		local hint: UIScale = Kit.new('UIScale', {}, holder)
		local button = Kit.button(holder, Kit.White, {
			Name = track, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromScale(1, 1),
		}, function()
			tap(track)
		end)
		-- a white badge: the emoji must read on blue, orange and purple
		local badge = Kit.card(button, { Position = UDim2.fromOffset(6, 7), Size = UDim2.fromOffset(38, 38) }, 19)
		Kit.label(badge, info.Icon, 27, { Position = UDim2.fromOffset(3, 3), Size = UDim2.new(1, -6, 1, -6) })
		local name = Kit.label(button, info.Name, 21, {
			Position = UDim2.fromOffset(48, 6), Size = UDim2.new(1, -56, 0, 24), TextXAlignment = Enum.TextXAlignment.Left,
		})
		local level = Kit.label(button, '', 14, {
			Position = UDim2.fromOffset(48, 30), Size = UDim2.new(1, -56, 0, 16), Font = Kit.Body,
			TextXAlignment = Enum.TextXAlignment.Left,
		})
		local tag = Kit.card(button, { Position = UDim2.fromOffset(8, 50), Size = UDim2.new(1, -16, 0, 24) }, 10)
		local price = Kit.label(tag, '', 19, { Position = UDim2.fromOffset(4, 2), Size = UDim2.new(1, -8, 1, -4) })
		buttons[track] = { button = button, name = name, level = level, price = price, tag = tag, affordable = false, hint = hint }
	end

	-- the button the tutorial points at keeps bouncing until it is bought
	local hinted: string? = nil
	local bounce: Tween? = nil
	local function point(track: string?)
		if track == hinted then
			return
		end
		if bounce then
			bounce:Cancel()
			bounce = nil
		end
		if hinted and buttons[hinted] then
			buttons[hinted].hint.Scale = 1
		end
		hinted = if track and buttons[track] then track else nil
		if hinted then
			local info = TweenInfo.new(0.45, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true)
			bounce = TweenService:Create(buttons[hinted].hint, info, { Scale = 1.08 })
			;(bounce :: Tween):Play()
		end
	end
	State.on('Hint', point)

	local function refresh()
		local view = State.View
		if not view then
			return
		end
		local visible = Progress.deliveries() >= 1
		local appeared = visible and not column.Visible
		column.Visible = visible
		for track, b in buttons do
			local level = view.Up[track] or 0
			local cost = Economy.upgradeCost(track, level)
			local can = cost ~= nil and view.Cash >= cost
			local color = COLORS[track]
			b.button.BackgroundColor3 = if can then color else Kit.Soft
			b.name.TextColor3 = if can then Kit.White else Kit.Ink
			b.level.TextColor3 = if can then Kit.White else Kit.Grey
			b.level.Text = 'Lv ' .. level
			b.price.Text = if cost then Kit.money(cost) else 'MAX'
			b.price.TextColor3 = if can then Kit.Cash else Kit.Grey
			if can and visible and (not b.affordable or appeared) then
				Kit.pop(b.button, 1.16)
			end
			b.affordable = can and visible
			if b.known and level > b.known then
				Sound.play('Buy')
				if hinted == track then
					point(nil)
				end
				Kit.pop(b.button, 1.16)
			end
			b.known = level
		end
	end
	State.on('Sync', refresh)
	State.on('Cash', refresh)
	Progress.onChange(refresh)
end

return Upgrades

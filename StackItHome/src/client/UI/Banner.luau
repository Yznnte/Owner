--!strict
--[=[
    @class blueprint Banner
    @description: The pay-out after a delivery: items x stack bonus x multiplier = cash, cards for new
    exhibits and 'Best stack!'. Goes away by itself or on tap.
]=]

local ReplicatedStorage = game:GetService('ReplicatedStorage')

local Shared = ReplicatedStorage:WaitForChild('Stack', 30)
local Config = require(Shared.Config)
local Items = require(Shared.Items)

local Kit = require(script.Parent.Kit)
local State = require(script.Parent.Parent.State)
local Sound = require(script.Parent.Parent.Sound)

export type Pay = { Total: number, StackMult: number, New: { string }, Wanted: number, Rider: boolean?, Best: boolean? }

local Banner = {}

local CARDS = 4 -- more new items than this are summed up in the last card

local listeners: { (boolean, number) -> () } = {}

--[=[ @public method onShow: (open, lower edge in design units), so others can step aside ]=]
function Banner.onShow(fn: (boolean, number) -> ())
	table.insert(listeners, fn)
end

local function announce(open: boolean, bottom: number)
	for _, fn in listeners do
		fn(open, bottom)
	end
end

local function chip(parent: Instance, order: number, width: number, top: string, bottom: string)
	local c = Kit.card(parent, { LayoutOrder = order, Size = UDim2.fromOffset(width, 46), BackgroundColor3 = Kit.Soft }, 10)
	Kit.label(c, top, 22, { Position = UDim2.fromOffset(4, 1), Size = UDim2.new(1, -8, 0, 27) })
	Kit.label(c, bottom, 14, { Position = UDim2.fromOffset(4, 28), Size = UDim2.new(1, -8, 0, 15), Font = Kit.Body })
end

function Banner.start(ctx: Kit.Ctx)
	local root = ctx.layer('Banner', 50)
	local serial = 0
	local holder: Frame? = nil
	local guided = false -- Guide's own sentence is on screen, 90..130 px down
	local tall = 0
	local variants: { [string]: string } = {}

	-- sit below Guide's sentence, a little smaller if the screen is short
	local function place()
		if not holder then
			return
		end
		local screen = ctx.size()
		local pixels = (root.Parent :: ScreenGui).AbsoluteSize.Y / math.max(1, screen.Y)
		local top = if guided then math.max(56, 138 / math.max(0.1, pixels)) else 56
		local fit = math.min(1, (screen.Y - top - 6) / tall)
		holder.Position = UDim2.new(0.5, 0, 0, top)
		;(holder:FindFirstChildOfClass('UIScale') :: UIScale).Scale = fit
		announce(true, top + tall * fit)
	end
	ctx.onResize(place)
	State.on('GuideText', function(text: string?)
		guided = text ~= nil
		place()
	end)

	local function close()
		serial += 1
		if holder then
			holder:Destroy()
			holder = nil
			announce(false, 0)
		end
	end

	local function show(count: number, pay: Pay)
		close()
		local screen = ctx.size()
		local width = math.clamp(screen.X - 480, 390, 540)
		local new = pay.New
		local best = pay.Best == true
		local height = 140 + (if #new > 0 then 112 else 0)

		local box = Kit.frame(root, { AnchorPoint = Vector2.new(0.5, 0), Size = UDim2.fromOffset(width, height) })
		Kit.new('UIScale', {}, box)
		local card: TextButton = Kit.new('TextButton', {
			Name = 'PayOut', AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromScale(1, 1), BackgroundColor3 = Kit.White, Text = '', AutoButtonColor = false,
			Selectable = false,
		}, box)
		Kit.corner(card, 20)
		Kit.stroke(card, 4)
		card.Activated:Connect(close)
		holder = box
		tall = height + (if best then 16 else 0)

		local total = Kit.label(card, '+' .. Kit.money(pay.Total), 52, {
			Position = UDim2.fromOffset(10, 6), Size = UDim2.new(1, -20, 0, 54), TextColor3 = Kit.Cash,
		}, 3)

		local row = Kit.frame(card, { Position = UDim2.fromOffset(10, 66), Size = UDim2.new(1, -20, 0, 46) })
		Kit.list(row, true, 8, { HorizontalAlignment = Enum.HorizontalAlignment.Center })
		local mult = State.View and State.View.Mult or 1
		local each = math.floor((width - 20 - 24) / 4)
		chip(row, 1, each, tostring(count), if count == 1 then 'item' else 'items')
		chip(row, 2, each, string.format('x%.2f', pay.StackMult), if pay.Rider then 'stack + rider' else 'stack bonus')
		chip(row, 3, each, string.format('x%.2f', mult), 'your bonus')
		if pay.Wanted > 0 then
			chip(row, 4, each, `x{Config.Wanted.Mult}`, `wanted ⭐ ({pay.Wanted})`)
		end

		if best then
			local ribbon = Kit.card(card, {
				AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, height - 16),
				Size = UDim2.fromOffset(200, 32), BackgroundColor3 = Kit.Boots, ZIndex = 3,
			}, 16)
			Kit.label(ribbon, `Best stack: {count}!`, 20, { TextColor3 = Kit.White, ZIndex = 3 }, 2)
			Sound.play('Fanfare')
		end
		if #new == 0 and not best then
			Kit.label(card, 'Tap to close', 13, {
				Position = UDim2.fromOffset(10, 116), Size = UDim2.new(1, -20, 0, 16), Font = Kit.Body,
				TextColor3 = Kit.Grey,
			})
		end

		if #new > 0 then
			local cards = Kit.frame(card, { Position = UDim2.fromOffset(10, 122), Size = UDim2.new(1, -20, 0, 94) })
			Kit.list(cards, true, 8, { HorizontalAlignment = Enum.HorizontalAlignment.Center })
			local fit = math.min(104, math.floor((width - 20 - 8 * (CARDS - 1)) / CARDS))
			for i, key in new do
				if i == CARDS and #new > CARDS then
					local more = Kit.card(cards, { LayoutOrder = i, Size = UDim2.fromOffset(fit, 94), BackgroundColor3 = Kit.Soft }, 10)
					Kit.label(more, `+{#new - CARDS + 1} more\nNEW!`, 22, {})
					break
				end
				local v = variants[key] or 'N'
				local c = Kit.card(cards, { LayoutOrder = i, Size = UDim2.fromOffset(fit, 94) }, 10)
				Kit.paint(c, v)
				Kit.picture(c, key, v, { Position = UDim2.fromOffset(4, 16), Size = UDim2.new(1, -8, 0, 54) })
				Kit.label(c, 'NEW!', 17, {
					Position = UDim2.fromOffset(2, 1), Size = UDim2.new(1, -4, 0, 20), TextColor3 = Kit.Gift,
				})
				Kit.label(c, Items.List[key].Name, 14, {
					Position = UDim2.fromOffset(3, 70), Size = UDim2.new(1, -6, 0, 22), Font = Kit.Body,
				})
			end
		end

		Kit.pop(card, 0.7)
		Kit.pop(total, 1.3)
		place()
		local mine = serial
		task.delay(if #new > 0 then 5 else 3.5, function()
			if serial == mine then
				close()
			end
		end)
	end

	State.on('Bank', function(userId: number, entries: { { K: string, V: string } }, pay: Pay?)
		if userId ~= State.Me.UserId or not pay then
			return
		end
		table.clear(variants)
		for _, e in entries do
			if e.V ~= 'N' then
				variants[e.K] = e.V
			end
		end
		Sound.play('Cash')
		show(#entries, pay)
	end)
end

return Banner

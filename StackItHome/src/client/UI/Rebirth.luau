--!strict
--[=[
    @class blueprint Rebirth
    @description: Panel: what you lose, keep and get, then a second clear question before it happens.
]=]

local ReplicatedStorage = game:GetService('ReplicatedStorage')

local Shared = ReplicatedStorage:WaitForChild('Stack', 30)
local Config = require(Shared.Config)
local Economy = require(Shared.Economy)

local Kit = require(script.Parent.Kit)
local Panels = require(script.Parent.Panels)
local State = require(script.Parent.Parent.State)
local Sound = require(script.Parent.Parent.Sound)

local Rebirth = {}

local asking = false
local savings: TextLabel? = nil -- 'You have ...': updated in place, a redraw would eat a tap

local function column(parent: Instance, order: number, width: number, title: string, color: Color3, text: string)
	local c = Kit.card(parent, { LayoutOrder = order, Size = UDim2.fromOffset(width, 156), BackgroundColor3 = Kit.Soft })
	local head = Kit.card(c, { Position = UDim2.fromOffset(6, 6), Size = UDim2.new(1, -12, 0, 32), BackgroundColor3 = color }, 10)
	Kit.label(head, title, 20, { TextColor3 = Kit.White }, 2)
	Kit.label(c, text, 17, {
		Position = UDim2.fromOffset(8, 44), Size = UDim2.new(1, -16, 1, -50), Font = Kit.Body,
	})
end

local function build(body: ScrollingFrame, width: number)
	local view = State.View
	if not view then
		return
	end
	Kit.list(body, false, 10)
	Kit.pad(body, 3)
	local inner = width - 6
	local cost = Economy.rebirthCost(view.Rebirths)
	local can = view.Cash >= cost
	local each = math.floor((inner - 16) / 3)
	local row = Kit.frame(body, { LayoutOrder = 1, Size = UDim2.fromOffset(inner, 156) })
	Kit.list(row, true, 8)
	column(row, 1, each, 'You lose', Kit.Red, 'Your cash\nYour upgrades\nYour open zones')
	column(row, 2, each, 'You keep', Kit.Balance, 'Your museum\nYour trophy stand\nYour passes')
	local bonus = math.floor(Config.Rebirth.Bonus * 100 + 0.5)
	column(row, 3, each, 'You get', Kit.Cash, `+{bonus}% cash forever\n+{Config.Rebirth.Balance} balance forever\nNew stand colour`)

	local foot = Kit.frame(body, { LayoutOrder = 2, Size = UDim2.fromOffset(inner, 100) })
	savings = nil
	if #State.myStack() > 0 then
		Kit.label(foot, 'Bring your loot home first!', 26, { Size = UDim2.new(1, 0, 0, 90) })
	elseif asking and can then
		Kit.label(foot, 'Really start again?', 26, { Size = UDim2.new(1, 0, 0, 34) })
		Kit.textButton(foot, Kit.Grey, 'No, go back', 24, {
			Position = UDim2.new(0, 0, 0, 40), Size = UDim2.new(0.5, -8, 0, 56),
		}, function()
			asking = false
			Panels.refresh('Rebirth')
		end)
		Kit.textButton(foot, Kit.Rebirth, 'Yes, rebirth!', 24, {
			Position = UDim2.new(0.5, 8, 0, 40), Size = UDim2.new(0.5, -8, 0, 56),
		}, function()
			asking = false
			Sound.play('Click')
			State.send('Rebirth')
			Panels.close()
		end)
	else
		savings = Kit.label(foot, if can then 'You are ready!' else `You have {Kit.money(view.Cash)} of {Kit.money(cost)}`, 19, {
			Size = UDim2.new(1, 0, 0, 34), Font = Kit.Body, TextColor3 = if can then Kit.Cash else Kit.Grey,
		})
		Kit.textButton(foot, if can then Kit.Rebirth else Kit.Grey, 'Rebirth ' .. Kit.money(cost), 28, {
			Position = UDim2.new(0.5, -150, 0, 40), Size = UDim2.fromOffset(300, 56),
		}, function()
			if can then
				asking = true
				Sound.play('Click')
				Panels.refresh('Rebirth')
			else
				Sound.play('Error')
			end
		end)
	end
end

-- opening the panel again must never start on the question
Panels.onChange(function()
	if Panels.current() ~= 'Rebirth' then
		asking = false
	end
end)
State.on('Cash', function()
	Panels.refresh('Rebirth')
	local view, label = State.View, savings
	if view and label and label.Parent and Panels.current() == 'Rebirth' then
		local cost = Economy.rebirthCost(view.Rebirths)
		if view.Cash < cost then
			label.Text = `You have {Kit.money(view.Cash)} of {Kit.money(cost)}`
		end
	end
end)

local function stamp(): string
	local view = State.View
	if not view then
		return ''
	end
	local cost = Economy.rebirthCost(view.Rebirths)
	local can = view.Cash >= cost
	return `{view.Rebirths} {can} {asking} {#State.myStack() > 0}`
end

Rebirth.def = { Name = 'Rebirth', Title = 'Rebirth', Color = Kit.Rebirth, Height = 350, Build = build, Stamp = stamp }

return Rebirth

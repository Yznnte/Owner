--!strict
--[=[
    @class blueprint Shop
    @description: Panel: the passes and products that exist (Id ~= 0) with plain descriptions.
    The server opens Roblox's own purchase prompt, which shows the price.
]=]

local ReplicatedStorage = game:GetService('ReplicatedStorage')

local Shared = ReplicatedStorage:WaitForChild('Stack', 30)
local Config = require(Shared.Config)

local Kit = require(script.Parent.Kit)
local State = require(script.Parent.Parent.State)
local Sound = require(script.Parent.Parent.Sound)

local Shop = {}

type Offer = { kind: string, key: string, name: string, text: string }

local function offers(): { Offer }
	local list: { Offer } = {}
	for _, key in { 'Steady', 'VIP', 'Night' } do
		local p = Config.Passes[key]
		if p.Id ~= 0 then
			table.insert(list, { kind = 'Pass', key = key, name = p.Name, text = p.Text })
		end
	end
	for _, key in { 'Storm' } do
		local p = Config.Products[key]
		if p.Id ~= 0 then
			table.insert(list, { kind = 'Product', key = key, name = p.Name, text = p.Text })
		end
	end
	return list
end

function Shop.available(): boolean
	return #offers() > 0
end

local function build(body: ScrollingFrame, width: number)
	Kit.list(body, false, 8)
	Kit.pad(body, 3)
	for i, offer in offers() do
		local row = Kit.card(body, { LayoutOrder = i, Size = UDim2.fromOffset(width - 6, 78), BackgroundColor3 = Kit.Soft })
		Kit.label(row, offer.name, 22, {
			Position = UDim2.fromOffset(12, 6), Size = UDim2.new(1, -150, 0, 26), TextXAlignment = Enum.TextXAlignment.Left,
		})
		Kit.label(row, offer.text, 16, {
			Position = UDim2.fromOffset(12, 34), Size = UDim2.new(1, -150, 0, 38), Font = Kit.Body,
			TextXAlignment = Enum.TextXAlignment.Left,
		})
		local view = State.View
		local owned = offer.kind == 'Pass' and view ~= nil and view.Passes[offer.key] == true
		Kit.textButton(row, if owned then Kit.Grey else Kit.Cash, if owned then 'Owned' else 'Buy', 24, {
			Position = UDim2.new(1, -126, 0.5, -26), Size = UDim2.fromOffset(114, 52),
		}, function()
			if not owned then
				Sound.play('Click')
				State.send(offer.kind, offer.key)
			end
		end)
	end
end

local function stamp(): string
	local view = State.View
	local passes: { [string]: boolean } = if view then view.Passes else {}
	return `{passes.Steady} {passes.VIP} {passes.Night}`
end

Shop.def = { Name = 'Shop', Title = 'Shop', Color = Kit.Shop, Height = 340, Build = build, Stamp = stamp }

return Shop

--!strict
--[=[
    @class blueprint Museum
    @description: Panel: the index of all items, one row per zone. Missing ones are '?', owned ones
    show their best variant colour and level stars. A full row pays a bonus.
]=]

local ReplicatedStorage = game:GetService('ReplicatedStorage')

local Shared = ReplicatedStorage:WaitForChild('Stack', 30)
local Config = require(Shared.Config)
local Economy = require(Shared.Economy)
local Items = require(Shared.Items)

local Kit = require(script.Parent.Kit)
local State = require(script.Parent.Parent.State)

local Museum = {}

local GAP, CARD_H = 5, 88

local function card(row: Instance, key: string, width: number, shelf: Economy.Shelf?)
	local c = Kit.card(row, {
		LayoutOrder = select(2, Economy.parse(key)), Size = UDim2.fromOffset(width, CARD_H),
		BackgroundColor3 = Kit.Soft,
	}, 10)
	if not shelf then
		c.BackgroundColor3 = Color3.fromRGB(205, 208, 224)
		Kit.label(c, '?', 40, { TextColor3 = Color3.fromRGB(96, 100, 128) })
		return
	end
	Kit.paint(c, shelf.V)
	local item = Items.List[key]
	Kit.picture(c, key, shelf.V, { Position = UDim2.fromOffset(3, 2), Size = UDim2.new(1, -6, 0, 46) })
	Kit.label(c, item.Name, 12, {
		Position = UDim2.fromOffset(2, 48), Size = UDim2.new(1, -4, 0, 24), Font = Kit.Body,
	})
	local level = Economy.shelfLevel(shelf.N)
	Kit.label(c, string.rep('★', level) .. string.rep('☆', #Config.Museum.Levels - level), 13, {
		Position = UDim2.fromOffset(2, 71), Size = UDim2.new(1, -4, 0, 15), TextColor3 = Color3.fromRGB(230, 130, 0),
		Font = Kit.Body,
	})
end

local function build(body: ScrollingFrame, width: number)
	local view = State.View
	if not view then
		return
	end
	Kit.list(body, false, 8)
	Kit.pad(body, 3)
	local inner = width - 6
	local have = 0
	for _, key in Items.Order do
		if view.Museum[key] then
			have += 1
		end
	end
	Kit.label(body, `{have} of {#Items.Order} found. Every find earns cash forever!`, 17, {
		LayoutOrder = 0, Size = UDim2.fromOffset(inner, 22), Font = Kit.Body,
	})
	local slots = #Config.Slots
	local cardWidth = math.floor((inner - GAP * (slots - 1)) / slots)
	for zone, info in Config.Zones do
		local block = Kit.frame(body, { LayoutOrder = zone, Size = UDim2.fromOffset(inner, CARD_H + 26) })
		local full = true
		for slot = 1, slots do
			full = full and view.Museum[Economy.key(zone, slot)] ~= nil
		end
		local bonus = math.floor(Config.Museum.RowBonus * 100 + 0.5)
		Kit.label(block, info.Name, 20, { Size = UDim2.new(0.5, 0, 0, 22), TextXAlignment = Enum.TextXAlignment.Left })
		Kit.label(block, if full then `✔ Row bonus: +{bonus}% cash` else `Full row: +{bonus}% cash`, 15, {
			Position = UDim2.fromScale(0.5, 0), Size = UDim2.new(0.5, 0, 0, 22), Font = Kit.Body,
			TextColor3 = if full then Kit.Cash else Kit.Grey, TextXAlignment = Enum.TextXAlignment.Right,
		})
		local row = Kit.frame(block, { Position = UDim2.fromOffset(0, 26), Size = UDim2.fromOffset(inner, CARD_H) })
		Kit.list(row, true, GAP)
		for slot = 1, slots do
			local key = Economy.key(zone, slot)
			card(row, key, cardWidth, view.Museum[key])
		end
	end
end

local function stamp(): string
	local view = State.View
	local parts = {}
	for _, key in Items.Order do
		local shelf = view and view.Museum[key]
		if shelf then
			table.insert(parts, key .. shelf.V .. Economy.shelfLevel(shelf.N))
		end
	end
	return table.concat(parts, ',')
end

Museum.def = { Name = 'Museum', Title = 'Museum', Color = Kit.Museum, Height = 520, Build = build, Stamp = stamp }

return Museum

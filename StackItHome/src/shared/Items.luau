--!strict
--[=[
	@class blueprint Items
	@description: The 40 things you can stack on your head. Pure data, one file per zone.
]=]

local ItemKit = require("./ItemKit")
local Farm = require("./ItemsFarm")
local Toy = require("./ItemsToy")
local Candy = require("./ItemsCandy")
local Ice = require("./ItemsIce")
local Moon = require("./ItemsMoon")

export type PartDef = ItemKit.PartDef
export type Item = ItemKit.Item

local Items = {}

Items.List = {} :: { [string]: Item }
Items.Order = {} :: { string }

for zone, drafts in { Farm, Toy, Candy, Ice, Moon } do
	for slot, draft in drafts do
		local key = zone .. '_' .. slot -- the same key as Economy.key and the saved museum
		Items.List[key] = {
			Key = key,
			Name = draft.Name,
			Zone = zone,
			Slot = slot,
			Height = draft.Height,
			Parts = draft.Parts,
		}
		table.insert(Items.Order, key)
	end
end

return Items

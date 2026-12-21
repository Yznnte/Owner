--!strict
--[=[
    @class blueprint Themes
    @description: Colours of the five zones and the landmark builder of each.
]=]

local Kit = require('./Kit')
local Farm = require('./Farm')
local ToyTown = require('./ToyTown')
local CandyLand = require('./CandyLand')
local IcePeaks = require('./IcePeaks')
local MoonBase = require('./MoonBase')

export type Theme = {
	Ground: Kit.Color,
	Patch: Kit.Color,
	Road: Kit.Color,
	Curb: Kit.Color,
	Mark: Kit.Color,
	Fence: Kit.Color,
	Ledge: Kit.Color,
	Earth: Kit.Color,
	Gate: Kit.Color,
	Build: (any, number, number, Kit.Rng) -> (),
}

local Themes: { Theme } = {
	{
		Ground = { 120, 204, 76 },
		Patch = { 144, 218, 88 },
		Road = { 232, 196, 134 },
		Curb = { 250, 232, 190 },
		Mark = { 250, 232, 190 },
		Fence = { 196, 134, 82 },
		Ledge = { 104, 188, 70 },
		Earth = { 164, 116, 80 },
		Gate = { 224, 80, 62 },
		Build = Farm,
	},
	{
		Ground = { 82, 164, 240 },
		Patch = { 108, 184, 248 },
		Road = { 255, 212, 74 },
		Curb = { 240, 86, 76 },
		Mark = { 250, 248, 232 },
		Fence = { 240, 92, 80 },
		Ledge = { 66, 142, 224 },
		Earth = { 58, 100, 184 },
		Gate = { 66, 132, 236 },
		Build = ToyTown,
	},
	{
		Ground = { 255, 162, 204 },
		Patch = { 255, 186, 220 },
		Road = { 250, 222, 168 },
		Curb = { 250, 246, 238 },
		Mark = { 240, 96, 150 },
		Fence = { 244, 92, 148 },
		Ledge = { 244, 138, 190 },
		Earth = { 150, 86, 60 },
		Gate = { 240, 88, 156 },
		Build = CandyLand,
	},
	{
		Ground = { 194, 232, 248 },
		Patch = { 216, 242, 252 },
		Road = { 134, 196, 236 },
		Curb = { 232, 244, 252 },
		Mark = { 232, 244, 252 },
		Fence = { 76, 156, 214 },
		Ledge = { 178, 218, 242 },
		Earth = { 100, 156, 204 },
		Gate = { 66, 178, 232 },
		Build = IcePeaks,
	},
	{
		Ground = { 142, 138, 164 },
		Patch = { 126, 122, 150 },
		Road = { 78, 74, 108 },
		Curb = { 96, 240, 232 },
		Mark = { 96, 240, 232 },
		Fence = { 98, 90, 140 },
		Ledge = { 116, 112, 140 },
		Earth = { 66, 58, 94 },
		Gate = { 130, 92, 224 },
		Build = MoonBase,
	},
}

return Themes

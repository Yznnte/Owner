--!strict
--[=[
	@class blueprint ItemsIce
	@description: Zone 4 loot, slot 1..8 common -> legendary.
]=]

local K = require("./ItemKit")
local box, disc, rod, ball = K.box, K.disc, K.rod, K.ball

local black = { 40, 40, 55 }
local white = { 248, 252, 255 }
local snow, snowBlue = { 232, 244, 255 }, { 186, 220, 250 }
local ice = { 130, 210, 255 }
local red, orange, yellow = { 230, 55, 65 }, { 255, 145, 25 }, { 255, 205, 40 }
local wood, woodDark, steel = { 215, 140, 65 }, { 150, 90, 45 }, { 90, 140, 215 }
local penguin = { 45, 60, 105 }
local mammoth, mammothDark = { 165, 95, 50 }, { 110, 62, 38 }

return {
	K.item("IceCube", "Ice Cube", 2.3, {
		box(0, 0, 0, 2.4, 2.3, 2.3, ice, "TIce"),
		box(-0.15, 0.6, -1.17, 1.1, 0.8, 0.08, orange),
		box(0.6, 0.72, -1.17, 0.55, 0.55, 0.07, orange, nil, { 0, 0, 45 }),
		ball(-0.45, 1.12, -1.21, 0.24, black),
		box(-0.72, 1.55, -1.18, 0.22, 0.75, 0.08, white, "Neon", { 0, 0, -40 }),
		box(-0.38, 1.82, -1.18, 0.16, 0.4, 0.08, white, "Neon", { 0, 0, -40 }),
	}),
	K.item("Sled", "Sled", 1.4, {
		box(-0.9, 0, 0, 0.3, 0.28, 3.3, steel),
		box(0.9, 0, 0, 0.3, 0.28, 3.3, steel),
		box(0, 0.85, 0.15, 2.3, 0.4, 2.9, red, "T"),
		box(-0.55, 1.2, 0.15, 0.35, 0.2, 2.9, yellow, "T"),
		box(0.55, 1.2, 0.15, 0.35, 0.2, 2.9, yellow, "T"),
		box(-0.9, 0.25, 0.15, 0.22, 0.65, 1.9, woodDark),
		box(0.9, 0.25, 0.15, 0.22, 0.65, 1.9, woodDark),
		rod("x", 0, 0.65, -1.55, 2.5, 0.35, wood),
	}),
	K.item("Penguin", "Penguin", 2.65, {
		box(0, 0.25, 0, 1.9, 2.4, 1.6, penguin, "T"),
		box(0, 0.3, -0.82, 1.45, 1.45, 0.1, white),
		box(0, 0.7, 0, 2.6, 0.95, 0.55, penguin, "T"),
		box(0, 0, -0.25, 1.7, 0.3, 1.5, orange),
		box(0, 1.65, -1.0, 0.7, 0.34, 0.5, orange),
		K.eyes(0.42, 2.2, -0.77, 0.6),
	}),
	K.item("Snowman", "Snowman", 3.2, {
		ball(0, 1.0, 0, 2.0, snow, "T"),
		ball(0, 2.2, 0, 1.5, snow, "T"),
		disc(0, 1.6, 0, 1.55, 0.3, red, "T"),
		disc(0, 2.72, 0, 1.6, 0.18, black),
		disc(0, 2.85, 0, 1.05, 0.35, black),
		K.dots(0.27, 2.42, -0.68, 0.26),
		rod("z", 0, 2.14, -0.95, 0.7, 0.28, orange),
		rod("x", 0, 1.3, 0, 3.3, 0.2, woodDark),
	}),
	K.item("Igloo", "Igloo", 2.2, {
		disc(0, 0, 0.15, 3.0, 0.9, snow, "T"),
		disc(0, 0.88, 0.15, 2.8, 0.6, snowBlue, "T"),
		disc(0, 1.46, 0.15, 2.2, 0.45, snow, "T"),
		disc(0, 1.89, 0.15, 1.35, 0.31, snowBlue, "T"),
		box(0, 0.02, -1.3, 1.5, 1.15, 0.85, snowBlue, "T"),
		rod("z", 0, 1.12, -1.3, 0.9, 1.5, snow, "T"),
		box(0, 0.04, -1.73, 0.85, 1.1, 0.1, { 40, 70, 130 }),
	}),
	K.item("PolarBear", "Polar Bear", 2.6, {
		box(0, 0.45, 0.35, 2.7, 1.75, 2.1, snow, "T"),
		box(0, 0, 0.35, 2.3, 0.5, 1.8, snowBlue, "T"),
		box(0, 1.0, -1.05, 1.8, 1.5, 0.95, snow, "T"),
		rod("z", -0.85, 2.3, -1.0, 0.4, 0.6, snowBlue, "T"),
		rod("z", 0.85, 2.3, -1.0, 0.4, 0.6, snowBlue, "T"),
		box(0, 1.1, -1.65, 1.05, 0.65, 0.35, snowBlue),
		ball(0, 1.62, -1.83, 0.42, black),
		K.dots(0.45, 2.03, -1.52, 0.34),
	}),
	K.item("Yeti", "Yeti", 2.95, {
		box(0, 0, -0.15, 2.2, 0.5, 1.7, { 90, 160, 235 }, "T"),
		box(0, 0.45, 0, 2.5, 2.5, 1.9, white, "T"),
		box(0, 0.6, 0, 3.4, 0.8, 0.95, snowBlue, "T"),
		box(0, 1.35, -0.97, 1.95, 1.25, 0.1, { 120, 190, 250 }),
		K.eyes(0.45, 2.15, -1.0, 0.6),
		box(0, 2.3, 0, 3.3, 0.4, 0.5, { 255, 200, 90 }),
	}),
	K.item("Mammoth", "Mammoth", 3.95, {
		box(0, 0.75, 0.2, 3.4, 3.1, 2.5, mammoth, "T"),
		box(0, 0, 0.2, 3.0, 0.8, 2.2, mammothDark, "T"),
		box(0, 2.75, 0.45, 3.55, 1.2, 1.5, red),
		box(0, 1.7, -0.6, 4.4, 1.75, 0.45, mammothDark, "T"),
		box(0, 0.35, -1.35, 0.8, 2.2, 0.65, mammoth, "T"),
		box(-0.95, 1.2, -1.6, 0.55, 0.55, 1.8, white, nil, { 32, 16, 0 }),
		box(0.95, 1.2, -1.6, 0.55, 0.55, 1.8, white, nil, { 32, -16, 0 }),
		K.dots(0.65, 2.9, -1.08, 0.52),
	}),
}

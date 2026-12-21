--!strict
--[=[
	@class blueprint ItemsFarm
	@description: Zone 1 loot, slot 1..8 common -> legendary.
]=]

local K = require("./ItemKit")
local box, disc, rod, ball, wedge = K.box, K.disc, K.rod, K.ball, K.wedge

local black = { 40, 38, 48 }
local white = { 250, 250, 245 }

local hay, strap, straw = { 247, 196, 55 }, { 215, 62, 48 }, { 255, 228, 125 }
local orange, orangeDark, green = { 255, 138, 30 }, { 232, 112, 18 }, { 70, 170, 60 }
local silver, blue = { 205, 216, 232 }, { 55, 125, 230 }
local yellow, red = { 255, 176, 20 }, { 232, 52, 52 }
local pink, pinkDark = { 255, 152, 178 }, { 240, 105, 145 }
local sack, shirt, jeans = { 232, 196, 135 }, { 225, 66, 50 }, { 60, 100, 190 }
local hatBrown = { 140, 88, 45 }
local tractor = { 52, 178, 62 }

return {
	K.item("HayBale", "Hay Bale", 1.6, {
		box(0, 0.03, 0, 2.9, 1.54, 2.1, hay, "T"),
		box(-0.7, 0, 0, 0.3, 1.6, 2.18, strap),
		box(0.7, 0, 0, 0.3, 1.6, 2.18, strap),
		box(-1.52, 0.4, 0, 0.18, 0.75, 1.5, straw, "T"),
		box(1.52, 0.4, 0, 0.18, 0.75, 1.5, straw, "T"),
	}),
	K.item("Pumpkin", "Pumpkin", 2, {
		disc(0, 0, 0, 2.3, 1.75, orange, "T"),
		disc(-0.75, 0.05, 0, 1.55, 1.6, orangeDark, "T"),
		disc(0.75, 0.05, 0, 1.55, 1.6, orangeDark, "T"),
		disc(0, 0.05, 0.7, 1.55, 1.6, orangeDark, "T"),
		disc(0, 0.05, -0.55, 1.55, 1.6, orange, "T"),
		box(0, 1.7, 0, 0.45, 0.3, 0.45, { 130, 90, 40 }),
		box(0.55, 1.73, 0.1, 0.8, 0.14, 0.55, green, nil, { 0, 30, 0 }),
		ball(-0.45, 1.05, -1.3, 0.42, black),
		ball(0.45, 1.05, -1.3, 0.42, black),
	}),
	K.item("MilkCan", "Milk Can", 2.55, {
		disc(0, 0, 0, 2.1, 1.7, silver, "T"),
		disc(0, 0.2, 0, 2.2, 0.25, blue),
		disc(0, 1.25, 0, 2.2, 0.25, blue),
		disc(0, 1.68, 0, 1.35, 0.55, silver, "T"),
		disc(0, 2.2, 0, 1.85, 0.35, silver, "T"),
		box(-1.12, 0.85, 0, 0.3, 0.75, 0.4, blue),
		box(1.12, 0.85, 0, 0.3, 0.75, 0.4, blue),
		rod("z", 0, 0.85, -1.06, 0.12, 0.6, white),
	}),
	K.item("Chicken", "Chicken", 2.35, {
		box(0, 0.3, 0, 2.2, 1.8, 2.0, white, "T"),
		box(0, 0, -0.15, 1.5, 0.32, 1.2, yellow),
		K.eyes(0.52, 1.55, -0.98, 0.72),
		box(0, 0.8, -1.18, 0.72, 0.4, 0.5, yellow),
		box(0, 2.07, -0.15, 0.55, 0.28, 1.35, red),
		wedge(0, 0.9, 1.3, 1.4, 1.2, 0.65, 180, white, "T"),
	}),
	K.item("Pig", "Pig", 2.55, {
		box(0, 0, 0, 2.7, 2.2, 2.4, pink, "T"),
		rod("z", 0, 1.05, -1.35, 0.4, 1.15, pinkDark, "T"),
		box(-0.23, 0.9, -1.57, 0.2, 0.32, 0.06, { 130, 45, 75 }),
		box(0.23, 0.9, -1.57, 0.2, 0.32, 0.06, { 130, 45, 75 }),
		K.dots(0.72, 1.68, -1.19, 0.46),
		rod("z", 0, 1.1, 1.34, 0.3, 0.55, pinkDark, "T"),
		wedge(-0.95, 2.15, -0.85, 0.75, 0.4, 0.45, 0, pinkDark, "T"),
		wedge(0.95, 2.15, -0.85, 0.75, 0.4, 0.45, 0, pinkDark, "T"),
	}),
	K.item("Scarecrow", "Scarecrow", 3.1, {
		box(0, 0, 0, 1.2, 0.65, 0.8, jeans),
		box(0, 0.63, 0, 1.6, 1.05, 1.0, shirt, "T"),
		box(0, 1.18, 0, 2.9, 0.42, 0.45, shirt, "T"),
		box(0, 1.14, 0, 3.4, 0.5, 0.35, straw),
		box(0, 1.66, 0, 1.3, 0.95, 1.1, sack),
		K.dots(0.32, 2.2, -0.57, 0.34),
		disc(0, 2.5, 0, 2.2, 0.2, hatBrown),
		disc(0, 2.68, 0, 1.25, 0.42, hatBrown),
	}),
	K.item("Cow", "Cow", 2.6, {
		box(0, 0.5, 0.35, 2.7, 1.8, 2.2, white, "T"),
		box(-0.95, 0, 0.35, 0.65, 0.55, 1.9, black),
		box(0.95, 0, 0.35, 0.65, 0.55, 1.9, black),
		box(0.55, 1.25, 0.65, 1.7, 1.11, 1.1, black),
		box(0, 1.15, -1.1, 1.75, 1.45, 0.85, white, "T"),
		box(0, 1.05, -1.58, 1.9, 0.65, 0.35, pink),
		K.dots(0.45, 2.05, -1.56, 0.4),
		box(0, 2.25, -0.95, 2.5, 0.26, 0.3, { 255, 205, 90 }),
	}),
	K.item("Tractor", "Tractor", 3.9, {
		rod("x", -1.65, 1.25, 0.85, 0.85, 2.5, black),
		rod("x", 1.65, 1.25, 0.85, 0.85, 2.5, black),
		rod("x", 0, 1.25, 0.85, 4.3, 1.05, { 255, 210, 40 }),
		rod("x", 0, 0.7, -1.3, 2.9, 1.4, black),
		box(0, 0.9, -0.3, 2.2, 1.3, 3.3, tractor, "T"),
		box(0, 2.18, 0.65, 2.0, 1.4, 1.6, { 150, 220, 255 }),
		box(0, 3.55, 0.65, 2.7, 0.35, 2.3, tractor, "T"),
		disc(-0.55, 2.15, -1.2, 0.5, 1.5, { 90, 90, 105 }),
		box(0, 1.35, -1.98, 1.7, 0.45, 0.12, { 255, 245, 150 }, "Neon"),
	}),
}

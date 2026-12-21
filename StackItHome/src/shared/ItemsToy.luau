--!strict
--[=[
	@class blueprint ItemsToy
	@description: Zone 2 loot, slot 1..8 common -> legendary.
]=]

local K = require("./ItemKit")
local box, disc, rod, ball, wedge = K.box, K.disc, K.rod, K.ball, K.wedge

local black = { 40, 38, 48 }
local white = { 250, 250, 245 }
local red, blue, yellow, green = { 232, 52, 52 }, { 45, 130, 240 }, { 255, 214, 30 }, { 60, 190, 80 }
local orange, purple = { 255, 135, 25 }, { 150, 80, 220 }
local bear, tan = { 176, 112, 62 }, { 240, 205, 150 }
local metal, metalDark = { 170, 190, 215 }, { 95, 105, 135 }
local cyan = { 60, 245, 255 }

return {
	K.item("ToyBlock", "Toy Block", 2.3, {
		box(0, 0, 0, 2.3, 2.26, 2.3, red, "T"),
		box(0, 0.33, -1.16, 1.65, 1.65, 0.08, yellow, "T"),
		box(-0.3, 0.55, -1.24, 0.26, 1.25, 0.08, blue, nil, { 0, 0, -20 }),
		box(0.3, 0.55, -1.24, 0.26, 1.25, 0.08, blue, nil, { 0, 0, 20 }),
		box(0, 0.88, -1.23, 0.6, 0.22, 0.08, blue),
		box(-1.16, 0.33, 0, 0.08, 1.65, 1.65, blue, "T"),
		box(1.16, 0.33, 0, 0.08, 1.65, 1.65, green, "T"),
		box(0, 2.22, 0, 1.65, 0.08, 1.65, yellow, "T"),
	}),
	K.item("Drum", "Drum", 1.65, {
		disc(0, 0.1, 0, 2.6, 1.35, red, "T"),
		disc(0, 0, 0, 2.85, 0.26, yellow, "T"),
		disc(0, 1.35, 0, 2.85, 0.26, yellow, "T"),
		disc(0, 1.5, 0, 2.45, 0.15, white),
		box(-0.7, 0.22, -1.24, 0.16, 1.2, 0.16, white, nil, { 0, 0, 32 }),
		box(-0.12, 0.22, -1.32, 0.16, 1.2, 0.16, white, nil, { 0, 0, -32 }),
		box(0.48, 0.22, -1.27, 0.16, 1.2, 0.16, white, nil, { 0, 0, 32 }),
		box(0.95, 0.22, -0.98, 0.16, 1.2, 0.16, white, nil, { 0, 0, -20 }),
	}),
	K.item("RubberDuck", "Rubber Duck", 2.5, {
		box(0, 0, 0.2, 2.3, 1.25, 2.6, yellow, "T"),
		box(0, 1.2, -0.4, 1.75, 1.3, 1.5, yellow, "T"),
		box(0, 1.35, -1.35, 1.15, 0.35, 0.65, orange),
		K.eyes(0.42, 2.05, -1.12, 0.62),
		wedge(0, 1.23, 1.2, 1.5, 0.65, 0.6, 180, yellow, "T"),
	}),
	K.item("RaceCar", "Race Car", 1.95, {
		box(0, 0.4, 0.05, 2.0, 0.75, 3.15, red, "T"),
		box(0, 1.12, 0.2, 1.6, 0.66, 1.4, { 140, 215, 255 }),
		box(0, 1.75, 0.2, 1.75, 0.2, 1.55, red, "T"),
		rod("x", 0, 0.55, -1.0, 2.7, 1.1, black),
		rod("x", 0, 0.55, 1.0, 2.7, 1.1, black),
		rod("x", 0, 0.55, -1.0, 2.76, 0.5, white),
		rod("x", 0, 0.55, 1.0, 2.76, 0.5, white),
		box(0, 1.14, -1.1, 0.55, 0.08, 1.1, white),
		box(0, 1.3, 1.52, 2.4, 0.2, 0.45, yellow, "T"),
	}),
	K.item("TeddyBear", "Teddy Bear", 2.95, {
		box(0, 0, 0.15, 1.8, 1.5, 1.4, bear, "T"),
		rod("x", 0, 0.55, -0.15, 2.75, 0.75, tan, "T"),
		box(0, 1.4, 0, 2.2, 1.55, 1.6, bear, "T"),
		rod("z", -1.1, 2.45, 0, 0.45, 0.95, bear, "T"),
		rod("z", 1.1, 2.45, 0, 0.45, 0.95, bear, "T"),
		box(0, 1.5, -0.9, 1.05, 0.65, 0.3, tan),
		ball(0, 2.0, -1.08, 0.36, black),
		K.dots(0.55, 2.4, -0.8, 0.36),
	}),
	K.item("SurpriseBox", "Surprise Box", 3.2, {
		box(0, 0, 0, 2.2, 1.5, 2.2, purple, "T"),
		box(0, 0.35, -1.12, 0.8, 0.8, 0.08, yellow, "T", { 0, 0, 45 }),
		disc(0, 1.45, 0, 1.3, 0.3, red, "T"),
		ball(0, 2.3, 0, 1.45, white),
		K.dots(0.3, 2.45, -0.68, 0.26),
		ball(0, 2.15, -0.74, 0.4, red),
		disc(0, 2.8, 0, 1.7, 0.18, green, "T"),
		disc(0, 2.96, 0, 1.0, 0.24, yellow, "T"),
	}),
	K.item("Robot", "Robot", 2.95, {
		box(-0.55, 0, 0, 0.7, 0.65, 1.0, metalDark),
		box(0.55, 0, 0, 0.7, 0.65, 1.0, metalDark),
		box(0, 0.6, 0, 2.1, 1.3, 1.4, metal, "T"),
		box(-1.3, 0.7, 0, 0.45, 1.15, 0.6, red, "T"),
		box(1.3, 0.7, 0, 0.45, 1.15, 0.6, red, "T"),
		box(0, 1.88, 0, 1.8, 1.07, 1.4, metal, "T"),
		box(-0.4, 2.2, -0.73, 0.5, 0.45, 0.1, cyan, "Neon"),
		box(0.4, 2.2, -0.73, 0.5, 0.45, 0.1, cyan, "Neon"),
		box(0, 0.9, -0.73, 1.1, 0.65, 0.1, yellow),
	}),
	K.item("ToyTrain", "Toy Train", 3.75, {
		rod("z", -1.3, 0.65, 0, 2.7, 1.3, black),
		rod("z", 1.3, 0.65, 0, 2.7, 1.3, black),
		box(0, 0.75, 0, 4.4, 0.45, 2.2, yellow, "T"),
		rod("x", -0.8, 2.0, 0, 2.6, 1.75, blue, "T"),
		box(1.25, 1.18, 0, 1.7, 2.22, 2.1, red, "T"),
		box(1.2, 3.38, 0, 1.95, 0.37, 2.5, yellow, "T"),
		box(1.25, 2.2, 0, 1.05, 0.85, 2.16, { 160, 230, 255 }),
		disc(-1.35, 2.7, 0, 0.65, 0.7, black),
		disc(-1.35, 3.35, 0, 1.15, 0.4, red, "T"),
	}),
}

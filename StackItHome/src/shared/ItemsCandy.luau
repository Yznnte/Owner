--!strict
--[=[
	@class blueprint ItemsCandy
	@description: Zone 3 loot, slot 1..8 common -> legendary.
]=]

local K = require("./ItemKit")
local box, disc, ball, wedge = K.box, K.disc, K.ball, K.wedge

local white = { 255, 250, 242 }
local cream = { 255, 240, 205 }
local dough, cookie, choco = { 232, 165, 85 }, { 214, 150, 75 }, { 110, 62, 38 }
local chocoLight = { 150, 88, 52 }
local pink, red, blue = { 255, 115, 180 }, { 232, 45, 65 }, { 65, 170, 250 }
local yellow, lime, mint = { 255, 215, 45 }, { 110, 215, 55 }, { 110, 230, 200 }
local ginger = { 188, 112, 52 }

return {
	K.item("Cookie", "Cookie", 1.3, {
		disc(0, 0, 0, 3.0, 1.15, cookie, "T"),
		box(-0.65, 1.08, -0.5, 0.65, 0.22, 0.6, choco, "T", { 0, 20, 0 }),
		box(0.7, 1.08, -0.2, 0.55, 0.22, 0.65, choco, "T", { 0, -30, 0 }),
		box(-0.2, 1.08, 0.7, 0.65, 0.22, 0.55, choco, "T", { 0, 45, 0 }),
		box(0.2, 0.45, -1.48, 0.55, 0.45, 0.2, choco, "T"),
		box(-0.85, 0.2, -1.21, 0.45, 0.4, 0.2, choco, "T", { 0, 35, 0 }),
		box(0.95, 0.5, -1.12, 0.45, 0.4, 0.2, choco, "T", { 0, -40, 0 }),
	}),
	K.item("Donut", "Donut", 1.6, {
		disc(0, 0, 0, 3.1, 1.0, dough, "T"),
		disc(0, 0.85, 0, 2.95, 0.6, pink, "T"),
		disc(0, 1.4, 0, 1.15, 0.08, { 150, 90, 45 }),
		box(-0.9, 1.4, -0.2, 0.2, 0.2, 0.6, yellow, nil, { 0, 30, 0 }),
		box(0.85, 1.4, 0.3, 0.2, 0.2, 0.6, blue, nil, { 0, -35, 0 }),
		box(0.2, 1.4, -0.95, 0.6, 0.2, 0.2, white, nil, { 0, 15, 0 }),
		box(-0.25, 1.4, 0.95, 0.6, 0.2, 0.2, lime, nil, { 0, -20, 0 }),
		box(-0.55, 0.9, -1.45, 0.65, 0.4, 0.2, pink, "T", { 0, 20, 0 }),
		box(0.6, 0.65, -1.43, 0.55, 0.65, 0.2, pink, "T", { 0, -22, 0 }),
	}),
	K.item("ChocoBar", "Choco Bar", 1.2, {
		box(0, 0.03, -0.2, 2.3, 0.82, 3.0, choco),
		box(-0.55, 0.83, -1.2, 0.92, 0.37, 0.82, chocoLight),
		box(0.55, 0.83, -1.2, 0.92, 0.37, 0.82, chocoLight),
		box(-0.55, 0.83, -0.25, 0.92, 0.37, 0.82, chocoLight),
		box(0.55, 0.83, -0.25, 0.92, 0.37, 0.82, chocoLight),
		box(0, 0, 0.95, 2.5, 1.18, 1.45, red, "T"),
		box(0, 1.1, 0.95, 2.56, 0.1, 0.65, yellow, "T"),
		box(0, 0.02, 0.2, 2.56, 1.165, 0.15, { 215, 230, 245 }, "Foil"),
	}),
	K.item("Cupcake", "Cupcake", 3.0, {
		disc(0, 0, 0, 2.1, 1.15, blue, "T"),
		box(-0.45, 0.05, -0.98, 0.22, 1.0, 0.16, white, nil, { 0, 25, 0 }),
		box(0.45, 0.05, -0.98, 0.22, 1.0, 0.16, white, nil, { 0, -25, 0 }),
		box(0, 0.05, -1.05, 0.22, 1.0, 0.1, white),
		disc(0, 1.05, 0, 2.8, 0.6, pink, "T"),
		disc(0, 1.6, 0, 2.15, 0.5, cream, "T"),
		disc(0, 2.05, 0, 1.45, 0.45, pink, "T"),
		ball(0, 2.65, 0, 0.7, red),
	}),
	K.item("GummyFrog", "Gummy Frog", 2.35, {
		box(0, 0.15, 0, 2.6, 1.35, 2.2, lime, "T"),
		box(-1.2, 0, -0.55, 0.85, 0.45, 1.4, mint, "T"),
		box(1.2, 0, -0.55, 0.85, 0.45, 1.4, mint, "T"),
		K.eyes(0.72, 1.82, -0.5, 1.05),
		box(0, 0.62, -1.12, 1.6, 0.22, 0.08, { 70, 110, 40 }),
	}),
	K.item("GumballMachine", "Gumball Machine", 3.2, {
		disc(0, 0, 0, 2.3, 0.3, red, "T"),
		disc(0, 0.25, 0, 1.75, 0.8, red, "T"),
		ball(0, 2.0, 0, 2.3, { 185, 235, 255 }),
		ball(-0.5, 1.65, -0.8, 0.75, yellow),
		ball(0.48, 1.75, -0.82, 0.75, pink),
		ball(-0.05, 2.35, -0.83, 0.75, lime),
		ball(0.82, 2.35, -0.38, 0.7, blue),
		disc(0, 2.95, 0, 1.45, 0.25, red, "T"),
		box(0, 0.4, -0.9, 0.55, 0.45, 0.12, { 200, 210, 225 }, "Metal"),
	}),
	K.item("GingerHouse", "Ginger House", 2.9, {
		box(0, 0, 0, 2.6, 1.65, 2.3, ginger, "T"),
		wedge(-1.15, 1.63, 0, 2.6, 1.1, 1.0, 90, pink, "T"),
		wedge(1.15, 1.63, 0, 2.6, 1.1, 1.0, -90, pink, "T"),
		box(0, 1.63, 0, 1.3, 1.1, 2.5, ginger, "T"),
		box(0, 2.7, 0, 1.55, 0.2, 2.7, white),
		box(0, 0.02, -1.18, 0.7, 1.1, 0.1, choco),
		box(-0.82, 0.55, -1.18, 0.55, 0.55, 0.1, yellow, "Neon"),
		box(0.82, 0.55, -1.18, 0.55, 0.55, 0.1, yellow, "Neon"),
		ball(0, 2.0, -1.3, 0.65, lime),
	}),
	K.item("PartyCake", "Party Cake", 4.0, {
		disc(0, 0, 0, 4.25, 1.2, cream, "T"),
		disc(0, 0.95, 0, 4.4, 0.4, pink, "T"),
		disc(0, 1.33, 0, 3.15, 0.95, cream, "T"),
		disc(0, 2.05, 0, 3.3, 0.35, blue, "T"),
		disc(0, 2.38, 0, 2.1, 0.7, cream, "T"),
		disc(0, 2.9, 0, 2.25, 0.3, pink, "T"),
		disc(0, 3.15, 0, 0.45, 0.4, yellow),
		ball(0, 3.75, 0, 0.5, { 255, 150, 30 }, "Neon"),
		ball(0, 1.75, -1.6, 0.6, red),
	}),
}

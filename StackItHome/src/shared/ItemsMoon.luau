--!strict
--[=[
	@class blueprint ItemsMoon
	@description: Zone 5 loot, slot 1..8 common -> legendary.
]=]

local K = require("./ItemKit")
local box, disc, rod, ball, wedge = K.box, K.disc, K.rod, K.ball, K.wedge

local black = { 30, 30, 45 }
local white = { 245, 248, 255 }
local rock, rockLight, rockDark = { 160, 165, 188 }, { 192, 196, 214 }, { 105, 108, 135 }
local cheese, cheeseDark = { 255, 214, 50 }, { 225, 160, 20 }
local red, orange, yellow = { 235, 55, 65 }, { 255, 140, 30 }, { 255, 205, 45 }
local blue, silver = { 50, 90, 210 }, { 190, 205, 228 }
local alien, alienDark = { 125, 230, 70 }, { 80, 180, 55 }
local neonGreen, neonPink, neonCyan = { 120, 255, 120 }, { 255, 90, 200 }, { 70, 240, 255 }

return {
	K.item("MoonRock", "Moon Rock", 1.75, {
		box(0, 0, 0, 2.5, 1.5, 2.1, rock, "T"),
		box(-0.65, 0.02, 0.1, 1.2, 1.15, 1.8, rockDark, "T", { 0, 28, 0 }),
		box(0.6, 0.04, -0.1, 1.3, 1.0, 1.6, rock, "T", { 0, -32, 0 }),
		box(0.05, 1.4, 0.05, 1.8, 0.35, 1.6, rockLight, "T", { 0, 12, 0 }),
		rod("z", -0.35, 0.95, -1.06, 0.12, 0.75, rockDark),
		rod("z", 0.55, 0.45, -1.11, 0.12, 0.45, rockDark),
		box(0.95, 0.58, -1.0, 0.55, 0.95, 0.55, neonGreen, "Neon", { -12, 35, -18 }),
	}),
	K.item("MoonCheese", "Moon Cheese", 1.6, {
		box(0, 0, 0, 2.9, 1.6, 2.4, cheese, "T"),
		rod("z", -0.75, 0.95, -1.2, 0.08, 0.8, cheeseDark),
		rod("z", 0.55, 0.5, -1.2, 0.08, 0.6, cheeseDark),
		rod("z", 0.85, 1.2, -1.2, 0.08, 0.4, cheeseDark),
		rod("x", 1.45, 0.75, -0.2, 0.08, 0.75, cheeseDark),
		rod("x", -1.45, 0.65, 0.3, 0.08, 0.65, cheeseDark),
		rod("z", -0.3, 0.6, 1.2, 0.08, 0.7, cheeseDark),
	}),
	K.item("SpaceHelmet", "Space Helmet", 2.75, {
		disc(0, 0, 0, 2.3, 0.45, orange, "T"),
		ball(0, 1.45, 0, 2.5, white, "T"),
		box(0, 0.95, -1.1, 1.75, 1.1, 0.4, { 35, 50, 110 }, "Glass"),
		box(-0.45, 1.55, -1.33, 0.22, 0.45, 0.08, neonCyan, "Neon", { 0, 0, -35 }),
		rod("x", 0, 1.4, 0, 2.85, 0.85, orange, "T"),
		disc(0, 2.55, 0, 1.0, 0.2, orange, "T"),
	}),
	K.item("Satellite", "Satellite", 1.95, {
		box(0, 0, 0, 1.25, 1.75, 1.25, yellow, "TFoil"),
		box(-1.18, 0.1, 0, 1.0, 1.55, 0.18, blue, "T"),
		box(1.18, 0.1, 0, 1.0, 1.55, 0.18, blue, "T"),
		box(0, 0.88, 0, 3.4, 0.18, 0.12, silver),
		rod("z", 0, 0.85, -0.72, 0.2, 1.15, white),
		ball(0, 0.85, -0.93, 0.35, red),
		box(0, 1.72, 0, 1.5, 0.23, 1.5, silver),
	}),
	K.item("Alien", "Alien", 2.4, {
		box(0, 0, 0, 1.4, 0.85, 1.1, alienDark, "T"),
		box(0, 0.8, 0, 2.3, 1.6, 1.7, alien, "T"),
		K.dots(0.55, 1.55, -0.72, 0.82),
		ball(-0.42, 1.75, -1.1, 0.2, white),
		ball(0.68, 1.75, -1.1, 0.2, white),
		rod("x", 0, 2.1, 0, 2.9, 0.2, alienDark),
		ball(-1.45, 2.15, 0, 0.5, neonPink, "Neon"),
		ball(1.45, 2.15, 0, 0.5, neonPink, "Neon"),
	}),
	K.item("MoonBuggy", "Moon Buggy", 2.55, {
		box(0, 0.55, 0, 2.0, 0.55, 3.1, orange, "T"),
		rod("x", -1.25, 0.6, -1.05, 0.6, 1.2, black),
		rod("x", 1.25, 0.6, -1.05, 0.6, 1.2, black),
		rod("x", -1.25, 0.6, 1.05, 0.6, 1.2, black),
		rod("x", 1.25, 0.6, 1.05, 0.6, 1.2, black),
		box(0, 1.05, 0.55, 1.4, 0.8, 0.9, white, "T"),
		box(0, 1.75, 0.65, 0.22, 0.6, 0.22, silver),
		disc(0, 2.33, 0.65, 1.7, 0.22, yellow, "TFoil"),
		box(0, 0.7, -1.58, 1.3, 0.3, 0.1, neonCyan, "Neon"),
	}),
	K.item("Ufo", "UFO", 2.4, {
		disc(0, 0, 0, 2.0, 0.45, rockDark),
		disc(0, 0.4, 0, 3.1, 0.55, silver, "T"),
		disc(0, 0.9, 0, 2.4, 0.3, blue, "T"),
		ball(0, 1.55, 0, 1.7, neonGreen, "Glass"),
		ball(0, 0.67, -1.45, 0.5, yellow, "Neon"),
		ball(-1.4, 0.67, -0.8, 0.5, neonPink, "Neon"),
		ball(1.4, 0.67, -0.8, 0.5, neonPink, "Neon"),
		ball(0, 0.67, 1.45, 0.5, neonCyan, "Neon"),
	}),
	K.item("Rocket", "Rocket", 4.0, {
		disc(0, 0, 0, 1.7, 0.75, orange, "Neon"),
		disc(0, 0.7, 0, 2.2, 2.4, white, "T"),
		disc(0, 3.05, 0, 1.7, 0.55, red, "T"),
		disc(0, 3.55, 0, 1.0, 0.45, red, "T"),
		rod("z", 0, 2.25, -1.08, 0.2, 1.25, neonCyan),
		wedge(-1.6, 0, 0, 0.45, 2.0, 1.2, 90, red, "T"),
		wedge(1.6, 0, 0, 0.45, 2.0, 1.2, -90, red, "T"),
		wedge(0, 0, -1.6, 0.45, 1.6, 1.2, 0, red, "T"),
		wedge(0, 0, 1.6, 0.45, 1.6, 1.2, 180, red, "T"),
	}),
}

--!strict
--[=[
    @class blueprint Config
    @description: Every number of the game in one place. Pure data, no Roblox services.

    Layout of the world (studs, y = 0 is the walkable ground):
      plaza around (0, 0, 0), eight plots on an arc behind it (towards -Z),
      the road runs along +Z through five zones with a connector (hazard) before each next zone.
]=]

local Config = {}

Config.Version = 1

-- ZONES ----------------------------------------------------------------------------------------
Config.ZoneWidth = 120
Config.RoadWidth = 34
export type Zone = { Name: string, Z0: number, Z1: number, Cost: number, Value: number, Spawn: number }
Config.Zones = {
	{ Name = 'Farm', Z0 = 80, Z1 = 180, Cost = 0, Value = 5, Spawn = 42 },
	{ Name = 'Toy Town', Z0 = 230, Z1 = 330, Cost = 750, Value = 22, Spawn = 40 },
	{ Name = 'Candy Land', Z0 = 380, Z1 = 480, Cost = 15000, Value = 110, Spawn = 40 },
	{ Name = 'Ice Peaks', Z0 = 530, Z1 = 630, Cost = 400000, Value = 600, Spawn = 40 },
	{ Name = 'Moon Base', Z0 = 680, Z1 = 780, Cost = 9000000, Value = 3500, Spawn = 40 },
} :: { Zone }
Config.PlazaRadius = 78
Config.SafeZ = 62 -- south of this line nobody can be bonked

-- HAZARDS: axis-aligned boxes on the ground. Bump = one jolt when you walk over it,
-- Wind = constant push on the tower while inside (Push = lean acceleration, along X).
export type Hazard = { Kind: string, X0: number, X1: number, Z0: number, Z1: number, Push: number }
Config.Hazards = {
	{ Kind = 'Bump', X0 = -17, X1 = 17, Z0 = 192, Z1 = 194, Push = 0.5 },
	{ Kind = 'Bump', X0 = -17, X1 = 17, Z0 = 204, Z1 = 206, Push = 0.5 },
	{ Kind = 'Bump', X0 = -17, X1 = 17, Z0 = 216, Z1 = 218, Push = 0.5 },
	{ Kind = 'Wind', X0 = -17, X1 = 17, Z0 = 488, Z1 = 500, Push = 1.1 },
	{ Kind = 'Wind', X0 = -17, X1 = 17, Z0 = 510, Z1 = 522, Push = -1.1 },
	{ Kind = 'Bump', X0 = -9, X1 = 9, Z0 = 642, Z1 = 644, Push = 0.6 },
	{ Kind = 'Wind', X0 = -9, X1 = 9, Z0 = 650, Z1 = 664, Push = 1.3 },
	{ Kind = 'Bump', X0 = -9, X1 = 9, Z0 = 670, Z1 = 672, Push = 0.6 },
} :: { Hazard }
-- narrow bridges (deck width); left and right of them is a pit: falling in spills the stack
Config.Bridges = {
	{ Z0 = 330, Z1 = 380, Width = 12 },
	{ Z0 = 630, Z1 = 680, Width = 18 },
}
Config.PitY = -14 -- below this height the server puts you back on the road

-- LOOT -----------------------------------------------------------------------------------------
-- slot 1..8 of every zone: common -> legendary
Config.Slots = {
	{ Weight = 30, Mult = 1 },
	{ Weight = 22, Mult = 1.2 },
	{ Weight = 16, Mult = 1.5 },
	{ Weight = 12, Mult = 2 },
	{ Weight = 9, Mult = 3 },
	{ Weight = 6, Mult = 5 },
	{ Weight = 3.5, Mult = 10 },
	{ Weight = 1.5, Mult = 25 },
}
export type Variant = { Id: string, Name: string, Chance: number, Mult: number }
Config.Variants = { -- Chance is checked from the last to the first; Normal is what is left
	{ Id = 'N', Name = '', Chance = 1, Mult = 1 },
	{ Id = 'S', Name = 'Shiny', Chance = 1 / 20, Mult = 3 },
	{ Id = 'G', Name = 'Golden', Chance = 1 / 120, Mult = 10 },
	{ Id = 'R', Name = 'Rainbow', Chance = 1 / 800, Mult = 50 },
} :: { Variant }
Config.RespawnTime = 5 -- seconds until a taken item comes back somewhere in its zone
Config.PlazaLoot = { Count = 16, Radius = 62 } -- farm loot right between the plots: the first item is seconds away
Config.LootX = 48 -- loot lies between -48 and 48
Config.PadRadius = 9
Config.PickupGap = 0.11 -- seconds between two items flying onto one head
Config.MaxStack = 150
Config.Spill = { OwnerTime = 3, Life = 25, Radius = 11, Max = 60 }

-- BALANCE (see Shared.Balance) -------------------------------------------------------------------
Config.Balance = {
	Stiff = 9,
	Damp = 1.5,
	Gain = 0.1, -- how much a change of walking speed kicks the tower
	Noise = 0.3,
	Speed = 22, -- walking speeds are scaled to this, so faster boots never make the tower harder
	Smooth = 0.16, -- s, low-pass on the walking velocity
	Limit = 1, -- lean at which the tower falls
	ServerLimit = 1.6, -- the server's own copy may lean this far before it stops believing the client
	Bonk = 0.95,
	SlowMax = 0.28, -- part of the walking speed a full tower costs
}

-- PLAYER ---------------------------------------------------------------------------------------
export type Track = { Name: string, Icon: string, Cost: number, Growth: number, Max: number, Base: number, Step: number }
Config.Upgrades = {
	Balance = { Name = 'Balance', Icon = '⚖️', Cost = 20, Growth = 1.265, Max = 60, Base = 8, Step = 1.5 },
	Boots = { Name = 'Speed', Icon = '👟', Cost = 45, Growth = 1.5, Max = 25, Base = 24, Step = 0.6 },
	Magnet = { Name = 'Magnet', Icon = '🧲', Cost = 60, Growth = 1.6, Max = 20, Base = 6, Step = 0.5 },
} :: { [string]: Track }
Config.UpgradeOrder = { 'Balance', 'Boots', 'Magnet' }
Config.StackBonus = 0.03 -- every item above the first makes the whole delivery 3 % better

-- MUSEUM: every item you ever brought home stands on your trophy stand and earns
Config.Museum = {
	Rate = 0.012, -- part of the item's value per second
	Levels = { 1, 5, 20, 75, 250 }, -- deliveries needed for level 1..5
	RowBonus = 0.1, -- a complete zone row: +10 % cash for everything
	OfflineRate = 0.1,
	OfflineHours = 8,
}

Config.Rebirth = { Cost = 150000000, Growth = 4, Bonus = 0.5, Balance = 2 }

-- FRIENDS --------------------------------------------------------------------------------------
Config.Friends = { Bonus = 0.1, Max = 3 } -- +10 % cash for every friend on the same server
Config.Ride = { Reach = 12, Bonus = 0.25, Share = 0.25, MinStack = 3, Weight = 1 } -- Weight in items
Config.Bonk = { Reach = 9, Cooldown = 3, Protect = 180, MinStack = 5 }

-- EVENTS ---------------------------------------------------------------------------------------
Config.Storm = { Every = 240, Length = 35, SpawnMult = 2, Luck = 5 }
Config.Wanted = { Every = 300, Mult = 3 }
Config.Daily = { Hours = 20, Minutes = 4 } -- the gift is worth four minutes of your best delivery

-- SHOP: ids are 0 until the owner creates them on create.roblox.com; an id of 0 hides the button
export type Offer = { Id: number, Name: string, Text: string }
Config.Passes = {
	Steady = { Id = 0, Name = 'Steady Hands', Text = '+25% balance, forever' },
	VIP = { Id = 0, Name = 'VIP', Text = 'Gold name, sparkle trail, golden trophy stand' },
	Night = { Id = 0, Name = 'Night Shift', Text = 'Museum earns up to 24 h while you are away' },
} :: { [string]: Offer }
Config.Products = {
	Storm = { Id = 0, Name = 'Loot Storm', Text = '35 seconds of falling loot for the WHOLE server' },
} :: { [string]: Offer }

Config.Plots = 8
Config.PlotRadius = 128 -- distance plaza centre -> plot pad
Config.PlotArc = 200 -- degrees covered by the eight plots, centred on -Z

return Config

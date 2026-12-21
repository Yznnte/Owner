# STACK IT HOME! - build spec (contract between modules)

**One line:** Pile loot on your head, get the wobbling tower home before it falls, show it off.
**Verb:** stack. **Loop:** walk into loot -> it flies onto your head -> the higher, the more every item pays (+3 % each) but the
tower wobbles -> reach your pad -> every item pops into cash, new ones stand on your trophy stand and earn forever -> better balance,
next zone with 5x better loot and a longer, nastier way home.
**Clip:** the tower tips over in front of your home, 40 items roll across the street, everyone runs for them - and the friend who sat on top flies off.

**NOT in this game:** stealing things that are already home, paid random items, paid rescue/continue, limited-time pressure, trading,
fusion, combat, story, third-party characters.

## Rules for all code
- Luau, `--!strict`, tabs, single quotes, docstrings `--[=[ @class blueprint X ... ]=]`. English comments, short, say why.
- **No module over 500 lines.** Split instead.
- Everything a player reads is simple English (Roblox translates), few words, readable for an 8-year-old.
- Never `WaitForChild` without a timeout. Never trust the client: positions, prices, stacks are checked on the server.
- No asset ids except `rbxasset://` built-ins and official Roblox/APM sounds in `Sound.luau`. No free models, no HttpService.
- Phone first: one thumb, big buttons, nothing important under the thumbstick (bottom left) or jump button (bottom right).
- Pure modules (`Config`, `Balance`, `Economy`, `Items`) use no Roblox service, only `require('./X')`.
- Read `src/shared/*.luau` first; all numbers come from `Config`, never hard-code them a second time.

## Tree
- `ReplicatedStorage.Stack` = `src/shared`: Config, Balance, Economy, Net, Items, ItemModels
- `ServerScriptService.Stack` = `src/server`: Main.server.luau, Data, Loot, Carry, Plots, Social, Shop, Events, Funnel
- `StarterPlayer.StarterPlayerScripts.Stack` = `src/client`: Main.client.luau, State, Towers, LootView, Stands, Camera, Ride, Hazards, Fx, Sound, Guide, UI/*
- `Workspace.StackWorld` = built once by `tools/world/*` (Lune, saved into the .rbxl as normal Parts, editable in Studio)

## Items (`src/shared/Items.luau`, pure)
`Items.List: { [key]: Item }`, `Items.Order: { key }` (40 keys, zone by zone, slot 1..8 common -> legendary)
`Item = { Key: string, Name: string, Zone: number, Slot: number, Height: number, Parts: { PartDef } }`
`PartDef = { Shape: 'Block'|'Ball'|'Cylinder'|'Wedge', Size: {x,y,z}, Pos: {x,y,z}, Rot: {x,y,z}? (degrees), Color: {r,g,b} 0-255,
 Material: string? (Enum.Material name, default 'SmoothPlastic'), Tint: boolean? (true = main colour, recoloured by Shiny/Golden/Rainbow) }`
Origin = centre of the bottom face; the item occupies y 0..Height; next item sits at y = Height. Cylinder axis = local X like in Roblox.

## ItemModels (`src/shared/ItemModels.luau`)
`ItemModels.build(key, variant, scale?) -> Model` anchored, no collision/touch/query, no shadows on small parts, PrimaryPart = invisible
`Root` part (size 0.2) at the origin, WorldPivot at the origin. Templates cached, returned as clones.

## Workspace.StackWorld
- `Plots/Plot1..Plot8` Model, attribute `Index`. Children: `Pad` (Part, flat disc, trigger centre; radius 9), `Stand` (Folder of the steps),
  `Shelf_<key>` 40 invisible anchored non-collide Parts (0.2 cube) at the bottom centre of every pedestal, `Sign` (Part with SurfaceGui `Gui` > TextLabel `Label`),
  `Spawn` (invisible Part where the owner appears). All plots face the plaza centre (0,0,0). Trim parts have attribute `Trim`=true (recoloured per rebirth).
- `Zones/Zone1..5` Model: ground, decoration. `Gates/Gate2..5` Model at the start of the connector (z = previous zone Z1): part `Door` (see-through, CanCollide=true),
  part `Board` with SurfaceGui `Gui` > `Label`.
- `Hazards` Folder: visuals only (bumps, fans, bridges, pits); the logic comes from `Config.Hazards` / `Config.Bridges`.
- `Boards/Top` Part with SurfaceGui `Gui` > `Label` (tallest towers), `Boards/Wanted` the same (wanted item).
- `Spawns` nothing; players are placed by the server on their plot's `Spawn`.
- walkable ground top is always exactly y = 0. Fewer than 2500 parts in total.

## ToClient kinds
- `'Sync', view` full private state. `view = { Cash, Up, Zone, Museum, Rebirths, Best, BestPay, Delivered, Bonk, Income, Mult, Capacity, Speed, Radius, DailyAt (unix time when ready), Steps, Passes = {Steady,VIP,Night} }`
- `'Cash', cash, income` cheap update
- `'Loot', adds, removes` adds = array of `{ I=id, K=key, V=variant, X, Y, Z, FX?, FY?, FZ? (it was thrown from here), O? = owner UserId for the first seconds }`, removes = array of `{ I=id, U? = UserId it flew to }`
- `'Stack', userId, entries` full stack of a player (join, bank)
- `'Push', userId, lootId, entry` one item flew on
- `'Topple', userId, dirX, dirZ, count` the tower fell
- `'Bank', userId, entries, pay` pay only for the owner: `{ Total, StackMult, New = {keys}, Wanted, Rider = boolean }`, others get nil
- `'Plot', index, userId|0, museum, rebirths, name, vip` for every plot on join and on change
- `'Ride', riderUserId, carrierUserId|0`
- `'Kick', dirX, dirZ, power, byName` your tower was bonked
- `'Bonk', fromUserId, targetUserId` look for everybody
- `'Storm', endsAt (workspace:GetServerTimeNow time), byName|nil`, `'Wanted', key, endsAt`
- `'Gift', kind ('Daily'|'Offline'|'RideShare'), amount`
- `'Toast', text, tone ('good'|'bad'|'info')`
- `'Rebirth', userId, rebirths`
- `'Fell'` you fell into a pit (you were put back)

## ToServer kinds
`'Ready'`, `'Topple', dirX, dirZ`, `'Buy', track`, `'Unlock', zone`, `'Rebirth'`, `'Bonk', targetUserId`, `'Ride', carrierUserId`, `'HopOff'`,
`'BonkSetting', boolean`, `'Daily'`, `'Pass', name`, `'Product', name`, `'Step', name`

## First minute
0 s: you stand on your pad looking at the road; an arrow points at the nearest loot, text "Walk into the loot!".
~8 s: first items pop onto your head with rising notes. After 5: arrow turns home, "Bring it home!".
~25 s: cash explosion, first exhibits land on the stand, "Buy Balance" button bounces (you can afford it).
No menus, popups, daily gifts or shop before the second delivery.

## Client contract (`src/client/State.luau` exists, read it)
Every client module returns a table with `start()`; `Main.client.luau` requires them, calls `start()` on each, then `State.start()`.
Modules talk through `State.on(kind, fn)` and the public functions named here, never by reaching into each other's instances.
- `Towers.top(userId): CFrame?` CFrame of the top of a player's tower · `Towers.lean(): number` 0..1 of the own tower · `Towers.height(userId): number` studs
- `Fx.burst(pos, color, amount)`, `Fx.floatText(pos, text, color)`, `Fx.shake(power)`, `Fx.coins(pos, amount)`, `Fx.confetti(pos)`, `Fx.fly(model, from, getTarget: () -> Vector3, time, onDone)`
- `Sound.play(name, pitch?)` names: Pop, Coin, Cash, Topple, Buy, Click, Error, Whoosh, New, Fanfare, Bonk, Storm
- client-only kinds: `'LeanWarn', boolean` (own tower is about to fall), `'Open', panelName|nil`

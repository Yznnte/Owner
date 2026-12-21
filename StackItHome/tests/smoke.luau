--!nocheck
-- The whole game, two players, about eleven virtual minutes, then the special cases. Run from the project folder:
--   lune run tests/smoke.luau            (add `echo` to see errors and prints as they happen)
local process = require('@lune/process')
local engine = require('./engine')

local started = os.clock()
local echo = table.find(process.args, 'echo') ~= nil

local function fail(message: string)
	print('SMOKE FAILED: ' .. message)
	local errors = engine.formatErrors(20)
	if errors ~= '' then
		print(errors)
	end
	process.exit(1)
end

local function check(condition: any, message: string)
	if #engine.errors() > 0 then
		fail('script errors or warnings (while: ' .. message .. ')')
	end
	if not condition then
		fail(message)
	end
end

local function note(text: string)
	print(string.format('  ok  [t=%6.1f] %s', engine.time(), text))
end

engine.start({ players = 2, echo = echo })
engine.advance(3)

local Config = engine.server.require('Config')
local Economy = engine.server.require('Economy')
local world = engine.server.workspace.StackWorld

local function state(p)
	return p:require('State')
end

local function session(p)
	return engine.server.require('Session').All[p.userId]
end

local a, b = engine.players[1], engine.players[2]
for _, p in engine.players do
	check(session(p) and session(p).Ready, p.name .. ' did not get a ready session')
	check(state(p).View and state(p).myPlot(), p.name .. ' got no view or no plot')
	check(p:character(), p.name .. ' has no character')
end
check(state(a).myPlot().Index ~= state(b).myPlot().Index, 'both players got the same plot')
note('two players joined, world: ' .. engine.worldSource)

-- THE BOT ----------------------------------------------------------------------------------------
-- walk in straight lines, but cross the bridges in their middle
local function go(p, x: number, z: number)
	local at = p:position()
	local bridges = {}
	for _, bridge in Config.Bridges do
		if (at.Z < bridge.Z1 and z > bridge.Z0) and at.Z < z then
			table.insert(bridges, { bridge.Z0 - 3, bridge.Z1 + 3 })
		elseif (z < bridge.Z1 and at.Z > bridge.Z0) and at.Z > z then
			table.insert(bridges, 1, { bridge.Z1 + 3, bridge.Z0 - 3 })
		end
	end
	for _, leg in bridges do
		p:goTo(0, leg[1])
		p:goTo(0, leg[2])
	end
	p:goTo(x, z)
end

local function nearestLoot(p, zone: number)
	local at, best, far = p:position(), nil, math.huge
	for _, loot in state(p).Loot do
		local itemZone = Economy.parse(loot.K)
		local d = (loot.X - at.X) ^ 2 + (loot.Z - at.Z) ^ 2
		-- the newest zone first: pretend everything else is farther away
		if itemZone == zone and loot.Z > Config.Zones[zone].Z0 and d < far then
			best, far = loot, d
		end
	end
	return best
end

local function collect(p, want: number)
	local zone = state(p).View.Zone
	for _ = 1, want * 3 do
		if #state(p).myStack() >= want then
			return
		end
		local loot = nearestLoot(p, zone)
		if loot then
			go(p, loot.X, loot.Z)
		end
		engine.advance(0.2)
	end
end

local function goHome(p)
	local pad = world.Plots['Plot' .. state(p).myPlot().Index].Pad.Position
	go(p, pad.X, pad.Z)
	engine.advance(0.8)
end

local function button(p, name: string)
	for _, gui in p:buttons() do
		if gui.Name == name then
			return gui
		end
	end
	return nil
end

local bought, unlocked = 0, 0
local function shop(p)
	for _, track in { 'Balance', 'Boots', 'Magnet' } do
		local view = state(p).View
		local cost = Economy.upgradeCost(track, view.Up[track] or 0)
		local gui = button(p, track)
		if cost and view.Cash >= cost and gui then
			p:click(gui)
			engine.advance(0.3)
			check(state(p).View.Up[track] == (view.Up[track] or 0) + 1 or state(p).View.Cash < view.Cash,
				'clicking ' .. track .. ' bought nothing')
			bought += 1
		end
	end
	local view = state(p).View
	local zone = view.Zone + 1
	if Config.Zones[zone] and view.Cash >= Config.Zones[zone].Cost then
		go(p, 0, Config.Zones[zone - 1].Z1 - 6)
		engine.advance(0.5)
		local gate = p:findButton('Open ' .. Config.Zones[zone].Name)
		check(gate, 'no button to open ' .. Config.Zones[zone].Name .. ' at its gate')
		p:click(gate)
		engine.advance(0.5)
		check(state(p).View.Zone == zone, Config.Zones[zone].Name .. ' did not open')
		unlocked += 1
		note(p.name .. ' opened ' .. Config.Zones[zone].Name)
	end
end

local function trip(p)
	local view = state(p).View
	collect(p, math.max(5, math.floor(view.Capacity * 0.7)))
	goHome(p)
	shop(p)
end

-- FIRST DELIVERY ---------------------------------------------------------------------------------
collect(a, 5)
check(#state(a).myStack() >= 5, 'walking over loot did not put it on the head')
check(#session(a).Stack == #state(a).myStack(), 'server and client disagree about the stack')
note('collected ' .. #state(a).myStack() .. ' items')
goHome(a)
check(#state(a).myStack() == 0 and state(a).View.Delivered >= 5, 'walking home did not bank the tower')
check(state(a).View.Cash > 0, 'the delivery paid nothing')
note('banked, cash ' .. math.floor(state(a).View.Cash))
while state(a).View.Cash < Economy.upgradeCost('Balance', 0) do
	trip(a)
end
if (state(a).View.Up.Balance or 0) == 0 then
	local gui = button(a, 'Balance')
	check(gui, 'the Balance button is not visible although it is affordable')
	a:click(gui)
	engine.advance(0.5)
end
check(state(a).View.Up.Balance >= 1, 'Balance was not bought')
note('bought Balance')

-- TEN MINUTES ------------------------------------------------------------------------------------
local topples = 0
state(a).on('Topple', function(userId)
	if userId == a.userId then
		topples += 1
	end
end)
-- the screen is drawn 20 times a second here (a slow phone); the game itself still steps at 60 Hz
engine.setRenderRate(20)
local from, trips = engine.time(), 0
while engine.time() - from < 600 do
	trip(a)
	trips += 1
	check(true, 'bot trip ' .. trips)
end
engine.setRenderRate(60)
local view = state(a).View
check(view.Delivered > 50, 'ten minutes of play delivered only ' .. view.Delivered .. ' items')
note(string.format('%d trips: %d items delivered, cash %s, zone %d, %d upgrades, %d topples', trips, view.Delivered,
	Economy.short(view.Cash), view.Zone, bought, topples))

-- THE FRIEND -------------------------------------------------------------------------------------
local bonks, rides = 0, 0
state(b).on('Bonk', function(from_)
	if from_ == b.userId then
		bonks += 1
	end
end)
state(b).on('Ride', function(rider, carrier)
	if rider == b.userId and carrier == a.userId then
		rides += 1
	end
end)

-- a tower of at least 8 items, standing still on the farm road
local function load(minimum: number)
	for _ = 1, 4 do
		if #state(a).myStack() >= minimum then
			break
		end
		collect(a, minimum + 1)
	end
	check(#state(a).myStack() >= minimum, 'could not build a tower for the friend')
	engine.advance(2)
end

local function beside()
	local at = a:position()
	go(b, at.X + 4, at.Z)
	engine.advance(0.6)
end

load(8)
beside()
local hop = b:findButton('Hop on')
check(hop, 'standing next to a tower shows no "Hop on" button')
b:click(hop)
engine.advance(1)
check(rides == 1 and state(a).Riders[b.userId] == a.userId, 'hopping on did not start a ride')
check(b:position().Y > 4, 'the rider is not up on the tower (y = ' .. b:position().Y .. ')')
note('hopped on, rider height ' .. string.format('%.1f', b:position().Y))
local off = b:findButton('Hop off')
check(off, 'the rider has no "Hop off" button')
b:click(off)
engine.advance(2)
check(state(a).Riders[b.userId] == nil, 'hopping off did not end the ride')
note('hopped off')

load(8)
beside()
local bonk = b:findButton('Bonk')
check(bonk, 'standing next to a tall tower shows no "Bonk" button')
b:click(bonk)
engine.advance(1)
check(bonks == 1, 'the bonk did not happen')
note('bonked')
goHome(a)

-- LEAVE AND REJOIN -------------------------------------------------------------------------------
local before = session(a).P
local cash, delivered, zone, balance = before.Cash, before.Delivered, before.Zone, before.Up.Balance
local shelves = 0
for _ in before.Museum do
	shelves += 1
end
local userId = a.userId
a:leave()
engine.advance(5)
check(engine.server.require('Session').All[userId] == nil, 'the session stayed after leaving')
a = engine.join(userId)
engine.advance(5)
view = state(a).View
check(view, 'no view after rejoining')
local after = 0
for _ in view.Museum do
	after += 1
end
check(view.Delivered == delivered and view.Zone == zone and view.Up.Balance == balance and after == shelves,
	string.format('progress lost: delivered %d->%d, zone %d->%d, balance %d->%d, exhibits %d->%d', delivered,
		view.Delivered, zone, view.Zone, balance, view.Up.Balance, shelves, after))
check(view.Cash >= math.floor(cash), 'cash lost: ' .. cash .. ' -> ' .. view.Cash)
note('left and rejoined, progress kept (' .. shelves .. ' exhibits)')

-- the new client still works
collect(a, 4)
goHome(a)
check(state(a).View.Delivered > delivered, 'cannot deliver after rejoining')

-- TOPPLE: far too much on the head and a sharp zigzag ---------------------------------------------
local fell = 0
state(a).on('Topple', function(userId)
	if userId == a.userId then
		fell += 1
	end
end)
local function count(t)
	local n = 0
	for _ in t do
		n += 1
	end
	return n
end
collect(a, math.ceil(state(a).View.Capacity * 1.6))
for turn = 1, 40 do
	if fell > 0 then
		break
	end
	collect(a, math.min(#state(a).myStack() + 2, Config.MaxStack))
	local at = a:position()
	a:walkTo(at.X + (turn % 2 == 0 and 12 or -12), at.Z)
	engine.advance(0.5)
end
a:stop()
engine.advance(1)
check(fell > 0, 'an overloaded tower never fell')
check(#session(a).Stack == #state(a).myStack(), 'server and client disagree after a topple')
note('toppled, ' .. count(state(a).Loot) .. ' items lie around')

-- walking through your own spilled tower fills you up to the safe limit, not over it
do
	local mine = session(a)
	local cap = math.floor(state(a).View.Capacity)
	a:teleport(0, 100)
	engine.advance(3)
	mine.Stack = {}
	for i = 1, cap * 2 do
		mine.Stack[i] = { K = '1_' .. (i % 8 + 1), V = 'N' }
	end
	engine.server.require('Carry').topple(mine, 0, 1)
	a:walkTo(0, 118)
	engine.advance(12)
	a:stop()
	check(#mine.Stack > 0 and #mine.Stack <= cap * 1.25, -- ordinary loot beside the road still counts on top
		`the magnet refilled a fallen tower to {#mine.Stack} of {cap}`)
	note(`after a fall the magnet stops at {#mine.Stack} of {cap}`)
end

-- TOWERS of others are in workspace only while they are posed -------------------------------------
local function looseTowers(p)
	local folder = p.workspace:FindFirstChild('StackTowers')
	for _, model in folder and folder:GetChildren() or {} do
		if model:GetPivot().Position.Magnitude < 1 then
			return model.Name
		end
	end
	return nil
end
collect(a, 6)
engine.advance(1)
check(not looseTowers(b), 'a tower item of another player lies at the origin: ' .. tostring(looseTowers(b)))
b:teleport(0, 750) -- farther than anybody draws towers
engine.advance(1)
local held = #session(a).Stack
collect(a, held + 3)
engine.advance(1)
check(#session(a).Stack > held, 'nothing new was picked up, so the far tower proves nothing')
check(#b.workspace.StackTowers:GetChildren() <= #state(b).myStack(), 'the tower of a far player is still in the world')
check(not looseTowers(b), 'a tower item of a far player lies at the origin')
note('no tower item of another player at the origin')
goHome(a)

-- LOCKED GATE: a wall on the home side only -------------------------------------------------------
local gateZ = Config.Zones[1].Z1
local door = b.workspace.StackWorld.Gates.Gate2.Door
check(state(b).View.Zone == 1, 'the friend should not have opened a zone')
b:teleport(0, gateZ - 10)
engine.advance(0.5)
check(door.CanCollide, 'a locked gate is open from the home side')
b:teleport(0, gateZ + 10)
engine.advance(0.5)
check(not door.CanCollide, 'a locked gate blocks the way home')
note('locked gate collides on its home side only')

-- SHUTDOWN waits for the save and releases the lock -----------------------------------------------
engine.advance(2)
engine.setDataStoreLatency(2)
local atShutdown = session(a).P.Delivered
local took, returned = engine.shutdown()
check(returned, 'BindToClose did not return within 30 s')
local saved = engine.store.stores['DataStore/Stack_Player_v1/global']['u' .. a.userId]
check(saved and saved.Data.Delivered == atShutdown, 'BindToClose returned before the last save (' .. took .. ' s)')
check(saved.Lock == nil, 'the session lock was not released on shutdown')
note(string.format('shutdown waited %.1f s for the last save, lock released', took))

-- REBIRTH, with a rich save -----------------------------------------------------------------------
local function profile(fields)
	local p = Economy.newProfile()
	for k, v in fields do
		p[k] = v
	end
	return { Data = p }
end
engine.start({ players = 1, echo = echo, profiles = { [1001] = profile({
	Cash = Config.Rebirth.Cost * 2, Zone = 3, Delivered = 50, Museum = { ['1_1'] = { N = 2, V = 'N' } },
	Steps = { FirstDelivery = true, SecondDelivery = true },
}) } })
engine.advance(3)
a = engine.players[1]
check(state(a).View.Zone == 3, 'the seeded save was not loaded')
for _, label in { 'Rebirth', 'Rebirth $' .. Economy.short(Config.Rebirth.Cost), 'Yes, rebirth' } do
	local gui
	for _, candidate in a:buttons() do
		local first = candidate.Name == label or candidate.Text == label
		for _, child in candidate:GetChildren() do
			first = first or (child:IsA('TextLabel') and string.find(child.Text, label, 1, true) == 1)
		end
		if first and not (label ~= 'Rebirth' and candidate.Name == 'Rebirth') then
			gui = candidate
			break
		end
	end
	check(gui, 'rebirth: no button "' .. label .. '"')
	a:click(gui)
	engine.advance(0.8)
end
view = state(a).View
check(view.Rebirths == 1 and view.Zone == 1 and view.Cash < Config.Rebirth.Cost, 'rebirth did not happen')
check(view.Museum['1_1'], 'rebirth lost the museum')
note('rebirth')

-- READY before the save is there (slow DataStore) --------------------------------------------------
engine.start({ players = 0, echo = echo })
engine.setDataStoreLatency(4)
local slow = engine.join()
engine.advance(2)
check(state(slow).View == nil, 'this case needs a load that is still running')
engine.advance(10)
check(state(slow).View and state(slow).myPlot(), 'Ready sent before the save was loaded never got a Sync')
note('slow load still ends in a Sync')

-- NINE players, eight plots: the one without gets the next free one --------------------------------
engine.start({ players = 8, echo = echo })
engine.advance(3)
local ninth = engine.join()
engine.advance(3)
-- the warning about the full server is expected
for i = #engine.errors(), 1, -1 do
	if string.find(engine.errors()[i].message, 'no free plot', 1, true) then
		table.remove(engine.errors(), i)
	end
end
check(session(ninth) and session(ninth).Plot == 0, 'the ninth player should have no plot')
local freed = session(engine.players[3]).Plot
engine.players[3]:leave()
engine.advance(2)
check(session(ninth).Plot == freed, 'the player without a plot did not get the free one')
check(state(ninth).myPlot() and state(ninth).myPlot().Index == freed, 'its client was not told')
note('plot ' .. freed .. ' passed on to the player without one')

-- TWO FRIENDS join at the same moment: +10 % once each ---------------------------------------------
engine.start({ players = 0, echo = echo })
engine.befriend(1001, 1002)
local one, two = engine.join(), engine.join()
engine.advance(5)
for _, p in { one, two } do
	check(session(p).Friends == 1, p.name .. ' counts ' .. session(p).Friends .. ' friends instead of 1')
	check(math.abs(state(p).View.Mult - (1 + Config.Friends.Bonus)) < 1e-9, p.name .. ' has the wrong multiplier')
end
two:leave()
engine.advance(2)
check(session(one).Friends == 0, 'the friend bonus stayed after the friend left')
note('friend bonus once each, gone when the friend leaves')

print(string.format('SMOKE PASSED in %.0f s', os.clock() - started))

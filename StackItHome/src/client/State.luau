--!strict
--[=[
    @class blueprint State
    @description: What this client knows. The only module that listens to Net.ToClient; everybody else
    subscribes with State.on(kind, fn). Tables here are already updated when the handlers run.
]=]

local Players = game:GetService('Players')
local ReplicatedStorage = game:GetService('ReplicatedStorage')

local Shared = ReplicatedStorage:WaitForChild('Stack', 30)
local Net = require(Shared.Net)
local Economy = require(Shared.Economy)

export type Entry = Economy.Entry
export type View = {
	Cash: number, Up: { [string]: number }, Zone: number, Museum: { [string]: Economy.Shelf }, Rebirths: number,
	Best: number, BestPay: number, Delivered: number, Bonk: boolean, Income: number, Mult: number, Capacity: number,
	Speed: number, Radius: number, DailyAt: number, Steps: { [string]: boolean }, Passes: { [string]: boolean },
	Friends: number,
}
export type LootItem = {
	I: number, K: string, V: string, X: number, Y: number, Z: number, FX: number?, FY: number?, FZ: number?, O: number?,
}
export type PlotInfo = {
	Index: number, UserId: number, Museum: { [string]: Economy.Shelf }, Rebirths: number, Name: string, Vip: boolean,
}

local State = {
	Me = Players.LocalPlayer :: Player,
	View = nil :: View?,
	Loot = {} :: { [number]: LootItem },
	Stacks = {} :: { [number]: { Entry } }, -- by UserId; missing = empty
	Plots = {} :: { [number]: PlotInfo }, -- by plot index
	Riders = {} :: { [number]: number }, -- rider UserId -> carrier UserId
	StormEnds = 0, -- workspace:GetServerTimeNow()
	WantedKey = nil :: string?,
	WantedEnds = 0,
}

local handlers: { [string]: { (...any) -> () } } = {}

--[=[ @public method on: kinds are the ToClient kinds of SPEC.md ]=]
function State.on(kind: string, fn: (...any) -> ())
	local list = handlers[kind]
	if not list then
		list = {}
		handlers[kind] = list
	end
	table.insert(list, fn)
end

--[=[ @public method fire: runs the handlers of a kind (also used for client-only kinds) ]=]
function State.fire(kind: string, ...: any)
	for _, fn in handlers[kind] or {} do
		task.spawn(fn, ...)
	end
end

function State.send(kind: string, ...: any)
	Net.ToServer:FireServer(kind, ...)
end

function State.myStack(): { Entry }
	return State.Stacks[State.Me.UserId] or {}
end

function State.myPlot(): PlotInfo?
	for _, p in State.Plots do
		if p.UserId == State.Me.UserId then
			return p
		end
	end
	return nil
end

local apply: { [string]: (...any) -> () } = {
	Sync = function(view: View)
		State.View = view
	end,
	Cash = function(cash: number, income: number)
		if State.View then
			State.View.Cash, State.View.Income = cash, income
		end
	end,
	Loot = function(adds: { LootItem }, removes: { { I: number, U: number? } })
		for _, a in adds do
			State.Loot[a.I] = a
		end
		for _, r in removes do
			State.Loot[r.I] = nil
		end
	end,
	Stack = function(userId: number, entries: { Entry })
		State.Stacks[userId] = entries
	end,
	Push = function(userId: number, _: number, entry: Entry)
		local s = State.Stacks[userId]
		if not s then
			s = {}
			State.Stacks[userId] = s
		end
		table.insert(s, entry)
	end,
	Topple = function(userId: number)
		State.Stacks[userId] = {}
	end,
	Bank = function(userId: number)
		State.Stacks[userId] = {}
	end,
	Plot = function(index: number, userId: number, museum: any, rebirths: number, name: string, vip: boolean)
		State.Plots[index] = { Index = index, UserId = userId, Museum = museum, Rebirths = rebirths, Name = name, Vip = vip }
	end,
	Ride = function(rider: number, carrier: number)
		State.Riders[rider] = if carrier ~= 0 then carrier else nil
	end,
	Storm = function(ends: number)
		State.StormEnds = ends
	end,
	Wanted = function(key: string, ends: number)
		State.WantedKey, State.WantedEnds = key, ends
	end,
}

--[=[ @public method start: call once, after every module has subscribed ]=]
function State.start()
	Net.ToClient.OnClientEvent:Connect(function(kind: string, ...)
		if kind == 'Loot' then -- the view needs the old entry to let it fly to its new owner
			State.fire('LootBefore', ...)
		end
		local f = apply[kind]
		if f then
			f(...)
		end
		State.fire(kind, ...)
	end)
	Players.PlayerRemoving:Connect(function(p)
		State.Stacks[p.UserId] = nil
		State.Riders[p.UserId] = nil
	end)
	State.send('Ready')
end

return State

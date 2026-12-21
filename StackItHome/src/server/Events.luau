--!strict
--[=[
    @class blueprint Events
    @description: Things that happen to the whole server: the loot storm, the wanted item and the
    board with the tallest towers.
]=]

local DataStoreService = game:GetService('DataStoreService')
local Players = game:GetService('Players')
local ReplicatedStorage = game:GetService('ReplicatedStorage')

local Shared = ReplicatedStorage.Stack
local Config = require(Shared.Config)
local Economy = require(Shared.Economy)
local Items = require(Shared.Items)
local Session = require(script.Parent.Session)
local Loot = require(script.Parent.Loot)
local Carry = require(script.Parent.Carry)
local Shop = require(script.Parent.Shop)

local Events = {
	StormEnds = 0, -- workspace:GetServerTimeNow()
	WantedEnds = 0,
}

local rng = Random.new()

local function board(name: string, text: string)
	local world = workspace:FindFirstChild('StackWorld')
	local part = world and world:FindFirstChild(name, true)
	local label = part and part:FindFirstChildWhichIsA('TextLabel', true)
	if label then
		(label :: TextLabel).Text = text
	end
end

function Events.luck(): number
	return if workspace:GetServerTimeNow() < Events.StormEnds then Config.Storm.Luck else 1
end

--[=[ @public method storm: loot falls from the sky in every zone; `by` = who gave it to the server ]=]
function Events.storm(by: string?)
	local now = workspace:GetServerTimeNow()
	-- a second storm while one is running makes it longer instead of getting lost
	Events.StormEnds = math.max(now, Events.StormEnds) + Config.Storm.Length
	Session.sendAll('Storm', Events.StormEnds, by)
	task.spawn(function()
		local waves = 7
		for _ = 1, waves do
			for zone, def in Config.Zones do
				for _ = 1, math.ceil(def.Spawn * (Config.Storm.SpawnMult - 1) / waves) do
					Loot.spawn(zone, Config.Storm.Luck, true)
				end
			end
			task.wait(Config.Storm.Length / waves)
		end
	end)
end

--[=[ @private method pickWanted: an item from a zone somebody on this server can reach ]=]
local function pickWanted()
	local zones: { number } = {}
	for _, s in Session.All do
		table.insert(zones, s.P.Zone)
	end
	local zone = if #zones > 0 then rng:NextInteger(1, zones[rng:NextInteger(1, #zones)]) else 1
	local key = Economy.key(zone, rng:NextInteger(1, 6))
	Carry.Wanted = key
	Events.WantedEnds = workspace:GetServerTimeNow() + Config.Wanted.Every
	Session.sendAll('Wanted', key, Events.WantedEnds)
	board('Wanted', 'WANTED\n' .. Items.List[key].Name .. '\npays x' .. Config.Wanted.Mult)
end

local function loop(first: number, every: number, fn: () -> ())
	task.spawn(function()
		task.wait(first)
		while true do
			fn()
			task.wait(every)
		end
	end)
end

-- TALLEST TOWERS ---------------------------------------------------------------------------------
local names: { [number]: string } = {}
local function nameOf(userId: number): string
	if not names[userId] then
		local ok, name = pcall(function()
			return Players:GetNameFromUserIdAsync(userId)
		end)
		if not ok then
			return '???'
		end
		names[userId] = name
	end
	return names[userId]
end

local function startBoard()
	local ok, store = pcall(function()
		return DataStoreService:GetOrderedDataStore('Stack_Tallest_v1')
	end)
	if not ok then
		board('Top', 'TALLEST TOWERS')
		return
	end
	local sent: { [number]: number } = {}
	loop(20, 120, function()
		for id, s in Session.All do
			if s.Saves and s.P.Best > 0 and sent[id] ~= s.P.Best then
				local done = pcall(function()
					store:SetAsync(tostring(id), s.P.Best)
				end)
				if done then
					sent[id] = s.P.Best
				end
			end
		end
		local good, page = pcall(function()
			return store:GetSortedAsync(false, 10):GetCurrentPage()
		end)
		if good then
			local lines = { 'TALLEST TOWERS' }
			for i, row in page do
				table.insert(lines, i .. '. ' .. nameOf(tonumber(row.key) or 0) .. '  ' .. row.value .. ' items')
			end
			board('Top', table.concat(lines, '\n'))
		end
	end)
end

function Events.welcome(s: Session.Session)
	if workspace:GetServerTimeNow() < Events.StormEnds then
		Session.send(s, 'Storm', Events.StormEnds, nil)
	end
	if Carry.Wanted then
		Session.send(s, 'Wanted', Carry.Wanted, Events.WantedEnds)
	end
end

function Events.start()
	Shop.storm = Events.storm
	loop(Config.Storm.Every, Config.Storm.Every, function()
		Events.storm(nil)
	end)
	loop(5, Config.Wanted.Every, pickWanted)
	startBoard()
end

return Events

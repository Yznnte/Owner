--!strict
--[=[
    @class blueprint Data
    @description: Loading and saving. One key per player, UpdateAsync only, with a session lock so that two
    servers never write the same player. When the store does not answer the player can still play, but
    nothing is written, so an old save is never overwritten by an empty one.
]=]

local DataStoreService = game:GetService('DataStoreService')
local ReplicatedStorage = game:GetService('ReplicatedStorage')

local Economy = require(ReplicatedStorage.Stack.Economy)

local LOCK_TIME = 600 -- s; a lock older than this belongs to a crashed server
local JOB = if game.JobId ~= '' then game.JobId else 'studio'

type Saved = { Data: Economy.Profile, Lock: { Job: string, Time: number }? }

local Data = {}

local store: DataStore? = nil
do
	local ok, result = pcall(function()
		return DataStoreService:GetDataStore('Stack_Player_v1')
	end)
	if ok then
		store = result :: DataStore
	else
		warn('[Stack] data store is off, progress is not saved: ' .. tostring(result))
	end
end

local function key(userId: number): string
	return 'u' .. userId
end

--[=[ @private method fill: gives an old save the fields it does not know yet, throws away broken ones ]=]
local function fill(saved: any): Economy.Profile
	local p = Economy.newProfile() :: any
	if type(saved) == 'table' then
		for k, v in p do
			if type(saved[k]) == type(v) then
				p[k] = saved[k]
			end
		end
		for name in Economy.newProfile().Up do
			p.Up[name] = tonumber(p.Up[name]) or 0
		end
	end
	return p
end
Data.fill = fill

--[=[
    @public method load
    @description: returns the profile and whether it may be saved later. Yields.
]=]
function Data.load(userId: number, stillHere: () -> boolean): (Economy.Profile, boolean)
	local ds = store
	if not ds then
		return Economy.newProfile(), false
	end
	local fails = 0
	for try = 1, 9 do
		local locked = false
		local ok, result = pcall(function()
			return ds:UpdateAsync(key(userId), function(old: any)
				locked = false
				local now = os.time()
				local lock = if type(old) == 'table' then old.Lock else nil
				-- the last tries take the lock anyway: better than locking a child out of the game
				if lock and lock.Job ~= JOB and now - lock.Time < LOCK_TIME and try < 8 then
					locked = true
					return nil
				end
				return { Data = fill(old and old.Data), Lock = { Job = JOB, Time = now } }
			end)
		end)
		if not stillHere() then
			if ok and not locked then
				Data.release(userId)
			end
			return Economy.newProfile(), false
		end
		if ok and not locked and result then
			return fill((result :: any).Data), true
		end
		if not ok then
			fails += 1
			if fails >= 4 then
				warn('[Stack] could not load ' .. userId .. ': ' .. tostring(result))
				break
			end
		end
		task.wait(if ok then 4 else fails)
	end
	return Economy.newProfile(), false
end

local busy: { [number]: boolean } = {} -- one save per player at a time, so an old one never lands last

--[=[
    @public method save
    @description: writes the profile; `release` gives the lock back. `wanted` is asked before every try:
    an autosave that is still retrying must not take the lock again after the player has left. Returns success.
]=]
function Data.save(userId: number, profile: Economy.Profile, release: boolean, wanted: (() -> boolean)?): boolean
	local ds = store
	if not ds then
		return false
	end
	while busy[userId] do
		task.wait(0.05)
	end
	busy[userId] = true
	local done = Data.write(ds, userId, profile, release, wanted)
	busy[userId] = nil
	return done
end

function Data.write(ds: DataStore, userId: number, profile: Economy.Profile, release: boolean, wanted: (() -> boolean)?): boolean
	for try = 1, 3 do
		if wanted and not wanted() then
			return false
		end
		local lost = false
		local ok, err = pcall(function()
			ds:UpdateAsync(key(userId), function(old: any)
				local lock = if type(old) == 'table' then old.Lock else nil
				if lock and lock.Job ~= JOB then -- another server owns this player now
					lost = true
					return nil
				end
				return { Data = profile, Lock = if release then nil else { Job = JOB, Time = os.time() } }
			end)
		end)
		if ok then
			return not lost
		end
		if try == 3 then
			warn('[Stack] could not save ' .. userId .. ': ' .. tostring(err))
		else
			task.wait(try)
		end
	end
	return false
end

--[=[ @public method release: gives a lock back without touching the data ]=]
function Data.release(userId: number)
	local ds = store
	if not ds then
		return
	end
	pcall(function()
		ds:UpdateAsync(key(userId), function(old: any)
			if type(old) == 'table' and old.Lock and old.Lock.Job == JOB then
				old.Lock = nil
				return old
			end
			return nil
		end)
	end)
end

return Data

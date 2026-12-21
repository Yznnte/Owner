--!nocheck
-- DataStoreService, MarketplaceService, AnalyticsService and BadgeService: one in-memory backend.
local S = require('./scheduler')
local T = require('./types')
local Core = require('./instance')
local task = S.library() -- the virtual one, not Lune's

local data, DATA = Core.data, Core.DATA

local Store = {}
Store.LATENCY = 0.05

function Store.reset()
	Store.stores = {} -- [kind/name/scope][key] = value
	Store.seeds = {} -- [userId] = value, handed to the first read of a key containing that id
	Store.fail = nil -- number of calls to fail, or function(op, key): boolean
	Store.log = {}
	Store.analytics = {}
	Store.badges = {}
	Store.passes = {} -- [userId][passId] = true
	Store.prompts = {}
	Store.products = {}
	Store.friends = {} -- ['userId_userId'] = true
	Store.LATENCY = 0.05
end
Store.reset()

local function deep(v, path: string, seen)
	local t = type(v)
	if t == 'nil' or t == 'boolean' then
		return v
	elseif t == 'number' then
		if v ~= v or v == math.huge or v == -math.huge then
			error('104: Cannot store NaN or inf in data store (' .. path .. ')', 0)
		end
		return v
	elseif t == 'string' then
		if not utf8.len(v) then
			error('104: Cannot store invalid UTF-8 in data store (' .. path .. ')', 0)
		end
		return v
	elseif t ~= 'table' then
		error('104: Cannot store ' .. T.typeof(v) .. ' in data store (' .. path .. ')', 0)
	end
	if seen[v] then
		error('104: Cannot store a cyclic table (' .. path .. ')', 0)
	end
	seen[v] = true
	local count, numbers = 0, 0
	for k in v do
		count += 1
		if type(k) == 'number' then
			numbers += 1
		elseif type(k) ~= 'string' then
			error('104: Cannot store a key of type ' .. T.typeof(k) .. ' (' .. path .. ')', 0)
		end
	end
	local out = {}
	if numbers > 0 then
		if numbers ~= count then
			error('104: Cannot store a mixed table (' .. path .. ')', 0)
		end
		for i = 1, count do
			if v[i] == nil then
				error('104: Cannot store a sparse array or number keys (' .. path .. ')', 0)
			end
			out[i] = deep(v[i], path .. '[' .. i .. ']', seen)
		end
	else
		for k, x in v do
			out[k] = deep(x, path .. '.' .. k, seen)
		end
	end
	seen[v] = nil
	return out
end

local function begin(op: string, key: string)
	assert(type(key) == 'string' and #key > 0, 'DataStore: key must be a non-empty string')
	assert(#key <= 50, '101: Key name is too long (max 50)')
	table.insert(Store.log, { op = op, key = key, time = S.now })
	task.wait(Store.LATENCY)
	local f = Store.fail
	local failed = false
	if type(f) == 'function' then
		failed = f(op, key)
	elseif type(f) == 'number' and f > 0 then
		Store.fail = f - 1
		failed = true
	end
	if failed then
		error('502: API Services rejected request with error. (injected failure)', 0)
	end
end

local function bucket(d)
	local b = Store.stores[d.ext.id]
	if not b then
		b = {}
		Store.stores[d.ext.id] = b
	end
	return b
end

local function current(d, key)
	local b = bucket(d)
	local v = b[key]
	if v == nil then
		for userId, seed in Store.seeds do
			if string.find(key, tostring(userId), 1, true) then
				v = seed
				b[key] = seed
				Store.seeds[userId] = nil
				break
			end
		end
	end
	return v
end

local function put(d, key, value)
	local v = deep(value, key, {})
	local json = require('@lune/serde').encode('json', { v })
	assert(#json <= 4194304, '105: Serialized value exceeds the 4 MB limit')
	bucket(d)[key] = v
end

local function copy(v)
	return v ~= nil and deep(v, 'value', {}) or v
end

local global = {
	GetAsync = function(self, key)
		local d = data(self)
		begin('GetAsync', key)
		return copy(current(d, key))
	end,
	SetAsync = function(self, key, value)
		local d = data(self)
		begin('SetAsync', key)
		assert(value ~= nil, 'SetAsync: value cannot be nil')
		put(d, key, value)
		return '1'
	end,
	UpdateAsync = function(self, key, transform)
		local d = data(self)
		assert(type(transform) == 'function', 'UpdateAsync: function expected')
		begin('UpdateAsync', key)
		local co = coroutine.create(transform)
		local ok, result = coroutine.resume(co, copy(current(d, key)), nil)
		if not ok then
			error(result, 0)
		end
		if coroutine.status(co) ~= 'dead' then
			S.report('error', 'the UpdateAsync transform function yielded', debug.traceback(co), S.current())
			error('UpdateAsync: the transform function is not allowed to yield', 0)
		end
		if result == nil then
			return nil
		end
		put(d, key, result)
		return copy(result)
	end,
	IncrementAsync = function(self, key, delta)
		local d = data(self)
		begin('IncrementAsync', key)
		local v = (current(d, key) or 0) + (delta or 1)
		put(d, key, v)
		return v
	end,
	RemoveAsync = function(self, key)
		local d = data(self)
		begin('RemoveAsync', key)
		local old = current(d, key)
		bucket(d)[key] = nil
		return old
	end,
}

local function pages(list, size)
	local p = newproxy(true)
	T.TYPES[p] = 'Instance'
	local page = 1
	local methods = {
		GetCurrentPage = function()
			return table.move(list, (page - 1) * size + 1, math.min(#list, page * size), 1, {})
		end,
		AdvanceToNextPageAsync = function()
			assert(page * size < #list, 'No pages to advance to')
			task.wait(Store.LATENCY)
			page += 1
		end,
	}
	getmetatable(p).__index = function(_, key)
		if key == 'IsFinished' then
			return page * size >= #list
		end
		return methods[key] or error(tostring(key) .. ' is not a valid member of DataStorePages', 2)
	end
	return p
end

Core.def('GlobalDataStore', { methods = global })
Core.def('OrderedDataStore', {
	methods = {
		SetAsync = function(self, key, value)
			assert(type(value) == 'number' and value == math.floor(value), '103: OrderedDataStore values must be integers')
			return global.SetAsync(self, key, value)
		end,
		GetSortedAsync = function(self, ascending, size, min, max)
			local d = data(self)
			assert(size >= 1 and size <= 100, 'GetSortedAsync: page size must be 1..100')
			begin('GetSortedAsync', 'sorted')
			local list = {}
			for key, value in bucket(d) do
				if (not min or value >= min) and (not max or value <= max) then
					table.insert(list, { key = key, value = value })
				end
			end
			table.sort(list, function(a, b)
				if a.value == b.value then
					return a.key < b.key
				end
				return if ascending then a.value < b.value else a.value > b.value
			end)
			return pages(list, size)
		end,
	},
})

local function open(service, class: string, name, scope)
	local d = data(service)
	if not d.ctx.isServer then
		error('DataStore can\'t be accessed from the client', 3)
	end
	assert(type(name) == 'string' and #name > 0 and #name <= 50, 'DataStore name must be 1..50 characters')
	local id = class .. '/' .. name .. '/' .. (scope or 'global')
	d.ext.open = d.ext.open or {}
	local s = d.ext.open[id]
	if not s then
		s = Core.create(class, d.ctx)
		s.ext.id = id
		d.ext.open[id] = s
	end
	return s.proxy
end

Core.def('DataStoreService', {
	methods = {
		GetDataStore = function(self, name, scope)
			return open(self, 'DataStore', name, scope)
		end,
		GetOrderedDataStore = function(self, name, scope)
			return open(self, 'OrderedDataStore', name, scope)
		end,
		GetRequestBudgetForRequestType = function()
			return 100
		end,
	},
})

-- MARKETPLACE ------------------------------------------------------------------------------------
local function prompt(kind, player, id)
	assert(DATA[player] and DATA[player].class == 'Player', 'Prompt: Player expected')
	assert(type(id) == 'number', 'Prompt: number id expected')
	table.insert(Store.prompts, { kind = kind, userId = DATA[player].ext.userId, id = id })
end

local function owns(userId, passId)
	return Store.passes[userId] ~= nil and Store.passes[userId][passId] == true
end

Core.def('MarketplaceService', {
	events = {
		'PromptGamePassPurchaseFinished', 'PromptProductPurchaseFinished', 'PromptPurchaseFinished',
	},
	methods = {
		PromptProductPurchase = function(_, player, id)
			prompt('product', player, id)
		end,
		PromptGamePassPurchase = function(_, player, id)
			prompt('pass', player, id)
		end,
		PromptPurchase = function(_, player, id)
			prompt('asset', player, id)
		end,
		UserOwnsGamePassAsync = function(_, userId, passId)
			assert(type(userId) == 'number' and type(passId) == 'number', 'UserOwnsGamePassAsync: numbers expected')
			task.wait(Store.LATENCY)
			return owns(userId, passId)
		end,
		PlayerOwnsAsset = function()
			task.wait(Store.LATENCY)
			return false
		end,
		GetProductInfo = function(_, id)
			task.wait(Store.LATENCY)
			return Store.products[id] or { Name = 'Product ' .. id, PriceInRobux = 100, IsForSale = true }
		end,
	},
})

-- ANALYTICS, BADGES ------------------------------------------------------------------------------
local analytics = {}
for _, name in {
	'LogEconomyEvent', 'LogOnboardingFunnelStepEvent', 'LogFunnelStepEvent', 'LogCustomEvent', 'LogProgressionEvent',
} do
	analytics[name] = function(_, player, ...)
		if not (DATA[player] and DATA[player].class == 'Player') then
			error(name .. ': Player expected', 2)
		end
		table.insert(Store.analytics, { kind = name, userId = DATA[player].ext.userId, args = { ... } })
	end
end
Core.def('AnalyticsService', { methods = analytics })

Core.def('BadgeService', {
	methods = {
		AwardBadge = function(_, userId, badgeId)
			task.wait(Store.LATENCY)
			Store.badges[userId] = Store.badges[userId] or {}
			Store.badges[userId][badgeId] = true
			return true
		end,
		UserHasBadgeAsync = function(_, userId, badgeId)
			task.wait(Store.LATENCY)
			return Store.badges[userId] ~= nil and Store.badges[userId][badgeId] == true
		end,
		GetBadgeInfoAsync = function(_, id)
			return { Name = 'Badge ' .. id, IsEnabled = true }
		end,
	},
})

return Store

--!nocheck
-- DataModel, Players, RunService, CollectionService and the small services.
local S = require('./scheduler')
local T = require('./types')
local Core = require('./instance')
local Signal = require('./signal')
local task = S.library() -- the virtual one, not Lune's
local C = require('./characters')
local serde = require('@lune/serde')
local roblox = require('@lune/roblox')

local Vector2 = roblox.Vector2
local data, DATA = Core.data, Core.DATA

local Services = {}
Services.sharedStore = {} -- MessagingService topics

-- DATAMODEL --------------------------------------------------------------------------------------
function Services.get(ctx, class: string)
	local d = ctx.services[class]
	if d then
		return d
	end
	local api = require('./api')
	local c = api.classes[class]
	if not c or not c.service then
		return nil
	end
	d = Core.create(class, ctx)
	d.isService = true
	ctx.services[class] = d
	d.parent = ctx.game
	d.inGame = true
	table.insert(ctx.game.children, d)
	return d
end

local function getService(self, name)
	local d = data(self)
	local s = Services.get(d.ctx, name)
	if not s then
		error(string.format('\'%s\' is not a valid Service name', tostring(name)), 2)
	end
	return s.proxy
end

Core.def('DataModel', {
	events = { 'Loaded' },
	methods = {
		GetService = getService,
		FindService = getService,
		IsLoaded = function()
			return true
		end,
		BindToClose = function(self, fn)
			local ctx = data(self).ctx
			if not ctx.isServer then
				error('BindToClose can only be called on the server', 2)
			end
			table.insert(ctx.closing, fn)
		end,
	},
	get = {
		JobId = function(d)
			return d.ctx.isServer and 'fake-job-0001' or 'fake-job-0001'
		end,
		PlaceId = function()
			return 1
		end,
		GameId = function()
			return 1
		end,
		PlaceVersion = function()
			return 1
		end,
		CreatorId = function()
			return 1
		end,
		PrivateServerId = function()
			return ''
		end,
		PrivateServerOwnerId = function()
			return 0
		end,
		Workspace = function(d)
			return d.ctx.services.Workspace.proxy
		end,
	},
})

-- RUNSERVICE -------------------------------------------------------------------------------------
local function clientOnly(d, what)
	if d.ctx.isServer then
		error(what .. ' can only be used from local scripts', 3)
	end
end

Core.def('RunService', {
	events = { 'Heartbeat', 'Stepped', 'PreSimulation', 'PostSimulation', 'PreAnimation', 'PreRender', 'RenderStepped' },
	init = function(d)
		d.onConnect = {
			RenderStepped = function()
				clientOnly(d, 'RenderStepped event')
			end,
			PreRender = function()
				clientOnly(d, 'PreRender event')
			end,
		}
	end,
	methods = {
		IsServer = function(self)
			return data(self).ctx.isServer
		end,
		IsClient = function(self)
			return not data(self).ctx.isServer
		end,
		IsStudio = function()
			return false
		end,
		IsRunning = function()
			return true
		end,
		IsRunMode = function()
			return false
		end,
		IsEdit = function()
			return false
		end,
		BindToRenderStep = function(self, name, priority, fn)
			local d = data(self)
			clientOnly(d, 'BindToRenderStep')
			assert(type(name) == 'string' and type(priority) == 'number' and type(fn) == 'function',
				'BindToRenderStep(name: string, priority: number, function)')
			local list = d.ctx.bindings
			table.insert(list, { name = name, priority = priority, fn = fn, seq = #list })
			table.sort(list, function(a, b)
				return a.priority < b.priority or (a.priority == b.priority and a.seq < b.seq)
			end)
		end,
		UnbindFromRenderStep = function(self, name)
			local list = data(self).ctx.bindings
			for i = #list, 1, -1 do
				if list[i].name == name then
					table.remove(list, i)
				end
			end
		end,
	},
})

-- PLAYERS ----------------------------------------------------------------------------------------
local function playerList(d)
	local out = {}
	for _, c in d.children do
		if c.class == 'Player' then
			table.insert(out, c.proxy)
		end
	end
	return out
end

local function byUserId(d, id)
	for _, c in d.children do
		if c.class == 'Player' and c.ext.userId == id then
			return c.proxy
		end
	end
	return nil
end

Core.def('Players', {
	events = { 'PlayerAdded', 'PlayerRemoving', 'PlayerMembershipChanged' },
	get = {
		LocalPlayer = function(d)
			return d.ctx.player
		end,
		MaxPlayers = function()
			return 8
		end,
		RespawnTime = function(d)
			return d.props.RespawnTime or 5
		end,
		CharacterAutoLoads = function(d)
			return d.props.CharacterAutoLoads ~= false
		end,
	},
	methods = {
		GetPlayers = function(self)
			return playerList(data(self))
		end,
		GetPlayerByUserId = function(self, id)
			return byUserId(data(self), id)
		end,
		GetPlayerFromCharacter = function(self, model)
			for _, p in playerList(data(self)) do
				if model ~= nil and p.Character == model then
					return p
				end
			end
			return nil
		end,
		GetNameFromUserIdAsync = function(_, id)
			task.wait(0.05)
			return 'Player' .. id
		end,
		GetUserIdFromNameAsync = function(_, name)
			task.wait(0.05)
			return tonumber(string.match(name, '%d+')) or 1
		end,
		GetUserThumbnailAsync = function(_, id)
			task.wait(0.05)
			return 'rbxthumb://type=AvatarHeadShot&id=' .. id .. '&w=150&h=150', true
		end,
	},
})

-- COLLECTIONSERVICE ------------------------------------------------------------------------------
local function tagSignal(d, map, tag)
	local s = map[tag]
	if not s then
		s = Signal.new(d.ctx, 'tag ' .. tag)
		map[tag] = s
	end
	return s.proxy
end

Core.def('CollectionService', {
	methods = {
		GetTagged = function(self, tag)
			local set = data(self).ctx.tagged[tag]
			local out = {}
			for i, d in set and set.list or {} do
				out[i] = d.proxy
			end
			return out
		end,
		GetInstanceAddedSignal = function(self, tag)
			local d = data(self)
			return tagSignal(d, d.ctx.tagAdded, tag)
		end,
		GetInstanceRemovedSignal = function(self, tag)
			local d = data(self)
			return tagSignal(d, d.ctx.tagRemoved, tag)
		end,
		AddTag = function(_, inst, tag)
			inst:AddTag(tag)
		end,
		RemoveTag = function(_, inst, tag)
			inst:RemoveTag(tag)
		end,
		HasTag = function(_, inst, tag)
			return inst:HasTag(tag)
		end,
		GetTags = function(_, inst)
			return inst:GetTags()
		end,
	},
})

-- SMALL SERVICES ---------------------------------------------------------------------------------
Core.def('Debris', {
	methods = {
		AddItem = function(_, inst, life)
			local d = data(inst)
			S.after(life or 10, d.ctx, function()
				Core.destroy(d)
			end)
		end,
	},
})

local function record(d, what)
	d.ext.calls = d.ext.calls or {}
	table.insert(d.ext.calls, what)
end

Core.def('PhysicsService', {
	methods = {
		RegisterCollisionGroup = function(self, name)
			assert(type(name) == 'string', 'RegisterCollisionGroup: string expected')
			local d = data(self)
			d.ext.groups = d.ext.groups or { Default = true }
			d.ext.groups[name] = true
		end,
		CollisionGroupSetCollidable = function(self, a, b, on)
			local groups = data(self).ext.groups or { Default = true }
			assert(groups[a] and groups[b], 'CollisionGroupSetCollidable: collision group is not registered')
			assert(type(on) == 'boolean', 'CollisionGroupSetCollidable: boolean expected')
		end,
		IsCollisionGroupRegistered = function(self, name)
			local groups = data(self).ext.groups or { Default = true }
			return groups[name] == true
		end,
	},
})

Core.def('StarterGui', {
	methods = {
		SetCore = function(self, name)
			record(data(self), 'SetCore ' .. name)
		end,
		GetCore = function()
			return nil
		end,
		SetCoreGuiEnabled = function(self, kind, on)
			record(data(self), 'SetCoreGuiEnabled ' .. tostring(kind) .. ' ' .. tostring(on))
		end,
		GetCoreGuiEnabled = function()
			return true
		end,
	},
})

Core.def('SoundService', {
	methods = {
		PlayLocalSound = function(self, sound)
			assert(DATA[sound] and DATA[sound].class == 'Sound', 'PlayLocalSound: Sound expected')
			record(data(self), 'PlayLocalSound ' .. sound.SoundId)
		end,
	},
})

Core.def('Sound', {
	events = { 'Ended', 'Played', 'Stopped', 'Paused', 'Resumed', 'Loaded', 'DidLoop' },
	get = {
		IsPlaying = function(d)
			return d.props.Playing == true
		end,
		IsLoaded = function()
			return true
		end,
		IsPaused = function(d)
			return d.props.Playing ~= true
		end,
	},
	methods = {
		Play = function(self)
			local d = data(self)
			Core.set(d, 'Playing', true)
			d.ext.played = (d.ext.played or 0) + 1
			Core.fire(d, 'Played', d.props.SoundId)
		end,
		Stop = function(self)
			Core.set(data(self), 'Playing', false)
		end,
		Pause = function(self)
			Core.set(data(self), 'Playing', false)
		end,
		Resume = function(self)
			Core.set(data(self), 'Playing', true)
		end,
	},
})

Core.def('ContentProvider', {
	methods = {
		PreloadAsync = function() end,
	},
})

Core.def('HttpService', {
	methods = {
		JSONEncode = function(_, v)
			return serde.encode('json', v)
		end,
		JSONDecode = function(_, s)
			return serde.decode('json', s)
		end,
		GenerateGUID = function(self, braces)
			local d = data(self)
			d.ext.guid = (d.ext.guid or 0) + 1
			local g = string.format('00000000-0000-4000-8000-%012d', d.ext.guid)
			return braces == false and g or '{' .. g .. '}'
		end,
		GetAsync = function()
			error('Http requests are not enabled. Enable via game settings', 2)
		end,
	},
})

local function filterResult(text)
	local p = newproxy(true)
	T.TYPES[p] = 'Instance'
	local function get()
		return text
	end
	getmetatable(p).__index = {
		GetNonChatStringForBroadcastAsync = get,
		GetChatForUserAsync = get,
		GetNonChatStringForUserAsync = get,
	}
	return p
end

-- rough: every glyph is half the text size wide
local function textSize(text: string, size: number, width: number)
	local plain = string.gsub(text, '<[^>]->', '')
	local w = #plain * size * 0.5
	local lines = width > 0 and math.max(1, math.ceil(w / width)) or 1
	return Vector2.new(math.ceil(width > 0 and math.min(w, width) or w), lines * size)
end
Services.textSize = textSize

Core.def('TextService', {
	methods = {
		GetTextSize = function(_, text, size, _, frame)
			return textSize(text, size, frame.X)
		end,
		GetTextBoundsAsync = function(_, params)
			return textSize(params.Text, params.Size, params.Width)
		end,
		FilterStringAsync = function(_, text)
			task.wait(0.05)
			return filterResult(text)
		end,
	},
})

Core.def('PolicyService', {
	methods = {
		GetPolicyInfoForPlayerAsync = function()
			task.wait(0.05)
			return {
				ArePaidRandomItemsRestricted = false, IsPaidItemTradingAllowed = true, AllowedExternalLinkReferences = {},
				IsSubjectToChinaPolicies = false,
			}
		end,
	},
})

Core.def('LocalizationService', {
	get = {
		RobloxLocaleId = function()
			return 'en-us'
		end,
		SystemLocaleId = function()
			return 'en-us'
		end,
	},
})

Core.def('SocialService', {
	events = { 'GameInvitePromptClosed' },
	methods = {
		CanSendGameInviteAsync = function()
			return false
		end,
		PromptGameInvite = function() end,
	},
})

Core.def('MessagingService', {
	methods = {
		PublishAsync = function(_, topic, message)
			task.wait(0.05)
			for _, fn in Services.sharedStore[topic] or {} do
				task.spawn(fn, { Data = message, Sent = S.EPOCH + S.now })
			end
		end,
		SubscribeAsync = function(_, topic, fn)
			local list = Services.sharedStore[topic] or {}
			Services.sharedStore[topic] = list
			table.insert(list, fn)
			return Signal.new(S.current(), 'topic').proxy:Connect(function() end)
		end,
	},
})

Core.def('TextChatService', { events = { 'MessageReceived', 'SendingMessage' } })

return Services

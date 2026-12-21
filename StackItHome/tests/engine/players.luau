--!nocheck
-- Player methods, the mouse and animation tracks (which play nothing).
local T = require('./types')
local Core = require('./instance')
local World = require('./world')
local Store = require('./store')
local task = require('./scheduler').library() -- the virtual one

local data, DATA = Core.data, Core.DATA

local function track(d)
	local p = newproxy(true)
	T.TYPES[p] = 'Instance'
	local playing = false
	local stopped = require('./signal').new(d.ctx, 'AnimationTrack.Stopped')
	local values = { Length = 1, Looped = false, Priority = T.Enum.AnimationPriority.Core, Speed = 1, TimePosition = 0 }
	local methods = {
		Play = function()
			playing = true
		end,
		Stop = function()
			playing = false
		end,
		AdjustSpeed = function(_, s)
			values.Speed = s
		end,
		AdjustWeight = function() end,
		Destroy = function()
			playing = false
		end,
		GetMarkerReachedSignal = function()
			return require('./signal').new(d.ctx, 'marker').proxy
		end,
	}
	local mt = getmetatable(p)
	mt.__index = function(_, key)
		if key == 'IsPlaying' then
			return playing
		elseif key == 'Stopped' or key == 'Ended' then
			return stopped.proxy
		end
		local v = methods[key]
		if v == nil then
			v = values[key]
		end
		if v == nil then
			error('not implemented: AnimationTrack.' .. tostring(key), 2)
		end
		return v
	end
	mt.__newindex = function(_, key, v)
		values[key] = v
	end
	return p
end

Core.def('Animator', {
	methods = {
		LoadAnimation = function(self)
			return track(data(self))
		end,
		GetPlayingAnimationTracks = function()
			return {}
		end,
	},
})

-- PLAYER -----------------------------------------------------------------------------------------
local function flatDistance(self, point)
	local c = data(self).props.Character
	local m = c and DATA[Core.translate(c, data(self).ctx)]
	local r = m and Core.findChild(m, 'HumanoidRootPart')
	return r and (World.cframeOf(r).Position - point).Magnitude or 0
end

Core.def('Player', {
	events = { 'CharacterAdded', 'CharacterRemoving', 'CharacterAppearanceLoaded', 'Chatted', 'Idled', 'OnTeleport' },
	get = {
		UserId = function(d)
			return d.ext.userId
		end,
		AccountAge = function()
			return 100
		end,
		HasVerifiedBadge = function()
			return false
		end,
		LocaleId = function()
			return 'en-us'
		end,
	},
	methods = {
		GetNetworkPing = function()
			return 0.05
		end,
		DistanceFromCharacter = flatDistance,
		IsFriendsWith = function(self, userId)
			return Store.friends[data(self).ext.userId .. '_' .. userId] == true
		end,
		IsFriendsWithAsync = function(self, userId)
			local mine = data(self).ext.userId
			task.wait(Store.LATENCY)
			return Store.friends[mine .. '_' .. userId] == true
		end,
		IsInGroup = function()
			return false
		end,
		GetRankInGroup = function()
			return 0
		end,
		GetMouse = function(self)
			local d = data(self)
			d.ext.mouse = d.ext.mouse or Core.create('PlayerMouse', d.ctx)
			return d.ext.mouse.proxy
		end,
	},
})
Core.def('Mouse', { events = { 'Button1Down', 'Button1Up', 'Button2Down', 'Button2Up', 'Move', 'Idle' } })

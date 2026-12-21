--!strict
--[=[
    @class blueprint Sound
    @description: All game sounds, built only from Roblox's own library.
    Sound.play(name, pitch?). Without a pitch, 'Pop' climbs a scale while a pick-up run goes on.
]=]

local SoundService = game:GetService('SoundService')

-- Official sounds of the Roblox account (creator id 1), free for every experience. The old rbxasset://sounds
-- files (electronicpingshort.wav, splat.wav, ...) no longer ship with the client and would be silent.
local PING, CLICK, BRIGHT = 'rbxassetid://12221990', 'rbxassetid://15675032796', 'rbxassetid://15675059323'
local COINS, STINGER, CUTE = 'rbxassetid://127645268874265', 'rbxassetid://15675043410', 'rbxassetid://15675055424'
local BOOM, SPLAT, SPRING = 'rbxassetid://3149249837', 'rbxassetid://12222152', 'rbxassetid://12222124'
local PLUNK, WHOOSH, NEGATIVE = 'rbxassetid://12222054', 'rbxassetid://15674975792', 'rbxassetid://17208353912'
local THUNDER = 'rbxassetid://12222030'
local MUSIC = 'rbxassetid://9047837288' -- "Playful Promenade", APM library licensed for Roblox

-- Every sound is a few layers. To use your own audio, replace Id (and set Speed = 1).
type Layer = { Id: string, Speed: number, Volume: number, At: number? }
local SOUNDS: { [string]: { Layer } } = {
	Pop = { { Id = CLICK, Speed = 1.1, Volume = 0.45 }, { Id = PING, Speed = 0.75, Volume = 0.25 } },
	Coin = { { Id = PING, Speed = 1.6, Volume = 0.25 } },
	Cash = { { Id = COINS, Speed = 1, Volume = 0.6 }, { Id = PING, Speed = 1.26, Volume = 0.3, At = 0.08 }, { Id = PING, Speed = 1.5, Volume = 0.3, At = 0.16 } },
	Topple = { { Id = BOOM, Speed = 1.3, Volume = 0.35 }, { Id = SPLAT, Speed = 0.8, Volume = 0.6, At = 0.12 } },
	Buy = { { Id = BRIGHT, Speed = 1, Volume = 0.6 }, { Id = PING, Speed = 1.35, Volume = 0.35, At = 0.07 } },
	Click = { { Id = CLICK, Speed = 1, Volume = 0.5 } },
	Error = { { Id = NEGATIVE, Speed = 1, Volume = 0.5 } },
	Whoosh = { { Id = WHOOSH, Speed = 1, Volume = 0.5 } },
	New = { { Id = CUTE, Speed = 1, Volume = 0.5 }, { Id = PING, Speed = 1.8, Volume = 0.3, At = 0.09 } },
	Fanfare = { { Id = STINGER, Speed = 1, Volume = 0.7 } },
	Bonk = { { Id = SPRING, Speed = 1.1, Volume = 0.7 }, { Id = PLUNK, Speed = 1, Volume = 0.6 } },
	Storm = { { Id = THUNDER, Speed = 1.1, Volume = 0.4 }, { Id = STINGER, Speed = 0.8, Volume = 0.5, At = 0.25 } },
}

local VOICES = 4 -- copies per layer, so quick repeats overlap instead of cutting off
local RUN_GAP = 1.2 -- s without a pop ends the run
local SCALE = { 0, 2, 4, 7, 9 } -- pentatonic: every order sounds nice

local Sound = {}

local voices: { [Layer]: { Sound } } = {}
local nextVoice: { [Layer]: number } = {}
local run, lastPop = 0, 0

local function voice(layer: Layer): Sound
	local list = voices[layer]
	if not list then
		list = {}
		voices[layer] = list
	end
	local i = (nextVoice[layer] or 0) % VOICES + 1
	nextVoice[layer] = i
	local s = list[i]
	if not s then
		s = Instance.new('Sound')
		s.SoundId = layer.Id
		s.Volume = layer.Volume
		s.Parent = SoundService
		list[i] = s
	end
	return s
end

local function fire(layer: Layer, pitch: number)
	local s = voice(layer)
	s.PlaybackSpeed = layer.Speed * pitch
	s.TimePosition = 0
	s:Play()
end

function Sound.play(name: string, pitch: number?)
	local layers = SOUNDS[name]
	if not layers then
		return
	end
	local p = pitch or 1
	if name == 'Pop' and not pitch then
		local now = os.clock()
		run = if now - lastPop > RUN_GAP then 0 else run + 1
		lastPop = now
		local step = math.min(run, 14) -- stop climbing before it gets shrill
		p = 2 ^ ((SCALE[step % #SCALE + 1] + 12 * (step // #SCALE)) / 24)
	end
	for _, layer in layers do
		if layer.At then
			task.delay(layer.At, fire, layer, p)
		else
			fire(layer, p)
		end
	end
end

local music: Sound? = nil

--[=[ @public method music: background music on or off (only for this visit) ]=]
function Sound.music(on: boolean)
	local m: Sound = music or Instance.new('Sound')
	if not music then
		m.Name = 'StackMusic'
		m.SoundId = MUSIC
		m.Volume = 0.16
		m.Looped = true
		m.Parent = SoundService
		music = m
	end
	if on then
		m:Play()
	else
		m:Pause()
	end
end

function Sound.start()
	Sound.music(true)
end

return Sound

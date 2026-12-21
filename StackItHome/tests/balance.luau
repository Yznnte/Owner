--!nocheck
-- How does the tower feel? Runs the real pendulum against typical walking patterns and many seeds,
-- prints how often it falls, and fails when the promises of the design are broken.
local Balance = require('../src/shared/Balance')
local Config = require('../src/shared/Config')

local DT = 1 / 60
-- a humanoid reaches its speed within about 0.1 s
local function run(load, seed, seconds, wish, posOf)
	local s = Balance.new(seed)
	s.t = seed * 3.7
	local vx, vz, x, z = 0, 0, 0, 0
	local peak = 0
	for i = 1, seconds * 60 do
		local wx, wz = wish(i * DT, s, vx, vz)
		local f = Balance.speedFactor(load)
		vx += (wx * f - vx) * 0.2
		vz += (wz * f - vz) * 0.2
		x += vx * DT
		z += vz * DT
		local px, pz = x, z
		if posOf then px, pz = posOf(x, z) end
		if Balance.step(s, DT, vx, vz, load, px, pz) then return true, i * DT, 1 end
		peak = math.max(peak, Balance.lean(s))
	end
	return false, seconds, peak
end

local V = 22
local patterns = {
	stand = { 20, function() return 0, 0 end },
	['straight 12s then stop'] = { 15, function(t) return 0, if t < 12 then V else 0 end },
	['soft curve'] = { 14, function(t) local a = math.sin(t * 0.5) * 0.7 return math.sin(a) * V, math.cos(a) * V end },
	['90 turn'] = { 10, function(t) if t < 4 then return 0, V end return V, 0 end },
	['180 turn'] = { 10, function(t) return 0, if t < 4 then V else -V end },
	zigzag = { 12, function(t) return (if math.floor(t / 0.7) % 2 == 0 then 1 else -1) * V * 0.7, V * 0.7 end },
	-- a player who understood it: slows down in steps and steers into the lean
	['skilled way home'] = { 16, function(t, s)
		local push = math.clamp(s.x * 1.6 + s.vx * 0.5, -0.8, 0.8)
		local go = if t < 1 then t elseif t > 14 then math.max(0, 15 - t) else 1
		return push * V, go * V
	end },
}
local order = { 'stand', 'straight 12s then stop', 'soft curve', '90 turn', '180 turn', 'zigzag', 'skilled way home' }
local loads = { 0.4, 0.6, 0.8, 1, 1.2, 1.5, 1.8, 2.2, 3 }
local head = string.format('%-26s', 'falls % at load')
for _, l in loads do head ..= string.format('%7.1f', l) end
print(head)
local result = {}
for _, name in order do
	local p = patterns[name]
	local line = string.format('%-26s', name)
	result[name] = {}
	for _, l in loads do
		local falls, peakSum = 0, 0
		for seed = 1, 60 do
			local f, _, peak = run(l, seed, p[1], p[2])
			if f then falls += 1 end
			peakSum += peak
		end
		result[name][l] = falls / 60
		line ..= string.format('%4d/%.1f', math.floor(falls / 60 * 100), peakSum / 60)
	end
	print(line)
end

local bad = 0
local function want(ok, text) if not ok then bad += 1 print('FAIL ' .. text) end end
want(result.zigzag[0.6] == 0, 'a safe tower (0.6) never falls, whatever you do')
want(result['180 turn'][0.8] == 0, 'load 0.8 survives turning round')
want(result['straight 12s then stop'][1] == 0, 'load 1 survives walking and stopping')
want(result['180 turn'][1.2] >= 0.5, 'load 1.2 punishes a sudden about-turn')
want(result['straight 12s then stop'][1.8] >= 0.5, 'load 1.8 cannot be walked carelessly')
want(result['skilled way home'][1.5] <= 0.1, 'load 1.5 is possible with skill')
want(result['skilled way home'][3] >= 0.5, 'load 3 is madness')
want(result.stand[1.5] == 0, 'standing still is safe up to 1.5')
if bad > 0 then error(bad .. ' balance promises broken') end
print('balance ok')

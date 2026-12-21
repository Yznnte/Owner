--!strict
--[=[
    @class blueprint VisualMath
    @description: Small pure helpers of the client visuals (numbers only), so they can be tested in Lune.
]=]

local VisualMath = {}

--[=[ @public method arcY: height of a throw at t in [0, 1]; apex = extra height in the middle ]=]
function VisualMath.arcY(fromY: number, toY: number, apex: number, t: number): number
	return fromY + (toY - fromY) * t + 4 * apex * t * (1 - t)
end

function VisualMath.apexFor(dist: number): number
	return math.clamp(3 + dist * 0.3, 3, 14)
end

function VisualMath.flightTime(dist: number): number
	return math.clamp(0.45 + dist * 0.02, 0.45, 1.1)
end

--[=[ @public method inRange: culling with hysteresis, so things on the edge do not flicker (squared distances) ]=]
function VisualMath.inRange(shown: boolean, dist2: number, range: number, slack: number): boolean
	local r = if shown then range + slack else range
	return dist2 <= r * r
end

--[=[ @public method trimIndex: 1..5 by rebirths, 6 = the golden VIP stand ]=]
function VisualMath.trimIndex(rebirths: number, vip: boolean): number
	if vip then
		return 6
	end
	return math.clamp(math.floor(rebirths) + 1, 1, 5)
end

--[=[ @public method fitScale: scale that makes the largest side `fit` studs, never more than `most` ]=]
function VisualMath.fitScale(x: number, y: number, z: number, fit: number, most: number): number
	return math.min(most, fit / math.max(x, y, z, 0.01))
end

--[=[ @public method short: 950, 7.5K, 1M ]=]
function VisualMath.short(n: number): string
	local units = { '', 'K', 'M', 'B', 'T' }
	local i = 1
	while n >= 1000 and i < #units do
		n /= 1000
		i += 1
	end
	local text = string.format('%.1f', math.floor(n * 10 + 1e-6) / 10)
	return (string.gsub(text, '%.0$', '')) .. units[i]
end

return VisualMath

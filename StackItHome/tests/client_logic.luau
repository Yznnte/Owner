-- Pure helpers of the client visuals: lune run tests/client_logic.luau
local V = require('../src/client/VisualMath')

local function near(a: number, b: number)
	assert(math.abs(a - b) < 1e-6, `{a} ~= {b}`)
end

near(V.arcY(10, 2, 5, 0), 10)
near(V.arcY(10, 2, 5, 1), 2)
near(V.arcY(0, 0, 3, 0.5), 3)
assert(V.apexFor(0) == 3 and V.apexFor(1000) == 14)
assert(V.flightTime(0) == 0.45 and V.flightTime(1000) == 1.1)

assert(V.inRange(false, 260 * 260, 260, 20))
assert(not V.inRange(false, 270 * 270, 260, 20))
assert(V.inRange(true, 270 * 270, 260, 20))
assert(not V.inRange(true, 281 * 281, 260, 20))

assert(V.trimIndex(0, false) == 1 and V.trimIndex(4, false) == 5 and V.trimIndex(40, false) == 5)
assert(V.trimIndex(0, true) == 6)

near(V.fitScale(2, 7.2, 1, 3.6, 1.6), 0.5)
near(V.fitScale(1, 1, 1, 3.6, 1.6), 1.6)

assert(V.short(0) == '0' and V.short(950) == '950')
assert(V.short(7500) == '7.5K' and V.short(90000) == '90K')
assert(V.short(1000000) == '1M' and V.short(5e6) == '5M')

print('client_logic ok')

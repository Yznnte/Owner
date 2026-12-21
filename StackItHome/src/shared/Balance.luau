--!strict
--[=[
    @class blueprint Balance
    @description: The wobbling tower. A pure, deterministic pendulum that runs on the client (truth for
    the feeling), again on every other client (looks) and on the server (cheat check).

    x / z is the lean of the tower in world axes; 1 = it falls. Changing your walking speed kicks the
    tower the other way, so gentle steering is safe and a sharp turn is not. `load` = items / balance:
    below ~0.6 the tower practically cannot fall, at 1 a sharp turn is deadly, above 1.5 it is a circus act.
]=]

local Config = require('./Config')
local B = Config.Balance

export type State = {
	x: number, z: number, vx: number, vz: number, -- lean and its speed
	sx: number, sz: number, -- smoothed walking velocity
	t: number, seed: number,
	inBump: { [number]: boolean },
}

local Balance = {}

local STEP = 1 / 60

function Balance.new(seed: number?): State
	return { x = 0, z = 0, vx = 0, vz = 0, sx = 0, sz = 0, t = 0, seed = seed or 0, inBump = {} }
end

function Balance.reset(s: State)
	s.x, s.z, s.vx, s.vz = 0, 0, 0, 0
	table.clear(s.inBump)
end

function Balance.lean(s: State): number
	return math.sqrt(s.x * s.x + s.z * s.z)
end

function Balance.load(count: number, capacity: number): number
	return count / math.max(1, capacity)
end

--[=[ @public method pace: factor that turns this player's real velocity into the one `step` expects ]=]
function Balance.pace(speedStat: number): number
	return B.Speed / math.max(1, speedStat)
end

--[=[ @public method speedFactor: how much of the walking speed is left under this load ]=]
function Balance.speedFactor(load: number): number
	return 1 - B.SlowMax * math.clamp(load / 1.2, 0, 1)
end

--[=[ @public method kick: a push from outside (bonk, bump) along dx, dz ]=]
function Balance.kick(s: State, dx: number, dz: number, power: number, load: number)
	local f = power * math.clamp(load, 0.35, 1.5)
	s.vx += dx * f
	s.vz += dz * f
end

local function substep(s: State, dt: number, velX: number, velZ: number, load: number, posX: number, posZ: number)
	s.t += dt
	-- the walking speed, smoothed; its change is what throws the tower
	local a = 1 - math.exp(-dt / B.Smooth)
	local dx, dz = (velX - s.sx) * a, (velZ - s.sz) * a
	s.sx += dx
	s.sz += dz
	local gain = B.Gain * load ^ 1.25
	s.vx -= dx * gain
	s.vz -= dz * gain

	for i, h in Config.Hazards do
		local inside = posX >= h.X0 and posX <= h.X1 and posZ >= h.Z0 and posZ <= h.Z1
		if h.Kind == 'Bump' then
			if inside and not s.inBump[i] then
				s.inBump[i] = true
				local side = if math.sin(s.t * 7.3 + s.seed + i) >= 0 then 1 else -1
				Balance.kick(s, side * 0.8, if velZ >= 0 then -0.6 else 0.6, h.Push, load)
			elseif not inside then
				s.inBump[i] = nil
			end
		elseif inside then
			s.vx += h.Push * math.min(load, 1.6) * dt
		end
	end

	-- the tower never stands perfectly still: a slow sway that grows with the load
	local n = B.Noise * math.min(load, 2.5) ^ 2
	local t = s.t + s.seed
	s.vx += n * math.sin(t * 1.7) * math.sin(t * 0.63 + 1) * dt
	s.vz += n * math.sin(t * 1.3 + 2) * math.sin(t * 0.81) * dt

	local k = B.Stiff / (0.35 + load)
	local c = B.Damp / (0.55 + 0.45 * load)
	s.vx += (-k * s.x - c * s.vx) * dt
	s.vz += (-k * s.z - c * s.vz) * dt
	s.x += s.vx * dt
	s.z += s.vz * dt
end

--[=[
    @public method step
    @description: advances the tower. Returns true when it falls (lean above `limit`).
]=]
function Balance.step(
	s: State, dt: number, velX: number, velZ: number, load: number, posX: number, posZ: number, limit: number?
): boolean
	local max = limit or B.Limit
	if load <= 0 then
		Balance.reset(s)
		s.sx, s.sz = velX, velZ
		return false
	end
	local left = math.min(dt, 0.25)
	while left > 1e-6 do
		local d = math.min(STEP, left)
		left -= d
		substep(s, d, velX, velZ, load, posX, posZ)
		if s.x * s.x + s.z * s.z >= max * max then
			return true
		end
	end
	return false
end

return Balance

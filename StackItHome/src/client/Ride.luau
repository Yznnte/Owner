--!strict
--[=[
    @class blueprint Ride
    @description: Sitting on a friend's tower. The rider's own client moves the rider (it owns that
    character), so it looks smooth; when the tower falls the rider is thrown off in the same direction.
]=]

local RunService = game:GetService('RunService')

local State = require(script.Parent.State)
local Towers = require(script.Parent.Towers)
local Sound = require(script.Parent.Sound)

local Ride = {}

local carrier: number? = nil
local since = 0
local fell: { [number]: { At: number, X: number, Z: number } } = {}

local function body(): (Humanoid?, BasePart?)
	local char = State.Me.Character
	local hum = char and char:FindFirstChildOfClass('Humanoid')
	local root = char and char:FindFirstChild('HumanoidRootPart') :: BasePart?
	return hum, root
end

function Ride.carrier(): number?
	return carrier
end

function Ride.start()
	State.on('Topple', function(userId: number, x: number, z: number)
		fell[userId] = { At = os.clock(), X = x, Z = z }
	end)
	State.on('Ride', function(rider: number, on: number)
		if rider ~= State.Me.UserId then
			return
		end
		local hum, root = body()
		if on ~= 0 then
			carrier, since = on, os.clock()
			if hum then
				hum.Sit = true
			end
			Sound.play('Whoosh')
			return
		end
		local old = carrier
		carrier = nil
		if hum then
			hum.Sit = false
		end
		local f = if old then fell[old] else nil
		if root and f and os.clock() - f.At < 0.5 then
			root.AssemblyLinearVelocity = Vector3.new(f.X * 48, 52, f.Z * 48)
			root.AssemblyAngularVelocity = Vector3.new(f.Z * 14, 0, -f.X * 14)
		elseif root then
			root.AssemblyLinearVelocity = Vector3.new(0, 30, 0)
		end
	end)
	RunService.PreSimulation:Connect(function()
		local on = carrier
		if not on then
			return
		end
		local hum, root = body()
		local top = Towers.top(on)
		if not hum or not root then
			return
		end
		if top then
			root.CFrame = top * CFrame.new(0, 1.6, 0)
			root.AssemblyLinearVelocity = Vector3.zero
			root.AssemblyAngularVelocity = Vector3.zero
		end
		if os.clock() - since > 0.7 and not hum.Sit then -- the jump button stands up: that means "let me off"
			since = os.clock()
			State.send('HopOff')
		end
	end)
end

return Ride

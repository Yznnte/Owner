--!strict
--[=[
    @class blueprint Walk
    @description: Walking speed and camera under a tower. A loaded player starts softly (so a keyboard is as
    fair as a thumbstick), and the camera steps back far enough to see how high it has become.
]=]

local RunService = game:GetService('RunService')
local ReplicatedStorage = game:GetService('ReplicatedStorage')

local Shared = ReplicatedStorage:WaitForChild('Stack', 30)
local Balance = require(Shared.Balance)
local State = require(script.Parent.State)
local Towers = require(script.Parent.Towers)

local NEAR, FAR = 16, 78

local Walk = {}

local ramp = 1
local zoom = NEAR
local tall = false

local function step(dt: number)
	local view = State.View
	local char = State.Me.Character
	local hum = char and char:FindFirstChildOfClass('Humanoid')
	if not view or not hum then
		return
	end
	local load = Towers.load()
	if load > 0.3 and hum.MoveDirection.Magnitude < 0.05 then
		ramp = 0.45
	else
		ramp = math.min(1, ramp + dt * 1.3)
	end
	local speed = view.Speed * Balance.speedFactor(load) * (if load > 0.3 then ramp else 1)
	if math.abs(hum.WalkSpeed - speed) > 0.05 then
		hum.WalkSpeed = speed
	end

	local height = Towers.height(State.Me.UserId)
	local goal = math.clamp(NEAR + height * 0.8, NEAR, FAR)
	zoom += (goal - zoom) * math.min(1, dt * 2.5)
	local lift = math.min(height * 0.32, 18)
	hum.CameraOffset = hum.CameraOffset:Lerp(Vector3.new(0, lift, 0), math.min(1, dt * 2.5))
	if height > 5 then
		tall = true
		State.Me.CameraMaxZoomDistance = zoom + 22
		State.Me.CameraMinZoomDistance = zoom * 0.85
	elseif tall then
		-- bring the camera back once, then the player is free to zoom again
		State.Me.CameraMinZoomDistance = 0.5
		State.Me.CameraMaxZoomDistance = math.max(zoom + 2, NEAR + 2)
		if zoom < NEAR + 1 then
			tall = false
			State.Me.CameraMaxZoomDistance = 40
		end
	end
end

function Walk.start()
	State.Me.CameraMaxZoomDistance = 40
	RunService.Heartbeat:Connect(step)
end

return Walk

--!strict
--[=[
    @class blueprint Mood
    @description: The light changes with the zone you stand in: warm at home, crisp on the ice, night on the
    moon. Only for this player, eased, and only written while something changes.
]=]

local Lighting = game:GetService('Lighting')
local RunService = game:GetService('RunService')

local State = require(script.Parent.State)

type Look = { Z: number, Clock: number, Ambient: Color3, Haze: Color3 }
-- ClockTime past 24 keeps the way from afternoon to night monotonous
local LOOKS: { Look } = {
	{ Z = 0, Clock = 14, Ambient = Color3.fromRGB(143, 153, 173), Haze = Color3.fromRGB(199, 227, 255) },
	{ Z = 430, Clock = 14.6, Ambient = Color3.fromRGB(165, 145, 170), Haze = Color3.fromRGB(255, 214, 236) },
	{ Z = 580, Clock = 15.4, Ambient = Color3.fromRGB(145, 165, 195), Haze = Color3.fromRGB(214, 240, 255) },
	{ Z = 640, Clock = 17.4, Ambient = Color3.fromRGB(150, 135, 185), Haze = Color3.fromRGB(226, 170, 214) },
	{ Z = 700, Clock = 24, Ambient = Color3.fromRGB(128, 122, 190), Haze = Color3.fromRGB(70, 60, 130) },
}

local Mood = {}

--[=[ @public method at: the look at a depth of the map ]=]
function Mood.at(z: number): (number, Color3, Color3)
	for i = 1, #LOOKS - 1 do
		local a, b = LOOKS[i], LOOKS[i + 1]
		if z < b.Z then
			local k = math.clamp((z - a.Z) / (b.Z - a.Z), 0, 1)
			return a.Clock + (b.Clock - a.Clock) * k, a.Ambient:Lerp(b.Ambient, k), a.Haze:Lerp(b.Haze, k)
		end
	end
	local last = LOOKS[#LOOKS]
	return last.Clock, last.Ambient, last.Haze
end

function Mood.start()
	local air = Lighting:FindFirstChildOfClass('Atmosphere')
	local shown, wait = 0, 0
	RunService.Heartbeat:Connect(function(dt)
		wait += dt
		if wait < 0.05 then
			return
		end
		local char = State.Me.Character
		local root = char and char:FindFirstChild('HumanoidRootPart') :: BasePart?
		if root then
			local z = shown + (root.Position.Z - shown) * math.min(1, wait * 2)
			if math.abs(z - shown) > 0.5 then
				shown = z
				local clock, ambient, haze = Mood.at(z)
				Lighting.ClockTime = clock % 24
				Lighting.OutdoorAmbient = ambient
				if air then
					air.Color = haze
				end
			end
		end
		wait = 0
	end)
end

return Mood

-- Puts code (rojo) and map (tools/world) into one place file:
--   rojo build default.project.json -o build/code.rbxl && lune run tools/build.luau
local fs = require('@lune/fs')
local roblox = require('@lune/roblox')

local game = roblox.deserializePlace(fs.readFile('build/code.rbxl'))
local Workspace = game:GetService('Workspace')
local world = require('./world/build')()
world.Parent = Workspace

-- something to stand on for the first half second, before the server puts the player on a plot
local spawn = roblox.Instance.new('SpawnLocation')
spawn.Name = 'FirstSpawn'
spawn.Anchored, spawn.CanCollide, spawn.Transparency = true, false, 1
spawn.Size = roblox.Vector3.new(6, 1, 6)
spawn.CFrame = roblox.CFrame.new(0, 0.5, 20) * roblox.CFrame.Angles(0, math.pi, 0)
spawn.Neutral = true
spawn.Duration = 0
spawn.Parent = Workspace

local sky = roblox.Instance.new('Sky')
sky.CelestialBodiesShown = true -- stars over the moon base
sky.Parent = game:GetService('Lighting')

local parts, scripts = 0, 0
for _, d in game:GetDescendants() do
	if d:IsA('BasePart') then parts += 1 end
	if d:IsA('LuaSourceContainer') then scripts += 1 end
end
fs.writeFile('build/StackItHome.rbxl', roblox.serializePlace(game))
print('build/StackItHome.rbxl', parts .. ' parts', scripts .. ' scripts')

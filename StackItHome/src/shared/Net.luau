--!strict
--[=[
    @class blueprint Net
    @description: The two RemoteEvents of the game. ToClient(kind, ...) and ToServer(kind, ...).
    The kinds and their arguments are listed in SPEC.md. The server ignores unknown kinds and
    everything over its rate limit; nobody is ever kicked for it.
]=]

local RunService = game:GetService('RunService')
local ReplicatedStorage = game:GetService('ReplicatedStorage')

local Net = {}

local function remote(name: string): RemoteEvent
	if RunService:IsServer() then
		local old = ReplicatedStorage:FindFirstChild(name)
		if old then
			return old :: RemoteEvent
		end
		local r = Instance.new('RemoteEvent')
		r.Name = name
		r.Parent = ReplicatedStorage
		return r
	end
	local r = ReplicatedStorage:WaitForChild(name, 30)
	assert(r, 'the server did not create ' .. name)
	return r :: RemoteEvent
end

Net.ToClient = remote('StackToClient')
Net.ToServer = remote('StackToServer')

return Net

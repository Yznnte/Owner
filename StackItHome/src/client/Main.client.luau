--!strict
--[=[
    @class blueprint Main
    @description: Starts every client module. One broken module must not take the others down.
]=]

local MODULES = { 'Fx', 'Sound', 'LootView', 'Towers', 'Walk', 'Ride', 'Stands', 'Hazards', 'Mood', 'UI', 'Guide' }

for _, name in MODULES do
	local ok, err = pcall(function()
		local module = script.Parent:WaitForChild(name, 30)
		local api = require(module) :: any
		local start = api.start :: (() -> ())?
		if start then
			start()
		end
	end)
	if not ok then
		warn('[Stack] ' .. name .. ' did not start: ' .. tostring(err))
	end
end

require(script.Parent.State).start()

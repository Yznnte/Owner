--!strict
--[=[
    @class blueprint Progress
    @description: How far the player is, so the first minute stays empty: upgrades after the first
    delivery, the side buttons after the second.
]=]

local State = require(script.Parent.Parent.State)

local Progress = {}

local count: number? = nil -- nil until the first Sync
local listeners: { () -> () } = {}

local function changed()
	for _, fn in listeners do
		fn()
	end
end

State.on('Sync', function()
	local view = State.View
	if view and count == nil then
		-- someone who comes back has seen the start already
		count = if view.Delivered > 0 or view.Rebirths > 0 then 2 else 0
		changed()
	end
end)

State.on('Bank', function(userId: number)
	if userId == State.Me.UserId then
		count = (count or 0) + 1
		changed()
	end
end)

function Progress.deliveries(): number
	return count or 0
end

function Progress.onChange(fn: () -> ())
	table.insert(listeners, fn)
end

--[=[ @public method columnTop: where the two right-hand columns start; centred a bit high on big screens ]=]
function Progress.columnTop(height: number): number
	return math.max(8, math.floor((height - 430) * 0.4) + 8)
end

return Progress

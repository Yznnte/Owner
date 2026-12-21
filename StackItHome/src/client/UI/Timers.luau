--!strict
--[=[
    @class blueprint Timers
    @description: Small pills on top centre: the running Loot Storm and the wanted item.
]=]

local ReplicatedStorage = game:GetService('ReplicatedStorage')
local RunService = game:GetService('RunService')

local Shared = ReplicatedStorage:WaitForChild('Stack', 30)
local Config = require(Shared.Config)
local Items = require(Shared.Items)

local Kit = require(script.Parent.Kit)
local State = require(script.Parent.Parent.State)

local Timers = {}

function Timers.start(ctx: Kit.Ctx)
	local root = ctx.layer('Timers', 11)
	local row = Kit.frame(root, {
		AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 8), Size = UDim2.fromOffset(420, 34),
	})
	Kit.list(row, true, 10, { HorizontalAlignment = Enum.HorizontalAlignment.Center })

	local function pill(order: number, color: Color3): (Frame, TextLabel)
		local p = Kit.card(row, {
			LayoutOrder = order, Size = UDim2.fromOffset(200, 34), BackgroundColor3 = color, Visible = false,
		}, 17)
		local l = Kit.label(p, '', 18, {
			Position = UDim2.fromOffset(10, 4), Size = UDim2.new(1, -20, 1, -8), TextColor3 = Kit.White,
		}, 2)
		return p, l
	end
	local storm, stormText = pill(1, Kit.Balance)
	local wanted, wantedText = pill(2, Kit.Boots)

	local wait = 0
	RunService.Heartbeat:Connect(function(dt)
		wait -= dt
		if wait > 0 then
			return
		end
		wait = 0.2
		local now = workspace:GetServerTimeNow()
		storm.Visible = State.StormEnds > now
		if storm.Visible then
			stormText.Text = '⛈️ Loot Storm ' .. Kit.clock(State.StormEnds - now)
		end
		local item = State.WantedKey and Items.List[State.WantedKey]
		wanted.Visible = item ~= nil and State.WantedEnds > now
		if item and wanted.Visible then
			wantedText.Text = `⭐ {item.Name} x{Config.Wanted.Mult}  {Kit.clock(State.WantedEnds - now)}`
		end
	end)
end

return Timers

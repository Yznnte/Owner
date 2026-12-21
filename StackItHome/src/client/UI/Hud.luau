--!strict
--[=[
    @class blueprint Hud
    @description: Top left: cash (counts up) with income, and the own stack with its balance meter.
]=]

local ReplicatedStorage = game:GetService('ReplicatedStorage')
local RunService = game:GetService('RunService')
local SocialService = game:GetService('SocialService')

local Config = require(ReplicatedStorage:WaitForChild('Stack', 30).Config)
local Kit = require(script.Parent.Kit)
local State = require(script.Parent.Parent.State)
local Progress = require(script.Parent.Progress)
local Sound = require(script.Parent.Parent.Sound)
local Towers = require(script.Parent.Parent.Towers)

local Hud = {}

local GREEN = Color3.fromRGB(62, 200, 90)

local function meterColor(danger: number): Color3
	if danger < 0.5 then
		return GREEN:Lerp(Kit.Yellow, danger * 2)
	end
	return Kit.Yellow:Lerp(Kit.Red, math.min(danger * 2 - 1, 1))
end

function Hud.start(ctx: Kit.Ctx)
	local root = ctx.layer('Hud', 10)

	local cashCard = Kit.card(root, { Name = 'Cash', Position = UDim2.fromOffset(10, 8), Size = UDim2.fromOffset(212, 70) })
	local cash = Kit.label(cashCard, '$0', 36, {
		Position = UDim2.fromOffset(10, 4), Size = UDim2.new(1, -20, 0, 42), TextColor3 = Kit.Cash,
		TextXAlignment = Enum.TextXAlignment.Left,
	}, 2)
	local income = Kit.label(cashCard, '$0/s', 16, {
		Position = UDim2.fromOffset(12, 46), Size = UDim2.new(1, -24, 0, 18), Font = Kit.Body,
		TextColor3 = Kit.Grey, TextXAlignment = Enum.TextXAlignment.Left,
	})

	local stack = Kit.card(root, { Name = 'Stack', Position = UDim2.fromOffset(10, 88), Size = UDim2.fromOffset(212, 68) })
	local count = Kit.label(stack, 'x0', 32, {
		Position = UDim2.fromOffset(10, 6), Size = UDim2.fromOffset(70, 34), TextXAlignment = Enum.TextXAlignment.Left,
	})
	local safe = Kit.label(stack, '', 17, {
		Position = UDim2.fromOffset(82, 12), Size = UDim2.new(1, -92, 0, 24), Font = Kit.Body,
		TextXAlignment = Enum.TextXAlignment.Right,
	})
	local track = Kit.card(stack, {
		Position = UDim2.fromOffset(10, 45), Size = UDim2.new(1, -20, 0, 14), BackgroundColor3 = Kit.Soft,
	}, 7)
	local fill = Kit.frame(track, { Size = UDim2.fromScale(0, 1), BackgroundTransparency = 0, BackgroundColor3 = GREEN })
	Kit.corner(fill, 7)
	-- the mark where 'safe' ends; the bar runs to 1.2x, where a sharp turn is deadly
	Kit.frame(track, {
		Position = UDim2.new(1 / 1.2, -1, 0, 0), Size = UDim2.new(0, 3, 1, 0), BackgroundTransparency = 0,
		BackgroundColor3 = Kit.Ink, ZIndex = 2,
	})

	-- friends make everybody richer; the button waits until the player knows the game
	local invite, inviteText = Kit.textButton(root, Kit.Balance, '👥 Invite', 20, {
		Name = 'Invite', Position = UDim2.fromOffset(10, 164), Size = UDim2.fromOffset(150, 38), Visible = false,
	}, function()
		task.spawn(pcall, function()
			if SocialService:CanSendGameInviteAsync(State.Me) then
				SocialService:PromptGameInvite(State.Me)
			end
		end)
	end)
	local function friends()
		local view = State.View
		local bonus = Config.Friends.Bonus * 100 * math.min(view and view.Friends or 0, Config.Friends.Max)
		inviteText.Text = if bonus > 0 then `👥 Friends +{math.floor(bonus + 0.5)}%` else '👥 Invite +10%'
		invite.Visible = Progress.deliveries() >= 2
	end
	State.on('Sync', friends)
	Progress.onChange(friends)

	local steady = Kit.label(root, 'WHOA! Walk straight!', 34, {
		Name = 'Steady', AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.64),
		Size = UDim2.fromOffset(340, 44), TextColor3 = Kit.Yellow, Visible = false,
	}, 3)
	State.on('LeanWarn', function(on: boolean)
		steady.Visible = on
		if on then
			Kit.pop(steady, 0.6)
			Sound.play('Whoosh', 0.7)
		end
	end)

	local shown, target, lastText, lastCount = 0, 0, '', 0
	local synced = false

	local function read()
		local view = State.View
		if not view then
			return
		end
		target = view.Cash
		if not synced then
			shown, synced = target, true
		end
		income.Text = '+' .. Kit.money(view.Income) .. '/s'
		if view.Income > 0 and view.Income < 10 then -- the first exhibits earn less than $1
			income.Text = string.format('+$%.1f/s', view.Income)
		end
	end
	State.on('Sync', read)
	State.on('Cash', function()
		local view = State.View
		if view and view.Cash - target > view.Income * 1.6 + 1 then -- a real pay-out, not the museum's tick
			Kit.pop(cashCard, 1.06)
		end
		read()
	end)

	RunService.RenderStepped:Connect(function(dt)
		if shown ~= target then
			shown += (target - shown) * math.min(1, dt * 7)
			if math.abs(target - shown) < 1 then
				shown = target
			end
		end
		local text = Kit.money(shown)
		if text ~= lastText then
			cash.Text, lastText = text, text
		end

		local n = #State.myStack()
		local capacity = State.View and State.View.Capacity or 8
		local load = n / math.max(1, capacity)
		local lean = if n > 0 then Towers.lean() else 0
		-- red means "it may fall": either it leans now, or it is far above what is safe
		local over = if load > 1 then 0.5 + (load - 1) / 0.2 * 0.5 else (load - 0.8) * 1.5
		local danger = math.clamp(math.max(lean, over), 0, 1)
		fill.Size = UDim2.fromScale(math.clamp(load / 1.2, 0, 1), 1)
		fill.Visible = n > 0
		fill.BackgroundColor3 = meterColor(danger)
		count.Text = 'x' .. n
		local max = math.floor(capacity)
		local word = if load >= 1.2 then '  careful!' elseif load > 1 then '  wobbly!' else ' safe'
		safe.Text = n .. ' / ' .. max .. word
		safe.TextColor3 = if load > 1 then Kit.Red else Kit.Ink
		if n > lastCount then
			Kit.pop(count, 1.25)
		end
		lastCount = n
	end)
end

return Hud

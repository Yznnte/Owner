--!strict
--[=[
    @class blueprint Messages
    @description: Toasts on top, short big shouts in the middle, gift amounts. Nothing flashes.
    While the pay-out banner is up they wait their turn so nothing overlaps.
]=]

local ReplicatedStorage = game:GetService('ReplicatedStorage')
local TweenService = game:GetService('TweenService')

local Shared = ReplicatedStorage:WaitForChild('Stack', 30)
local Config = require(Shared.Config)

local Kit = require(script.Parent.Kit)
local Banner = require(script.Parent.Banner)
local State = require(script.Parent.Parent.State)
local Sound = require(script.Parent.Parent.Sound)

local Messages = {}

local MAX_TOASTS = 2
local TONES: { [string]: Color3 } = { good = Kit.Cash, bad = Kit.Red, info = Kit.Settings }

function Messages.start(ctx: Kit.Ctx)
	local root = ctx.layer('Messages', 45)
	local toasts = Kit.frame(root, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 50) })
	Kit.list(toasts, false, 6, { HorizontalAlignment = Enum.HorizontalAlignment.Center })

	-- Guide's sentence sits 90..130 pixels down (unscaled): step below it while it is there
	local guided = false
	local top = 50
	local function place()
		local screen = root.Parent :: ScreenGui
		local scale = screen.AbsoluteSize.Y / math.max(1, ctx.size().Y)
		top = if guided then math.max(50, 138 / math.max(0.1, scale)) else 50
		toasts.Position = UDim2.new(0.5, 0, 0, top)
		toasts.Size = UDim2.fromOffset(math.clamp(ctx.size().X - 500, 340, 440), MAX_TOASTS * 44)
	end
	ctx.onResize(place)
	State.on('GuideText', function(text: string?)
		guided = text ~= nil
		place()
	end)

	local busy = false
	local waiting: { () -> () } = {}
	local function when(fn: () -> ())
		if busy then
			table.insert(waiting, fn)
			while #waiting > 3 do
				table.remove(waiting, 1)
			end
		else
			fn()
		end
	end
	Banner.onShow(function(open: boolean)
		busy = open
		toasts.Visible = not open
		local big = root:FindFirstChild('Shout') :: TextLabel?
		if open and big then
			big:Destroy()
		end
		if not open then
			local list = table.clone(waiting)
			table.clear(waiting)
			for _, fn in list do
				fn()
			end
		end
	end)

	local order = 0
	local live: { Frame } = {}
	local function toast(text: string, tone: string)
		when(function()
			order += 1
			local t = Kit.card(toasts, {
				LayoutOrder = order, Size = UDim2.new(1, 0, 0, 38), BackgroundColor3 = TONES[tone] or TONES.info,
			}, 14)
			Kit.label(t, text, 19, {
				Position = UDim2.fromOffset(10, 3), Size = UDim2.new(1, -20, 1, -6), TextColor3 = Kit.White,
			}, 2)
			Kit.pop(t, 0.7)
			table.insert(live, t)
			while #live > MAX_TOASTS do
				(table.remove(live, 1) :: Frame):Destroy()
			end
			task.delay(3, function()
				local i = table.find(live, t)
				if i then
					table.remove(live, i)
					t:Destroy()
				end
			end)
		end)
	end

	local function shout(text: string, color: Color3)
		when(function()
			local old = root:FindFirstChild('Shout')
			if old then
				old:Destroy()
			end
			local l = Kit.label(root, text, 58, {
				Name = 'Shout', AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, top + 92),
				Size = UDim2.fromOffset(math.clamp(ctx.size().X - 480, 360, 560), 66), TextColor3 = color,
			}, 4)
			Kit.pop(l, 0.4)
			task.delay(1.3, function()
				local info = TweenInfo.new(0.35)
				TweenService:Create(l, info, { TextTransparency = 1 }):Play()
				local rim = l:FindFirstChildOfClass('UIStroke')
				if rim then
					TweenService:Create(rim, info, { Transparency = 1 }):Play()
				end
				task.delay(0.4, function()
					l:Destroy()
				end)
			end)
		end)
	end

	State.on('Toast', toast)
	State.on('Topple', function(userId: number, _: number, _: number, count: number)
		if userId == State.Me.UserId and count > 0 then
			shout('TIMBER!', Kit.Boots)
		end
	end)
	State.on('Storm', function(ends: number, byName: string?)
		if ends > workspace:GetServerTimeNow() then
			shout('LOOT STORM!', Kit.Yellow)
			Sound.play('Storm')
			if byName then
				toast(byName .. ' started a Loot Storm!', 'info')
			end
		end
	end)
	State.on('Kick', function(_: number, _: number, _: number, byName: string)
		toast(byName .. ' bonked you!', 'bad')
	end)
	State.on('Fell', function()
		shout('SPLAT!', Kit.Balance)
	end)
	State.on('Gift', function(kind: string, amount: number)
		local money = Kit.money(amount)
		if kind == 'Daily' then
			toast(`🎁 Daily gift: +{money}`, 'good')
		elseif kind == 'Offline' then
			toast(`Your museum earned {money} while you were away!`, 'good')
		else
			toast(`Thanks for the ride: +{money}`, 'good')
		end
	end)
	State.on('Rebirth', function(userId: number, rebirths: number)
		if userId == State.Me.UserId then
			shout('REBIRTH!', Kit.Rebirth)
			toast(`Rebirth {rebirths}: you earn more now!`, 'good')
		end
	end)

	local zone: number? = nil
	State.on('Sync', function()
		local view = State.View
		if not view then
			return
		end
		if zone and view.Zone > zone and Config.Zones[view.Zone] then
			shout(Config.Zones[view.Zone].Name .. ' is open!', Kit.Yellow)
		end
		zone = view.Zone
	end)
end

return Messages

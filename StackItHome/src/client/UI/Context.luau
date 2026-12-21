--!strict
--[=[
    @class blueprint Context
    @description: Bottom centre, above the thumbs: the buttons that only fit the place you stand in.
    Open a gate, hop on a friend, hop off, bonk. Keys E and F, gamepad X and Y.
    The server checks everything again; this only decides what to offer.
]=]

local Players = game:GetService('Players')
local ReplicatedStorage = game:GetService('ReplicatedStorage')
local RunService = game:GetService('RunService')
local UserInputService = game:GetService('UserInputService')

local Shared = ReplicatedStorage:WaitForChild('Stack', 30)
local Config = require(Shared.Config)

local Kit = require(script.Parent.Kit)
local Banner = require(script.Parent.Banner)
local State = require(script.Parent.Parent.State)
local Sound = require(script.Parent.Parent.Sound)

local Context = {}

local GATE_REACH = 14

local function position(player: Player): Vector3?
	local character = player.Character
	local root = character and character:FindFirstChild('HumanoidRootPart')
	return root and (root :: BasePart).Position
end

-- the gate to zone n stands across the road where zone n-1 ends
local function gateDistance(pos: Vector3, zone: number): number
	local dx = math.max(math.abs(pos.X) - Config.RoadWidth / 2, 0)
	local dz = pos.Z - Config.Zones[zone - 1].Z1
	return math.sqrt(dx * dx + dz * dz)
end

local function isRidden(userId: number): boolean
	for _, carrier in State.Riders do
		if carrier == userId then
			return true
		end
	end
	return false
end

-- nearest other player within `reach` whose tower has at least `min` items
local function nearest(from: Vector3, reach: number, min: number, ok: (Player, Vector3) -> boolean): Player?
	local best: Player? = nil
	local distance = reach
	for _, other in Players:GetPlayers() do
		local at = if other ~= State.Me then position(other) else nil
		local stack = State.Stacks[other.UserId]
		if at and stack and #stack >= min then
			local d = (at - from).Magnitude
			if d <= distance and ok(other, at) then
				best, distance = other, d
			end
		end
	end
	return best
end

function Context.start(ctx: Kit.Ctx)
	local root = ctx.layer('Context', 13)
	local row = Kit.frame(root, {
		AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -16), Size = UDim2.fromOffset(640, 64),
	})
	Kit.list(row, true, 12, { HorizontalAlignment = Enum.HorizontalAlignment.Center })

	-- on short screens the pay-out reaches down here for a few seconds
	Banner.onShow(function(open: boolean, bottom: number)
		row.Visible = not (open and bottom > ctx.size().Y - 84)
	end)

	local keyboard = UserInputService.KeyboardEnabled and not UserInputService.TouchEnabled
	local rideTarget: number? = nil
	local bonkTarget: number? = nil
	local gateZone: number? = nil
	local bonkedAt = 0

	local function ride()
		if State.Riders[State.Me.UserId] then
			Sound.play('Click')
			State.send('HopOff')
		elseif rideTarget then
			Sound.play('Click')
			State.send('Ride', rideTarget)
		end
	end
	local function bonk()
		if bonkTarget then
			bonkedAt = os.clock()
			State.send('Bonk', bonkTarget)
			bonkTarget = nil
		end
	end
	local function unlock()
		local view = State.View
		if gateZone and view then
			if view.Cash >= Config.Zones[gateZone].Cost then
				Sound.play('Click')
				State.send('Unlock', gateZone)
			else
				Sound.play('Error')
			end
		end
	end

	local function make(order: number, color: Color3, width: number, key: string, onTap: () -> ()): (TextButton, TextLabel)
		local b, l = Kit.textButton(row, color, '', 28, {
			LayoutOrder = order, Size = UDim2.fromOffset(width, 64), Visible = false,
		}, onTap)
		if keyboard and key ~= '' then
			local hint = Kit.card(b, { Position = UDim2.fromOffset(-6, -8), Size = UDim2.fromOffset(26, 26) }, 8)
			Kit.label(hint, key, 18, {})
		end
		return b, l
	end
	local gateButton, gateText = make(1, Kit.Cash, 300, '', unlock)
	local rideButton, rideText = make(2, Kit.Shop, 180, 'E', ride)
	local bonkButton, bonkText = make(3, Kit.Red, 180, 'F', bonk)
	bonkText.Text = 'Bonk!'

	local function offer(b: TextButton, show: boolean)
		if show and not b.Visible then
			b.Visible = true
			Kit.pop(b, 0.6)
		elseif not show then
			b.Visible = false
		end
	end

	local function look()
		local view = State.View
		local me = position(State.Me)
		rideTarget, bonkTarget, gateZone = nil, nil, nil
		local riding = State.Riders[State.Me.UserId] ~= nil
		if view and me and not riding then
			local zone = view.Zone + 1
			if Config.Zones[zone] and gateDistance(me, zone) <= GATE_REACH then
				gateZone = zone
				local cost = Config.Zones[zone].Cost
				gateText.Text = `Open {Config.Zones[zone].Name} {Kit.money(cost)}`
				gateButton.BackgroundColor3 = if view.Cash >= cost then Kit.Cash else Kit.Grey
			end
			local friend = nearest(me, Config.Ride.Reach, Config.Ride.MinStack, function(other)
				return not isRidden(other.UserId) and not State.Riders[other.UserId]
			end)
			-- only with empty hands and nobody on your own head
			local free = #State.myStack() == 0 and not isRidden(State.Me.UserId)
			rideTarget = if free and friend then friend.UserId else nil
			-- nobody can be bonked at home; the server may mark protected players with CanBonk = false
			if view.Bonk and me.Z > Config.SafeZ and os.clock() - bonkedAt > Config.Bonk.Cooldown then
				local victim = nearest(me, Config.Bonk.Reach, Config.Bonk.MinStack, function(other, at)
					return at.Z > Config.SafeZ and other:GetAttribute('CanBonk') ~= false
				end)
				bonkTarget = victim and victim.UserId
			end
		end
		rideText.Text = if riding then 'Hop off' else 'Hop on!'
		offer(gateButton, gateZone ~= nil)
		offer(rideButton, riding or rideTarget ~= nil)
		offer(bonkButton, bonkTarget ~= nil)
	end

	local wait = 0
	RunService.Heartbeat:Connect(function(dt)
		wait -= dt
		if wait <= 0 then
			wait = 0.15
			look()
		end
	end)

	UserInputService.InputBegan:Connect(function(input, processed)
		if processed then
			return
		end
		local key = input.KeyCode
		if key == Enum.KeyCode.E or key == Enum.KeyCode.ButtonX then
			if rideButton.Visible then
				ride()
			else
				unlock()
			end
		elseif key == Enum.KeyCode.F or key == Enum.KeyCode.ButtonY then
			bonk()
		end
	end)
end

return Context

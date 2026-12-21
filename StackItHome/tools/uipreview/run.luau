--[=[
    @class blueprint UiPreview
    @description: Plays a few situations through the real UI code and writes each screen as JSON.
    Use (project folder): lune run tools/uipreview/run "$PWD" <out>   then   node tools/uipreview/render.js <out>
]=]

local fs = require('@lune/fs')
local process = require('@lune/process')
local roblox = require('@lune/roblox')
local serde = require('@lune/serde')
local Stub = require('./stub')
local dump = require('./dump')

local ROOT = process.args[1] or '.'
local OUT = process.args[2] or 'out'
fs.writeDir(OUT)

local SCREENS = {
	{ name = 'phone', size = { 812, 375 }, inset = 58, touch = true },
	{ name = 'hd', size = { 1280, 720 }, inset = 58, touch = false },
	{ name = 'tablet', size = { 1024, 768 }, inset = 58, touch = true },
}

local function view(extra)
	local museum = {}
	for zone = 1, 3 do
		for slot = 1, if zone == 1 then 8 else 6 - zone do
			local i = (slot - 1) % 5 + 1
			museum[zone .. '_' .. slot] = { N = ({ 1, 6, 30, 80, 300 })[i], V = ({ 'N', 'N', 'S', 'G', 'R' })[i] }
		end
	end
	local v = {
		Cash = 1240, Up = { Balance = 7, Boots = 4, Magnet = 2 }, Zone = 1, Museum = museum, Rebirths = 0, Best = 11,
		BestPay = 900, Delivered = 40, Bonk = true, Income = 38, Mult = 1.1, Capacity = 14, Speed = 20, Radius = 6,
		DailyAt = 0, Steps = {}, Passes = {},
	}
	for k, x in extra or {} do
		v[k] = x
	end
	return v
end

local function stack(n)
	local s = {}
	for i = 1, n do
		s[i] = { K = '1_' .. ((i - 1) % 8 + 1), V = 'N' }
	end
	return s
end

local function open(name)
	return function(w)
		w.click('StackSide', name)
	end
end

local SCENES = {
	{ name = 'first', view = view({ Delivered = 0, Cash = 0, Income = 0, Museum = {} }), play = function(w)
		w.send('GuideText', 'Walk into the loot!')
		w.send('Stack', 1, stack(3))
	end },
	{ name = 'upgrades', view = view({ Delivered = 0, Cash = 0, Museum = {} }), play = function(w)
		w.send('Bank', 1, stack(5), { Total = 45, StackMult = 1.12, New = {}, Wanted = 0, Best = false })
		w.send('Sync', view({ Delivered = 5, Cash = 45, Museum = {}, Up = { Balance = 0, Boots = 0, Magnet = 0 } }))
		w.send('GuideText', 'Buy Balance!')
		w.send('Hint', 'Balance')
		for _, fn in w.delayed do
			fn()
		end
	end },
	{ name = 'busy', view = view(), play = function(w)
		w.send('Stack', 1, stack(16))
		w.send('Storm', w.time + 23)
		w.send('Wanted', '2_3', w.time + 130)
		local friend = w.addPlayer(2, 'Friend', 3, 184)
		w.stand(0, 182)
		w.send('Stack', friend.UserId, stack(9))
		w.send('Toast', 'Friend joined your tower!', 'good')
		w.send('Toast', 'Not enough cash yet', 'bad')
	end },
	{ name = 'timber', view = view(), play = function(w)
		w.send('Stack', 1, stack(20))
		w.send('Topple', 1, 1, 0, 20)
		w.send('Gift', 'Offline', 5300)
	end },
	{ name = 'payout', view = view(), play = function(w)
		w.send('Bank', 1, stack(14), {
			Total = 12450, StackMult = 1.39, New = { '1_7', '2_3', '2_4', '3_1', '3_2', '3_3' }, Wanted = 2, Best = true,
		})
	end },
	{ name = 'payout_guided', view = view(), play = function(w)
		w.send('Bank', 1, stack(14), { Total = 12450, StackMult = 1.39, New = { '1_7', '2_3' }, Wanted = 0, Best = true })
		w.send('GuideText', 'Buy Balance!')
	end },
	{ name = 'payout_small', view = view(), play = function(w)
		w.send('Bank', 1, stack(4), { Total = 80, StackMult = 1.09, New = {}, Wanted = 0, Best = false })
	end },
	{ name = 'museum', view = view(), play = open('Museum') },
	{ name = 'rebirth', view = view(), play = open('Rebirth') },
	{ name = 'rebirth_ask', view = view({ Cash = 6e9 }), play = function(w)
		w.click('StackSide', 'Rebirth')
		w.clickText('Rebirth $')
	end },
	{ name = 'shop', view = view({ Passes = { VIP = true } }), shop = true, play = open('Shop') },
	{ name = 'settings', view = view(), play = open('Settings') },
}

local warnKeys = false

local function find(node, pred)
	if pred(node) then
		return node
	end
	for _, c in node:GetChildren() do
		local hit = find(c, pred)
		if hit then
			return hit
		end
	end
	return nil
end

for _, screen in SCREENS do
	for _, scene in SCENES do
		local w = Stub.world(ROOT, screen.size, screen.inset, screen.touch)
		w.set(w.client.Sound, { play = function() end })
		w.set(w.client.Towers, { lean = function()
			return 0.2
		end })
		local State = w.require(w.client.State)
		if scene.shop then
			local Config = w.require(w.shared.Config)
			Config.Passes.Steady.Id, Config.Passes.VIP.Id, Config.Passes.Night.Id, Config.Products.Storm.Id = 1, 2, 3, 4
		end
		local Items = w.require(w.shared.Items)
		if not Items.List['1_1'] then -- SPEC keys are 'zone_slot'; without this the items cannot be drawn
			warnKeys = true
			for i, old in Items.Order do
				local item = Items.List[old]
				local key = `{item.Zone}_{item.Slot}`
				Items.List[key], Items.Order[i] = item, key
				item.Key = key
			end
		end
		w.require(w.client.UI).start()
		State.start()
		local guide: string? = nil
		State.on('GuideText', function(text)
			guide = text
		end)
		function w.send(kind, ...)
			if kind == 'GuideText' or kind == 'Hint' then -- client-only kinds
				State.fire(kind, ...)
			else
				w.toClient.OnClientEvent:Fire(kind, ...)
			end
		end
		function w.stand(x, z)
			w.me.Character.HumanoidRootPart.Position = roblox.Vector3.new(x, 3, z)
		end
		function w.click(gui, name)
			local b = find(w.playerGui[gui], function(n)
				return n.ClassName == 'TextButton' and n.Name == name
			end)
			b.Activated:Fire()
		end
		function w.clickText(text)
			local l = find(w.playerGui, function(n)
				return n.ClassName == 'TextLabel' and string.sub(n.Text, 1, #text) == text
			end)
			assert(l, 'no label ' .. text).Parent.Activated:Fire()
		end
		w.send('Sync', scene.view)
		scene.play(w)
		for _ = 1, 8 do
			w.run.Heartbeat:Fire(1)
			w.run.RenderStepped:Fire(1)
		end
		local data = dump(w)
		data.guide, data.screen, data.inset, data.touch = guide, screen.size, screen.inset, screen.touch
		fs.writeFile(`{OUT}/{screen.name}_{scene.name}.json`, serde.encode('json', data))
	end
end
if warnKeys then
	print('WARNING: Items.luau is not keyed zone_slot, remapped for the preview only')
end
print('written to ' .. OUT)

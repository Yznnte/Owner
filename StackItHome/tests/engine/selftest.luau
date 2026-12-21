--!nocheck
-- Checks that the fake behaves like Roblox where the game depends on it.  lune run tests/engine/selftest.luau
local process = require('@lune/process')
local engine = require('../engine')

local failed, passed = 0, 0
local function test(name: string, fn)
	local ok, err = pcall(fn)
	if ok then
		passed += 1
	else
		failed += 1
		print('FAIL ' .. name .. ': ' .. tostring(err))
	end
end

engine.start({ players = 2, world = 'stub' })
engine.advance(2)
local a, b = engine.players[1], engine.players[2]

local function throws(player, source: string, part: string)
	local ok, err = pcall(engine.exec, player, source)
	assert(not ok, 'no error from: ' .. source)
	assert(string.find(tostring(err), part, 1, true), 'error "' .. tostring(err) .. '" does not mention "' .. part .. '"')
end

local function eval(player, source: string)
	return engine.exec(player, source)
end

test('unknown members throw', function()
	throws(nil, 'return Instance.new("Part").Colour', 'not a valid member')
	throws(nil, 'Instance.new("Frame").Text = "x"', 'not a valid member')
	throws(nil, 'Instance.new("Part").Size = 5', 'Vector3 expected')
	throws(nil, 'Instance.new("Part").Mass = 5', 'read only')
	throws(nil, 'return Instance.new("Nope")', 'Unable to create')
	throws(nil, 'return Enum.Material.Cheese', 'not a valid member')
	throws(nil, 'return game:GetService("Nope")', 'not a valid Service')
	throws(nil, 'workspace.Terrain:FillBall(Vector3.zero, 1, Enum.Material.Air)', 'not implemented: Terrain:FillBall')
	throws(nil, 'return Instance.new("Part").Touched', 'not implemented: event')
	-- those two are recorded even though the caller caught them
	assert(#engine.errors() == 2, 'not implemented was not recorded')
	table.clear(engine.errors())
end)

test('defaults', function()
	assert(eval(nil, 'local p = Instance.new("Part") return p.Size == Vector3.new(4, 1.2, 2) and p.Anchored == false'))
	assert(eval(nil, 'return Instance.new("TextLabel").Visible and Instance.new("Humanoid").Health == 100'))
end)

test('destroy locks the parent, clone copies', function()
	throws(nil, 'local f = Instance.new("Folder") f:Destroy() f.Parent = workspace', 'locked')
	assert(eval(nil, [[
		local m = Instance.new('Model')
		local p = Instance.new('Part') p.Parent = m
		p:SetAttribute('N', 3) p:AddTag('t')
		m.PrimaryPart = p
		local c = m:Clone()
		return c.PrimaryPart ~= p and c.PrimaryPart == c.Part and c.Part:GetAttribute('N') == 3 and c.Part:HasTag('t')
	]]))
end)

test('WaitForChild honours the timeout', function()
	local t = engine.time()
	local got, waited = engine.run(function()
		return engine.exec(nil, 'local t = os.clock() return workspace:WaitForChild("none", 2), os.clock() - t')
	end)
	assert(got == nil and waited and waited >= 1.999 and waited < 2.1, tostring(waited))
end)

test('remotes refuse bad arguments', function()
	eval(nil, 'local r = Instance.new("RemoteEvent") r.Name = "T" r.Parent = game.ReplicatedStorage')
	local send = 'game.ReplicatedStorage.T:FireAllClients(%s)'
	for _, bad in {
		'function() end', '{ 1, a = 2 }', '{ [1] = 1, [3] = 3 }', '{ 1, nil, 3 }', '{ [true] = 1 }', '{ [1001] = true }',
		'coroutine.create(print)',
	} do
		assert(not pcall(eval, nil, string.format(send, bad)), bad .. ' was accepted')
	end
	eval(nil, string.format(send, '1, nil, "x", { a = { 1, 2 } }, Vector3.zero, Enum.Material.Sand'))
end)

test('remotes copy, keep nil arguments and queue until somebody listens', function()
	eval(nil, 'SENT = { n = 1 } game.ReplicatedStorage.T:FireAllClients(SENT, nil, workspace) SENT.n = 2')
	engine.advance(0.1)
	eval(a, 'game.ReplicatedStorage.T.OnClientEvent:Connect(function(...) _G.got = table.pack(...) end)')
	engine.advance(0.1)
	-- the first queued message is the valid one of the test above
	assert(eval(a, 'return _G.got.n == 3 and _G.got[1].n == 1 and _G.got[2] == nil and _G.got[3] == workspace'))
end)

test('clients have their own trees', function()
	eval(a, 'local f = Instance.new("Folder") f.Name = "Mine" f.Parent = workspace')
	assert(a.workspace:FindFirstChild('Mine') and not b.workspace:FindFirstChild('Mine'))
	assert(not engine.server.workspace:FindFirstChild('Mine'))
	eval(nil, 'local f = Instance.new("Folder") f.Name = "All" f.Parent = workspace')
	assert(a.workspace:FindFirstChild('All') and b.workspace:FindFirstChild('All'))
	eval(a, 'workspace.All.Name = "Local"')
	assert(b.workspace:FindFirstChild('All') and engine.server.workspace:FindFirstChild('All'))
	assert(a.client ~= b.client and eval(a, 'return game.Players.LocalPlayer.Name') == a.name)
	assert(eval(a, 'return game:GetService("ServerScriptService"):FindFirstChild("Stack") == nil'))
	assert(eval(a, 'local r = game:GetService("RunService") return r:IsClient() and not r:IsServer()'))
end)

test('task library on the virtual clock', function()
	eval(nil, [[
		_G.LOG = {}
		local t = os.clock()
		task.delay(1, function() table.insert(_G.LOG, 'delay') end)
		local c = task.delay(1, function() table.insert(_G.LOG, 'cancelled') end)
		task.cancel(c)
		task.defer(function() table.insert(_G.LOG, 'defer') end)
		task.spawn(function() task.wait(0.5) table.insert(_G.LOG, 'wait') end)
	]])
	engine.advance(1.1)
	assert(eval(nil, 'return table.concat(_G.LOG, ",")') == 'defer,wait,delay')
end)

test('tweens finish and report it', function()
	eval(a, [[
		local f = Instance.new('Frame')
		local tw = game:GetService('TweenService'):Create(f, TweenInfo.new(1), { Size = UDim2.fromScale(1, 1) })
		tw.Completed:Connect(function(s) _G.done = s == Enum.PlaybackState.Completed and f.Size.X.Scale == 1 end)
		tw:Play()
	]])
	engine.advance(1.2)
	assert(eval(a, 'return _G.done'))
end)

test('data store: UpdateAsync, validation, injected failure', function()
	local run = function(source)
		return engine.run(function()
			return engine.exec(nil, source)
		end)
	end
	local head = 'local s = game:GetService("DataStoreService"):GetDataStore("T") '
	run(head .. 's:UpdateAsync("k", function(o) return (o or 0) + 1 end)')
	assert(run(head .. 's:UpdateAsync("k", function(o) return nil end) return s:GetAsync("k")') == 1)
	assert(not run(head .. 'return (pcall(s.SetAsync, s, "k", { f = function() end }))'))
	assert(not run(head .. 'return (pcall(s.SetAsync, s, "k", { [5] = 1 }))'))
	engine.failDataStore(1)
	assert(not run(head .. 'return (pcall(s.GetAsync, s, "k"))'))
	assert(run(head .. 'return (pcall(s.GetAsync, s, "k"))'))
end)

test('characters walk at WalkSpeed, the server sees it', function()
	a:teleport(0, 100)
	engine.advance(0.5)
	local from = a:position()
	a:walkTo(from.X, from.Z + 100)
	engine.advance(1)
	local speed = a:character().Humanoid.WalkSpeed
	local moved = a:position().Z - from.Z
	assert(math.abs(moved - speed) < speed * 0.05, 'moved ' .. moved .. ' at speed ' .. speed)
	a:stop()
end)

test('a dead character respawns', function()
	local old = a.instance.Character
	old.Humanoid.Health = 0
	engine.advance(7)
	assert(a.instance.Character and a.instance.Character ~= old and a:character().Humanoid.Health == 100)
end)

test('no script errors', function()
	assert(#engine.errors() == 0, engine.formatErrors())
end)

print(string.format('%d passed, %d failed', passed, failed))
process.exit(failed == 0 and 0 or 1)

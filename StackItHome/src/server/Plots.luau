--!strict
--[=[
    @class blueprint Plots
    @description: Who lives where. Eight plots, one per player; tells every client whose museum stands where.
]=]

local Session = require(script.Parent.Session)

local Plots = {
	Owner = {} :: { [number]: number }, -- plot index -> UserId
	Pad = {} :: { [number]: Vector3 },
	SpawnAt = {} :: { [number]: CFrame },
}

function Plots.start()
	local world = workspace:WaitForChild('StackWorld', 30)
	assert(world, 'StackWorld is missing: build the place with tools/build')
	for _, plot in (world :: any).Plots:GetChildren() do
		local i = plot:GetAttribute('Index')
		Plots.Pad[i] = plot.Pad.Position
		Plots.SpawnAt[i] = plot.Spawn.CFrame
	end
end

--[=[ @public method announce: sends one plot to everybody (or to one player) ]=]
function Plots.announce(index: number, only: Session.Session?)
	if not Plots.Pad[index] then
		return -- a ninth player has no plot
	end
	local s = Session.All[Plots.Owner[index] or 0]
	local args: { any } = if s
		then { index, s.Player.UserId, s.P.Museum, s.P.Rebirths, s.Player.DisplayName, s.Passes.VIP == true }
		else { index, 0, {}, 0, '', false }
	if only then
		Session.send(only, 'Plot', table.unpack(args))
	else
		Session.sendAll('Plot', table.unpack(args))
	end
end

function Plots.claim(s: Session.Session): boolean
	for i = 1, #Plots.Pad do
		if not Plots.Owner[i] then
			Plots.Owner[i] = s.Player.UserId
			s.Plot = i
			Plots.announce(i)
			return true
		end
	end
	return false
end

function Plots.free(s: Session.Session)
	if s.Plot > 0 then
		Plots.Owner[s.Plot] = nil
		Plots.announce(s.Plot)
		s.Plot = 0
	end
end

--[=[ @public method home: puts the character on its own plot ]=]
function Plots.home(s: Session.Session)
	local at = Plots.SpawnAt[s.Plot]
	local char = s.Player.Character
	if at and char then
		char:PivotTo(at + Vector3.new(0, 3.5, 0))
		s.Pos = at.Position
		s.Budget = 60
	end
end

function Plots.isHome(s: Session.Session, pos: Vector3, radius: number): boolean
	local pad = Plots.Pad[s.Plot]
	return pad ~= nil and (pos.X - pad.X) ^ 2 + (pos.Z - pad.Z) ^ 2 <= radius * radius
end

return Plots

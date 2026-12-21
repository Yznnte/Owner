--!strict
--[=[
    @class blueprint build
    @description: Returns the finished StackWorld folder (see SPEC.md). Same result on every run.
    Usage from a Lune script: local world = require('./tools/world/build')()
]=]

local Kit = require('./Kit')
local Loot = require('./Loot')
local Plaza = require('./Plaza')
local Plots = require('./Plots')
local Zones = require('./Zones')
local Connectors = require('./Connectors')
local Boards = require('./Boards')
local Scenery = require('./Scenery')

local function build(): any
	local rng = Kit.rng(20261221)
	local world = Kit.Instance.new('Folder')
	world.Name = 'StackWorld'
	Plaza.build(world, rng)
	Plots.build(world)
	Zones.build(world, rng)
	Connectors.build(world, rng)
	Boards.build(world)
	Scenery.build(world, rng)
	Loot.keepClear(world)
	return world
end

return build

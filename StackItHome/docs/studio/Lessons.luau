--[=[
    @doc Lessons
    @description: Game-specific lessons, newest on top. Reference text only.
]=]
return [==[
## rbxasset://sounds/electronicpingshort.wav and friends are gone
What happened:  the classic sound files (ping, splat, bass, button, victory, ...) do not ship with the client any more.
Rule:           use official Roblox sounds by id (creator id 1); see StarterPlayerScripts.Stack.Sound.

## The tower must fall because of the player, never by chance
What happened:  the first tuning toppled a standing player. It felt unfair in the simulation.
Rule:           after changing Config.Balance run tests/balance.luau; it checks the promises (safe up to load 0.8, ...).

## Speed upgrades must not make balancing harder
Rule:           velocities go through Balance.pace(speedStat) before Balance.step.
]==]

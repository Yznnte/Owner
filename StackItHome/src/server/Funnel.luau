--!strict
--[=[
    @class blueprint Funnel
    @description: Where do new players stop? One onboarding funnel (Creator Dashboard > Analytics) and
    economy events. A step counts once per player, for life.
]=]

local AnalyticsService = game:GetService('AnalyticsService')

local Session = require(script.Parent.Session)

local STEPS = {
	'Joined', 'FirstItem', 'FiveItems', 'FirstDelivery', 'FirstUpgrade', 'SecondDelivery', 'FirstTopple', 'Zone2',
	'TenDeliveries', 'Zone3', 'FirstRebirth',
}
local index: { [string]: number } = {}
for i, name in STEPS do
	index[name] = i
end

local Funnel = {}

function Funnel.step(s: Session.Session, name: string)
	local i = index[name]
	if not i or s.P.Steps[name] then
		return
	end
	s.P.Steps[name] = true
	s.Dirty = true
	pcall(function()
		AnalyticsService:LogOnboardingFunnelStepEvent(s.Player, i, name)
	end)
end

--[=[ @public method cash: money that came in (positive) or was spent (negative) ]=]
function Funnel.cash(s: Session.Session, amount: number, kind: string, item: string)
	pcall(function()
		AnalyticsService:LogEconomyEvent(
			s.Player,
			if amount >= 0 then Enum.AnalyticsEconomyFlowType.Source else Enum.AnalyticsEconomyFlowType.Sink,
			'Cash', math.abs(amount), s.P.Cash, kind, item
		)
	end)
end

return Funnel

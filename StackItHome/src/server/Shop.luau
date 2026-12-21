--!strict
--[=[
    @class blueprint Shop
    @description: Upgrades, zones, rebirth, the daily gift and the Robux part (passes, products).
    Everything here is a fixed, described thing: nothing random is ever sold.
]=]

local MarketplaceService = game:GetService('MarketplaceService')
local Players = game:GetService('Players')
local ReplicatedStorage = game:GetService('ReplicatedStorage')

local Shared = ReplicatedStorage.Stack
local Config = require(Shared.Config)
local Economy = require(Shared.Economy)
local Session = require(script.Parent.Session)
local Plots = require(script.Parent.Plots)
local Funnel = require(script.Parent.Funnel)
local Data = require(script.Parent.Data)

local Shop = {
	storm = nil :: ((string?) -> ())?, -- set by Events
}

function Shop.buy(s: Session.Session, track: any)
	if type(track) ~= 'string' or not Config.Upgrades[track] then
		return
	end
	local cost = Economy.upgradeCost(track, s.P.Up[track] or 0)
	if not cost or s.P.Cash < cost then
		return
	end
	s.P.Cash -= cost
	s.P.Up[track] = (s.P.Up[track] or 0) + 1
	s.Dirty = true
	Funnel.step(s, 'FirstUpgrade')
	Funnel.cash(s, -cost, 'Shop', track)
	Session.flush()
end

function Shop.unlock(s: Session.Session, zone: any)
	local def = if type(zone) == 'number' then Config.Zones[zone] else nil
	if not def or zone ~= s.P.Zone + 1 or s.P.Cash < def.Cost then
		return
	end
	s.P.Cash -= def.Cost
	s.P.Zone = zone
	s.Dirty = true
	Funnel.step(s, 'Zone' .. zone)
	Funnel.cash(s, -def.Cost, 'Shop', 'Zone' .. zone)
	Session.toast(s, def.Name .. ' is open!', 'good')
	Session.flush()
end

function Shop.rebirth(s: Session.Session)
	if #s.Stack > 0 or s.Riding then
		Session.toast(s, 'Bring your loot home first!', 'bad')
		return
	end
	if not Economy.rebirth(s.P) then
		return
	end
	s.Dirty = true
	Funnel.step(s, 'FirstRebirth')
	Session.sendAll('Rebirth', s.Player.UserId, s.P.Rebirths)
	Plots.home(s)
	Plots.announce(s.Plot)
	Session.flush()
end

function Shop.daily(s: Session.Session)
	local now = os.time()
	if now < s.P.LastDaily + Config.Daily.Hours * 3600 or s.P.Delivered == 0 then
		return
	end
	local amount = Economy.daily(s.P)
	s.P.LastDaily = now
	s.P.Cash += amount
	s.Dirty = true
	Session.send(s, 'Gift', 'Daily', amount)
	Funnel.cash(s, amount, 'TimedReward', 'Daily')
	Session.flush()
end

-- ROBUX ------------------------------------------------------------------------------------------
function Shop.loadPasses(s: Session.Session)
	for name, pass in Config.Passes do
		if pass.Id ~= 0 then
			local ok, owns = pcall(function()
				return MarketplaceService:UserOwnsGamePassAsync(s.Player.UserId, pass.Id)
			end)
			s.Passes[name] = ok and owns == true
		else
			s.Passes[name] = false
		end
	end
	s.Dirty = true
end

function Shop.promptPass(s: Session.Session, name: any)
	local pass = if type(name) == 'string' then Config.Passes[name] else nil
	if pass and pass.Id ~= 0 and not s.Passes[name] then
		MarketplaceService:PromptGamePassPurchase(s.Player, pass.Id)
	end
end

function Shop.promptProduct(s: Session.Session, name: any)
	local product = if type(name) == 'string' then Config.Products[name] else nil
	if product and product.Id ~= 0 and s.Saves then
		MarketplaceService:PromptProductPurchase(s.Player, product.Id)
	end
end

local function receipt(info: { [string]: any }): Enum.ProductPurchaseDecision
	local player = Players:GetPlayerByUserId(info.PlayerId)
	local s = if player then Session.get(player) else nil
	if not s or not s.Saves then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	local id = tostring(info.PurchaseId)
	if not s.P.Receipts[id] then
		if info.ProductId ~= 0 and info.ProductId == Config.Products.Storm.Id and Shop.storm then
			Shop.storm(s.Player.DisplayName)
		else
			return Enum.ProductPurchaseDecision.NotProcessedYet
		end
		s.P.Receipts[id] = true
	end
	-- only a written receipt counts as delivered
	if Data.save(s.Player.UserId, s.P, false) then
		return Enum.ProductPurchaseDecision.PurchaseGranted
	end
	return Enum.ProductPurchaseDecision.NotProcessedYet
end

function Shop.start()
	MarketplaceService.ProcessReceipt = receipt
	MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player: Player, passId: number, bought: boolean)
		local s = Session.get(player)
		if not s or not bought then
			return
		end
		for name, pass in Config.Passes do
			if pass.Id == passId and passId ~= 0 then
				s.Passes[name] = true
				s.Dirty = true
				Session.toast(s, 'Thank you! ' .. pass.Name .. ' is yours.', 'good')
				Plots.announce(s.Plot)
			end
		end
	end)
end

return Shop

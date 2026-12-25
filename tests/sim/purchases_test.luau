--!nonstrict
-- The real MonetizationService and DataService with simulated receipts, outages and repeated deliveries.
return function(Sim, t)
	local function boot()
		local server = Sim.server()
		local restocks = { Count = 0 }
		local services = server:start({ "DataService", "MonetizationService" }, {
			StateService = { AddProvider = function() end },
			PedestalService = { RefreshPlayer = function() end },
			ShieldService = {
				Activate = function()
					return true
				end,
			},
			SeedShopService = {
				ResetPlayer = function()
					restocks.Count += 1
				end,
			},
		})
		server:run(function()
			server:require("Remotes")
		end)
		Sim.advance(2)
		return server, services, restocks, server:require("MonetizationConfig")
	end

	-- What Roblox does: call the handler, keep the answer.
	local function deliver(server, services, receipt)
		local decision
		server:run(function()
			decision = services.MonetizationService:ProcessReceipt(receipt)
		end)
		Sim.advance(60)
		return decision and decision.Name
	end

	t.case("a purchase is granted exactly once, however often the receipt arrives", function()
		local server, services, restocks, config = boot()
		server:join(1, "Ann")
		Sim.advance(2)
		local receipt = { PlayerId = 1, ProductId = config.Products.SeedRestock.Id, PurchaseId = "p1" }
		for _ = 1, 3 do
			t.equal(deliver(server, services, receipt), "PurchaseGranted")
		end
		t.equal(restocks.Count, 1, "restocks")
	end)

	t.case("a purchase is only confirmed once it is really saved", function()
		local server, services, restocks, config = boot()
		server:join(1, "Ann")
		Sim.advance(2)
		local receipt = { PlayerId = 1, ProductId = config.Products.SeedRestock.Id, PurchaseId = "p1" }
		Sim.onStore = function()
			return "fail"
		end
		t.equal(deliver(server, services, receipt), "NotProcessedYet", "first delivery during an outage")
		t.equal(deliver(server, services, receipt), "NotProcessedYet", "second delivery, still not saved")
		Sim.onStore = nil
		t.equal(deliver(server, services, receipt), "PurchaseGranted", "after the outage")
		t.equal(restocks.Count, 1, "restocks")
		local store = server:require("GameConfig").DataStoreName
		t.check(table.find(Sim.saved(store, "Player_1").Data.PurchaseIds, "p1") ~= nil, "the purchase is not in the save")
	end)

	t.case("a receipt waits for a player whose save has not loaded", function()
		local server, services, restocks, config = boot()
		local receipt = { PlayerId = 1, ProductId = config.Products.SeedRestock.Id, PurchaseId = "p1" }
		t.equal(deliver(server, services, receipt), "NotProcessedYet")
		t.equal(restocks.Count, 0, "restocks")
	end)

	t.case("one failed ownership check does not cost a player their game pass", function()
		local server, services, _, config = boot()
		Sim.passes[`1:{config.GamePasses.IncomeBoost.Id}`] = true
		local failures = 2
		Sim.onMarket = function()
			failures -= 1
			return if failures >= 0 then "fail" else nil
		end
		local ann = server:join(1, "Ann")
		Sim.advance(120)
		t.check(services.MonetizationService:HasPass(ann, "IncomeBoost"), "the paid pass is missing")
	end)

	t.case("a pass the player does not own is not granted", function()
		local server, services = boot()
		local ann = server:join(1, "Ann")
		Sim.advance(120)
		t.check(not services.MonetizationService:HasPass(ann, "IncomeBoost"), "pass granted for free")
	end)
end

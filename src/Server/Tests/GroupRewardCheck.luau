-- GroupRewardCheck.luau (ServerScriptService.Server.Tests.GroupRewardCheck)
-- Purpose: tests GroupRewardService.Claim against a COPY of the service with FAKE DataService / EconomyService /
-- ShipmentService / SkinService and a fake group check (no real Roblox calls), plus the group skin's config rules.
-- Owner: Dev 3 (Sean). Depends on: GroupRewardService, Shared.Config (GroupReward, Skins, Crates), Shared.Stock, Lib.
-- Run: game.ServerStorage.DevTools:Invoke("testAll", game.Players:GetPlayers()[1]) while Playing.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local GroupRewardCheck = {}

function GroupRewardCheck.run()
	local lines: { string } = {}
	local passCount, failCount = 0, 0
	local function check(name: string, cond: boolean, detail: any?)
		if cond then
			passCount += 1
			table.insert(lines, "PASS " .. name)
		else
			failCount += 1
			table.insert(lines, `FAIL {name}{if detail ~= nil then " -> " .. tostring(detail) else ""}`)
		end
	end

	local GroupReward = require(ReplicatedStorage.Shared.Config.GroupReward)
	local Skins = require(ReplicatedStorage.Shared.Config.Skins)
	local Crates = require(ReplicatedStorage.Shared.Config.Crates)
	local Stock = require(ReplicatedStorage.Shared.Stock)

	-- ===== Config =====
	local setOk, kinds = #GroupReward.SkinIds == 3, {}
	for _, id in GroupReward.SkinIds do
		local s = Skins.BY_ID[id]
		setOk = setOk and s ~= nil and s.group == true and s.rarity == "Legendary"
		if s then
			kinds[s.kind] = true
		end
	end
	check("config: the Emerald Vault set = 3 group-only Legendary skins, one per kind", setOk and kinds.Pedestal and kinds.Cashier and kinds.Shelf)
	check("config: the shown skin is in the set", table.find(GroupReward.SkinIds, GroupReward.SkinId) ~= nil)
	local crate = Crates[GroupReward.Crate]
	check("config: the Insider Crate is group-only, free to no one (price 0), level 1", crate ~= nil and crate.groupOnly == true and crate.price == 0 and crate.requiredLevel == 1)
	check("config: the Insider Crate is Rare or better only", crate ~= nil and crate.odds.Common == 0 and crate.odds.Uncommon == 0
		and crate.odds.Rare + crate.odds.Epic + crate.odds.Legendary == 100)
	check("config: cash 2,500, top-up 2,000, 3 crates, +10% sales", GroupReward.Cash == 2500 and GroupReward.TopUpCash == 2000
		and GroupReward.CrateCount == 3 and GroupReward.SaleBonus == 0.10)
	local inStock = false
	for i = 1, 3000 do
		local rolled = Stock.roll(i)
		for _, id in GroupReward.SkinIds do
			if table.find(rolled, id) then
				inStock = true
			end
		end
		if inStock then
			break
		end
	end
	check("config: no group skin is ever in the skins stall (3000 restocks)", not inStock)

	-- ===== Claim on a copy with fakes =====
	local kit = Instance.new("Folder")
	kit.Name = "GroupRewardCheckKit"
	ServerScriptService.Server.Lib:Clone().Parent = kit
	local services = Instance.new("Folder")
	services.Name = "Services"
	services.Parent = kit
	ServerScriptService.Server.Services.GroupRewardService:Clone().Parent = services
	kit.Parent = ServerScriptService

	local ok, err = pcall(function()
		local store: { [string]: any } = {}
		local cash: { [string]: number } = {}
		local crates: { [string]: { string } } = {}
		local skins: { [string]: { string } } = {}
		local members: { [string]: boolean } = {}
		local boxLimitHit: { [string]: boolean } = {}
		local fakeData = {}
		-- the real DataService's reward-commit API (reward durability); a fake has no draft to roll back, so run the step straight through
		function fakeData.AfterRewardCommit(_p, effect)
			effect()
		end
		function fakeData.CommitReward(_p, prepare)
			local accepted, reason, result = prepare()
			if accepted ~= true then
				return false, reason, result
			end
			return true, reason, result
		end
		function fakeData.GetValue(p, path)
			return store[p] and store[p][path]
		end
		function fakeData.Set(p, path, value)
			store[p][path] = value
			return true
		end
		function fakeData.OnPlayerLoaded() end
		local fakeEconomy = {}
		function fakeEconomy.AddCash(p, amount)
			cash[p] = (cash[p] or 0) + amount
			return true
		end
		local fakeShipment = {}
		function fakeShipment.GrantCrate(p, crateId)
			if boxLimitHit[p] then
				return false, "tooManyBoxes"
			end
			crates[p] = crates[p] or {}
			table.insert(crates[p], crateId)
			return true
		end
		local fakeSkins = {}
		function fakeSkins.Grant(p, skinId)
			skins[p] = skins[p] or {}
			table.insert(skins[p], skinId)
			return true
		end
		local Service = require(services.GroupRewardService)
		Service.Init({ DataService = fakeData, EconomyService = fakeEconomy, ShipmentService = fakeShipment, SkinService = fakeSkins })
		Service._checkMember = function(p)
			return members[p] == true
		end

		store.p = { level = 20, groupRewardClaimed = false, groupVaultGift = false }
		check("Claim: not in the group -> refused, nothing given", select(2, Service.Claim("p")) == "notMember" and cash.p == nil and crates.p == nil and store.p.groupRewardClaimed == false)
		members.p = true
		boxLimitHit.p = true
		check("Claim: a full box pile refuses and saves nothing", select(2, Service.Claim("p")) == "tooManyBoxes" and cash.p == nil and store.p.groupRewardClaimed == false)
		boxLimitHit.p = false
		local claimed, reason, kind = Service.Claim("p")
		check("Claim: a member gets $2,500, 3 Insider Crates and the 3-piece set once", claimed and kind == "full" and cash.p == GroupReward.Cash
			and crates.p and #crates.p == 3 and crates.p[3] == GroupReward.Crate and skins.p and #skins.p == 3
			and store.p.groupRewardClaimed == true and store.p.groupVaultGift == true, reason)
		check("Claim: a second claim is refused and pays nothing", select(2, Service.Claim("p")) == "alreadyClaimed" and cash.p == GroupReward.Cash)

		store.old = { level = 3, groupRewardClaimed = true, groupVaultGift = false }
		members.old = true
		claimed, reason, kind = Service.Claim("old")
		check("Claim: an old-gift claimer gets the top-up ($2,000 + crates + set) once", claimed and kind == "topUp" and cash.old == GroupReward.TopUpCash
			and #crates.old == 3 and #skins.old == 3 and store.old.groupVaultGift == true, reason)
		check("Claim: the top-up can't be claimed twice", select(2, Service.Claim("old")) == "alreadyClaimed" and cash.old == GroupReward.TopUpCash)

		check("Claim: a player with no data is refused (notLoaded)", select(2, Service.Claim("nobody")) == "notLoaded")
	end)

	kit:Destroy()
	if not ok then
		failCount += 1
		table.insert(lines, "FAIL test runner crashed: " .. tostring(err))
	end
	for _, line in lines do
		print(line)
	end
	print(`[GroupRewardCheck] {passCount} passed, {failCount} failed`)
	return lines, passCount, failCount
end

return GroupRewardCheck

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
	local skin = Skins.BY_ID[GroupReward.SkinId]
	check("config: the reward skin exists and is group-only", skin ~= nil and skin.group == true)
	check("config: the reward crate exists", Crates[GroupReward.Crate] ~= nil)
	check("config: the cash is a whole number above 0", type(GroupReward.Cash) == "number" and GroupReward.Cash > 0 and GroupReward.Cash % 1 == 0)
	local inStock = false
	for i = 1, 3000 do
		if table.find(Stock.roll(i), GroupReward.SkinId) then
			inStock = true
			break
		end
	end
	check("config: the group skin is never in the skins stall (3000 restocks)", not inStock)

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

		store.p = { level = 20, groupRewardClaimed = false }
		check("Claim: not in the group -> refused, nothing given", select(2, Service.Claim("p")) == "notMember" and cash.p == nil and crates.p == nil and store.p.groupRewardClaimed == false)
		members.p = true
		boxLimitHit.p = true
		check("Claim: a full box pile refuses and saves nothing", select(2, Service.Claim("p")) == "tooManyBoxes" and cash.p == nil and store.p.groupRewardClaimed == false)
		boxLimitHit.p = false
		local claimed, reason = Service.Claim("p")
		check("Claim: a member gets the cash, crate and skin once", claimed and cash.p == GroupReward.Cash and crates.p and crates.p[1] == GroupReward.Crate
			and skins.p and skins.p[1] == GroupReward.SkinId and store.p.groupRewardClaimed == true, reason)
		check("Claim: a second claim is refused and pays nothing", select(2, Service.Claim("p")) == "alreadyClaimed" and cash.p == GroupReward.Cash)

		store.low = { level = 1, groupRewardClaimed = false }
		members.low = true
		claimed = Service.Claim("low")
		local got = crates.low and crates.low[1]
		check("Claim: a level-1 player gets an unlocked crate instead", claimed and got ~= nil and Crates[got].requiredLevel <= 1, got)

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

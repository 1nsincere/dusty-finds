-- SecurityCoverageCheck.luau (ServerScriptService.Server.Tests.SecurityCoverageCheck)
-- Studio/command-bar audit of RemoteEvent and RemoteFunction ingress declarations. No game services are started.
-- Owner: Dev 1 (Ace). Depends on the declaration format in ReplicatedStorage.Shared.Remotes.

local Check = {}
local COVERAGE = {
	RequestOpenBox = { handler = "ShipmentService", status = "guarded", followup = "3" },
	RequestBuyCrate = { handler = "ShipmentService", status = "guarded", followup = "3" },
	RequestClaimFreeDelivery = { handler = "ShipmentService", status = "guarded", followup = "5" },
	RequestStartRestore = { handler = "RestorationService", status = "guarded", followup = "6" },
	ReportStepComplete = { handler = "RestorationService", status = "guarded", followup = "6" },
	RequestExitRestore = { handler = "RestorationService", status = "guarded", followup = "6" },
	RequestPlaceDisplay = { handler = "DisplayService", status = "guarded", followup = "6" },
	RequestPlaceExhibit = { handler = "DisplayService", status = "guarded", followup = "6" },
	RequestRemoveFromSlot = { handler = "DisplayService", status = "guarded", followup = "6" },
	RequestDeclineCustomer = { handler = "DisplayService", status = "guarded", followup = "6" },
	RequestDropFavor = { handler = "FavorService", status = "guarded", followup = "6" },
	RequestQuickSell = { handler = "InventoryService", status = "guarded", followup = "3" },
	RequestBuyUpgrade = { handler = "UpgradeService", status = "guarded", followup = "5" },
	RequestUnequipDecor = { handler = "UpgradeService", status = "guarded", followup = "6" },
	RequestVisit = { handler = "ShopSocialService", status = "guarded", followup = "6" },
	RequestSaveSettings = { handler = "SettingsService", status = "guarded", followup = "6" },
	RequestTutorialStep = { handler = "TutorialService", status = "guarded", followup = "6" },
	RequestIntroBeat = { handler = "IntroService", status = "guarded", followup = "6" },
	RequestGiveChange = { handler = "CashierService", status = "guarded", followup = "3" },
	RequestCloseCashier = { handler = "CashierService", status = "guarded-with-existing-checks", followup = "existing", reason = "CashierService rate-limits and closes only the caller's active till. No payload is consumed." },
	RequestTravel = { handler = "TravelService", status = "guarded", followup = "3" },
	RequestBuySkin = { handler = "SkinService", status = "guarded", followup = "5" },
	RequestApplySkin = { handler = "SkinService", status = "guarded", followup = "6" },
	RequestBuyPaint = { handler = "PaintService", status = "guarded", followup = "5" },
	RequestApplyPaint = { handler = "PaintService", status = "guarded", followup = "6" },
	RequestBuyTheme = { handler = "PaintService", status = "guarded", followup = "5" },
	RequestApplyTheme = { handler = "PaintService", status = "guarded", followup = "6" },
	RequestSetWishlist = { handler = "SkinService", status = "guarded", followup = "6" },
	RequestPurchasePass = { handler = "MonetizationService", status = "guarded", followup = "5" },
	RequestPurchaseProduct = { handler = "MonetizationService", status = "guarded", followup = "5" },
	RequestRedeemVoucher = { handler = "MonetizationService", status = "guarded", followup = "5" },
	RequestSetRide = { handler = "MonetizationService", status = "guarded", followup = "6", rideKeys = {
		RollerSkates = true, Skateboard = true, Hoverboard = true,
	} },
	RequestSetShopSound = { handler = "MonetizationService", status = "guarded", followup = "6" },
	RequestSetVip = { handler = "MonetizationService", status = "guarded", followup = "6" },
	RequestSaveLayoutSlot = { handler = "LayoutService", status = "guarded", followup = "6" },
	RequestLoadLayoutSlot = { handler = "LayoutService", status = "guarded", followup = "6" },
	RequestSaveLayout = { handler = "LayoutService", status = "guarded", followup = "6" },
	RequestDisposeItems = { handler = "InventoryService", status = "guarded", followup = "6" },
	RequestDoorbell = { handler = "DoorbellService", status = "guarded", followup = "6" },
	RequestDoorbellAnswer = { handler = "DoorbellService", status = "guarded", followup = "6" },
	RequestKickVisitor = { handler = "DoorbellService", status = "guarded", followup = "6" },
	RequestClaimDaily = { handler = "DailyRewardService", status = "guarded", followup = "5" },
	RequestClaimGroupReward = { handler = "GroupRewardService", status = "guarded", followup = "5" },
	RequestClaimPlaytimeReward = { handler = "PlaytimeService", status = "guarded", followup = "5" },
	RequestDrinkPotion = { handler = "PotionService", status = "guarded", followup = "6" },
	RequestGuessPrice = { handler = "EventService", status = "guarded", followup = "5" },
	RequestSetTitle = { handler = "ProgressionService", status = "guarded", followup = "6" },
	RequestClaimMilestone = { handler = "ProgressionService", status = "guarded", followup = "5" },
	RequestAnnounceFind = { handler = "ShipmentService", status = "guarded", followup = "6" },
	RequestDoorVisitorChoice = { handler = "DoorVisitorService", status = "guarded", followup = "6" },
	GetInitialState = { handler = "DataService", status = "guarded-with-existing-checks", followup = "existing", reason = "DataService limits requests, allows one in-flight call per player, and projects the caller's state. No payload is consumed." },
}
local STATUS = { guarded = true, ["guarded-with-existing-checks"] = true, exempt = true }

local function declarations(source)
	local names = {}
	local block = nil
	local seen = {}
	for raw in (source .. "\n"):gmatch("(.-)\n") do
		local line = raw:gsub("%-%-.*$", ""):match("^%s*(.-)%s*$")
		if line:match("^local CLIENT_TO_SERVER%s*=%s*{$") then
			block = "CLIENT_TO_SERVER"
		elseif line:match("^local FUNCTIONS%s*=%s*{$") then
			block = "FUNCTIONS"
		elseif block and line == "}" then
			seen[block] = true
			block = nil
		elseif block and line ~= "" then
			local name = line:match('^"([%w_]+)"%s*,?$')
			if name == nil then
				return nil, "Unexpected declaration syntax in " .. block
			end
			if names[name] then
				return nil, "Duplicate inbound declaration " .. name
			end
			names[name] = true
		end
	end
	if block or not seen.CLIENT_TO_SERVER or not seen.FUNCTIONS then
		return nil, "Missing or incomplete inbound declaration block"
	end
	return names, nil
end

-- Pure function for detached fixtures. The optional table is supplied only by tests.
function Check.checkSource(source, override)
	local inbound, err = declarations(source)
	if not inbound then
		return { "FAIL " .. err }, 0, 1
	end
	local records = override or COVERAGE
	local lines, passed, failed = {}, 0, 0
	local function add(ok, line)
		table.insert(lines, (if ok then "PASS " else "FAIL ") .. line)
		if ok then passed += 1 else failed += 1 end
	end
	for name in inbound do
		local row = records[name]
		if row == nil then
			add(false, name .. " is declared and has no coverage entry")
		elseif not STATUS[row.status] then
			add(false, name .. " has an invalid guard status")
		elseif type(row.followup) ~= "string" or row.followup:match("%S") == nil then
			add(false, name .. " needs a coverage reference")
		elseif row.status == "exempt" and (type(row.reason) ~= "string" or row.reason:match("%S") == nil) then
			add(false, name .. " is exempt without a reason")
		elseif row.status ~= "exempt" and (type(row.handler) ~= "string" or row.handler:match("%S") == nil) then
			add(false, name .. " has no named handler")
		else
			add(true, name .. " — " .. row.status)
		end
	end
	for name in records do
		if not inbound[name] then
			add(false, name .. " has a coverage entry but is no longer declared")
		end
	end
	table.sort(lines)
	return lines, passed, failed
end

-- The ride catalog currently declares id and kind on the same line of each pass entry.
function Check.checkRideKeys(configSource)
	local expectedKeys = COVERAGE.RequestSetRide.rideKeys
	local current = {}
	for raw in (configSource .. "\n"):gmatch("(.-)\n") do
		local line = raw:gsub("%-%-.*$", "")
		if line:match('kind%s*=%s*"Ride"') then
			local name = line:match('^%s*{%s*id%s*=%s*"([%w_]+)"')
			if not name or current[name] then
				return { "FAIL Unsupported or duplicate Ride pass declaration" }, 0, 1
			end
			current[name] = true
		end
	end
	local lines, passed, failed = {}, 0, 0
	for name in current do
		local ok = expectedKeys[name] == true
		table.insert(lines, (if ok then "PASS " else "FAIL ") .. "RequestSetRide key " .. name)
		if ok then passed += 1 else failed += 1 end
	end
	for name in expectedKeys do
		if not current[name] then
			table.insert(lines, "FAIL RequestSetRide key no longer configured: " .. name)
			failed += 1
		end
	end
	table.sort(lines)
	return lines, passed, failed
end

function Check.run(source, configSource)
	if not game:GetService("RunService"):IsStudio() then
		return { "FAIL SecurityCoverageCheck is Studio-only" }, 0, 1
	end
	if source == nil or configSource == nil then
		local shared = game:GetService("ReplicatedStorage"):FindFirstChild("Shared")
		local remotes = shared and shared:FindFirstChild("Remotes")
		local config = shared and shared:FindFirstChild("Config")
		local monetization = config and config:FindFirstChild("Monetization")
		if not remotes or not monetization then
			return { "FAIL Shared.Remotes or Shared.Config.Monetization is missing" }, 0, 1
		end
		local editor = game:GetService("ScriptEditorService")
		local ok, remoteText, configText = pcall(function()
			return source or editor:GetEditorSource(remotes), configSource or editor:GetEditorSource(monetization)
		end)
		if not ok then
			return { "FAIL Editor Source is unavailable. Run from the Studio command bar in Edit mode." }, 0, 1
		end
		source, configSource = remoteText, configText
	end
	local lines, passed, failed = Check.checkSource(source)
	local rideLines, ridePassed, rideFailed = Check.checkRideKeys(configSource)
	for _, line in rideLines do table.insert(lines, line) end
	return lines, passed + ridePassed, failed + rideFailed
end

return Check

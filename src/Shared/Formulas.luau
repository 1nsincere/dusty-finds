-- Formulas.luau (ReplicatedStorage.Shared.Formulas)
-- Purpose: pure price / quality / XP / rating math from docs/02_Economy.md, used by the server AND by UI previews.
-- Owner: Dev 1 (Ace). Depends on: Config/Economy, Config/Items, Config/Rarities.
-- "Pure" = no side effects, same inputs always give the same output. All numbers come from Config, never hardcoded.
-- Bad input never errors: it is clamped or gives 0 (rules are noted on each function). Prices round to whole dollars.

local Config = script.Parent:WaitForChild("Config")
local Economy = require(Config:WaitForChild("Economy"))
local Items = require(Config:WaitForChild("Items"))
local Rarities = require(Config:WaitForChild("Rarities"))
local Upgrades = require(Config:WaitForChild("Upgrades"))
local Monetization = require(Config:WaitForChild("Monetization"))

local Formulas = {}

-- A usable number: not nil, not NaN, not infinite. Anything else becomes `fallback`.
local function cleanNumber(value: any, fallback: number): number
	if type(value) ~= "number" or value ~= value or value == math.huge or value == -math.huge then
		return fallback
	end
	return value
end

-- Rounds to the nearest whole number, with .5 going up. The tiny extra amount stops floating-point error from
-- turning an exact .5 into .4999999 (e.g. 2925 x 0.7 is stored as 2047.4999999999998 but should round to 2048).
local function round(x: number): number
	return math.floor(x + 0.5 + 1e-9)
end

-- Stars are whole numbers 1-3. Missing/invalid -> 1, decimals round down, out of range is clamped.
local function cleanStars(stars: any): number
	return math.clamp(math.floor(cleanNumber(stars, 1)), 1, #Economy.QualityMult)
end

-- baseValue x qualityMult x variantMult for one item. Returns 0 if the item id is unknown.
local function baseTimesQualityTimesVariant(itemId: any, stars: any, golden: any): number
	local item = type(itemId) == "string" and Items[itemId] or nil
	if item == nil then
		return 0
	end
	local variantMult = if golden == true then Economy.GoldenValueMult else 1
	return item.baseValue * Economy.QualityMult[cleanStars(stars)] * variantMult
end

-- What a customer pays before any tip: baseValue x qualityMult x variantMult x wishMult.
-- wishMatch = true when the item's category matches the customer's wish (x1.25).
function Formulas.sellPrice(itemId: string, stars: number, golden: boolean?, wishMatch: boolean?): number
	local wishMult = if wishMatch == true then Economy.WishMult else 1
	return round(baseTimesQualityTimesVariant(itemId, stars, golden) * wishMult)
end

-- Quick Sell at the counter: 70% of baseValue x qualityMult x variantMult. No wish bonus, no tip.
function Formulas.quickSellPrice(itemId: string, stars: number, golden: boolean?): number
	return round(baseTimesQualityTimesVariant(itemId, stars, golden) * Economy.QuickSellFraction)
end

-- Chance (0.15-0.98) that a customer standing at a shelf decides to BUY the item: the shop's rating stars (1-5) set the base, a
-- wish match and the item's restore stars (1-3) nudge it, `bonus` is for a customer who came back to think about it.
function Formulas.buyChance(ratingStars: number, itemStars: number?, wishMatched: boolean?, bonus: number?): number
	local rating = math.clamp(math.floor(cleanNumber(ratingStars, 1)), 1, #Economy.BuyChanceByRating)
	local chance = Economy.BuyChanceByRating[rating]
	if wishMatched == true then
		chance += Economy.BuyChanceWish
	end
	chance += Economy.BuyChanceItemStars[cleanStars(itemStars)] or 0
	chance += cleanNumber(bonus, 0)
	return math.clamp(chance, 0.15, 0.98)
end

-- Dispose payout for a Dirty item: DisposeFraction of its estimated value (price at DisposeEstimateStars), rounded down, at
-- least DisposeMinimum. Always far below what a restored item sells for, so disposing never beats restoring. 0 = unknown item.
function Formulas.disposePrice(itemId: string, golden: boolean?): number
	local estimate = baseTimesQualityTimesVariant(itemId, Economy.DisposeEstimateStars, golden)
	if estimate <= 0 then
		return 0
	end
	return math.max(Economy.DisposeMinimum, math.floor(estimate * Economy.DisposeFraction))
end

-- Final quality: average step score + tool bonus, capped at 100, then >=90 -> 3 stars, >=70 -> 2 stars, else 1.
-- `averageScore` is clamped to 0-100 (missing = 0); `toolBonus` is clamped to 0-MaxToolQualityBonus (missing = 0).
function Formulas.qualityStars(averageScore: number, toolBonus: number?): number
	local score = math.clamp(cleanNumber(averageScore, 0), 0, 100)
	local bonus = math.clamp(cleanNumber(toolBonus, 0), 0, Economy.MaxToolQualityBonus)
	local final = math.min(100, score + bonus)
	if final >= Economy.QualityThreeStarMin then
		return 3
	elseif final >= Economy.QualityTwoStarMin then
		return 2
	end
	return 1
end

-- XP needed to go from `level` to level + 1: round(XpBase x level^XpExponent) below Economy.XpLinearFrom; from there each
-- level costs XpLinearStep more than the one before (2026-11-29: a gentler road to level 50).
-- Level below 1 or missing counts as 1. At or above MaxLevel nothing is needed or possible: returns math.huge.
function Formulas.xpToNext(level: number): number
	local lv = math.max(1, math.floor(cleanNumber(level, 1)))
	if lv >= Economy.MaxLevel then
		return math.huge
	end
	local from = Economy.XpLinearFrom
	if from and lv >= from then
		local last = round(Economy.XpBase * (from - 1) ^ Economy.XpExponent) -- the last curve level (14)
		return last + (lv - from + 1) * (Economy.XpLinearStep or 0)
	end
	return round(Economy.XpBase * lv ^ Economy.XpExponent)
end

-- XP for selling a restored item (2026-11-29): Economy.SaleXpFraction of the XP restoring it gave (tier 2 counts double),
-- at least 1. 0 for an unknown item.
function Formulas.saleXp(itemId: string): number
	local def = Items[itemId]
	local rarity = def and Rarities[def.rarity]
	if rarity == nil then
		return 0
	end
	local restoreXp = rarity.xpPerRestore * (if def.tier == 2 then Economy.Tier2XpMult else 1)
	return math.max(1, math.floor(restoreXp * (Economy.SaleXpFraction or 0) + 0.5))
end

-- Shop rating stars (1-5) from rating points (decor + expansions + exhibits).
-- Negative or missing points count as 0, so the result is never below 1.
function Formulas.ratingStars(points: number): number
	local p = math.max(0, cleanNumber(points, 0))
	local stars = 1
	for star, minPoints in Economy.RatingStarMinPoints do
		if p >= minPoints and star > stars then
			stars = star
		end
	end
	return stars
end

-- Inventory slots for a Storage Racks level (0 = not bought). One copy for the server and the UI.
-- `entitlements` (optional, data.entitlements): the Big Storage Room pass (Config.Monetization) adds its slots on top.
function Formulas.inventoryCapacity(storageLevel: number, entitlements: any?): number
	local level = math.floor(cleanNumber(storageLevel, 0))
	local base = Economy.StartingInventoryCapacity
	if level > 0 then
		base = Upgrades.StorageRacks.effect.inventoryCapacity[level] or Economy.StartingInventoryCapacity
	end
	if type(entitlements) == "table" and entitlements.BigStorage == true then
		base += Monetization.BY_PASS.BigStorage.storageSlots
	end
	return base
end

-- One level's value from an upgrade effect list (level 0 or a missing entry = nil). Upgrades config only.
local function effectAt(upgradeId: string, key: string, level: any): any
	local def = Upgrades[upgradeId]
	local values = def and def.effect and def.effect[key]
	local lvl = math.floor(cleanNumber(level, 0))
	if type(values) ~= "table" or lvl <= 0 then
		return nil
	end
	return values[math.min(lvl, #values)]
end

-- Unopened boxes that may wait at the door: Economy.MaxWaitingBoxes, more with the Delivery Van (server + box UI).
function Formulas.maxWaitingBoxes(vanLevel: number?): number
	return effectAt("DeliveryVan", "maxWaitingBoxes", vanLevel) or Economy.MaxWaitingBoxes
end

-- Seconds between free deliveries: Economy.FreeDeliveryIntervalSeconds, sooner with the Delivery Van.
function Formulas.freeDeliverySeconds(vanLevel: number?): number
	return effectAt("DeliveryVan", "freeDeliverySeconds", vanLevel) or Economy.FreeDeliveryIntervalSeconds
end

-- Sale price multiplier from Display Lights (1 = none). Used by the sale and by the till, so both ask the same price.
function Formulas.displayLightsMult(lightsLevel: number?): number
	return 1 + (effectAt("DisplayLights", "salePriceBonus", lightsLevel) or 0)
end

-- How much longer customers wait at the till with the Comfy Waiting Bench (1 = normal).
function Formulas.patienceMult(benchLevel: number?): number
	return 1 + (effectAt("WaitingBench", "patienceBonus", benchLevel) or 0)
end

-- Extra Test-step green width from the Tester Kit (0 = none).
function Formulas.testGreenBonus(kitLevel: number?): number
	return effectAt("TesterKit", "testGreenBonus", kitLevel) or 0
end

-- Most customers inside a shop at once: 3 (5 with the Showroom), +1 with Shop Sign level 3.
function Formulas.maxCustomers(hasShowroom: boolean, signLevel: number?, shopLevel: number?): number
	local base = if hasShowroom then Economy.MaxCustomersShowroom else Economy.MaxCustomers
	local pace = if shopLevel then Formulas.customerPace(shopLevel) else nil
	return base + (effectAt("ShopSign", "extraCustomers", signLevel) or 0) + (if pace then pace.maxChange else 0)
end

-- The Economy.CustomerPace row for this shop level.
function Formulas.customerPace(shopLevel: number?): { level: number, seconds: number, maxChange: number, patience: number }
	local row = Economy.CustomerPace[1]
	for _, entry in Economy.CustomerPace do
		if (shopLevel or 1) >= entry.level then
			row = entry
		end
	end
	return row
end

-- Chance (0-1) that a customer tips: 5% + 5% x rating stars (docs/02 §5), plus the customer type's own bonus.
-- Rating stars are clamped to 1-5, a missing bonus counts as 0, the result is clamped to 0-1.
function Formulas.tipChance(ratingStars: number, customerBonus: number?): number
	local stars = math.clamp(math.floor(cleanNumber(ratingStars, 1)), 1, #Economy.RatingStarMinPoints)
	local bonus = cleanNumber(customerBonus, 0)
	return math.clamp(Economy.TipBaseChance + Economy.TipChancePerRatingStar * stars + bonus, 0, 1)
end

-- Tip in dollars = price x fraction, where fraction is clamped to TipMinFraction..TipMaxFraction (10-25%).
-- A price of 0 or less gives 0. The caller supplies the random fraction, so this stays pure.
function Formulas.tipAmount(price: number, fraction: number): number
	local p = cleanNumber(price, 0)
	if p <= 0 then
		return 0
	end
	local f = math.clamp(cleanNumber(fraction, Economy.TipMinFraction), Economy.TipMinFraction, Economy.TipMaxFraction)
	return round(p * f)
end

-- Extra cash for tapping Checkout before the auto-checkout: 10% of the price. Price 0 or less gives 0.
function Formulas.checkoutBonus(price: number): number
	local p = cleanNumber(price, 0)
	if p <= 0 then
		return 0
	end
	return round(p * Economy.CheckoutBonusFraction)
end

-- Seconds between customer arrivals: 30 s x 0.9^(Shop Sign level) x rating multiplier, never below the minimum.
-- Sign level below 0 counts as 0; rating stars are clamped to 1-5.
function Formulas.customerSpawnInterval(signLevel: number, ratingStars: number, shopLevel: number?): number
	local sign = math.max(0, math.floor(cleanNumber(signLevel, 0)))
	local stars = math.clamp(math.floor(cleanNumber(ratingStars, 1)), 1, #Economy.CustomerSpawnRatingMult)
	local base = if shopLevel then Formulas.customerPace(shopLevel).seconds else Economy.CustomerSpawnBaseSeconds
	local seconds = base * Economy.CustomerSpawnSignFactor ^ sign * Economy.CustomerSpawnRatingMult[stars]
	return math.max(Economy.CustomerSpawnMinSeconds, seconds)
end

return Formulas

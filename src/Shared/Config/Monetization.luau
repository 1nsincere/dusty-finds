-- Monetization.luau (ReplicatedStorage.Shared.Config.Monetization)
-- Purpose: every Robux product in one place (docs/11, docs/12 Stage 5, approved by Ace 2026-11-25): game passes (permanent) and
-- developer products (the tip jar). DATA ONLY: prices and ids can be changed without touching code.
-- Owner: Dev 1 (Ace). Read by: MonetizationService (server: prompt, check, grant), the Collector's Corner window, the effects.
--
-- RULES (docs/05 K, changed 2026-12-08 by the team, Ace OK): nothing sold here is random and nothing changes odds; prices are
-- shown in Robux up front. Cash packs, potions and boost passes ARE sold (the "Cash & Boosts" tab). Because Robux cash can buy
-- crates, anything marked `cashLinked = true` is hidden from and refused to players Roblox marks as "paid random items restricted"
-- (PolicyService, MonetizationService). Every cosmetic can also be earned in the game where one exists (themes are the exception).
-- Passes can't be deleted once created on Roblox, so keep them off sale until the Creator Dashboard setup is done.
--
-- `passId` / `productId` = the Roblox id from the Creator Dashboard. 0 = NOT CREATED YET: the stall shows "Coming soon" and the
-- server refuses to prompt it. Fill the ids in after the passes exist. `price` is the Robux price shown in the window and must
-- match the price set on Roblox (Roblox charges the dashboard price, not this one).

local Monetization = {}

Monetization.PASSES = {
	{ id = "ThemeArcade", kind = "Theme", name = "Theme: Retro Arcade", price = 149, passId = 2116423736,
		blurb = "Neon pink and midnight blue: matching walls, floor, shelves, pedestals and counter for your whole shop.",
		grants = { paints = { "WallArcade", "FloorArcade", "TrimArcade", "AccentArcade" }, skins = { "ShelfArcade", "PedestalArcade", "CashierArcade" } } },
	{ id = "ThemeCabin", kind = "Theme", name = "Theme: Cozy Cabin", price = 149, passId = 2117827756,
		blurb = "Warm logs and honey wood: matching walls, floor, shelves, pedestals and counter.",
		grants = { paints = { "WallCabin", "FloorCabin", "TrimCabin", "AccentCabin" }, skins = { "ShelfCabin", "PedestalCabin", "CashierCabin" } } },
	-- Christmas (Filipino Pasko): two whole-shop looks (Parol Pasko and Noche Buena) plus the parol, wreath and belen for the front of the
	-- shop (Facade.Decor_Pasko, shown in December by SeasonService). The parol string lights are free for everyone in December.
	{ id = "ThemePasko", kind = "Theme", name = "Theme: Pasko Pack", price = 149, passId = 2117515986,
		blurb = "Two Christmas looks: Parol Pasko (cream, deep red and gold) and Noche Buena (pine green and gold), plus a glowing parol, a wreath and a belen for your door.",
		grants = { paints = { "WallPasko", "FloorPasko", "TrimPasko", "AccentPasko", "WallNoche", "FloorNoche", "TrimNoche", "AccentNoche" }, skins = { "ShelfPasko", "PedestalPasko", "CashierPasko" } } },
	-- Beach House (2026-12-03, pilot of the full theme pack): paints + shelf / pedestal / cashier skins + facade decor (Facade.Decor_Beach,
	-- always on while the owner has the pass, see Config.Seasons `always`). 149 R$ is the working price; passId 0 = "Coming soon".
	{ id = "ThemeBeach", kind = "Theme", name = "Theme: Beach House", price = 149, passId = 2117221828,
		blurb = "Whitewashed walls, driftwood floor and rope trim, with a matching shelf, pedestal and counter, plus a striped awning, a surfboard and a buoy at your door.",
		grants = { paints = { "WallBeach", "FloorBeach", "TrimBeach", "AccentBeach" }, skins = { "ShelfBeach", "PedestalBeach", "CashierBeach" } } },
	-- Banig Weave (2026-12-03, theme pack #2): woven diamond-mat panels, bamboo, nipa thatch, glowing capiz lanterns. Same shape as ThemeBeach.
	{ id = "ThemeBanig", kind = "Theme", name = "Theme: Banig Weave", price = 149, passId = 2117791787,
		blurb = "Hand-woven banig mats in a diamond pattern, bamboo and nipa thatch, with a matching shelf, pedestal and counter, plus a thatched awning, woven hangings and glowing capiz lanterns at your door.",
		grants = { paints = { "WallBanig", "FloorBanig", "TrimBanig", "AccentBanig" }, skins = { "ShelfBanig", "PedestalBanig", "CashierBanig" } } },
	-- Spooky Parlor (2026-12-03, theme pack #3): plum wood, gothic arch panels, jack-o'-lanterns, candles, a cauldron counter, bats. passId 0 until created.
	{ id = "ThemeSpooky", kind = "Theme", name = "Theme: Spooky Parlor", price = 149, passId = 2117431780,
		blurb = "A friendly haunted parlor: plum wood and glowing gothic windows, jack-o'-lanterns and candles on every shelf, a bubbling cauldron counter, plus cobwebs, hanging bats and floating candles at your door.",
		grants = { paints = { "WallSpooky", "FloorSpooky", "TrimSpooky", "AccentSpooky" }, skins = { "ShelfSpooky", "PedestalSpooky", "CashierSpooky" } } },
	-- Winter Lodge (2026-12-03, theme pack #4): stacked logs, knit snowflake panels, snow caps, icicles, pine trees, warm lanterns. passId 0 until created.
	{ id = "ThemeWinter", kind = "Theme", name = "Theme: Winter Lodge", price = 149, passId = 2116711784,
		blurb = "A cozy mountain lodge: stacked pine logs, knit snowflake panels, snow-capped shelves with icicles and lanterns, a snowy counter, plus snowmen, icicles and warm lights at your door.",
		grants = { paints = { "WallWinter", "FloorWinter", "TrimWinter", "AccentWinter" }, skins = { "ShelfWinter", "PedestalWinter", "CashierWinter" } } },
	-- Theme Bundle (2026-12-03, approved by Ace): the four theme packs of this batch for less than buying them one by one (4 x 149 = 596).
	-- Granting it grants each included pass (MonetizationService.Grant), so every pack's paints, skins and shop-front decor come with it.
	-- Cosmetic only, no randomness. passId 0 until created on Roblox.
	{ id = "ThemeBundle", kind = "Bundle", name = "Theme Bundle: 4 Shop Looks", price = 399, passId = 2117539758,
		blurb = "Beach House, Banig Weave, Spooky Parlor and Winter Lodge together: every paint, shelf, pedestal and counter skin, and the shop-front decor of all four. Save 197 Robux versus buying them one by one.",
		grants = { passes = { "ThemeBeach", "ThemeBanig", "ThemeSpooky", "ThemeWinter" } } },
	-- Skin-set themes (2026-12-05, approved by Ace): the Robux SHORTCUT to a premium set's whole-shop look (Config.Themes tier "skinset").
	-- Only offered (MonetizationService.PromptPass) once the player owns at least 1 piece of that set; owning all 3 pieces gets the same
	-- theme FREE at the Paint Bar, and every card says so. Sold on the Paint Bar theme cards, so `hidden` keeps them off the Corner list.
	-- Paints only (the skins themselves are never sold for Robux here). passId 0 = "Coming soon" until created on Roblox.
	{ id = "ThemeSetGilded", kind = "SetTheme", name = "Theme: Gilded Showcase", price = 49, passId = 0, hidden = true,
		blurb = "The whole-shop look of the Gilded set. Free if you own all 3 Gilded pieces.",
		grants = { paints = { "WallSetGilded", "FloorSetGilded", "TrimSetGilded", "AccentSetGilded" } } },
	{ id = "ThemeSetCelestial", kind = "SetTheme", name = "Theme: Celestial Ascension", price = 49, passId = 0, hidden = true,
		blurb = "The whole-shop look of the Celestial set. Free if you own all 3 Celestial pieces.",
		grants = { paints = { "WallSetCelestial", "FloorSetCelestial", "TrimSetCelestial", "AccentSetCelestial" } } },
	{ id = "ThemeSetMachuca", kind = "SetTheme", name = "Theme: Machuca Tiles", price = 49, passId = 0, hidden = true,
		blurb = "The whole-shop look of the Machuca set. Free if you own all 3 Machuca pieces (any colour).",
		grants = { paints = { "WallSetMachuca", "FloorSetMachuca", "TrimSetMachuca", "AccentSetMachuca" } } },
	{ id = "ThemeSetRunic", kind = "SetTheme", name = "Theme: Runic Antique", price = 79, passId = 2116651900, hidden = true,
		blurb = "The whole-shop look of the Runic set. Free if you own all 3 Runic pieces.",
		grants = { paints = { "WallSetRunic", "FloorSetRunic", "TrimSetRunic", "AccentSetRunic" } } },
	{ id = "ThemeSetGalleon", kind = "SetTheme", name = "Theme: Galleon Trade", price = 79, passId = 2116303740, hidden = true,
		blurb = "The whole-shop look of the Galleon set. Free if you own all 3 Galleon pieces.",
		grants = { paints = { "WallSetGalleon", "FloorSetGalleon", "TrimSetGalleon", "AccentSetGalleon" } } },
	{ id = "ThemeSetCosmic", kind = "SetTheme", name = "Theme: Cosmic Harmony", price = 99, passId = 2117131730, hidden = true,
		blurb = "The whole-shop look of the Cosmic set. Free if you own all 3 Cosmic pieces.",
		grants = { paints = { "WallSetCosmic", "FloorSetCosmic", "TrimSetCosmic", "AccentSetCosmic" } } },
	{ id = "ThemeSetSakura", kind = "SetTheme", name = "Theme: Sakura Starlight", price = 99, passId = 2118427834, hidden = true,
		blurb = "The whole-shop look of the Sakura set. Free if you own all 3 Sakura pieces.",
		grants = { paints = { "WallSetSakura", "FloorSetSakura", "TrimSetSakura", "AccentSetSakura" } } },
	{ id = "ThemeSetPerlas", kind = "SetTheme", name = "Theme: Perlas ng Silangan", price = 149, passId = 2117455921, hidden = true,
		blurb = "The whole-shop look of the Perlas set. Free if you own all 3 Perlas pieces.",
		grants = { paints = { "WallSetPerlas", "FloorSetPerlas", "TrimSetPerlas", "AccentSetPerlas" } } },
	{ id = "ThemeSetBakunawa", kind = "SetTheme", name = "Theme: Bakunawa Eclipse", price = 149, passId = 2117215874, hidden = true,
		blurb = "The whole-shop look of the Bakunawa set. Free if you own all 3 Bakunawa pieces.",
		grants = { paints = { "WallSetBakunawa", "FloorSetBakunawa", "TrimSetBakunawa", "AccentSetBakunawa" } } },
	{ id = "GlowPack", kind = "Effect", name = "Restoration Glow Pack", price = 99, passId = 0,
		blurb = "Golden sparkles when you finish restoring and a shower of confetti when you open a box. Looks only: same speed, same score." },
	{ id = "SavedLayouts", kind = "Convenience", name = "Saved Layouts", price = 149, passId = 0, hidden = true, -- hidden while Edit mode is paused (2026-11-26); remove `hidden` when it returns
		blurb = "Save 3 shop layouts in Edit Mode and switch between them in one tap." },
	{ id = "Companion", kind = "Pet", name = "Shopkeeper's Companion", price = 199, passId = 0,
		blurb = "A little friend that follows you around the market and your shop. Everyone can see it." },
	{ id = "BigStorage", kind = "Convenience", name = "Big Storage Room", price = 149, passId = 0, storageSlots = 16,
		blurb = "+16 inventory slots. (You can also grow your storage with Storage Racks in the game.)" },
	-- Sean, Ace OK 2026-12-05: your shop's sound. Cosmetic only; the choices live in Config/Sounds (MUSIC_BOX, DOORBELLS).
	{ id = "MusicBox", kind = "Sound", name = "Shop Music Box", price = 99, passId = 0,
		blurb = "Pick your shop's music from extra playlists. Everyone inside your shop hears it." },
	{ id = "Doorbell", kind = "Bell", name = "Custom Doorbell", price = 49, passId = 0,
		blurb = "Pick the chime that rings when a customer walks into your shop. Visitors hear it too." },
	-- Rides (Sean, Ace OK 2026-12-05; docs/11 §2 rule 1 exception): faster than Sprint (walk 16, sprint 26), with a trail. Prices are
	-- PROPOSALS for Ace (faster = pricier). ride = what RideController draws: style ("Skates" | "Board" | "Hover"), speed, trail colours,
	-- lift (studs the rider is raised to stand on it). The server only checks ownership; speed is client-side like Sprint.
	{ id = "RollerSkates", kind = "Ride", name = "Roller Skates", price = 149, passId = 2113438747,
		ride = { style = "Skates", speed = 35, lift = 0.35, trail = { Color3.fromRGB(255, 107, 142), Color3.fromRGB(255, 200, 58) } },
		blurb = "Glide around town at 35 speed (Sprint is 26) with a pink-and-gold trail. Tap the Ride button to put them on." },
	{ id = "Skateboard", kind = "Ride", name = "Skateboard", price = 199, passId = 2114164724,
		ride = { style = "Board", speed = 38, lift = 0.55, trail = { Color3.fromRGB(63, 167, 255), Color3.fromRGB(31, 194, 165) } },
		blurb = "Cruise at 38 speed on a wooden board with a blue-teal trail. Tap the Ride button to hop on." },
	{ id = "Hoverboard", kind = "Ride", name = "Hoverboard", price = 299, passId = 2114362792,
		ride = { style = "Hover", speed = 41, lift = 1.6, trail = { Color3.fromRGB(145, 104, 255), Color3.fromRGB(120, 240, 255) } },
		blurb = "Float above the street at 41 speed, the fastest ride, with a glowing violet trail. Tap the Ride button to hop on." },
	-- Gear passes (user, 2026-12-12; docs/36 Camera + Payong): cheap toys held in the hotbar (GearService). Cosmetic and fun only,
	-- nothing that earns. `gear` = the Config.Gears id the pass unlocks. passId 0 = not created yet ("Coming soon", never prompted):
	-- paste the Creator Dashboard ids here (the one edit), and set the same Robux price on the dashboard.
	{ id = "PayongPass", kind = "Gear", name = "Payong", price = 29, passId = 0, gear = "Payong", -- PLACEHOLDER passId: real id from the Creator Dashboard
		blurb = "A red umbrella that glides you down from bridges and rooftops like a small paraglider. Everyone sees it." },
	{ id = "CameraPass", kind = "Gear", name = "Selfie Camera", price = 49, passId = 0, gear = "Camera", -- PLACEHOLDER passId: real id from the Creator Dashboard
		blurb = "A phone camera that follows you live: flip between selfie and rear view, then snap with a flash. Looks only." },
	{ id = "VIP", kind = "VIP", name = "VIP", price = 349, passId = 0, buff = "10% off cash buys",
		blurb = "10% off everything you buy with cash, plus your own pet, title, aura style and nameplate colour." },
	-- Boost passes (Sean 2026-12-08, Ace OK; docs/05 K): on the Cash & Boosts tab. Boosts ADD up, they never multiply each other.
	-- `buff` = the short line in the HUD's My Buffs panel (PotionController, 2026-12-09).
	{ id = "DoubleCash", kind = "Boost", name = "2x Cash", price = 399, passId = 2113790674, cashLinked = true, saleBonus = 1, buff = "+100% sales", -- +100% of each sale's price (InventoryService)
		blurb = "Every customer sale pays double, forever. Adds to the Money Potion (2.5x together)." },
	{ id = "DoubleXp", kind = "Boost", name = "2x XP", price = 249, passId = 2114218667, xpBonus = 1, buff = "+1x XP", -- +1x XP (EconomyService.AddXp)
		blurb = "Earn double XP from everything, forever. Adds to the XP Potion (3x together)." },
	{ id = "LongerPotions", kind = "Boost", name = "Longer Potions", price = 149, passId = 2114152724, cashLinked = true, potionTimeMult = 2, buff = "Potions last 2x", -- PotionService
		blurb = "Every potion you drink lasts twice as long (20 min, Super 30 min)." },
	-- Stage B (Sean 2026-12-08, Ace OK)
	{ id = "BusyShop", kind = "Boost", name = "Busy Shop", price = 249, passId = 2113346705, cashLinked = true, customerRateMult = 1.5, buff = "1.5x customers", -- CustomerService.SpawnInterval
		blurb = "Customers come to your shop 1.5x as often, forever." },
	{ id = "FastUnbox", kind = "Convenience", name = "Fast Unbox", price = 79, passId = 2114458693, -- DiscoveryController: the box show always runs quick
		blurb = "Every box opens with the quick show, so you see your finds sooner." },
	-- Stage C (Sean 2026-12-08, Ace OK; Dwayne OK for the minigame tuning)
	-- Swift Hands: Wipe needs less time per spot, Polish less rubbing, Scrape fewer rust layers, and the server's minimum step
	-- time (Economy.MinStepSeconds) is divided by the same number (RestorationService). Reassemble / Replace / Test are puzzle
	-- and timing steps: they stay the same.
	{ id = "SwiftHands", kind = "Boost", name = "Swift Hands", price = 199, passId = 2114236689, cashLinked = true, stepSpeedMult = 1.5, buff = "1.5x faster restoring",
		blurb = "Wiping, scraping and polishing go 1.5x faster, forever." },
	-- Offline Earnings: on the next join the shop pays offlineShare (25%) of the normal price for every customer who would have
	-- come while away (CustomerService.SpawnInterval), from the items on the shelves. Items stay on the shelves. Counts from
	-- offlineMinSeconds away, up to offlineMaxSeconds (OfflineEarningsService; data lastOnline, v18).
	{ id = "OfflineEarnings", kind = "Boost", name = "Offline Earnings", price = 349, passId = 2113408715, cashLinked = true,
		offlineShare = 0.25, offlineMinSeconds = 300, offlineMaxSeconds = 7200, buff = "Earns while you're away",
		blurb = "Your shop keeps earning while you are away, up to 2 hours. Fill your shelves before you leave!" },
}

-- The tip jar (developer products, can be bought again and again): a thank-you toast, never a gameplay effect.
Monetization.PRODUCTS = {
	{ id = "TipSmall", name = "Tip the team", price = 25, productId = 0 },
	{ id = "TipMedium", name = "Big thanks!", price = 100, productId = 0 },
	{ id = "TipLarge", name = "You're amazing!", price = 250, productId = 0 },
}

-- ===== Premium paints and sets (Robux, docs/12 Premium tab): developer products that GIVE paints for good (the receipt handler saves them
-- before it confirms the purchase). Single paints 25-49 R$, sets 99-119 R$ (Signature sets 149-169 R$, 2026-12-03). Cosmetic only; every paint also has `earnTier` rules in Config.Paints
-- where it can be earned. productId 0 = not created on Roblox yet ("Coming soon"). Names and prices here are what Roblox should be set to. =====
local PREMIUM = {
	{ paint = "WallPremPearl", name = "Capiz Pearl Wall", price = 39, productId = 0 },
	{ paint = "WallPremMarble", name = "Machuca Marble Wall", price = 49, productId = 0 },
	{ paint = "WallPremVelvet", name = "Ube Velvet Wall", price = 39, productId = 0 },
	{ paint = "FloorPremMarble", name = "Machuca Marble Floor", price = 35, productId = 0 },
	{ paint = "FloorPremGranite", name = "Mayon Granite Floor", price = 29, productId = 0 },
	{ paint = "TrimPremBrass", name = "Brushed Brass Trim", price = 29, productId = 0 },
	{ paint = "TrimPremGold", name = "Gold-Leaf Trim", price = 35, productId = 0 },
	{ paint = "AccentPremBrass", name = "Barako Brass Accent", price = 25, productId = 0 },
	{ paint = "AccentPremVelvet", name = "Ube Velvet Accent", price = 25, productId = 0 },
}
for _, entry in PREMIUM do
	table.insert(Monetization.PRODUCTS, { id = "Paint" .. entry.paint, kind = "Paint", name = entry.name, price = entry.price, productId = entry.productId, paints = { entry.paint } })
end
table.insert(Monetization.PRODUCTS, { id = "SetPearl", kind = "PaintSet", name = "Capiz Pearl Set", price = 99, productId = 0,
	blurb = "Pearl walls, a marble floor, brass trim and a brass accent: one matching look.",
	paints = { "WallPremPearl", "FloorPremMarble", "TrimPremBrass", "AccentPremBrass" } })
table.insert(Monetization.PRODUCTS, { id = "SetVelvet", kind = "PaintSet", name = "Ube Velvet Set", price = 119, productId = 0,
	blurb = "Velvet walls, a granite floor, gold-leaf trim and a velvet accent: one matching look.",
	paints = { "WallPremVelvet", "FloorPremGranite", "TrimPremGold", "AccentPremVelvet" } })

-- Signature sets (2026-12-03): four matched paints each (Config.Palettes.SIGNATURE), single paints or the whole set. productId 0 = "Coming soon".
local SigPalettes = require(script.Parent.Palettes)
for _, set in SigPalettes.SIGNATURE do
	local ids = {}
	for _, kindName in SigPalettes.KIND_ORDER do
		local paintId = `{kindName}Prem{set.key}`
		table.insert(ids, paintId)
		table.insert(Monetization.PRODUCTS, { id = "Paint" .. paintId, kind = "Paint", name = `{set.name} {kindName}`, price = SigPalettes.SIGNATURE_PART_PRICE, productId = 0, paints = { paintId } })
	end
	table.insert(Monetization.PRODUCTS, { id = "Set" .. set.key, kind = "PaintSet", name = set.name .. " Set", price = set.price, productId = 0, blurb = set.blurb, paints = ids })
end

-- ===== Cash packs and potions (Sean 2026-12-08, Ace OK; docs/05 K): developer products on the Cash & Boosts tab. The receipt handler
-- saves the cash / potions AND the receipt id together before it confirms, so a repeated receipt never gives twice. Fixed amounts (no
-- level scaling). Bought potions may go past Potions.MaxHeld (a paid potion is never refused). Created on Roblox 2026-12-08 (Open Cloud,
-- on sale, placeholder icons from assets/product-icons). The boost passes above were created the same day OFF SALE: switch them on
-- sale in the Creator Dashboard when this code is published. =====
for _, pack in {
	{ id = "CashPouch", name = "Cash Pouch", price = 49, productId = 3741517717, cash = 5000, emoji = "💵" },
	{ id = "CashBag", name = "Cash Bag", price = 129, productId = 3741517733, cash = 15000, emoji = "💰" },
	{ id = "CashChest", name = "Cash Chest", price = 299, productId = 3741517748, cash = 50000, emoji = "🧰" },
	{ id = "CashVault", name = "Cash Vault", price = 599, productId = 3741517831, cash = 125000, emoji = "🏦" },
} do
	table.insert(Monetization.PRODUCTS, { id = pack.id, kind = "Cash", name = pack.name, price = pack.price, productId = pack.productId, cash = pack.cash,
		emoji = pack.emoji, cashLinked = true })
end
for _, p in {
	{ id = "PotionMoney", name = "Money Potion", price = 25, productId = 3741517849, potion = "Money", count = 1, cashLinked = true },
	{ id = "PotionXp", name = "XP Potion", price = 25, productId = 3741517866, potion = "Xp", count = 1 },
	{ id = "PotionSuper", name = "Super Potion", price = 49, productId = 3741517926, potion = "Super", count = 1, cashLinked = true },
	{ id = "PotionCrate", name = "Potion Crate", price = 119, productId = 3741517945, potion = "Super", count = 3, cashLinked = true },
} do
	table.insert(Monetization.PRODUCTS, { id = p.id, kind = "Potion", name = p.name, price = p.price, productId = p.productId, potion = p.potion,
		count = p.count, cashLinked = p.cashLinked })
end

-- ===== Skin vouchers (Robux, docs/12): "buy it now" for skins instead of waiting for the stock roll. A voucher is a developer product that
-- gives ONE voucher of its tier (saved in data.vouchers); at the skins stall you redeem it for ANY skin of that rarity (no randomness, you see
-- the skin first). Epic 49 R$, Legendary 99 R$, Relic 199 R$, Mythic 299 R$ (Relic + Mythic added 2026-12-04, Ace: a Robux way to get the
-- top skins for players who don't have the cash; the stock card's "R$" button buys the voucher and redeems it for that skin in one go).
-- Theme / pass skins are not redeemable. Cosmetic only. productId 0 = "Coming soon". =====
Monetization.VOUCHER_TIERS = { "Epic", "Legendary", "Relic", "Mythic" }
table.insert(Monetization.PRODUCTS, { id = "VoucherEpic", kind = "Voucher", tier = "Epic", name = "Epic Skin Voucher", price = 49, productId = 3742939295,
	blurb = "Choose any Epic skin for your shop, right now, without waiting for the stock." })
table.insert(Monetization.PRODUCTS, { id = "VoucherLegendary", kind = "Voucher", tier = "Legendary", name = "Legendary Skin Voucher", price = 99, productId = 3742939311,
	blurb = "Choose any Legendary skin for your shop, right now, without waiting for the stock." })
table.insert(Monetization.PRODUCTS, { id = "VoucherRelic", kind = "Voucher", tier = "Relic", name = "Relic Skin Voucher", price = 199, productId = 3742939336,
	blurb = "Choose any Relic skin for your shop, right now, without waiting for the stock." })
table.insert(Monetization.PRODUCTS, { id = "VoucherMythic", kind = "Voucher", tier = "Mythic", name = "Mythic Skin Voucher", price = 299, productId = 3742939354,
	blurb = "Choose any Mythic skin for your shop, right now, without waiting for the stock." })

-- ===== VIP choices (cosmetic only) =====
-- The server checks every choice against these lists (and filters a custom title with Roblox's text filter).
Monetization.VIP = {
	Pets = {
		{ id = "Cat", name = "Cat", color = Color3.fromRGB(240, 170, 90) },
		{ id = "Bunny", name = "Bunny", color = Color3.fromRGB(245, 240, 236) },
		{ id = "Pup", name = "Pup", color = Color3.fromRGB(190, 140, 96) },
	},
	PetColors = {
		{ id = "Default", name = "Natural", color = nil },
		{ id = "Pink", name = "Pink", color = Color3.fromRGB(255, 170, 205) },
		{ id = "Sky", name = "Sky", color = Color3.fromRGB(150, 200, 255) },
		{ id = "Mint", name = "Mint", color = Color3.fromRGB(160, 230, 190) },
		{ id = "Gold", name = "Gold", color = Color3.fromRGB(245, 205, 90) },
	},
	-- aura STYLES recolour the sparkles; the tier (earned) still decides how strong the aura is
	AuraStyles = {
		{ id = "Gold", name = "Gold Dust", color = Color3.fromRGB(255, 208, 92) },
		{ id = "Sakura", name = "Sakura Petals", color = Color3.fromRGB(255, 170, 205) },
		{ id = "Parol", name = "Parol Glow", color = Color3.fromRGB(255, 120, 80) },
		{ id = "Ube", name = "Ube Violet", color = Color3.fromRGB(176, 140, 235) },
		{ id = "Pandan", name = "Pandan Green", color = Color3.fromRGB(130, 210, 140) },
	},
	TitleMaxLength = 20,
	-- preset titles that need no text filtering
	Titles = { "Treasure Hunter", "Dust Whisperer", "Master Restorer", "Antique Lover", "Shop Keeper", "Collector" },
}

-- ===== VIP cash discount (Sean + Ace, 2026-12-05; docs/11 section 4.5) =====
-- VIP pays this much less for EVERYTHING bought with in-game cash (crates, upgrades, decor, skins, paints, cash themes). Never on
-- Robux items. The server charges cashPrice() and the windows show it, so both always agree; the client never sends a price.
Monetization.VipCashDiscount = 0.10

-- What a player with these `entitlements` (data.entitlements) pays for a cash price. One copy for the server and the UI.
function Monetization.cashPrice(price: number, entitlements: any): number
	if type(price) ~= "number" or price <= 0 then
		return price
	end
	if type(entitlements) == "table" and entitlements.VIP == true then
		return math.max(1, math.floor(price * (1 - Monetization.VipCashDiscount) + 0.5))
	end
	return price
end

-- ===== Saved layouts (Edit Mode) =====
Monetization.SavedLayoutSlots = 3 -- the Saved Layouts pass
Monetization.VipExtraSlots = 1 -- VIP adds one more (on top of the pass if you have both)

-- How many layout slots a player has (0 = none). `entitlements` = data.entitlements. One copy for the server and the UI.
function Monetization.layoutSlots(entitlements: any): number
	if type(entitlements) ~= "table" then
		return 0
	end
	local n = 0
	if entitlements.SavedLayouts == true then
		n += Monetization.SavedLayoutSlots
	end
	if entitlements.VIP == true then
		n += Monetization.VipExtraSlots
	end
	return n
end

Monetization.BY_PASS = {}
for _, pass in Monetization.PASSES do
	Monetization.BY_PASS[pass.id] = pass
end
Monetization.BY_PRODUCT = {}
for _, product in Monetization.PRODUCTS do
	Monetization.BY_PRODUCT[product.id] = product
end

-- ===== Pass icons (Sean, 2026-12-05) =====
-- Display only: the Gemini-made icon of each pass (assets/gamepass-icons, uploaded as Roblox images). The Collector's Corner
-- cards show it in place of the kind emoji; a pass with no icon here keeps its emoji. Use the same art on the Creator Dashboard.
Monetization.PASS_ICONS = {
	VIP = 101158204915375,
	Hoverboard = 115153128713538,
	Skateboard = 98795278695048,
	RollerSkates = 95238605483725,
	Companion = 83224018485601,
	GlowPack = 124795653081869,
	BigStorage = 120981477727331,
	MusicBox = 129589074919407,
	Doorbell = 126255370448390,
	ThemeBundle = 79025942846578, -- TODO: re-make, the art says "PARLER" (should be PARLOR)
	ThemeArcade = 103651035558572,
	ThemeCabin = 133292760154457,
	ThemePasko = 118842302142771,
	ThemeBeach = 129686885972041,
	ThemeBanig = 90379021249516,
	ThemeSpooky = 96158770356121,
	ThemeWinter = 89162725860851,
	ThemeSetRunic = 132568724982170,
	ThemeSetGalleon = 113608169838688,
	ThemeSetCosmic = 131757708406072,
	ThemeSetSakura = 131950078736610,
	ThemeSetPerlas = 128925183629626,
	ThemeSetBakunawa = 86003477539184,
	-- not made yet: ThemeSetGilded, ThemeSetCelestial, ThemeSetMachuca (they keep the emoji)
	-- boosts + cash / potion products (Sean 2026-12-08; product ids work here too: they never share an id with a pass)
	DoubleCash = 129363735208082,
	DoubleXp = 96478662237761,
	LongerPotions = 92513599865661,
	BusyShop = 88072154384280,
	SwiftHands = 104518473096450,
	OfflineEarnings = 77706265238876,
	FastUnbox = 85370495531891,
	CashPouch = 122487181085902,
	CashBag = 96992130724506,
	CashChest = 124653819109264,
	CashVault = 124543375965719,
	PotionMoney = 72797485595673,
	PotionXp = 81084770833409,
	PotionSuper = 102973335699614,
	PotionCrate = 72543159596843,
}

-- Sticker icons (Sean 2026-12-08): transparent cartoon stickers (tools/blender/gamepass_icon_prompts.md), drawn on the card's
-- round coloured badge, a little bigger than it. Key = a pass OR product id (they never share an id); value = image asset id.
-- A sticker wins over PASS_ICONS, so the old tile art is replaced one icon at a time as the new ones are uploaded.
Monetization.STICKERS = {}

return Monetization

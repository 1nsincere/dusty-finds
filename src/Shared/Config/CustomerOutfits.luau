-- CustomerOutfits.luau (ReplicatedStorage.Shared.Config.CustomerOutfits)
-- Purpose: the starter customer looks and the settings of the /admin NPCs tab. Free catalog items made by Roblox only.
-- Owner: Dev 1 (Ace). Depends on: nothing. Used by NpcOutfitService and AdminPanelController.
-- An outfit: shirt / pants = catalog asset ids (left out = the rig's own), accessories = { { id, type } } with an
-- Enum.AccessoryType name, keep = names of the rig's own accessories to leave on (the others are taken off when
-- `accessories` is given), body = { rig, parts, scales } = the whole avatar instead of the rig's own. Admin edits are saved in a DataStore and replace a type's list from then on.

local CustomerOutfits = {}

CustomerOutfits.Types = { "Kid", "Teen", "Grandpa", "Collector" } -- DonKritiko is never redressed
CustomerOutfits.MaxPerType = 12
-- The shared looks of street walkers and park extras (ReplicatedStorage.Assets.Townsfolk). One outfit each; the admin
-- commands call them "Town<Look>" (TownKid is not the customer Kid).
CustomerOutfits.TownLooks = { "Kid", "Teen", "Student", "Shopper", "Jogger", "Vendor", "Collector", "Grandpa" }
CustomerOutfits.MaxTownLooks = 6 -- custom looks per townsfolk type, each with its own walker count (0..MaxExtraWalkers)
CustomerOutfits.MaxDedicatedWalkers = 30 -- all custom-look walkers together (performance)
CustomerOutfits.MaxExtraWalkers = 5 -- more street walkers per look than the normal crowd
CustomerOutfits.Store = "NpcOutfits_v1"
CustomerOutfits.StudioStore = "NpcOutfits_DEV"
CustomerOutfits.Topic = "DF_NpcOutfits"
-- Whole avatars (2026-12-12): an added look may carry its own body (R6 or R15). Bigger ones are scaled down to these (studs).
CustomerOutfits.MaxBodyHeight = 6.2
CustomerOutfits.MaxBodyWidth = 4.8
CustomerOutfits.FetchCooldown = 3 -- seconds between two username lookups by one admin

local function hair(id: number)
	return { id = id, type = "Hair" }
end
local function hat(id: number)
	return { id = id, type = "Hat" }
end

CustomerOutfits.Defaults = {
	Kid = { -- bright casual
		{}, -- the rig's own look
		{ shirt = 382538059, pants = 382537950, accessories = { hair(63690008) } },
		{ shirt = 3670737444, pants = 382537806, accessories = { hat(48474313) } },
		{ shirt = 398634295, pants = 398634487, accessories = { hair(9244097555) } },
	},
	Teen = { -- streetwear
		{},
		{ shirt = 398633584, pants = 398635338, accessories = { hair(1103003368) } },
		{ shirt = 4047884046, pants = 382537569, accessories = { hair(3814474927) } },
		{ shirt = 607785314, pants = 398633812, accessories = { hair(7193437847) } },
	},
	Grandpa = { -- muted and plain, keeps the straw hat
		{},
		{ shirt = 144076436, pants = 144076760, keep = { "Meshes/strawhatataAccessory" }, accessories = {} },
		{ shirt = 398635081, pants = 382537569, keep = { "Meshes/strawhatataAccessory" }, accessories = {} },
	},
	Collector = { -- jacket, keeps the round glasses
		{},
		{ shirt = 144076436, pants = 382538503, keep = { "Accessory (Round Glasses)" }, accessories = { hair(9244021842) } },
		{ shirt = 398633584, pants = 144076760, keep = { "Accessory (Round Glasses)", "Accessory (Fedora)" }, accessories = {} },
		{ shirt = 607785314, pants = 382537569, keep = { "Accessory (Round Glasses)" }, accessories = { hair(6993758617) } },
	},
}

return CustomerOutfits

-- GroupReward.luau (ReplicatedStorage.Shared.Config.GroupReward)
-- Purpose: the one-time reward for joining the game's Roblox community group, the "Vault Insider" title members wear
-- and the members' +10% sale bonus.
-- Owner: Dev 3 (Sean). Depends on: Config/Crates (crate id), Config/Skins (skin id). Read by GroupRewardService,
-- GroupRewardController, FlairController (title text) and PlayerListController (badge).
-- Only the group join is rewarded: Roblox gives games no way to check likes or favorites (Sean + Claude, 2026-11-28),
-- so the window only ASKS for those, with no reward attached.

-- 2026-12-09 (Sean): the Emerald Vault welcome gift. Players who claimed the OLD gift (500 cash, one crate, the pink
-- Insider's Plinth) get the difference once (TopUpCash, the crates and the skin set; saved flag groupVaultGift).
local GroupReward = {
	GroupId = 165295576, -- the team's community group (same one PlayerListController reads for roles)
	Cash = 2500,
	TopUpCash = 2000, -- for players who already claimed the old gift (it gave 500)
	Crate = "Insider", -- group-only crate (Config/Crates: price 0, never sold), all Rare or better
	CrateCount = 3,
	SkinIds = { "PedestalVault", "CashierVault", "ShelfVault" }, -- the Emerald Vault set (Config/Skins, group = true)
	SkinId = "PedestalVault", -- the piece shown on the booth's showcase plinth and the window's skin card
	SetName = "Emerald Vault",
	Title = "Vault Insider", -- shown above the head while the player is in the group (attribute DF_Insider)
	TitleIcon = "🏛️",
	TitleColor = Color3.fromRGB(64, 214, 140), -- emerald
	SaleBonus = 0.10, -- +10% of the price on every customer sale while in the group (InventoryService, DF_Insider)
}

return GroupReward

-- GroupReward.luau (ReplicatedStorage.Shared.Config.GroupReward)
-- Purpose: the one-time reward for joining the game's Roblox community group, and the "Shop Insider" title members wear.
-- Owner: Dev 3 (Sean). Depends on: Config/Crates (crate id), Config/Skins (skin id). Read by GroupRewardService,
-- GroupRewardController, FlairController (title text) and PlayerListController (badge).
-- Only the group join is rewarded: Roblox gives games no way to check likes or favorites (Sean + Claude, 2026-11-28),
-- so the window only ASKS for those, with no reward attached.

local GroupReward = {
	GroupId = 165295576, -- the team's community group (same one PlayerListController reads for roles)
	Cash = 500,
	Crate = "FleaMarket", -- a level too low for it gets the best unlocked crate instead (Shared/Daily.crateFor)
	SkinId = "PedestalInsider", -- group-only pedestal skin (Config/Skins, group = true: never in the stall)
	Title = "Shop Insider", -- shown above the head while the player is in the group (attribute DF_Insider)
	TitleColor = Color3.fromRGB(255, 150, 190),
}

return GroupReward

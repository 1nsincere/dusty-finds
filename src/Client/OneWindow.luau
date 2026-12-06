-- OneWindow.luau (StarterPlayerScripts.Client.OneWindow)
-- Purpose: "one window at a time". Every window's Open() calls OneWindow.CloseOthers(controllers, itself), so clicking a new
-- HUD button / counter always replaces the window that was open before (docs/01 J4). One list here instead of a different
-- hand-written list inside each controller (those drifted: Daily Reward didn't close Inventory, Titles didn't close Settings…).
-- Owner: Dev 3 (Sean). Depends on: nothing; gets the controllers table from the caller.
-- Not in the list on purpose: Discovery (the unboxing reveal) and Restoration are full-screen modes, not windows.

local OneWindow = {}

local DEBUG = false

-- Every controller that owns a pop-up window. Add a new window controller here, nowhere else.
local WINDOWS = {
	"ShopController", -- Supply, Upgrades, Decor counter (CloseAll)
	"InventoryController",
	"SettingsController",
	"CollectionController",
	"VisitController",
	"SkinShopController",
	"PaintShopController",
	"CollectorsCornerController",
	"DailyRewardController",
	"GroupRewardController",
	"TitlesController",
	"AchievementsController",
	"LayoutSlotsController",
}

function OneWindow.CloseOthers(controllers: { [string]: any }?, keep: any?)
	if controllers == nil then
		return
	end
	-- the HUD's Menu flyout counts as a window too
	local hud = controllers.HudLayoutController
	if type(hud) == "table" and hud ~= keep and hud.CloseMenu then
		pcall(hud.CloseMenu)
	end
	for _, name in WINDOWS do
		local c = controllers[name]
		-- Phase 3.1 (perf plan): skip lazy stubs that have not loaded yet. `Lazy` is a real key on the stub, so reading it
		-- does NOT trigger a load (any other key would). An unloaded controller has no window to close anyway.
		if type(c) == "table" and c ~= keep and not c.Lazy then
			local close = c.CloseAll or c.Close
			if close then
				local ok, err = pcall(close)
				if not ok then
					warn("[OneWindow] closing " .. name .. " failed: " .. tostring(err))
				elseif DEBUG then
					print("[OneWindow] closed " .. name)
				end
			end
		end
	end
end

return OneWindow

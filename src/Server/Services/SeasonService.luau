-- SeasonService.luau (ServerScriptService.Server.Services.SeasonService)
-- Purpose: shows and hides seasonal shop decor (docs/12, Christmas "Pasko"). Each shop can carry a folder Facade.Decor_<Season>
-- (for example Decor_Pasko) of Models; a Model with the attribute RequiresPass = <pass id> only shows while the SHOP'S OWNER owns
-- that pass, a Model without it is free for everyone. Nothing shows outside the season (Config.Seasons). Looks only.
-- Owner: Dev 1 (Ace). Depends on: Shared.Config.Seasons, MonetizationService (Has), Workspace.Plots (OwnerUserId attribute).
-- It only changes Transparency / Light.Enabled (the shown values are kept in attributes) and never touches collision: decor does not collide.
-- WORLD dressing (docs/21, Bayan Life): any instance in Workspace.CanalTownWow with the attribute Season = "<id>" (the park's Pasko folder,
-- ChristmasTree, ChristmasParol) is parented to ServerStorage.SeasonDressing while its season is off, and back home while it is on.
-- Moving it out (not just hiding it) means nothing of it streams to clients or renders out of season.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Log = require(script.Parent.Parent.Lib.Log)
local Seasons = require(ReplicatedStorage.Shared.Config.Seasons)

local SeasonService = {}
local DEBUG = game:GetService("RunService"):IsStudio() -- logs only in Studio, silent in the live game
local log = Log.new("SeasonService", DEBUG)

local ServerStorage = game:GetService("ServerStorage")

local REFRESH_EVERY = 5 -- seconds: cheap (six shops), and picks up a pass bought a moment ago

local MonetizationService = nil
local DataService = nil

-- Replaceable so tests can use fake owners / passes / a fixed season.
local ownerHasPass = function(plot: Instance, passId: string): boolean
	local userId = plot:GetAttribute("OwnerUserId")
	local owner = if type(userId) == "number" then Players:GetPlayerByUserId(userId) else nil
	return owner ~= nil and MonetizationService ~= nil and MonetizationService.Has(owner, passId)
end
-- The wall paint the shop's owner has on ("" = the default look). A decor Model with the attribute ShowWithWall = <paint id> only shows while that
-- paint is applied, so two theme packs never draw on top of each other (the decor follows the look in use, not just the pass owned).
local ownerWallPaint = function(plot: Instance): string
	local userId = plot:GetAttribute("OwnerUserId")
	local owner = if type(userId) == "number" then Players:GetPlayerByUserId(userId) else nil
	local wall = if owner ~= nil and DataService ~= nil then DataService.GetValue(owner, "paints.wall") else nil
	return if type(wall) == "string" then wall else ""
end
local activeSeasons = function(): { [string]: boolean }
	local override = if RunService:IsStudio() then workspace:GetAttribute("SeasonOverride") else nil
	return Seasons.activeNow(if type(override) == "string" then override else nil)
end

function SeasonService.SetLookups(hasPass: ((Instance, string) -> boolean)?, active: (() -> { [string]: boolean })?, wallPaint: ((Instance) -> string)?)
	ownerHasPass = hasPass or ownerHasPass
	activeSeasons = active or activeSeasons
	ownerWallPaint = wallPaint or ownerWallPaint
end

local function setShown(part: BasePart, shown: boolean)
	if part:GetAttribute("SeasonShownTransparency") == nil then
		part:SetAttribute("SeasonShownTransparency", part.Transparency)
	end
	part.Transparency = if shown then part:GetAttribute("SeasonShownTransparency") else 1
	for _, child in part:GetChildren() do
		if child:IsA("Light") then
			child.Enabled = shown
		end
	end
end

-- Draws one shop's seasonal decor for the current date and its owner's passes.
function SeasonService.Refresh(plot: Instance, active: { [string]: boolean }?)
	local on = active or activeSeasons()
	-- Facade = the shop front; ThemeInterior = the theme's indoor decor (same rules, plus NeedsRoom)
	for _, rootName in { "Facade", "ThemeInterior" } do
		local root = plot:FindFirstChild(rootName)
		if root == nil then
			continue
		end
		for seasonId, season in Seasons.LIST do
			local folder = root:FindFirstChild("Decor_" .. seasonId)
			if folder then
				for _, model in folder:GetChildren() do
					local required = model:GetAttribute("RequiresPass")
					local needWall = model:GetAttribute("ShowWithWall")
					local needRoom = model:GetAttribute("NeedsRoom") -- an expansion room the shop must own
					local shown = (on[seasonId] == true or season.always == true) and (required == nil or (type(required) == "string" and ownerHasPass(plot, required)))
						and (needWall == nil or ownerWallPaint(plot) == needWall)
						and (needRoom == nil or plot:FindFirstChild("Expansion_" .. tostring(needRoom)) ~= nil)
					local parts = if model:IsA("BasePart") then { model } else model:GetDescendants()
					for _, part in parts do
						if part:IsA("BasePart") then
							setShown(part, shown)
						end
					end
				end
			end
		end
	end
end

-- ===== world dressing =====
type WorldItem = { inst: Instance, home: Instance, season: string }
local worldItems: { WorldItem } = {}

local function collectWorld()
	local town = workspace:FindFirstChild("CanalTownWow")
	if town == nil then
		return
	end
	for _, d in town:GetDescendants() do
		local season = d:GetAttribute("Season")
		if type(season) == "string" and d.Parent then
			-- skip anything inside another tagged item: the outer one moves as a whole
			local outer = d.Parent
			local nested = false
			while outer and outer ~= town do
				if outer:GetAttribute("Season") ~= nil then
					nested = true
					break
				end
				outer = outer.Parent
			end
			if not nested then
				table.insert(worldItems, { inst = d, home = d.Parent :: Instance, season = season })
			end
		end
	end
	log.info("world dressing:", #worldItems, "seasonal items")
end

function SeasonService.RefreshWorld(active: { [string]: boolean }?)
	local on = active or activeSeasons()
	local store = ServerStorage:FindFirstChild("SeasonDressing")
	for _, item in worldItems do
		local want = on[item.season] == true
		if want and item.inst.Parent ~= item.home then
			item.inst.Parent = item.home
			log.info("season on:", item.inst.Name)
		elseif not want and item.inst.Parent == item.home then
			if store == nil then
				store = Instance.new("Folder")
				store.Name = "SeasonDressing"
				store.Parent = ServerStorage
			end
			item.inst.Parent = store
			log.info("season off:", item.inst.Name)
		end
	end
end

function SeasonService.RefreshAll()
	local plots = workspace:FindFirstChild("Plots")
	if plots == nil then
		return
	end
	local active = activeSeasons()
	SeasonService.RefreshWorld(active)
	for _, plot in plots:GetChildren() do
		SeasonService.Refresh(plot, active)
	end
end

function SeasonService.Init(services)
	MonetizationService = services.MonetizationService
	DataService = services.DataService
	log.info("Init")
end

function SeasonService.Start()
	collectWorld()
	SeasonService.RefreshWorld()
	task.spawn(function()
		while true do
			SeasonService.RefreshAll()
			task.wait(REFRESH_EVERY)
		end
	end)
	log.info("Start")
end

return SeasonService

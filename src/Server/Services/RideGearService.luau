-- RideGearService.luau (ServerScriptService.Server.Services.RideGearService)
-- Purpose: the ride passes (Roller Skates / Skateboard / Hoverboard, Config/Monetization kind "Ride") as gears: one Tool per
--   owned ride in the player's Backpack (on join, on every respawn, and right after buying the pass). Equipping the Tool hops
--   on that ride (MonetizationService.SetRide, which checks the pass); putting it away steps off. The ride itself (speed, the
--   board / skates under the feet, the trail, the pose) is drawn by RideController from DF_Ride, exactly as with the HUD tile.
-- Owner: Dev 3 (Sean) for the rides, Dev 1 (Ace) for the server. Depends on: MonetizationService (Has, SetRide,
--   OnPassesChanged), Shared.Config.Monetization (PASSES, PASS_ICONS), Shared.Remotes (Notify).
-- No remote: the client equips from the hotbar (number key, click or tap), Roblox moves the Tool into the character, and the
--   server reacts to that. The Tool has no Handle: nothing is held in the hand, the ride is under the feet.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Log = require(script.Parent.Parent.Lib.Log)
local Validate = require(script.Parent.Parent.Lib.Validate)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Config = require(ReplicatedStorage.Shared.Config.Monetization)

local RideGearService = {}
local DEBUG = game:GetService("RunService"):IsStudio() -- logs only in Studio, silent in the live game
local log = Log.new("RideGearService", DEBUG)

-- Every ride Tool carries this attribute (value = the ride's pass id), so we never touch other tools (the Broom, Sweep).
RideGearService.ATTRIBUTE = "DF_RideGear"

local MonetizationService: any = nil
local RIDE_IDS: { string } = {} -- pass ids of kind "Ride", slowest first (the hotbar order)

for _, pass in Config.PASSES do
	if pass.kind == "Ride" and pass.ride then
		table.insert(RIDE_IDS, pass.id)
	end
end
table.sort(RIDE_IDS, function(a, b)
	return Config.BY_PASS[a].ride.speed < Config.BY_PASS[b].ride.speed
end)

local TIPS = {
	Skates = "Equip to skate around town",
	Board = "Equip to hop on your board",
	Hover = "Equip to float on your hoverboard",
}

function RideGearService.RideIds(): { string }
	return table.clone(RIDE_IDS)
end

-- The ride pass id a Tool stands for, or nil if it isn't a ride gear.
function RideGearService.RideOf(tool: any): string?
	if typeof(tool) ~= "Instance" or not tool:IsA("Tool") then
		return nil
	end
	local id = tool:GetAttribute(RideGearService.ATTRIBUTE)
	if type(id) == "string" and Config.BY_PASS[id] ~= nil and Config.BY_PASS[id].kind == "Ride" then
		return id
	end
	return nil
end

-- A new ride Tool for `passId` (not parented). The hotbar shows the pass icon (or the name if there is no icon).
function RideGearService.MakeTool(passId: string): Tool?
	local pass = Config.BY_PASS[passId]
	if pass == nil or pass.kind ~= "Ride" or pass.ride == nil then
		return nil
	end
	local tool = Instance.new("Tool")
	tool.Name = pass.name
	tool.ToolTip = TIPS[pass.ride.style] or ("Equip to ride your " .. pass.name)
	tool.RequiresHandle = false -- the ride is drawn under the feet by RideController, nothing is held
	tool.CanBeDropped = false -- Backspace must not throw away a paid pass
	tool.ManualActivationOnly = true -- clicking / tapping the screen while riding does nothing
	local icon = Config.PASS_ICONS and Config.PASS_ICONS[passId]
	if type(icon) == "number" and icon > 0 then
		tool.TextureId = "rbxassetid://" .. icon
	end
	tool:SetAttribute(RideGearService.ATTRIBUTE, passId)
	return tool
end

-- Makes the ride gear in `containers` match `wanted` (a list of pass ids): removes gear not wanted and any duplicate, and puts
-- each missing one into `target` (the Backpack), in `wanted` order. Other tools are never touched. Pure on the instances it is
-- given, so the check can run it on loose Folders. Returns how many Tools were added and removed.
function RideGearService.SyncTools(containers: { Instance }, target: Instance, wanted: { string }): (number, number)
	local want: { [string]: boolean } = {}
	for _, id in wanted do
		want[id] = true
	end
	local have: { [string]: boolean } = {}
	local added, removed = 0, 0
	for _, holder in containers do
		for _, child in holder:GetChildren() do
			local id = RideGearService.RideOf(child)
			if id == nil and child:IsA("Tool") and child:GetAttribute(RideGearService.ATTRIBUTE) ~= nil then
				child:Destroy() -- a ride gear for a pass that no longer exists in the config
				removed += 1
			elseif id ~= nil then
				if want[id] and not have[id] then
					have[id] = true
				else
					child:Destroy()
					removed += 1
				end
			end
		end
	end
	for _, id in wanted do
		if not have[id] then
			local tool = RideGearService.MakeTool(id)
			if tool then
				tool.Parent = target
				have[id] = true
				added += 1
			end
		end
	end
	return added, removed
end

-- The rides this player owns, slowest first.
local function owned(player: Player): { string }
	local out = {}
	for _, id in RIDE_IDS do
		if MonetizationService.Has(player, id) then
			table.insert(out, id)
		end
	end
	return out
end

-- Gives / takes back ride gear so the Backpack matches the passes this player owns. Safe to call any time, as often as needed.
function RideGearService.Refresh(player: any)
	if not Validate.isPlayer(player) or player.Parent == nil then
		return -- MonetizationCheck calls PublishCosmetics with fake players: nothing to do for them
	end
	local backpack = player:FindFirstChildOfClass("Backpack")
	if backpack == nil then
		return -- no character yet: CharacterAdded gives them
	end
	local containers: { Instance } = { backpack }
	if player.Character then
		table.insert(containers, player.Character)
	end
	local added, removed = RideGearService.SyncTools(containers, backpack, owned(player))
	if added > 0 or removed > 0 then
		log.info(`{player.Name}: +{added} / -{removed} ride gear`)
	end
end

-- True when the player holds ride gear (it is in the character) but none of it is the ride in use (DF_Ride).
local function holdsWrongGear(player: Player): boolean
	local character = player.Character
	if character == nil then
		return false
	end
	local riding = player:GetAttribute("DF_Ride")
	local holds = false
	for _, child in character:GetChildren() do
		local id = RideGearService.RideOf(child)
		if id == riding and id ~= nil then
			return false
		elseif id then
			holds = true
		end
	end
	return holds
end

-- Puts every tool away (back in the Backpack). Deferred: we are often inside the event that just moved the tool.
local function putAway(player: Player)
	task.defer(function()
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if humanoid then
			humanoid:UnequipTools()
		end
	end)
end

local function notify(player: Player, text: string)
	Remotes.Notify:FireClient(player, "Info", text)
end

-- A ride gear went into the character (the player equipped it).
local function onEquipped(player: Player, passId: string)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if humanoid == nil or humanoid.Health <= 0 then
		putAway(player)
		return
	end
	if humanoid.SeatPart ~= nil then
		-- seated (jeepney, tricycle, a bench): the ride would step off at once anyway
		putAway(player)
		notify(player, "Stand up first, then equip your ride.")
		return
	end
	local ok, reason = MonetizationService.SetRide(player, passId)
	if not ok then
		log.info(`{player.Name}: equip {passId} refused ({tostring(reason)})`)
		putAway(player)
		RideGearService.Refresh(player) -- a pass they don't own (any more): the gear goes
		return
	end
	log.info(`{player.Name}: rides {passId} (gear)`)
end

-- A ride gear left the character (put back in the Backpack, or destroyed): step off if that ride is still the one in use.
local function onUnequipped(player: Player, passId: string)
	if player:GetAttribute("DF_Ride") == passId then
		MonetizationService.SetRide(player, "")
		log.info(`{player.Name}: off {passId} (gear put away)`)
	end
end

local function watchCharacter(player: Player, character: Model)
	character.ChildAdded:Connect(function(child)
		local id = RideGearService.RideOf(child)
		if id then
			onEquipped(player, id)
		end
	end)
	character.ChildRemoved:Connect(function(child)
		local id = RideGearService.RideOf(child)
		if id then
			onUnequipped(player, id)
		end
	end)
	-- a fresh Backpack comes with each respawn: give the gear again (deferred so the new Backpack is in place)
	task.defer(function()
		if player.Character == character then
			if player:FindFirstChildOfClass("Backpack") == nil then
				player:WaitForChild("Backpack", 5)
			end
			RideGearService.Refresh(player)
		end
	end)
end

local function watchPlayer(player: Player)
	player.CharacterAdded:Connect(function(character)
		watchCharacter(player, character)
	end)
	if player.Character then
		watchCharacter(player, player.Character)
	end
	-- the ride changed some other way (Q / HUD tile, sat down, a scripted camera, pass lost): keep the held gear honest,
	-- so a held Skateboard never shows while you walk or ride something else
	player:GetAttributeChangedSignal("DF_Ride"):Connect(function()
		-- checked again after a moment: while you swap one ride gear for another, both are briefly in the character
		task.defer(function()
			if holdsWrongGear(player) then
				local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
				if humanoid then
					humanoid:UnequipTools()
				end
			end
		end)
	end)
end

function RideGearService.Init(services)
	MonetizationService = services.MonetizationService
	log.info("Init:", #RIDE_IDS, "ride gears")
end

function RideGearService.Start()
	if MonetizationService == nil then
		warn("[RideGearService] MonetizationService missing: no ride gear")
		return
	end
	-- every pass change (join-time check, a purchase, DevTools givePass, a pass taken back) ends in PublishCosmetics
	MonetizationService.OnPassesChanged(RideGearService.Refresh)
	Players.PlayerAdded:Connect(watchPlayer)
	for _, player in Players:GetPlayers() do
		watchPlayer(player)
	end
	log.info("Start")
end

return RideGearService

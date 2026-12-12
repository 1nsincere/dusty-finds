-- GearService.luau (ServerScriptService.Server.Services.GearService)
-- Purpose: every gear (a Roblox Tool in the Backpack). The one module that gives, takes back and reacts to gear:
--   * Ride gears: one Tool per owned ride pass (Roller Skates / Skateboard / Hoverboard, Config/Monetization kind "Ride"),
--     given on each spawn and right after buying the pass. Equipping it hops on that ride (MonetizationService.SetRide, which
--     checks the pass); putting it away steps off. RideController draws the ride from DF_Ride, as with the HUD tile. No Handle:
--     nothing is held, the ride is under the feet.
--   * Other gears (Config.Gears): the Payong and the Selfie Camera, each sold as a cheap game pass (giveTo "Pass", kind "Gear"
--     in Config.Monetization), given on each spawn and right after buying, like the ride gears. Also giveTo "Everyone" or only
--     through DevTools `gear`. Their feel is client-side (PayongController glides, PhoneCameraController moves the view), like
--     Sprint and the rides: a player's own movement and camera are theirs.
-- Owner: Dev 3 (Sean) for the gear feel, Dev 1 (Ace) for the server. Depends on: MonetizationService (Has, SetRide,
--   OnPassesChanged), Shared.Config.Monetization (PASSES, PASS_ICONS), Shared.Config.Gears, Shared.Remotes (Notify).
-- No remote: the client equips from the hotbar (number key, click or tap), Roblox moves the Tool into the character, and the
--   server reacts to that. Nothing is saved.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Log = require(script.Parent.Parent.Lib.Log)
local Validate = require(script.Parent.Parent.Lib.Validate)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Config = require(ReplicatedStorage.Shared.Config.Monetization)
local Gears = require(ReplicatedStorage.Shared.Config.Gears)

local GearService = {}
local DEBUG = game:GetService("RunService"):IsStudio() -- logs only in Studio, silent in the live game
local log = Log.new("GearService", DEBUG)

-- Every gear Tool carries this attribute (value = its id: a ride pass id or a Config.Gears id), so other tools (the Broom,
-- the Sweep broom) are never touched. The client reads it too (PayongController).
GearService.ATTRIBUTE = "DF_Gear"

local MonetizationService: any = nil
local RIDE_IDS: { string } = {} -- pass ids of kind "Ride", slowest first (the hotbar order)
local granted: { [Player]: { [string]: boolean } } = {} -- DevTools `gear`: test gears given this session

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

local function isRide(id: any): boolean
	local pass = type(id) == "string" and Config.BY_PASS[id] or nil
	return pass ~= nil and pass.kind == "Ride" and pass.ride ~= nil
end

function GearService.RideIds(): { string }
	return table.clone(RIDE_IDS)
end

-- The gear id a Tool stands for (a ride pass id or a Config.Gears id), or nil if it isn't one of our gears.
function GearService.GearOf(tool: any): string?
	if typeof(tool) ~= "Instance" or not tool:IsA("Tool") then
		return nil
	end
	local id = tool:GetAttribute(GearService.ATTRIBUTE)
	if isRide(id) or (type(id) == "string" and Gears.BY_ID[id] ~= nil) then
		return id
	end
	return nil
end

-- The ride pass id a Tool stands for, or nil if it isn't a ride gear.
function GearService.RideOf(tool: any): string?
	local id = GearService.GearOf(tool)
	return if id and isRide(id) then id else nil
end

local function gearPart(parent: Instance, name: string, size: Vector3, color: Color3, material: Enum.Material?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	p.CanCollide, p.CanQuery, p.CanTouch = false, false, false
	p.Massless = true
	p.Parent = parent
	return p
end

-- Same grip maths as the Robber broom (RobberService, measured in Play 2026-11-29): the shaft is long along Z, the hand
-- holds near the +Z end, and turning -180° around the grip's X axis stands it straight up, so the canopy (-Z end) is over the
-- head while Roblox holds the arm out.
local PAYONG_SHAFT = 3.4
local PAYONG_GRIP = CFrame.new(0, 0, 1.4) * CFrame.fromMatrix(Vector3.zero, Vector3.new(1, 0, 0), Vector3.new(0, 0, 1))
	* CFrame.Angles(math.rad(-180), 0, 0)

-- The placeholder payong: a dark shaft (the Handle), a curved wooden hook at the bottom, a wide red dome with a gold rim
-- and a small tip on top. 5 parts, welded to the shaft. A real mesh can replace it later (keep the Handle name).
local function buildPayong(tool: Tool, gear: any)
	local colors = gear.model
	local shaft = gearPart(tool, "Handle", Vector3.new(0.16, 0.16, PAYONG_SHAFT), colors.shaft, Enum.Material.Metal)
	local function attach(part: BasePart, offset: CFrame)
		part.CFrame = shaft.CFrame * offset
		local weld = Instance.new("WeldConstraint")
		weld.Part0, weld.Part1 = shaft, part
		weld.Parent = part
	end
	local top = -PAYONG_SHAFT / 2 -- the canopy end (-Z)
	local bottom = PAYONG_SHAFT / 2
	-- canopy: a flattened sphere, flat side along the shaft, sitting just below the top so the dome shows above
	local canopy = gearPart(tool, "Canopy", Vector3.new(6, 6, 1.6), colors.canopy, Enum.Material.Fabric)
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Parent = canopy
	attach(canopy, CFrame.new(0, 0, top + 0.5))
	-- gold rim: a thin wide disc under the dome's edge
	local rim = gearPart(tool, "Rim", Vector3.new(0.08, 6.1, 6.1), colors.rim, Enum.Material.SmoothPlastic)
	rim.Shape = Enum.PartType.Cylinder
	attach(rim, CFrame.new(0, 0, top + 0.75) * CFrame.Angles(0, math.rad(90), 0))
	local tip = gearPart(tool, "Tip", Vector3.new(0.22, 0.22, 0.5), colors.rim, Enum.Material.Metal)
	attach(tip, CFrame.new(0, 0, top - 0.2))
	-- the hook: two short pieces bent back like a J
	local hookDown = gearPart(tool, "Hook", Vector3.new(0.22, 0.22, 0.5), colors.handle, Enum.Material.Wood)
	attach(hookDown, CFrame.new(0, 0, bottom + 0.2))
	local hookCurl = gearPart(tool, "HookCurl", Vector3.new(0.22, 0.22, 0.5), colors.handle, Enum.Material.Wood)
	attach(hookCurl, CFrame.new(0, 0.2, bottom + 0.4) * CFrame.Angles(math.rad(70), 0, 0))
	tool.Grip = PAYONG_GRIP
end

-- The placeholder phone (Selfie Camera): a dark body (the Handle) standing up in the hand, a light screen on the side facing
-- you, an orange case edge, and a lens on the back. 4 parts, welded to the body. Held with Roblox's default grip; if it sits
-- at a wrong angle in Play, change `model.grip` in Config.Gears (no code change).
local function buildPhone(tool: Tool, gear: any)
	local colors = gear.model
	local body = gearPart(tool, "Handle", Vector3.new(0.55, 1.05, 0.1), colors.body, Enum.Material.SmoothPlastic)
	local function attach(part: BasePart, offset: CFrame)
		part.CFrame = body.CFrame * offset
		local weld = Instance.new("WeldConstraint")
		weld.Part0, weld.Part1 = body, part
		weld.Parent = part
	end
	local case = gearPart(tool, "Case", Vector3.new(0.6, 1.1, 0.07), colors.case, Enum.Material.SmoothPlastic)
	attach(case, CFrame.new(0, 0, 0.02))
	local screen = gearPart(tool, "Screen", Vector3.new(0.48, 0.92, 0.02), colors.screen, Enum.Material.Glass)
	attach(screen, CFrame.new(0, 0, -0.06))
	local lens = gearPart(tool, "Lens", Vector3.new(0.05, 0.14, 0.14), colors.lens, Enum.Material.Glass)
	lens.Shape = Enum.PartType.Cylinder
	attach(lens, CFrame.new(-0.15, 0.38, 0.08) * CFrame.Angles(0, math.rad(90), 0))
	tool.Grip = if typeof(colors.grip) == "CFrame" then colors.grip else CFrame.new(0, -0.3, 0)
end

-- A new gear Tool for `id` (not parented): a ride pass id or a Config.Gears id. nil for anything else.
function GearService.MakeTool(id: string): Tool?
	if isRide(id) then
		local pass = Config.BY_PASS[id]
		local tool = Instance.new("Tool")
		tool.Name = pass.name
		tool.ToolTip = TIPS[pass.ride.style] or ("Equip to ride your " .. pass.name)
		tool.RequiresHandle = false -- the ride is drawn under the feet by RideController, nothing is held
		tool.CanBeDropped = false -- Backspace must not throw away a paid pass
		tool.ManualActivationOnly = true -- clicking / tapping the screen while riding does nothing
		local icon = Config.PASS_ICONS and Config.PASS_ICONS[id]
		if type(icon) == "number" and icon > 0 then
			tool.TextureId = "rbxassetid://" .. icon
		end
		tool:SetAttribute(GearService.ATTRIBUTE, id)
		return tool
	end
	local gear = Gears.BY_ID[id]
	if gear == nil then
		return nil
	end
	local tool = Instance.new("Tool")
	tool.Name = gear.name
	tool.ToolTip = gear.toolTip or gear.name
	tool.CanBeDropped = false
	tool.ManualActivationOnly = true
	tool.RequiresHandle = true
	if id == "Payong" then
		buildPayong(tool, gear)
	elseif id == "Camera" then
		buildPhone(tool, gear)
	end
	tool:SetAttribute(GearService.ATTRIBUTE, id)
	return tool
end

-- Makes the gear in `containers` match `wanted` (a list of gear ids): removes gear not wanted and any duplicate, and puts
-- each missing one into `target` (the Backpack), in `wanted` order. Other tools are never touched. Pure on the instances it is
-- given, so the check can run it on loose Folders. Returns how many Tools were added and removed.
function GearService.SyncTools(containers: { Instance }, target: Instance, wanted: { string }): (number, number)
	local want: { [string]: boolean } = {}
	for _, id in wanted do
		want[id] = true
	end
	local have: { [string]: boolean } = {}
	local added, removed = 0, 0
	for _, holder in containers do
		for _, child in holder:GetChildren() do
			local id = GearService.GearOf(child)
			if id == nil and child:IsA("Tool") and child:GetAttribute(GearService.ATTRIBUTE) ~= nil then
				child:Destroy() -- a gear whose id is no longer in the config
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
			local tool = GearService.MakeTool(id)
			if tool then
				tool.Parent = target
				have[id] = true
				added += 1
			end
		end
	end
	return added, removed
end

-- The gear wanted for someone who owns the passes `has` says yes to, plus `testing` (DevTools `gear`). Pure, so GearCheck can
-- run it without a real player: owned rides (slowest first), then Config.Gears in ORDER (for everyone, owned pass, or testing).
function GearService.PickWanted(has: (string) -> boolean, testing: { [string]: boolean }?): { string }
	local out = {}
	for _, id in RIDE_IDS do
		if has(id) then
			table.insert(out, id)
		end
	end
	for _, id in Gears.ORDER do
		local gear = Gears.BY_ID[id]
		local owned = gear ~= nil and gear.giveTo == "Pass" and type(gear.pass) == "string" and has(gear.pass)
		if gear and (gear.giveTo == "Everyone" or owned or (testing ~= nil and testing[id] == true)) then
			table.insert(out, id)
		end
	end
	return out
end

-- The gear this player should have (see PickWanted).
function GearService.Wanted(player: Player): { string }
	return GearService.PickWanted(function(passId: string): boolean
		return MonetizationService.Has(player, passId)
	end, granted[player])
end

-- The pass ids that unlock a Config.Gears gear (giveTo "Pass"), in hotbar order. DevTools `gearPasses` grants these.
function GearService.GearPassIds(): { string }
	local out = {}
	for _, id in Gears.ORDER do
		local gear = Gears.BY_ID[id]
		if gear and gear.giveTo == "Pass" and type(gear.pass) == "string" then
			table.insert(out, gear.pass)
		end
	end
	return out
end

-- Gives / takes back gear so the Backpack matches what this player should have. Safe to call any time, as often as needed.
function GearService.Refresh(player: any)
	if not Validate.isPlayer(player) or player.Parent == nil or MonetizationService == nil then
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
	local added, removed = GearService.SyncTools(containers, backpack, GearService.Wanted(player))
	if added > 0 or removed > 0 then
		log.info(`{player.Name}: +{added} / -{removed} gear`)
	end
end

-- DevTools `gear`: give (on = true) or take back (false) a Config.Gears gear for this session only. Returns ok.
function GearService.GrantForTesting(player: Player, id: string, on: boolean): boolean
	if Gears.BY_ID[id] == nil then
		return false
	end
	granted[player] = granted[player] or {}
	granted[player][id] = if on then true else nil
	GearService.Refresh(player)
	return true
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
		local id = GearService.RideOf(child)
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
local function onRideEquipped(player: Player, passId: string)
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
		GearService.Refresh(player) -- a pass they don't own (any more): the gear goes
		return
	end
	log.info(`{player.Name}: rides {passId} (gear)`)
end

-- A ride gear left the character (put back in the Backpack, or destroyed): step off if that ride is still the one in use.
local function onRideUnequipped(player: Player, passId: string)
	if player:GetAttribute("DF_Ride") == passId then
		MonetizationService.SetRide(player, "")
		log.info(`{player.Name}: off {passId} (gear put away)`)
	end
end

local function watchCharacter(player: Player, character: Model)
	character.ChildAdded:Connect(function(child)
		local id = GearService.RideOf(child)
		if id then
			onRideEquipped(player, id)
		end
	end)
	character.ChildRemoved:Connect(function(child)
		local id = GearService.RideOf(child)
		if id then
			onRideUnequipped(player, id)
		end
	end)
	-- a fresh Backpack comes with each respawn: give the gear again (deferred so the new Backpack is in place)
	task.defer(function()
		if player.Character == character then
			if player:FindFirstChildOfClass("Backpack") == nil then
				player:WaitForChild("Backpack", 5)
			end
			GearService.Refresh(player)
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

function GearService.Init(services)
	MonetizationService = services.MonetizationService
	log.info("Init:", #RIDE_IDS, "ride gears,", #Gears.ORDER, "other gears")
end

function GearService.Start()
	if MonetizationService == nil then
		warn("[GearService] MonetizationService missing: no gear")
		return
	end
	-- every pass change (join-time check, a purchase, DevTools givePass, a pass taken back) ends in PublishCosmetics
	MonetizationService.OnPassesChanged(GearService.Refresh)
	Players.PlayerAdded:Connect(watchPlayer)
	for _, player in Players:GetPlayers() do
		watchPlayer(player)
	end
	Players.PlayerRemoving:Connect(function(player)
		granted[player] = nil
	end)
	log.info("Start")
end

return GearService

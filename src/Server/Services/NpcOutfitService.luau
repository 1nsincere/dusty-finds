-- NpcOutfitService.luau (ServerScriptService.Server.Services.NpcOutfitService)
-- Purpose: what customers wear. Dresses a spawning customer, and runs the admin edits (/npcoutfit and the panel's NPCs
-- tab): copy an admin's or another username's look, save it, tell every server to read the list again.
-- Townsfolk looks ("Town<Look>"): redresses the templates in ReplicatedStorage.Assets.Townsfolk, keeping untouched
-- copies in Assets.TownsfolkOriginal (named characters use those). TownOutfitController updates NPCs already out.
-- Owner: Dev 1 (Ace). Depends on: Shared.Config.CustomerOutfits, ServerStorage.NPCs, DataStoreService, MessagingService.
-- Whole avatars (Sean 2026-12-12, replaces "never a head or face"): a look added from now on also keeps its body, head, face,
-- scales and rig type (R6 or R15) in outfit.body, and is worn as a body of its own by customers and street walkers. Looks
-- saved before have no body and stay clothes on the normal rig. Never saved: a username or a user id.
-- AdminService checks that the caller is an admin before anything here is reached.

local CollectionService = game:GetService("CollectionService")
local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")
local MessagingService = game:GetService("MessagingService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")

local Config = require(ReplicatedStorage.Shared.Config.CustomerOutfits)

local NpcOutfitService = {}
local DEBUG = RunService:IsStudio()
local KEY = "outfits"
local BODY_IDS = { "Head", "Face", "Torso", "LeftArm", "RightArm", "LeftLeg", "RightLeg" }
local BODY_SCALES = { "HeadScale", "HeightScale", "WidthScale", "DepthScale", "BodyTypeScale", "ProportionScale" }
local MAX_ACCESSORIES = 20
local COLORS = { "HeadColor", "TorsoColor", "LeftArmColor", "RightArmColor", "LeftLegColor", "RightLegColor" }

local store: DataStore? = nil
local saved: { [string]: { any } } = {} -- only the types an admin has edited
local donors: { [string]: Model | boolean } = {} -- outfit key -> loaded donor model; false = loading or failed
local fetched: { [number]: { name: string, outfit: any } } = {} -- per admin: the username look they are previewing
local lastFetch: { [number]: number } = {}

local function debugPrint(...)
	if DEBUG then
		print("[NpcOutfitService]", ...)
	end
end

-- "TownVendor" -> "Vendor"; nil for a customer type
local function townLook(typeId: string): string?
	local name = string.match(typeId, "^Town(%a+)$")
	return if name and table.find(Config.TownLooks, name) then name else nil
end

local function listFor(typeId: string): { any }
	return saved[typeId] or Config.Defaults[typeId] or {}
end

-- ===== loading and dressing =====

local function isPlain(outfit: any): boolean
	return not (outfit.full or outfit.shirt or outfit.pants or outfit.accessories)
end

local function rigOf(outfit: any): Enum.HumanoidRigType
	return if outfit.body and outfit.body.rig == "R6" then Enum.HumanoidRigType.R6 else Enum.HumanoidRigType.R15
end

-- The same look without its body: what the shared town templates wear (park extras, drivers and vendors keep the normal rig).
local function clothesOnly(outfit: any): any
	if outfit == nil or outfit.body == nil then
		return outfit
	end
	local copy = table.clone(outfit)
	copy.body = nil
	return copy
end

local function describe(outfit: any): HumanoidDescription
	local description = Instance.new("HumanoidDescription")
	description.Shirt = outfit.shirt or 0
	description.Pants = outfit.pants or 0
	description.GraphicTShirt = outfit.graphic or 0
	if outfit.body then
		for _, name in BODY_IDS do
			(description :: any)[name] = outfit.body[name] or 0
		end
		for _, name in BODY_SCALES do
			local value = outfit.body[name]
			if value then
				(description :: any)[name] = value
			end
		end
	end
	local r6 = rigOf(outfit) == Enum.HumanoidRigType.R6
	local list = {}
	for i, entry in outfit.accessories or {} do
		local ok, kind = pcall(function()
			return (Enum.AccessoryType :: any)[entry.type]
		end)
		if ok and not (r6 and entry.layered) then -- an R6 body cannot wear layered clothing
			-- rigid items get only id + type: adding Order and IsLayered=false to one makes Roblox silently drop it
			local spec: { [string]: any } = { AssetId = entry.id, AccessoryType = kind }
			if entry.layered then
				spec.IsLayered, spec.Order = true, entry.order or i
			end
			table.insert(list, spec)
		end
	end
	description:SetAccessories(list, true)
	for _, name in COLORS do
		local hex = outfit.colors and outfit.colors[name]
		if hex then
			(description :: any)[name] = Color3.fromHex(hex)
		end
	end
	return description
end

-- the walker count is not part of what an outfit looks like
local function keyOf(outfit: any): string
	local copy = table.clone(outfit)
	copy.walkers = nil
	return HttpService:JSONEncode(copy)
end

local function walkersOf(outfit: any): number
	return math.clamp(math.floor(tonumber(outfit.walkers) or 1), 0, Config.MaxExtraWalkers)
end

-- Makes a downloaded avatar ready to be cloned as an NPC body.
local function tidy(model: Model)
	model.PrimaryPart = model:FindFirstChild("HumanoidRootPart") :: BasePart? -- R6 avatars come with the head as primary part
	for _, d in model:GetDescendants() do
		if d:IsA("LuaSourceContainer") and d.Name ~= "Animate" then
			d:Destroy()
		end
	end
	for _, child in model:GetChildren() do
		local handle = child:IsA("Accessory") and child:FindFirstChild("Handle")
		local weld = handle and handle:FindFirstChild("AccessoryWeld")
		if handle and weld and weld:IsA("Weld") and weld.Part1 then -- previews have no physics to pull the hat onto the head
			handle.CFrame = weld.Part1.CFrame * weld.C1 * weld.C0:Inverse()
		end
	end
end

-- Downloads an outfit once. Yields; returns the donor model or nil.
local function load(outfit: any): Model?
	local key = keyOf(outfit)
	local waited = 0
	while donors[key] == false and waited < 10 do
		waited += task.wait(0.25)
	end
	local donor = donors[key]
	if donor == nil then
		donors[key] = false
		local ok, result = pcall(function()
			return Players:CreateHumanoidModelFromDescriptionAsync(describe(outfit), rigOf(outfit))
		end)
		if ok then
			if outfit.body then
				tidy(result)
			end
			donors[key] = result
			return result
		end
		warn("[NpcOutfitService] could not load an outfit:", tostring(result))
		task.delay(60, function()
			if donors[key] == false then
				donors[key] = nil -- try again later
			end
		end)
		return nil
	end
	return if donor then donor :: Model else nil
end

local function preload()
	for _, typeId in Config.Types do
		for _, outfit in listFor(typeId) do
			if not isPlain(outfit) then
				load(outfit)
			end
		end
	end
	debugPrint("outfits loaded")
end

-- Hand placement for preview models: they are never in the physics world, so no weld would move the handle.
local function placeStatic(model: Model, accessory: Accessory)
	local handle = accessory:FindFirstChild("Handle") :: BasePart?
	local own = handle and handle:FindFirstChildWhichIsA("Attachment")
	if not (handle and own) then
		return
	end
	for _, d in model:GetDescendants() do
		if d:IsA("Attachment") and d.Name == own.Name and d.Parent ~= handle and d.Parent:IsA("BasePart") and d.Parent.Parent == model then
			handle.CFrame = d.Parent.CFrame * d.CFrame * own.CFrame:Inverse()
			local weld = Instance.new("Weld")
			weld.Name = "AccessoryWeld"
			weld.Part0, weld.Part1 = handle, d.Parent
			weld.C0, weld.C1 = own.CFrame, d.CFrame
			weld.Parent = handle
			return
		end
	end
end

local function put(model: Model, outfit: any, donor: Model, static: boolean?)
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	if not humanoid then
		return
	end
	for _, spec in { { "Shirt", outfit.shirt }, { "Pants", outfit.pants }, { "ShirtGraphic", outfit.graphic } } do
		if outfit.full or spec[2] then
			local old = model:FindFirstChildOfClass(spec[1])
			if old then
				old:Destroy()
			end
			local new = donor:FindFirstChildOfClass(spec[1])
			if new then
				new:Clone().Parent = model
			end
		end
	end
	if outfit.full then
		local colors = donor:FindFirstChildOfClass("BodyColors")
		if colors then
			local old = model:FindFirstChildOfClass("BodyColors")
			if old then
				old:Destroy()
			end
			colors:Clone().Parent = model
			for _, part in model:GetChildren() do -- MeshPart bodies read their own Color, so set it too
				local from = donor:FindFirstChild(part.Name)
				if part:IsA("BasePart") and from and from:IsA("BasePart") then
					part.Color = from.Color
				end
			end
		end
	end
	if not (outfit.full or outfit.accessories) then
		return
	end
	for _, child in model:GetChildren() do
		if child:IsA("Accessory") and not table.find(outfit.keep or {}, child.Name) then
			child:Destroy()
		end
	end
	local root = model.PrimaryPart
	for _, child in donor:GetChildren() do
		if child:IsA("Accessory") then
			local accessory = child:Clone()
			for _, d in accessory:GetDescendants() do
				if d:IsA("Weld") and d.Name == "AccessoryWeld" then
					d:Destroy()
				elseif d:IsA("BasePart") then
					d.CanCollide, d.Massless = false, true
					if root then
						d.CollisionGroup = root.CollisionGroup
					end
				end
			end
			if static then
				accessory.Parent = model
				placeStatic(model, accessory)
			else
				humanoid:AddAccessory(accessory)
			end
		end
	end
end

-- ===== whole bodies =====

local function bodySize(model: Model): (number, number)
	local root = model:FindFirstChild("HumanoidRootPart") :: BasePart
	local bottom, top, left, right = math.huge, -math.huge, math.huge, -math.huge
	for _, part in model:GetChildren() do -- direct children only: hats and wings do not count
		if part:IsA("BasePart") and part ~= root then
			local at, half = root.CFrame:PointToObjectSpace(part.Position), part.Size / 2
			bottom, top = math.min(bottom, at.Y - half.Y), math.max(top, at.Y + half.Y)
			left, right = math.min(left, at.X - half.X), math.max(right, at.X + half.X)
		end
	end
	return top - bottom, right - left
end

-- A fresh NPC wearing the whole avatar, or nil (no body in this look / not downloaded yet). `template` = the type's normal
-- model: its attributes carry over, and a Kid is always scaled to the size of the normal Kid.
local function newBody(outfit: any, template: Model, kid: boolean): Model?
	local donor = outfit.body and donors[keyOf(outfit)]
	if not donor then
		return nil
	end
	local model = (donor :: Model):Clone()
	local ok, err = pcall(function()
		local height, width = bodySize(model)
		local scale = math.min(1, Config.MaxBodyHeight / height, Config.MaxBodyWidth / width)
		if kid then
			local kidHeight, kidWidth = bodySize(template)
			scale = math.min(kidHeight / height, kidWidth * 1.25 / width)
		end
		if math.abs(scale - 1) > 0.01 then
			model:ScaleTo(scale)
		end
	end)
	if not ok then
		warn("[NpcOutfitService] could not size a body:", tostring(err))
		model:Destroy()
		return nil
	end
	for name, value in template:GetAttributes() do
		model:SetAttribute(name, value)
	end
	local humanoid = model:FindFirstChildOfClass("Humanoid") :: Humanoid
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	humanoid.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	model.Name = template.Name
	return model
end

local CLOTHES = { "Shirt", "Pants", "ShirtGraphic", "BodyColors", "Accessory" }

local function isClothing(child: Instance): boolean
	for _, class in CLOTHES do
		if child:IsA(class) then
			return true
		end
	end
	return false
end

local function townFolders(): (Instance?, Instance?)
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local looks = assets and assets:FindFirstChild("Townsfolk")
	if not (assets and looks) then
		return nil, nil
	end
	local originals = assets:FindFirstChild("TownsfolkOriginal")
	if not originals then
		local copy = looks:Clone() -- taken before anything is changed, and before any template is tagged
		copy.Name = "TownsfolkOriginal"
		copy.Parent = assets
		originals = copy
		for _, template in looks:GetChildren() do
			template:SetAttribute("TownLook", template.Name)
			CollectionService:AddTag(template, "DF_TownLook")
		end
	end
	return looks, originals
end

local applied: { [string]: string } = {} -- look -> the outfit its template wears now ("" = original)

local function extraFor(name: string): number
	local counts = (saved :: any).Extra
	return math.clamp(math.floor(tonumber(counts and counts[name]) or 0), 0, Config.MaxExtraWalkers)
end

local generation = 0

-- One dressed model per custom town look in Assets.TownsfolkVariants; TownsfolkController walks Walkers of each.
local function buildVariants(originals: Instance)
	generation += 1
	local mine = generation
	local built = {}
	for _, name in Config.TownLooks do
		local source = originals:FindFirstChild(name)
		for i, outfit in listFor("Town" .. name) do
			local donor = load(outfit)
			if source and donor then
				local model = newBody(outfit, source :: Model, name == "Kid")
				if not model then
					model = source:Clone() :: Model
					pcall(put, model, outfit, donor, true)
				end
				model.Name = `{name}_{i}`
				model:SetAttribute("Look", name)
				model:SetAttribute("Index", i)
				model:SetAttribute("Walkers", walkersOf(outfit))
				model:SetAttribute("Custom", true)
				table.insert(built, model)
			end
		end
	end
	if mine ~= generation then
		return -- a newer edit is already building
	end
	local assets = originals.Parent :: Instance
	local folder = assets:FindFirstChild("TownsfolkVariants")
	if not folder then
		local new = Instance.new("Folder")
		new.Name = "TownsfolkVariants"
		new.Parent = assets
		folder = new
	end
	local variants = folder :: Instance
	variants:ClearAllChildren()
	for _, model in built do
		model.Parent = variants
	end
	variants:SetAttribute("Revision", (variants:GetAttribute("Revision") or 0) + 1)
end

-- Yields while outfits download. Changes the templates in place: clients hold references to them.
local function applyTown()
	local looks, originals = townFolders()
	if not (looks and originals) then
		return
	end
	for _, name in Config.TownLooks do
		local template = looks:FindFirstChild(name)
		local source = originals:FindFirstChild(name)
		if template then
			template:SetAttribute("ExtraWalkers", extraFor(name))
		end
		local outfit = clothesOnly(listFor("Town" .. name)[1])
		local donor = if outfit then load(outfit) else nil
		local key = if donor then keyOf(outfit) else ""
		if template and source and key ~= (applied[name] or "") then
			applied[name] = key
			for _, child in template:GetChildren() do
				local from = source:FindFirstChild(child.Name)
				if isClothing(child) then
					child:Destroy()
				elseif child:IsA("BasePart") and from and from:IsA("BasePart") then
					child.Color = from.Color
				end
			end
			for _, child in source:GetChildren() do
				if isClothing(child) then
					child:Clone().Parent = template
				end
			end
			if donor then
				put(template :: Model, outfit, donor, true)
			end
			template:SetAttribute("Custom", donor ~= nil or nil)
			template:SetAttribute("OutfitRevision", (template:GetAttribute("OutfitRevision") or 0) + 1)
		end
	end
	buildVariants(originals)
end

-- Called by CustomerNpcService when a customer spawns: one random look of this type (nil = the normal look). Never yields: a
-- look that is not downloaded yet is skipped.
function NpcOutfitService.Pick(typeId: string): any?
	local ready = {}
	for _, outfit in listFor(typeId) do
		if isPlain(outfit) or donors[keyOf(outfit)] then
			table.insert(ready, outfit)
		end
	end
	local outfit = ready[math.random(1, math.max(#ready, 1))]
	return if outfit and not isPlain(outfit) then outfit else nil
end

-- The whole body of a picked look (not parented), or nil: then clone the template and call Dress.
function NpcOutfitService.Body(outfit: any, typeId: string, template: Model): Model?
	return newBody(outfit, template, typeId == "Kid")
end

-- Puts a picked look's clothes on a normal rig that is already in the world.
function NpcOutfitService.Dress(model: Model, outfit: any)
	local donor = donors[keyOf(outfit)]
	if not donor or outfit.body then
		return
	end
	local ok, err = pcall(put, model, outfit, donor :: Model)
	if not ok then
		warn("[NpcOutfitService] could not dress a customer:", tostring(err))
	end
end

-- ===== reading a look =====

local function outfitFrom(description: HumanoidDescription, rig: Enum.HumanoidRigType): any
	local accessories = {}
	for _, entry in description:GetAccessories(true) do
		if #accessories < MAX_ACCESSORIES and entry.AssetId and entry.AssetId > 0 then
			table.insert(accessories, { id = entry.AssetId, type = entry.AccessoryType.Name, layered = entry.IsLayered or nil, order = entry.Order })
		end
	end
	local colors = {}
	for _, name in COLORS do
		colors[name] = (description :: any)[name]:ToHex()
	end
	local function id(value: number): number?
		return if value > 0 then value else nil
	end
	local body: { [string]: any } = { rig = rig.Name }
	for _, name in BODY_IDS do
		body[name] = id((description :: any)[name])
	end
	for _, name in BODY_SCALES do
		body[name] = math.round((description :: any)[name] * 1000) / 1000
	end
	return { full = true, body = body, shirt = id(description.Shirt), pants = id(description.Pants), graphic = id(description.GraphicTShirt), accessories = accessories, colors = colors }
end

local function ownLook(admin: Player): any?
	local humanoid = admin.Character and admin.Character:FindFirstChildOfClass("Humanoid")
	if not humanoid then
		return nil
	end
	local ok, description = pcall(humanoid.GetAppliedDescription, humanoid)
	return if ok then outfitFrom(description, humanoid.RigType) else nil
end

local function lookOf(admin: Player, username: string): (any?, string?)
	if #username < 3 or #username > 20 or not string.match(username, "^[%w_]+$") then
		return nil, "That is not a Roblox username (3 to 20 letters, numbers or _)."
	end
	local cached = fetched[admin.UserId]
	if cached and cached.name == string.lower(username) then
		return cached.outfit -- what gets saved is exactly what was previewed
	end
	local now = os.clock()
	if now - (lastFetch[admin.UserId] or -math.huge) < Config.FetchCooldown then
		return nil, "Wait a few seconds before the next lookup."
	end
	lastFetch[admin.UserId] = now
	local userId = 0
	local ok, description = pcall(function()
		userId = Players:GetUserIdFromNameAsync(username)
		return Players:GetHumanoidDescriptionFromUserIdAsync(userId)
	end)
	if not ok then
		return nil, `Could not find the avatar of "{username}".`
	end
	-- a description does not say R6 or R15; a model made from the user does
	local rig = Enum.HumanoidRigType.R15
	local rigOk, rigError = pcall(function()
		local model = Players:CreateHumanoidModelFromUserIdAsync(userId)
		rig = (model:FindFirstChildOfClass("Humanoid") :: Humanoid).RigType
		model:Destroy()
	end)
	if not rigOk then
		warn("[NpcOutfitService] could not read the avatar type, using R15:", tostring(rigError))
	end
	local outfit = outfitFrom(description, rig)
	fetched[admin.UserId] = { name = string.lower(username), outfit = outfit }
	return outfit
end

-- ===== saving =====

local function readStore()
	local data = store
	if not data then
		return
	end
	local ok, value = pcall(function()
		local options = Instance.new("DataStoreGetOptions")
		options.UseCache = false
		return data:GetAsync(KEY, options)
	end)
	if ok then
		saved = if type(value) == "table" then value else {}
		task.spawn(preload)
		task.spawn(applyTown)
	else
		warn("[NpcOutfitService] could not read saved outfits:", tostring(value))
	end
end

-- edit(list) changes a copy of the type's list and returns an error text to cancel. Returns ok, message.
local function change(typeId: string, edit: ({ any }) -> string?): (boolean, string)
	local data = store
	if not data then
		return false, "Saving is not available on this server."
	end
	local problem: string? = nil
	local ok, result = pcall(function()
		return data:UpdateAsync(KEY, function(old)
			local all = if type(old) == "table" then old else {}
			local list = table.clone(all[typeId] or Config.Defaults[typeId] or {})
			problem = edit(list)
			if problem then
				return nil
			end
			all[typeId] = list
			return all
		end)
	end)
	if problem then
		return false, problem
	end
	if not ok or type(result) ~= "table" then
		warn("[NpcOutfitService] save failed:", tostring(result))
		return false, "Could not save. Try again in a moment."
	end
	saved = result
	task.spawn(preload)
	task.spawn(applyTown)
	local sent = pcall(MessagingService.PublishAsync, MessagingService, Config.Topic, "reload")
	return true, if sent then "Saved and sent to every server." else "Saved. Other servers could not be told; they read it when they start."
end

-- ===== the admin's view =====

local function preview(typeId: string, outfit: any, name: string, parent: Instance)
	local look = townLook(typeId)
	local templates = if look then select(2, townFolders()) else ServerStorage:FindFirstChild("NPCs")
	local template = templates and templates:FindFirstChild(look or typeId)
	if not template then
		return
	end
	if outfit.body then
		load(outfit)
	end
	local whole = newBody(outfit, template :: Model, typeId == "Kid" or typeId == "TownKid")
	local model = whole or template:Clone() :: Model
	model.Name = name
	model:SetAttribute("Kind", if whole then outfit.body.rig elseif isPlain(outfit) then nil else "clothes")
	for _, d in model:GetDescendants() do
		if d:IsA("LuaSourceContainer") then
			d:Destroy()
		end
	end
	model:PivotTo(CFrame.new())
	if not whole and not isPlain(outfit) then
		local donor = load(clothesOnly(outfit))
		if donor then
			pcall(put, model, outfit, donor, true)
		end
	end
	model.Parent = parent
end

-- The panel reads this: a hidden ScreenGui in the admin's PlayerGui (so no new remote is needed).
local function publish(admin: Player, typeId: string, status: string)
	local playerGui = admin:FindFirstChildOfClass("PlayerGui")
	if not playerGui then
		return
	end
	local box = playerGui:FindFirstChild("AdminNpcData") :: ScreenGui?
	if not box then
		local gui = Instance.new("ScreenGui")
		gui.Name = "AdminNpcData"
		gui.Enabled = false
		gui.ResetOnSpawn = false
		gui.Parent = playerGui
		box = gui
	end
	local data = box :: ScreenGui
	data:ClearAllChildren()
	local list = listFor(typeId)
	for i, outfit in list do
		preview(typeId, outfit, "Saved" .. i, data)
	end
	if townLook(typeId) then
		preview(typeId, {}, "Original", data)
	end
	local look = fetched[admin.UserId]
	if look then
		preview(typeId, look.outfit, "Fetched", data)
	end
	data:SetAttribute("Type", typeId)
	data:SetAttribute("Count", #list)
	for i, outfit in list do
		data:SetAttribute("Walkers" .. i, walkersOf(outfit))
	end
	data:SetAttribute("Extra", if townLook(typeId) then extraFor(townLook(typeId) :: string) else nil)
	data:SetAttribute("FetchedName", look and look.name or nil)
	data:SetAttribute("Status", status)
	data:SetAttribute("Revision", (data:GetAttribute("Revision") or 0) + 1)
end

NpcOutfitService.Usage = "/npcoutfit <add|replace|remove|list> <Kid|Teen|Grandpa|Collector|TownVendor...> [number] [username]  (no username = your own look)"

-- args as typed after /npcoutfit. Also "show" (refresh the panel), "preview <type> <username>" and "clear" for the panel.
-- Yields. Returns the message for the admin (nil = nothing to say).
function NpcOutfitService.Command(admin: Player, args: { string }): string?
	local action = string.lower(args[1] or "")
	local typeId: string? = nil
	for _, id in Config.Types do
		if string.lower(id) == string.lower(args[2] or "") then
			typeId = id
		end
	end
	local asked = string.lower(args[2] or "")
	for _, name in Config.TownLooks do
		if asked == "town" .. string.lower(name) then
			typeId = "Town" .. name
		end
	end
	if not typeId then
		return NpcOutfitService.Usage
	end
	local id = typeId :: string
	local message: string
	if action == "show" or action == "list" then
		message = `{id}: {#listFor(id)} outfit(s).`
		publish(admin, id, "")
		return if action == "list" then message else nil
	elseif action == "clear" then
		fetched[admin.UserId] = nil
		publish(admin, id, "")
		return nil
	elseif (action == "more" or action == "fewer") and args[3] then
		local index = tonumber(args[3])
		local _
		_, message = change(id, function(list)
			if not (townLook(id) and index and list[index]) then
				return `There is no {id} look #{tostring(args[3])}.`
			end
			local outfit = table.clone(list[index])
			outfit.walkers = math.clamp(walkersOf(outfit) + (if action == "more" then 1 else -1), 0, Config.MaxExtraWalkers)
			list[index] = outfit
			return nil
		end)
	elseif action == "more" or action == "fewer" then
		local name = townLook(id)
		local data = store
		if not (name and data) then
			return "More / fewer works for townsfolk looks only."
		end
		local ok, result = pcall(function()
			return data:UpdateAsync(KEY, function(old)
				local all = if type(old) == "table" then old else {}
				all.Extra = all.Extra or {}
				all.Extra[name] = math.clamp((all.Extra[name] or 0) + (if action == "more" then 1 else -1), 0, Config.MaxExtraWalkers)
				return all
			end)
		end)
		if ok and type(result) == "table" then
			saved = result
			task.spawn(applyTown)
			pcall(MessagingService.PublishAsync, MessagingService, Config.Topic, "reload")
			message = `{name}: {extraFor(name :: string)} extra walker(s), on every server.`
		else
			message = "Could not save. Try again in a moment."
		end
	elseif action == "preview" then
		local look, why = lookOf(admin, args[3] or "")
		message = if look then `Preview of {args[3]} ({look.body.rig} avatar). Add it or replace one.` else why :: string
	elseif action == "add" or action == "replace" then
		local index = if action == "replace" then tonumber(args[3]) else nil
		if action == "replace" and (not index or index % 1 ~= 0) then
			return NpcOutfitService.Usage
		end
		local username = args[if action == "replace" then 4 else 3]
		local look, why
		if username then
			look, why = lookOf(admin, username)
		else
			look, why = ownLook(admin), "Your character is not loaded yet."
		end
		if not look then
			message = why :: string
		else
			local ok
			ok, message = change(id, function(list)
				local max = if townLook(id) then Config.MaxTownLooks else Config.MaxPerType
				if index then
					if not list[index] then
						return `There is no {id} outfit #{index}.`
					end
					local new = table.clone(look)
					new.walkers = list[index].walkers
					list[index] = new
				elseif #list >= max then
					return `{id} already has {max} outfits. Replace or remove one.`
				else
					table.insert(list, look)
				end
				return nil
			end)
			if ok and username then
				fetched[admin.UserId] = nil
			end
		end
	elseif action == "remove" then
		local index = tonumber(args[3])
		local _
		_, message = change(id, function(list)
			if not (index and list[index]) then
				return `There is no {id} outfit #{tostring(args[3])}.`
			end
			table.remove(list, index)
			return nil
		end)
	else
		return NpcOutfitService.Usage
	end
	publish(admin, id, message)
	return message
end

function NpcOutfitService.Init(_services) end

function NpcOutfitService.Start()
	townFolders() -- keep the untouched looks and tag the templates before any client copies them
	local ok, result = pcall(function()
		return DataStoreService:GetDataStore(if RunService:IsStudio() then Config.StudioStore else Config.Store)
	end)
	if ok then
		store = result
	else
		warn("[NpcOutfitService] no DataStore, starter outfits only:", tostring(result))
	end
	task.spawn(function()
		readStore()
		preload()
	end)
	task.spawn(function()
		local subscribed, err = pcall(function()
			MessagingService:SubscribeAsync(Config.Topic, function()
				readStore()
			end)
		end)
		if not subscribed then
			warn("[NpcOutfitService] SubscribeAsync failed (live updates off on this server):", tostring(err))
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		fetched[player.UserId] = nil
		lastFetch[player.UserId] = nil
	end)
end

return NpcOutfitService

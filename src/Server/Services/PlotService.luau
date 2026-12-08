-- PlotService.luau
-- Purpose: gives each player a free shop plot when their data loads, teleports them to it, shows their name on the
-- sign, enables the display/exhibit slots they own, and resets the plot when they leave (docs/01 multiplayer section, docs/03 §2).
-- Owner: Dev 1 (Ace). Depends on: DataService, Shared.Config (Economy, Upgrades), Workspace.Plots (Sean's greybox).
-- Server only. No remotes. Decor is shown from upgrade levels; expansion rooms (Back Room, Showroom) are cloned from ServerStorage.Expansions when owned.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local MovementTelemetry = require(script.Parent.Parent.Lib.MovementTelemetry)
local Log = require(script.Parent.Parent.Lib.Log)
local Economy = require(ReplicatedStorage.Shared.Config.Economy)
local Upgrades = require(ReplicatedStorage.Shared.Config.Upgrades)

local PlotService = {}
local DEBUG = game:GetService("RunService"):IsStudio() -- logs only in Studio, silent in the live game
local log = Log.new("PlotService", DEBUG)

local SIGN_FOR_SALE = "For Sale" -- the default text Sean put on every sign
local SPAWN_LIFT = Vector3.new(0, 3, 0) -- stand above the Spawn part instead of inside it

local DataService = nil
local plots: { Model } = {} -- sorted Plot1, Plot2, ...
local plotOf: { [Player]: Model } = {}
local ownerOf: { [Model]: Player } = {}
local characterConnections: { [Player]: RBXScriptConnection } = {}

local function setSign(plot: Model, text: string)
	local sign = plot:FindFirstChild("Sign")
	local gui = sign and sign:FindFirstChildOfClass("SurfaceGui")
	local label = gui and gui:FindFirstChild("OwnerName")
	if label and label:IsA("TextLabel") then
		label.Text = text
	else
		log.warn(plot.Name, "has no Sign.SurfaceGui.OwnerName TextLabel")
	end
	-- the big fascia signs on the building front (Facade) show the same name; optional, art only
	local facade = plot:FindFirstChild("Facade")
	if facade then
		for _, descendant in facade:GetDescendants() do
			if descendant:IsA("TextLabel") and descendant.Name == "OwnerName" then
				descendant.Text = text
			end
		end
	end
end

-- Slots are Parts with attributes SlotIndex and Enabled; slot N is on when N <= count.
-- A slot with the attribute HideWhenLocked (Sean, 2026-11-24: the Showroom pedestals upstairs) is invisible and not
-- solid while locked, so it doesn't float in the air in shops without the second floor.
local function setSlots(folder: Instance?, count: number)
	if folder == nil then
		return
	end
	for _, slot in folder:GetChildren() do
		local index = slot:GetAttribute("SlotIndex")
		if type(index) == "number" then
			local enabled = index <= count
			slot:SetAttribute("Enabled", enabled)
			if slot:IsA("BasePart") and slot:GetAttribute("HideWhenLocked") == true then
				-- VisibleTransparency: the look when on (the upstairs shelf pads are 0.5 like the ones downstairs; pedestals 0)
				slot.Transparency = if enabled then (slot:GetAttribute("VisibleTransparency") or 0) else 1
				slot.CanCollide = enabled
			end
		end
	end
end

-- Shelf pieces (plot.Shelves) with HideWhenLocked + UnlockSlot (Sean, 2026-11-28: the 4 upstairs shelves, Display Shelves 4-5) are
-- invisible and not solid until display slot UnlockSlot is on, so they don't float in shops without the Showroom. Skins follow
-- the part's Transparency (SkinService, SkinModelController), so a skinned locked shelf stays hidden too.
local function setShelves(folder: Instance?, displayCount: number)
	if folder == nil then
		return
	end
	for _, shelf in folder:GetChildren() do
		local unlockSlot = shelf:GetAttribute("UnlockSlot")
		if shelf:IsA("BasePart") and shelf:GetAttribute("HideWhenLocked") == true and type(unlockSlot) == "number" then
			local on = displayCount >= unlockSlot
			shelf.Transparency = if on then 0 else 1
			shelf.CanCollide = on
			shelf.CanQuery = on
		end
	end
end

-- How many display slots and exhibit pedestals this upgrade table gives (all numbers come from Config).
local function slotCounts(upgrades: { [string]: number }?)
	local owned = upgrades or {}
	local displayCount = Economy.StartingDisplaySlots
	local shelfLevel = owned.DisplayShelves or 0
	-- a level that needs another upgrade (levels 4-5 stand in the Showroom) only counts while that upgrade is owned
	local levelRequires = Upgrades.DisplayShelves.levelRequires or {}
	while shelfLevel > 0 and levelRequires[shelfLevel] and (owned[levelRequires[shelfLevel]] or 0) < 1 do
		shelfLevel -= 1
	end
	if shelfLevel > 0 then
		displayCount = Upgrades.DisplayShelves.effect.displaySlots[shelfLevel] or displayCount
	end

	local exhibitCount = Economy.StartingExhibitPedestals
	if (owned.Showroom or 0) > 0 then
		exhibitCount = exhibitCount + Upgrades.Showroom.effect.exhibitPedestals
		-- the Upper Back Room's pedestals (11-14) are reached from the Showroom gallery: they count only together with it
		if (owned.UpperBackRoom or 0) > 0 then
			exhibitCount = exhibitCount + Upgrades.UpperBackRoom.effect.exhibitPedestals
		end
	end
	return displayCount, exhibitCount
end

-- Shows or hides one decor model. Hidden = Transparency 1 and no collision (what Sean's greybox starts as).
-- A part can opt in to its own look when shown with attributes: VisibleTransparency (default 0) and
-- VisibleCanCollide (default false, so decor never traps a player).
local function setDecorVisible(slot: Instance, visible: boolean)
	for _, part in slot:GetDescendants() do
		if part:IsA("BasePart") then
			if visible then
				part.Transparency = part:GetAttribute("VisibleTransparency") or 0
				part.CanCollide = part:GetAttribute("VisibleCanCollide") == true
			else
				part.Transparency = 1
				part.CanCollide = false
			end
		elseif part:IsA("Light") then
			part.Enabled = visible -- a hidden piece must not keep glowing
		end
	end
	slot:SetAttribute("Visible", visible)
end

-- Decor comes from Config: an upgrade's `decorSlots` lists the DecorSlots models, slot i shows at level >= i.
-- A piece the player UNEQUIPPED (data.decorHidden[upgradeId] = true, RequestUnequipDecor) stays bought but is not shown.
local function applyDecor(plot: Model, upgrades: { [string]: number }?, decorHidden: { [string]: any }?)
	local folder = plot:FindFirstChild("DecorSlots")
	if folder == nil then
		return
	end
	local owned = upgrades or {}
	local unequipped = decorHidden or {}
	local closed = Economy.ClosedUpgradeTabs or {} -- a switched-off tab (decor until the decor shop) shows nothing
	for _, def in Upgrades do
		if def.decorSlots then
			local level = if closed[def.tab] then 0 else (owned[def.id] or 0)
			local stored = unequipped[def.id] == true
			for index, slotName in def.decorSlots do
				local slot = folder:FindFirstChild(slotName)
				if slot then
					setDecorVisible(slot, level >= index and not stored)
				end
			end
		end
	end
end

-- ===== Expansion rooms (Back Room, Showroom) =====
-- Rooms are built in Studio under ServerStorage.Expansions/<name> in PLOT-LOCAL coordinates (plot Floor centre = origin) and cloned
-- into the plot when the upgrade (Config effect.expansion) is owned. A room may carry Benches/<Bench2> and DecorSlots/<model>
-- children: those are moved into the plot's own Benches / DecorSlots folders so the rest of the game finds them by name.
-- Everything created is marked with the attribute ExpansionOf = <name> so it can be removed again (release, refund, resetProfile).
local function removeExpansion(plot: Model, name: string)
	local doomed = {}
	for _, descendant in plot:GetDescendants() do
		if descendant:GetAttribute("ExpansionOf") == name then
			table.insert(doomed, descendant)
		end
	end
	for _, instance in doomed do
		instance:Destroy()
	end
end

local function buildExpansion(plot: Model, template: Instance, name: string)
	local floor = plot:FindFirstChild("Floor")
	if floor == nil or not floor:IsA("BasePart") or not template:IsA("Model") then
		log.warn(plot.Name, "can't build expansion", name)
		return
	end
	local clone = template:Clone()
	clone.Name = "Expansion_" .. name
	clone:SetAttribute("ExpansionOf", name)
	clone:PivotTo(floor.CFrame)
	-- a shop can be scaled (a 56 stud shop is 1.4x the 40 stud original): the template room is authored at 1x, so scale it with the plot
	local scale = floor.Size.X / 40
	if math.abs(scale - 1) > 0.001 then
		clone:ScaleTo(scale)
	end
	-- art that moves with another room (Ace, 2026-11-26: the Showroom's arched gallery wall and rope go to the back of the Upper Back Room):
	-- MoveWithExpansion = <room> and MoveBy = a template-unit offset. Now that the room is scaled, turn it into the plot-local
	-- HomeCFrame / ExpansionCFrame pair that applyMovedParts uses.
	for _, part in clone:GetDescendants() do
		local by = part:GetAttribute("MoveBy")
		if part:IsA("BasePart") and typeof(by) == "Vector3" then
			local home = floor.CFrame:ToObjectSpace(part.CFrame)
			part:SetAttribute("HomeCFrame", home)
			part:SetAttribute("ExpansionCFrame", CFrame.new(by * scale) * home)
		end
	end
	for _, folderName in { "Benches", "DecorSlots" } do
		local source = clone:FindFirstChild(folderName)
		local target = plot:FindFirstChild(folderName)
		if source and target then
			for _, child in source:GetChildren() do
				child:SetAttribute("ExpansionOf", name)
				child.Parent = target
			end
			source:Destroy()
		end
	end
	clone.Parent = plot
end

-- Art that has to make room for an expansion (Sean, 2026-11-24: the jar shelf and clock on the right wall, where the
-- Showroom stairs go): any model or part with the attribute HideWithExpansion = <expansion name> is invisible while that
-- room is owned. Only Transparency changes (the original is kept in the attribute ShownTransparency).
local function applyHiddenArt(plot: Model, ownedRooms: { [string]: boolean })
	for _, tagged in plot:GetDescendants() do
		local room = tagged:GetAttribute("HideWithExpansion")
		if type(room) == "string" then
			local hide = ownedRooms[room] == true
			local parts = if tagged:IsA("BasePart") then { tagged } else tagged:GetDescendants()
			for _, part in parts do
				if part:IsA("BasePart") then
					if part:GetAttribute("ShownTransparency") == nil then
						part:SetAttribute("ShownTransparency", part.Transparency)
					end
					part.Transparency = if hide then 1 else part:GetAttribute("ShownTransparency")
				end
			end
		end
	end
end

-- Walls that open for an expansion (Ace, 2026-11-26): a part with the attribute OpenWithExpansion = <expansion name> does not block
-- you while that room is owned (the Showroom's invisible rear wall opens onto the Upper Back Room). Its own CanCollide is kept in
-- the attribute ClosedCanCollide.
local function applyOpenWalls(plot: Model, ownedRooms: { [string]: boolean })
	for _, tagged in plot:GetDescendants() do
		local room = tagged:GetAttribute("OpenWithExpansion")
		if type(room) == "string" and tagged:IsA("BasePart") then
			if tagged:GetAttribute("ClosedCanCollide") == nil then
				tagged:SetAttribute("ClosedCanCollide", tagged.CanCollide)
			end
			tagged.CanCollide = if ownedRooms[room] == true then false else tagged:GetAttribute("ClosedCanCollide") == true
		end
	end
end

-- Parts that move with an expansion (Sean, 2026-11-24: pedestal 1 stands downstairs, and upstairs in the gallery once the
-- Showroom is owned): attribute MoveWithExpansion = <expansion name>, with plot-local CFrame attributes HomeCFrame and
-- ExpansionCFrame (relative to the plot Floor). The item on it is the same; only where it stands changes.
-- Also works on a MODEL (Ace, 2026-11-26: the Cozy decor pieces re-arrange themselves when the Back Room is bought, so the shop
-- always looks arranged): the CFrame is where the model's pivot goes.
local function applyMovedParts(plot: Model, ownedRooms: { [string]: boolean })
	local floor = plot:FindFirstChild("Floor")
	if floor == nil or not floor:IsA("BasePart") then
		return
	end
	for _, part in plot:GetDescendants() do
		local room = part:GetAttribute("MoveWithExpansion")
		if type(room) == "string" and (part:IsA("BasePart") or part:IsA("Model")) then
			local target = part:GetAttribute(if ownedRooms[room] then "ExpansionCFrame" else "HomeCFrame")
			if typeof(target) == "CFrame" then
				local cf = floor.CFrame * target
				if part:IsA("Model") then
					local pivot = part:GetPivot()
					if (pivot.Position - cf.Position).Magnitude > 0.05 or pivot.LookVector:Dot(cf.LookVector) < 0.999 then
						part:PivotTo(cf)
					end
				elseif part.CFrame ~= cf then
					part.CFrame = cf
				end
			end
		end
	end
end

-- Adds or removes each room from the upgrades, and opens the back wall while a room behind the shop exists.
-- Only templates with the attribute OpensBackWall = true count (the Back Room; the Showroom is the second floor inside
-- the building since 2026-11-24 and must not open the wall onto nothing).
-- The plot's BackWall is only restyled (Transparency / CanCollide), never resized or moved.
local function applyExpansions(plot: Model, upgrades: { [string]: number }?)
	local storage = ServerStorage:FindFirstChild("Expansions")
	local owned = upgrades or {}
	local ownedCount = 0 -- owned rooms that open the back wall
	local ownedRooms: { [string]: boolean } = {}
	for _, def in Upgrades do
		local name = def.effect and def.effect.expansion
		if name then
			local has = (owned[def.id] or 0) > 0
			ownedRooms[name] = has
			local built = plot:FindFirstChild("Expansion_" .. name) ~= nil
			local template = storage and storage:FindFirstChild(name)
			if has and template and template:GetAttribute("OpensBackWall") == true then
				ownedCount += 1
			end
			if has and not built then
				if template then
					buildExpansion(plot, template, name)
				else
					log.warn("no ServerStorage.Expansions." .. name .. " model: the room is bought but invisible")
				end
			elseif not has and built then
				removeExpansion(plot, name)
			end
		end
	end
	applyHiddenArt(plot, ownedRooms)
	applyOpenWalls(plot, ownedRooms)
	applyMovedParts(plot, ownedRooms)
	local walls = plot:FindFirstChild("Walls")
	local backWall = walls and walls:FindFirstChild("BackWall")
	if backWall and backWall:IsA("BasePart") then
		local open = ownedCount > 0
		backWall.Transparency = if open then 1 else 0
		backWall.CanCollide = not open
	end
	if ownedCount >= 2 then
		-- both rooms exist: the plaster fills that closed the other half of the opening are no longer needed
		local fills = {}
		for _, descendant in plot:GetDescendants() do
			if descendant.Name == "WallFill" then
				table.insert(fills, descendant)
			end
		end
		for _, fill in fills do
			fill:Destroy()
		end
	end
end

-- ===== Shop Sign looks (Sean, 2026-11-28) =====
-- The plot's Sign part changes with the Shop Sign upgrade: 0 plain (as built in Studio), 1 painted (dark wood, gold frame and
-- lettering), 2 lit (+ two lamps that LightingController turns on at night: parts named "Bulb" with a PointLight "LampLight"),
-- 3 neon (+ a glowing neon border and sparkles). The Sign part sits in front of the facade's brass trim and lamp bar (moved forward in
-- Studio 2026-11-28, attribute MovedForward), just under the balcony. Everything extra is built here
-- under Sign.SignExtras and rebuilt on every refresh, so visitors see it too and a released plot goes back to plain.
local SIGN_GOLD = Color3.fromRGB(255, 200, 58)
local SIGN_WOOD = Color3.fromRGB(58, 36, 24)
local SIGN_NEON = Color3.fromRGB(255, 150, 60)
local SIGN_FONT = Font.new("rbxasset://fonts/families/Oswald.json", Enum.FontWeight.Bold)
local signPlain: { [BasePart]: { color: Color3, material: Enum.Material, textColor: Color3, font: Font, stroke: number } } = {}

local function signPart(parent: Instance, name: string, size: Vector3, cframe: CFrame, color: Color3, material: Enum.Material, shape: Enum.PartType?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
	p.Size, p.CFrame, p.Color, p.Material = size, cframe, color, material
	if shape then
		p.Shape = shape
	end
	p.Parent = parent
	return p
end

local function applySign(plot: Model, level: number)
	local sign = plot:FindFirstChild("Sign")
	if sign == nil or not sign:IsA("BasePart") then
		return
	end
	local gui = sign:FindFirstChildOfClass("SurfaceGui")
	local label = gui and gui:FindFirstChild("OwnerName")
	if not (gui and label and label:IsA("TextLabel")) then
		return
	end
	if signPlain[sign] == nil then -- remember the Studio look once, to go back to it
		signPlain[sign] = { color = sign.Color, material = sign.Material, textColor = label.TextColor3, font = label.FontFace, stroke = label.TextStrokeTransparency }
	end
	local plain = signPlain[sign]
	local old = sign:FindFirstChild("SignExtras")
	if old then
		old:Destroy()
	end
	local oldFrame = gui:FindFirstChild("SignFrame")
	if oldFrame then
		oldFrame:Destroy()
	end
	if level <= 0 then
		sign.Color, sign.Material = plain.color, plain.material
		label.TextColor3, label.FontFace, label.TextStrokeTransparency = plain.textColor, plain.font, plain.stroke
		return
	end

	-- 1: painted. Dark wood board, gold lettering in a gold frame.
	sign.Color, sign.Material = SIGN_WOOD, Enum.Material.Wood
	label.TextColor3, label.FontFace = SIGN_GOLD, SIGN_FONT
	label.TextStrokeColor3, label.TextStrokeTransparency = Color3.fromRGB(43, 27, 20), 0.2
	local frame = Instance.new("Frame")
	frame.Name = "SignFrame"
	frame.BackgroundTransparency = 1
	frame.Size = UDim2.fromScale(1, 1)
	frame.ZIndex = 0
	local stroke = Instance.new("UIStroke")
	stroke.Color, stroke.Thickness, stroke.ApplyStrokeMode = SIGN_GOLD, 8, Enum.ApplyStrokeMode.Border
	stroke.Parent = frame
	frame.Parent = gui

	local extras = Instance.new("Folder")
	extras.Name = "SignExtras"
	extras.Parent = sign
	-- the sign's front: the face its SurfaceGui is drawn on
	local front = sign.CFrame:VectorToWorldSpace(Vector3.FromNormalId(gui.Face))
	local right = sign.CFrame.RightVector
	local up = sign.CFrame.UpVector
	local halfW, halfH, halfD = sign.Size.X / 2, sign.Size.Y / 2, sign.Size.Z / 2
	local facing = CFrame.lookAt(sign.Position, sign.Position + front, up) -- -Z = out of the sign

	-- 2: lit. A lamp on a short brass arm over each end; LightingController lights the "Bulb" parts at night.
	if level >= 2 then
		for _, side in { -1, 1 } do
			local base = sign.Position + right * side * (halfW - 1.2) + up * (halfH + 0.1) + front * halfD
			signPart(extras, "LampArm", Vector3.new(0.25, 0.25, 1.4), CFrame.lookAt(base + front * 0.6, base + front * 2, up), Color3.fromRGB(181, 140, 60), Enum.Material.Metal)
			local bulb = signPart(extras, "Bulb", Vector3.new(0.8, 0.8, 0.8), CFrame.new(base + front * 1.3 - up * 0.3), Color3.fromRGB(255, 226, 160), Enum.Material.SmoothPlastic, Enum.PartType.Ball)
			local light = Instance.new("PointLight")
			light.Name = "LampLight"
			light.Color, light.Range, light.Brightness, light.Shadows, light.Enabled = Color3.fromRGB(255, 205, 140), 12, 2, false, false
			light.Parent = bulb
		end
	end

	-- 3: neon. A glowing border round the board and sparkles. (A floating name tag was tried and dropped 2026-11-28: the balcony right
	-- above the sign always cut into it; the sign stand outside shows the name at street level instead.)
	if level >= 3 then
		local depth = halfD + 0.12
		local t = 0.25
		for _, strip in {
			{ Vector3.new(sign.Size.X + t, t, t), up * (halfH + t / 2) },
			{ Vector3.new(sign.Size.X + t, t, t), -up * (halfH + t / 2) },
			{ Vector3.new(t, sign.Size.Y, t), right * (halfW + t / 2) },
			{ Vector3.new(t, sign.Size.Y, t), -right * (halfW + t / 2) },
		} do
			local center = sign.Position + strip[2] + front * (depth - halfD)
			signPart(extras, "NeonStrip", strip[1], CFrame.lookAt(center, center + front, up), SIGN_NEON, Enum.Material.Neon)
		end
		local sparkles = Instance.new("ParticleEmitter")
		sparkles.Name = "SignSparkles"
		sparkles.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		sparkles.Color = ColorSequence.new(SIGN_GOLD)
		sparkles.LightEmission, sparkles.Rate, sparkles.Lifetime = 1, 4, NumberRange.new(0.8, 1.4)
		sparkles.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(1, 0) })
		sparkles.Speed, sparkles.SpreadAngle = NumberRange.new(0.3, 0.8), Vector2.new(180, 180)
		sparkles.Parent = signPart(extras, "SparkleArea", Vector3.new(sign.Size.X, sign.Size.Y, 0.2), facing * CFrame.new(0, 0, -(halfD + 0.2)), SIGN_GOLD, Enum.Material.SmoothPlastic)
		sparkles.Parent.Transparency = 1
	end
end

-- ===== Delivery corner (Sean, 2026-11-28) =====
-- Boxes arrive on the plot's DeliveryPoint (DiscoveryController puts 3 in a row on it, and stacks the Delivery Van's 4th and
-- 5th on top). It used to be a see-through gold square on the walkway from the door to the shelves, so customers walked
-- through the boxes. Now it is a wooden pallet in a yellow-taped area against the front wall, left of the door, with a
-- "DELIVERIES" sign. Built once per plot at start: the DeliveryPoint moves there (invisible, at the pallet's top, facing into
-- the shop) and an invisible PathfindingModifier volume (label DELIVERY_LABEL) makes customers plan their routes round it
-- (CustomerNpcService gives that label an infinite cost). Nothing has collision, so nobody can get stuck on it.
local DELIVERY_SPOT = Vector3.new(-11, 0, -23.7) -- plot-local x / z (Floor centre = origin); y = the floor's top
local DELIVERY_LABEL = "DeliveryArea" -- PathfindingModifier label; CustomerNpcService avoids it
local PALLET = { width = 9.6, depth = 3.4, height = 0.55 }
local WOOD = Color3.fromRGB(176, 132, 84)
local TAPE = Color3.fromRGB(255, 200, 58)

local function applyDeliveryArea(plot: Model)
	local point = plot:FindFirstChild("DeliveryPoint")
	local floor = plot:FindFirstChild("Floor")
	if point == nil or not point:IsA("BasePart") or floor == nil or not floor:IsA("BasePart") or point:FindFirstChild("DeliveryArea") then
		return
	end
	local area = Instance.new("Model")
	area.Name = "DeliveryArea"
	-- the area's frame: on the floor at DELIVERY_SPOT, turned so its -Z (its front) faces into the shop
	local mid = floor.CFrame * CFrame.new(DELIVERY_SPOT.X, floor.Size.Y / 2, DELIVERY_SPOT.Z) * CFrame.Angles(0, math.pi, 0)
	local function piece(name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material): Part
		return signPart(area, name, size, cf, color, material)
	end
	-- taped floor area (a thin dark mat with a yellow border)
	local tapeW, tapeD = PALLET.width + 2, PALLET.depth + 2
	piece("Mat", Vector3.new(tapeW, 0.04, tapeD), mid * CFrame.new(0, 0.02, 0), Color3.fromRGB(74, 58, 46), Enum.Material.Fabric)
	for _, strip in {
		{ Vector3.new(tapeW, 0.06, 0.35), CFrame.new(0, 0.03, -tapeD / 2) },
		{ Vector3.new(tapeW, 0.06, 0.35), CFrame.new(0, 0.03, tapeD / 2) },
		{ Vector3.new(0.35, 0.06, tapeD), CFrame.new(-tapeW / 2, 0.03, 0) },
		{ Vector3.new(0.35, 0.06, tapeD), CFrame.new(tapeW / 2, 0.03, 0) },
	} do
		piece("Tape", strip[1], mid * strip[2], TAPE, Enum.Material.SmoothPlastic)
	end
	-- the pallet: 3 runners under 4 deck boards
	for _, x in { -PALLET.width / 2 + 0.4, 0, PALLET.width / 2 - 0.4 } do
		piece("Runner", Vector3.new(0.7, PALLET.height - 0.12, PALLET.depth), mid * CFrame.new(x, (PALLET.height - 0.12) / 2, 0), WOOD:Lerp(Color3.new(0, 0, 0), 0.2), Enum.Material.WoodPlanks)
	end
	local boards = 4
	local gap = PALLET.depth / boards
	for i = 1, boards do
		local z = -PALLET.depth / 2 + gap * (i - 0.5)
		piece("Board", Vector3.new(PALLET.width, 0.12, gap - 0.15), mid * CFrame.new(0, PALLET.height - 0.06, z), WOOD, Enum.Material.WoodPlanks)
	end
	-- a sign on a post in the back corner (by the wall, shelf side), its board reaching toward the door and facing into the shop
	local postAt = mid * CFrame.new(tapeW / 2 - 0.3, 0, tapeD / 2 - 0.3)
	piece("SignPost", Vector3.new(0.3, 4.4, 0.3), postAt * CFrame.new(0, 2.2, 0), Color3.fromRGB(43, 27, 20), Enum.Material.Wood)
	local board = piece("SignBoard", Vector3.new(3.6, 1.1, 0.2), postAt * CFrame.new(-1.6, 4.0, 0), Color3.fromRGB(58, 36, 24), Enum.Material.Wood)
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front -- the board's -Z = into the shop
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 50
	gui.LightInfluence = 0.4
	local text = Instance.new("TextLabel")
	text.BackgroundTransparency = 1
	text.Size = UDim2.fromScale(1, 1)
	text.FontFace = SIGN_FONT
	text.TextScaled = true
	text.TextColor3 = TAPE
	text.Text = "DELIVERIES"
	local padding = Instance.new("UIPadding")
	padding.PaddingLeft, padding.PaddingRight, padding.PaddingTop, padding.PaddingBottom = UDim.new(0, 8), UDim.new(0, 8), UDim.new(0, 6), UDim.new(0, 6)
	padding.Parent = text
	text.Parent = gui
	gui.Parent = board
	-- the invisible zone customers' pathfinding steers round (no collision: players and NPCs can still step through). It must
	-- have CanQuery on or the pathfinder ignores its modifier (tested 2026-11-28), so it is a thin slab BELOW the pallet top:
	-- it never blocks the boxes' Open prompts (line of sight) or clicks.
	local keepOut = piece("KeepOut", Vector3.new(tapeW + 1, 0.5, tapeD + 1), mid * CFrame.new(0, 0.25, 0), TAPE, Enum.Material.SmoothPlastic)
	keepOut.Transparency = 1
	keepOut.CanQuery = true
	local modifier = Instance.new("PathfindingModifier")
	modifier.Label = DELIVERY_LABEL
	modifier.Parent = keepOut
	area.Parent = point

	-- the (now invisible) point moves onto the pallet: boxes sit on its top, facing into the shop
	point.Transparency = 1
	point.CFrame = mid * CFrame.new(0, PALLET.height - point.Size.Y / 2, 0)
end

-- ===== Sign stand outside + waiting bench (Sean, 2026-11-28) =====
-- Sign stand: a small A-frame on the pavement beside the door (not on the door -> street line customers walk). It shows the
-- owner's name and OPEN / CLOSED (Workspace attribute ShopOpen, set by HoursService), or FOR SALE; its look follows the Shop
-- Sign level (chalkboard, wood + gold, + a lamp, + a neon edge). Waiting bench: the Comfy Waiting Bench upgrade shows a bench
-- beside the till queue (level 2: cushions and a side table with a plant). Both are rebuilt on every refresh.
local STAND_SPOT = Vector3.new(-10.5, 0, -37.5) -- plot-local x / z: on the pavement in front of the left window, clear of the door steps
-- (x -7.3 .. 7.3) and the column (x -11, z -32); its height comes from a ray down to whatever ground is there
local BENCH_SPOT = Vector3.new(9, 0, -25.7) -- plot-local x / z: back against the front wall right of the door (the delivery corner
-- mirrors it on the left), facing into the shop; the till queue (x 14) passes beside it

local function rebuild(plot: Model, name: string): Model
	local old = plot:FindFirstChild(name)
	if old then
		old:Destroy()
	end
	local model = Instance.new("Model")
	model.Name = name
	return model
end

local function applySignStand(plot: Model, level: number)
	local floor = plot:FindFirstChild("Floor")
	local approach = plot:FindFirstChild("CustomerPath") and plot.CustomerPath:FindFirstChild("Approach")
	local label = plot:FindFirstChild("Sign") and plot.Sign:FindFirstChildOfClass("SurfaceGui") and plot.Sign:FindFirstChildOfClass("SurfaceGui"):FindFirstChild("OwnerName")
	if not (floor and floor:IsA("BasePart") and approach and approach:IsA("BasePart") and label and label:IsA("TextLabel")) then
		return
	end
	local stand = rebuild(plot, "SignStand")
	-- standing on whatever is under the spot (pavement, podium edge...), facing the street (-Z of the plot = out of the door).
	-- Fallback: the Approach marker's bottom.
	local groundY = floor.CFrame:PointToObjectSpace(approach.Position).Y - approach.Size.Y / 2
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { stand, plot:FindFirstChild("SignStand") :: Instance }
	local from = floor.CFrame:PointToWorldSpace(Vector3.new(STAND_SPOT.X, 10, STAND_SPOT.Z))
	local hit = workspace:Raycast(from, -floor.CFrame.UpVector * 30, params)
	if hit then
		groundY = floor.CFrame:PointToObjectSpace(hit.Position).Y
	end
	local base = floor.CFrame * CFrame.new(STAND_SPOT.X, groundY, STAND_SPOT.Z) * CFrame.Angles(0, math.rad(-12), 0)
	local chalk = level <= 0
	local boardColor = if chalk then Color3.fromRGB(38, 52, 44) else SIGN_WOOD
	local frameColor = if chalk then Color3.fromRGB(120, 86, 60) else SIGN_GOLD
	local H, W, tilt = 3.2, 2.4, math.rad(14)
	local panels = {}
	for i, side in { -1, 1 } do -- front (toward the street) and back panel, leaning together at the top
		-- each panel's top leans toward the middle (a +X rotation tips the top toward +Z), so the two meet at the top
		local cf = base * CFrame.new(0, H / 2 * math.cos(tilt), side * H / 2 * math.sin(tilt)) * CFrame.Angles(-side * tilt, 0, 0)
		local panel = signPart(stand, if i == 1 then "Front" else "Back", Vector3.new(W, H, 0.15), cf, boardColor, if chalk then Enum.Material.Slate else Enum.Material.Wood)
		signPart(stand, "Rim", Vector3.new(W + 0.2, 0.18, 0.2), cf * CFrame.new(0, H / 2, 0), frameColor, Enum.Material.Wood)
		panels[i] = panel
		-- wooden side legs and a brass knob on the ridge, so it reads as a real standing board
		for _, x in { -1, 1 } do
			signPart(stand, "Leg", Vector3.new(0.2, H + 0.2, 0.22), cf * CFrame.new(x * (W / 2 + 0.05), -0.05, 0), Color3.fromRGB(110, 64, 36), Enum.Material.Wood)
		end
	end
	signPart(stand, "Knob", Vector3.new(0.5, 0.5, 0.5), base * CFrame.new(0, H * math.cos(tilt) + 0.3, 0), SIGN_GOLD, Enum.Material.Metal)
	-- writing on both panels: the name and OPEN / CLOSED (or FOR SALE)
	local texts = {}
	for i, panel in panels do
		local gui = Instance.new("SurfaceGui")
		gui.Face = if i == 1 then Enum.NormalId.Front else Enum.NormalId.Back
		gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		gui.PixelsPerStud = 60
		gui.LightInfluence = 0.5
		local frame = Instance.new("Frame")
		frame.BackgroundTransparency = 1
		frame.Size = UDim2.fromScale(1, 1)
		local stroke = Instance.new("UIStroke")
		stroke.Color, stroke.Thickness = frameColor, 6
		stroke.Parent = frame
		frame.Parent = gui
		local name = Instance.new("TextLabel")
		name.Name = "ShopName"
		name.BackgroundTransparency = 1
		name.Position, name.Size = UDim2.fromScale(0.08, 0.08), UDim2.fromScale(0.84, 0.42)
		name.TextScaled, name.TextWrapped = true, true
		name.FontFace = SIGN_FONT
		name.TextColor3 = if chalk then Color3.fromRGB(240, 236, 224) else SIGN_GOLD
		name.Parent = gui
		local state = Instance.new("TextLabel")
		state.Name = "State"
		state.BackgroundTransparency = 1
		state.Position, state.Size = UDim2.fromScale(0.12, 0.56), UDim2.fromScale(0.76, 0.3)
		state.TextScaled = true
		state.FontFace = SIGN_FONT
		state.Parent = gui
		gui.Parent = panel
		table.insert(texts, { name = name, state = state })
	end
	local function refreshText()
		local forSale = label.Text == SIGN_FOR_SALE
		local open = workspace:GetAttribute("ShopOpen") ~= false
		for _, t in texts do
			t.name.Text = if forSale then "This shop is" else label.Text
			t.state.Text = if forSale then "FOR SALE" elseif open then "OPEN" else "CLOSED"
			t.state.TextColor3 = if forSale then SIGN_GOLD elseif open then Color3.fromRGB(95, 209, 107) else Color3.fromRGB(255, 106, 77)
		end
	end
	refreshText()
	local connections = {}
	table.insert(connections, label:GetPropertyChangedSignal("Text"):Connect(refreshText))
	table.insert(connections, workspace:GetAttributeChangedSignal("ShopOpen"):Connect(refreshText))
	stand.Destroying:Connect(function()
		for _, c in connections do
			c:Disconnect()
		end
	end)

	if level >= 2 then -- a little lamp on top (LightingController lights "Bulb" parts at night)
		local top = base * CFrame.new(0, H * math.cos(tilt) + 0.35, 0)
		local bulb = signPart(stand, "Bulb", Vector3.new(0.55, 0.55, 0.55), top, Color3.fromRGB(255, 226, 160), Enum.Material.SmoothPlastic, Enum.PartType.Ball)
		local light = Instance.new("PointLight")
		light.Name = "LampLight"
		light.Color, light.Range, light.Brightness, light.Shadows, light.Enabled = Color3.fromRGB(255, 205, 140), 8, 1.5, false, false
		light.Parent = bulb
	end
	if level >= 3 then -- a neon edge round the street-side panel
		local front = panels[1]
		for _, e in { { Vector3.new(W + 0.3, 0.15, 0.1), CFrame.new(0, -H / 2, -0.1) }, { Vector3.new(0.15, H, 0.1), CFrame.new(-W / 2 - 0.08, 0, -0.1) }, { Vector3.new(0.15, H, 0.1), CFrame.new(W / 2 + 0.08, 0, -0.1) } } do
			signPart(stand, "NeonEdge", e[1], front.CFrame * e[2], SIGN_NEON, Enum.Material.Neon)
		end
	end
	stand.Parent = plot
end

local function applyWaitingBench(plot: Model, level: number)
	local old = plot:FindFirstChild("WaitingBench")
	if old then
		old:Destroy()
	end
	local floor = plot:FindFirstChild("Floor")
	if level <= 0 or floor == nil or not floor:IsA("BasePart") then
		return
	end
	local bench = rebuild(plot, "WaitingBench")
	-- seat runs along the front wall (plot X), its back against the wall, the sitter faces into the shop
	local base = floor.CFrame * CFrame.new(BENCH_SPOT.X, floor.Size.Y / 2, BENCH_SPOT.Z) * CFrame.Angles(0, math.pi, 0)
	local dark = SIGN_WOOD
	local function solid(name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material): Part
		local p = signPart(bench, name, size, cf, color, material)
		p.CanCollide, p.CanQuery = true, true -- a real obstacle: customers' paths go round it
		return p
	end
	local L, D = 4.6, 1.5
	solid("Seat", Vector3.new(L, 0.25, D), base * CFrame.new(0, 1.55, 0), WOOD, Enum.Material.WoodPlanks)
	solid("Back", Vector3.new(L, 1.6, 0.2), base * CFrame.new(0, 2.45, D / 2 - 0.1) * CFrame.Angles(math.rad(-10), 0, 0), WOOD, Enum.Material.WoodPlanks)
	for _, x in { -L / 2 + 0.3, L / 2 - 0.3 } do
		for _, z in { -D / 2 + 0.2, D / 2 - 0.2 } do
			solid("Leg", Vector3.new(0.25, 1.45, 0.25), base * CFrame.new(x, 0.72, z), dark, Enum.Material.Wood)
		end
	end
	if level >= 2 then -- comfier: cushions, armrests and a little side table with a plant
		for _, x in { -L / 4, L / 4 } do
			signPart(bench, "Cushion", Vector3.new(L / 2 - 0.25, 0.3, D - 0.2), base * CFrame.new(x, 1.82, -0.05), Color3.fromRGB(190, 60, 60), Enum.Material.Fabric)
		end
		for _, x in { -L / 2 - 0.1, L / 2 + 0.1 } do
			solid("Arm", Vector3.new(0.2, 0.7, D), base * CFrame.new(x, 2.0, 0), dark, Enum.Material.Wood)
		end
		local tableAt = base * CFrame.new(L / 2 + 1.1, 0, 0) -- door side (the bench turned 180°: its +X is the plot's -X)
		solid("SideTable", Vector3.new(1.2, 0.15, 1.2), tableAt * CFrame.new(0, 1.6, 0), dark, Enum.Material.Wood)
		solid("TableLeg", Vector3.new(0.25, 1.55, 0.25), tableAt * CFrame.new(0, 0.78, 0), dark, Enum.Material.Wood)
		signPart(bench, "Pot", Vector3.new(0.6, 0.55, 0.6), tableAt * CFrame.new(0, 1.95, 0), Color3.fromRGB(196, 110, 70), Enum.Material.SmoothPlastic)
		signPart(bench, "Plant", Vector3.new(0.9, 0.9, 0.9), tableAt * CFrame.new(0, 2.55, 0), Color3.fromRGB(80, 160, 80), Enum.Material.Grass, Enum.PartType.Ball)
	end
	-- Two seat markers (Sean, 2026-11-29): customers 3 and 4 in the till line sit here (CustomerNpcService). Invisible, on the
	-- seat's top surface, LookVector = the way a sitter faces (into the shop).
	local seatTop = if level >= 2 then 1.97 else 1.675
	for i, x in { -L / 4, L / 4 } do
		local marker = Instance.new("Part")
		marker.Name = "SeatSpot" .. i
		marker.Size = Vector3.new(0.4, 0.1, 0.4)
		marker.Transparency = 1
		marker.Anchored, marker.CanCollide, marker.CanQuery, marker.CanTouch = true, false, false, false
		marker.CFrame = base * CFrame.new(x, seatTop, -0.05) -- base's front (-Z) already faces into the shop (its back is at +Z)
		marker.Parent = bench
	end
	bench.Parent = plot
end

-- Rebuilds everything a plot shows from the owner's upgrades (nil = the empty "For Sale" look).
local function applySlots(plot: Model, upgrades: { [string]: number }?, decorHidden: { [string]: any }?)
	local displayCount, exhibitCount = slotCounts(upgrades)
	setSlots(plot:FindFirstChild("DisplaySlots"), displayCount)
	setShelves(plot:FindFirstChild("Shelves"), displayCount)
	setSlots(plot:FindFirstChild("ExhibitSlots"), exhibitCount)
	applyExpansions(plot, upgrades) -- rooms first: they bring their own Bench2 and decor models
	applyDecor(plot, upgrades, decorHidden)
	applySign(plot, (upgrades or {}).ShopSign or 0)
	applySignStand(plot, (upgrades or {}).ShopSign or 0)
	applyWaitingBench(plot, (upgrades or {}).WaitingBench or 0)
end

local function teleportToPlot(player: Player, plot: Model)
	local character = player.Character
	local spawnPart = plot:FindFirstChild("Spawn")
	if character == nil or spawnPart == nil or not spawnPart:IsA("BasePart") then
		return
	end
	-- The character may still be loading; give the root part a moment instead of failing silently.
	if character:WaitForChild("HumanoidRootPart", 5) == nil then
		return
	end
	if plotOf[player] ~= plot then
		return -- player left or was reassigned while we waited
	end
	MovementTelemetry.MarkDestination(character, spawnPart.Position + SPAWN_LIFT)
	character:PivotTo(spawnPart.CFrame + SPAWN_LIFT)
end

local function freePlot(): Model?
	for _, plot in plots do
		if ownerOf[plot] == nil then
			return plot
		end
	end
	return nil
end

local refreshHook: ((Player) -> ())? = nil

-- Gives the player the first free plot (does nothing if they already have one). Returns the plot or nil if full.
local function assignPlot(player: Player): Model?
	if plotOf[player] then
		return plotOf[player]
	end
	local plot = freePlot()
	if plot == nil then
		log.warn("no free plot for", player.Name, "- the server has more players than plots")
		return nil
	end

	plotOf[player] = plot
	ownerOf[plot] = player
	plot:SetAttribute("OwnerUserId", player.UserId)
	-- Streaming (perf plan 2.2): plots are PersistentPerPlayer, so the owner's own shop never streams out on
	-- them (client prompts/UI for the plot stay connected no matter how far they wander; everyone else gets Atomic).
	plot:AddPersistentPlayer(player)
	setSign(plot, player.DisplayName)
	applySlots(plot, DataService.GetValue(player, "upgrades"), DataService.GetValue(player, "decorHidden"))

	task.spawn(teleportToPlot, player, plot) -- own thread: it may wait for the character, and DataService calls us inline
	characterConnections[player] = player.CharacterAdded:Connect(function()
		teleportToPlot(player, plot) -- every respawn starts at the shop
	end)

	log.info(player.Name, "->", plot.Name)
	return plot
end

-- Resets the plot for the next owner.
local function releasePlot(player: Player)
	local plot = plotOf[player]
	if plot == nil then
		return
	end
	if characterConnections[player] then
		characterConnections[player]:Disconnect()
		characterConnections[player] = nil
	end
	plotOf[player] = nil
	ownerOf[plot] = nil
	plot:RemovePersistentPlayer(player) -- back to normal Atomic streaming for the leaving player
	plot:SetAttribute("OwnerUserId", nil)
	-- Shelves show their item through attributes (DisplayService.SyncSlots): clear them for the next owner.
	for _, folderName in { "DisplaySlots", "ExhibitSlots" } do
		local folder = plot:FindFirstChild(folderName)
		if folder then
			for _, slot in folder:GetChildren() do
				slot:SetAttribute("ItemId", nil)
				slot:SetAttribute("Golden", nil)
				slot:SetAttribute("Stars", nil)
			end
		end
	end
	setSign(plot, SIGN_FOR_SALE)
	applySlots(plot, nil)
	log.info(player.Name, "left", plot.Name)
end

-- ===== Public API for other services =====

function PlotService.GetPlot(player: Player): Model?
	return plotOf[player]
end

-- Call after a purchase changes what the plot shows: slot counts and decor (UpgradeService does this after a buy).
function PlotService.RefreshSlots(player: Player)
	local plot = plotOf[player]
	if plot then
		applySlots(plot, DataService.GetValue(player, "upgrades"), DataService.GetValue(player, "decorHidden"))
		if refreshHook then
			refreshHook(player) -- LayoutService puts the saved shelf layout back on top of the default spots
		end
	end
end

-- LayoutService registers here so a purchase never undoes a player's shop layout.
function PlotService.SetRefreshHook(hook: ((Player) -> ())?)
	refreshHook = hook
end

function PlotService.Init(services)
	DataService = services.DataService
	log.info("Init")
end

function PlotService.Start()
	local folder = workspace:FindFirstChild("Plots")
	if folder == nil then
		log.warn("Workspace.Plots is missing: nobody will get a plot")
	else
		for _, child in folder:GetChildren() do
			if child:IsA("Model") then
				table.insert(plots, child)
			end
		end
		-- Plot1, Plot2, ... Plot10 would sort wrong as text, so compare the number part.
		table.sort(plots, function(a, b)
			return (tonumber(a.Name:match("%d+")) or 0) < (tonumber(b.Name:match("%d+")) or 0)
		end)
		for _, plot in plots do
			setSign(plot, SIGN_FOR_SALE)
			applySlots(plot, nil)
			applyDeliveryArea(plot)
		end
	end

	DataService.OnPlayerLoaded(assignPlot)
	DataService.OnPlayerReleasing(releasePlot)
	-- Safety net: a player can leave between data loading and release callbacks.
	Players.PlayerRemoving:Connect(releasePlot)

	log.info(`Start, {#plots} plots found`)
end

return PlotService

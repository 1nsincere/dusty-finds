-- DisplayController.luau
-- Purpose: shelves and pedestals on the client. (1) Draws the item on every plot's occupied slot for everyone,
-- from the slot part's attributes (ItemId, Golden, Stars) that DisplayService sets on the server.
-- (2) In MY shop, adds a prompt to each unlocked EMPTY slot: "Place item" (opens the Inventory picker). Taking an item back
-- is in the Inventory (Take back, RequestRemoveFromSlot). The server checks everything (ownership, place, state, slot free/unlocked).
-- Owner: Dev 3 (Sean). Depends on: InventoryController (OpenPicker), UiTheme, Shared.Remotes,
-- Shared.Config.Items, Workspace.Plots (DisplaySlots/Slot<N>, ExhibitSlots/Exhibit<N>, attributes SlotIndex,
-- Enabled, ItemId, Golden, Stars; OwnerUserId on the plot), ReplicatedStorage.Assets.Items (real models, later).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local UiTheme = require(script.Parent.Parent:WaitForChild("UiTheme"))
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared:WaitForChild("Remotes"))
local DeclineConfirm = require(script.Parent.Parent:WaitForChild("DeclineConfirm"))
local Items = require(Shared:WaitForChild("Config"):WaitForChild("Items"))
local Skins = require(Shared:WaitForChild("Config"):WaitForChild("Skins"))
local ClientState = require(script.Parent.Parent:WaitForChild("ClientState"))
local ItemVfx = require(script.Parent.Parent:WaitForChild("ItemVfx")) -- ambient glow by rarity (Config.ItemVfx)
local SecretFx = require(script.Parent.Parent:WaitForChild("SecretFx")) -- texture ids for the Kitsune item blessing (2026-12-05)
local RunService = game:GetService("RunService")
local Mutations = require(Shared:WaitForChild("Config"):WaitForChild("Mutations")) -- the name prefix of a mutated item
local Formulas = require(Shared:WaitForChild("Formulas")) -- the item's value in the details card
local Economy = require(Shared:WaitForChild("Config"):WaitForChild("Economy"))
local UserInputService = game:GetService("UserInputService")
local GuiService = game:GetService("GuiService")
local Skins = require(Shared:WaitForChild("Config"):WaitForChild("Skins"))
local ClientState = require(script.Parent.Parent:WaitForChild("ClientState"))
local RunService = game:GetService("RunService")

local DisplayController = {}
local DEBUG = game:GetService("RunService"):IsStudio() -- logs only in Studio, silent in the live game

local PLACEHOLDER_SIZE = Vector3.new(1.2, 1.2, 1.2) -- until Dev 2's item models exist
local TAG_MAX_DISTANCE = 30 -- name tags only show when close, to keep the street readable
local TAG_WIDTH_STUDS = 2.15 -- slots are 2.5 studs apart: leaves a visible gap between neighbouring tags
local TAG_BACKGROUND = Color3.fromRGB(31, 45, 58) -- UI ink colour (same as window text)
local REMOVE_COOLDOWN = 1.5
-- Folder name in the plot -> the `kind` the server expects, and the words players see.
local KINDS = {
	DisplaySlots = { kind = "Display", label = "Shelf" },
	ExhibitSlots = { kind = "Exhibit", label = "Pedestal" },
}

local player = Players.LocalPlayer
local others = nil
local visualsFolder: Folder? = nil
local visuals: { [BasePart]: Instance } = {} -- [slot part] = the item drawn on it
local bases: { [BasePart]: CFrame } = {} -- [slot] = where its item sits when not floating (see Floating items below)
local floating: { [BasePart]: boolean } = {}
-- premium item effects (look.itemFx, Relic / Mythic): where each drawn item is, and the effect built on it (see Item effects below)
type FxSpot = { anchor: BasePart, centre: Vector3, size: Vector3, pad: CFrame }
local fxSpots: { [BasePart]: FxSpot } = {}
local infoSpots: { [BasePart]: { centre: Vector3, radius: number } } = {} -- [slot] = where its item is, for hover / tap
local itemFx: { [BasePart]: any } = {} -- [slot] = its ShowFx (see Item showcase below)
local removeCooldownUntil: { [BasePart]: number } = {}

local function log(...)
	if DEBUG then
		print("[DisplayController]", ...)
	end
end

local function starsText(stars: any): string
	local n = if type(stars) == "number" then math.clamp(math.floor(stars), 0, 3) else 0
	return string.rep("★", n) .. string.rep("☆", 3 - n)
end

local buildTag -- defined with the item details below (used by renderSlot)

-- ===== Visuals (every plot, everyone) =====

-- A real model from ReplicatedStorage.Assets.Items.<ItemId> if Dev 2 made one, else a rarity-colored block.
local function makeItemVisual(itemId: string, golden: boolean): (Instance, BasePart)
	local models = ReplicatedStorage:FindFirstChild("Assets") and ReplicatedStorage.Assets:FindFirstChild("Items")
	local template = models and models:FindFirstChild(itemId)
	if template and template:IsA("Model") then
		local model = template:Clone()
		-- Shelf items are restored: put each loose part in its socket, then drop the restoration helpers
		-- (dirt/rust decals, ghost sockets, tray decoys) so only the finished item shows.
		local sockets, loose = model:FindFirstChild("Sockets"), model:FindFirstChild("LooseParts")
		if sockets and loose then
			for _, piece in loose:GetChildren() do
				local socket = sockets:FindFirstChild(piece.Name)
				if socket and socket:IsA("BasePart") and piece:IsA("BasePart") then
					piece.CFrame = socket.CFrame
					piece.Parent = model
				end
			end
		end
		for _, helper in { "Sockets", "LooseParts", "DirtSpots", "RustSpots" } do
			local folder = model:FindFirstChild(helper)
			if folder then folder:Destroy() end
		end
		for _, part in model:GetDescendants() do
			if part:IsA("BasePart") then
				part.Anchored = true
				part.CanCollide = false
				part.CanQuery = false -- don't block clicks/prompts on the slot underneath
				part.CanTouch = false
			end
		end
		ItemVfx.Attach(model, itemId) -- Rare+ items shimmer; Legendary and up glow (nothing with Reduce effects)
		local primary = model.PrimaryPart or model:FindFirstChildWhichIsA("BasePart", true)
		return model, primary :: BasePart
	end
	local def = Items[itemId]
	local block = Instance.new("Part")
	block.Size = PLACEHOLDER_SIZE
	block.Anchored = true
	block.CanCollide = false
	block.CanQuery = false
	block.Material = if golden then Enum.Material.Neon else Enum.Material.SmoothPlastic
	block.Color = if golden then UiTheme.Golden else UiTheme.rarityColor(def and def.rarity)
	return block, block
end

local function dropItemFx(slot: BasePart)
	local fx = itemFx[slot]
	if fx then
		for _, inst in fx.parts do
			inst:Destroy()
		end
		itemFx[slot] = nil
	end
end

local function clearVisual(slot: BasePart)
	dropItemFx(slot)
	fxSpots[slot] = nil
	infoSpots[slot] = nil
	local old = visuals[slot]
	if old then
		old:Destroy()
		visuals[slot] = nil
		bases[slot] = nil
		floating[slot] = nil
	end
end

-- ===== Item styles (look.itemStyle, or look.floatItems = "float"; e.g. Sakura Starlight) =====
-- On a shelf or pedestal whose skin has an item style, the items on it move in that skin's own way (float, spin on a turntable,
-- hop in 8-bit steps, bob like a buoy...). It is only how the item is DRAWN on this screen (the real slot, price and selling are
-- unchanged). Off with Reduce effects. Every style stays within a few tenths of a stud sideways so items never touch.
local FLOAT_LIFT = 0.6 -- studs above the pad
local FLOAT_BOB = 0.16
local plotFloats: { [Instance]: { at: number, Display: string?, Exhibit: string?, DisplaySkin: any?, ExhibitSkin: any? } } = {}

-- where an item sits relative to its pad at time `now` (seed = a per-slot offset so neighbours don't move in step)
local STYLES: { [string]: (now: number, seed: number) -> CFrame } = {
	-- Galleon Trade (2026-12-04): afloat on a calm sea, a slow pitch and roll and a gentle swell
	ship = function(now, seed)
		local t = now + seed
		return CFrame.new(0, 0.35 + 0.08 * math.sin(t * 0.9), 0) * CFrame.Angles(0.09 * math.sin(t * 0.7), 0, 0.12 * math.sin(t * 0.55 + 1))
	end,
	-- Perlas ng Silangan: rises slowly out of the shell, turns once round at the top, sinks back, again
	pearl = function(now, seed)
		local t = ((now + seed) % 9) / 9
		local up = math.sin(t * math.pi) -- 0 -> 1 -> 0
		local ease = up * up * (3 - 2 * up)
		return CFrame.new(0, 0.1 + 0.85 * ease, 0) * CFrame.Angles(0, (now + seed) * 0.25 + ease * math.pi * 2, 0)
	end,
	-- Bakunawa Eclipse: hangs in front of the moon, turning very slowly with a slight serpent sway
	eclipse = function(now, seed)
		local t = now + seed
		return CFrame.new(0.06 * math.sin(t * 0.8), 0.9 + 0.05 * math.sin(t * 1.3), 0) * CFrame.Angles(0, t * 0.18, 0.06 * math.sin(t * 0.8))
	end,
	-- Kitsune Shrine (2026-12-05): sits low and still like a fox watching, then a quick playful pounce (a hop and a half turn)
	pounce = function(now, seed)
		local t = ((now + seed) % 7) / 7
		local hop = if t > 0.8 then math.sin((t - 0.8) / 0.2 * math.pi) else 0
		local turn = if t > 0.8 then (t - 0.8) / 0.2 * math.pi else 0
		return CFrame.new(0, 0.25 + 0.55 * hop + 0.03 * math.sin((now + seed) * 2), 0) * CFrame.Angles(0, (math.floor((now + seed) / 7) % 2) * math.pi + turn, 0.08 * hop)
	end,
	-- Sakura: lifts off and hovers, a slow bob and a gentle sway
	float = function(now, seed)
		return CFrame.new(0, FLOAT_LIFT + FLOAT_BOB * math.sin(now * 1.15 + seed), 0) * CFrame.Angles(0, 0.22 * math.sin(now * 0.55 + seed), 0)
	end,
	-- Cosmic: zero gravity, floating higher and slowly tumbling round
	zerog = function(now, seed)
		local t = now + seed
		return CFrame.new(0, 0.85 + 0.2 * math.sin(t * 0.8), 0)
			* CFrame.Angles(0.18 * math.sin(t * 0.6), t * 0.35, 0.18 * math.cos(t * 0.5))
	end,
	-- Celestial: rises up as if lifted by light, turning slowly all the way round
	ascend = function(now, seed)
		local t = now + seed
		return CFrame.new(0, 0.75 + 0.12 * math.sin(t * 0.7), 0) * CFrame.Angles(0, t * 0.3, 0)
	end,
	-- Gilded: a jeweller's turntable, the item stays on the pad and turns round slowly
	turntable = function(now, seed)
		return CFrame.new(0, 0.05, 0) * CFrame.Angles(0, (now + seed) * 0.5, 0)
	end,
	-- Runic: held up by a spell, it turns a quarter, then stops, then turns again (a ratchet), with a faint shiver
	rune = function(now, seed)
		local t = (now + seed) / 2.2
		local k = math.floor(t)
		local f = math.clamp((t - k) * 3, 0, 1) -- turn in the first third of each beat, then rest
		local ease = f * f * (3 - 2 * f)
		local shiver = 0.015 * math.sin(now * 40 + seed)
		return CFrame.new(shiver, 0.65 + 0.06 * math.sin(now * 2 + seed), 0) * CFrame.Angles(0, (k + ease) * math.pi / 2, 0)
	end,
	-- Machuca: a showroom swivel, turning left and right on the pad
	swivel = function(now, seed)
		return CFrame.new(0, 0.03, 0) * CFrame.Angles(0, 0.7 * math.sin((now + seed) * 0.6), 0)
	end,
	-- Arcade: hops up and down in 8-bit steps (time and height snapped)
	pixel = function(now, seed)
		local t = math.floor((now + seed) / 0.1) * 0.1
		local h = math.abs(math.sin(t * 2.4)) * 0.5
		return CFrame.new(0, math.floor(h / 0.1) * 0.1, 0)
	end,
	-- Cabin: rocks gently back and forth, like a rocking chair by the fire
	rock = function(now, seed)
		return CFrame.Angles(0, 0, 0.09 * math.sin((now + seed) * 1.1))
	end,
	-- Pasko: hangs in the air like a parol ornament, swinging a little and turning
	ornament = function(now, seed)
		local t = now + seed
		return CFrame.new(0, 0.5, 0) * CFrame.Angles(0.1 * math.sin(t * 1.3), t * 0.4, 0.1 * math.cos(t * 1.3))
	end,
	-- Beach: bobs like a buoy on the waves, rolling side to side
	buoy = function(now, seed)
		local t = now + seed
		return CFrame.new(0, 0.18 + 0.12 * math.sin(t * 1.4), 0) * CFrame.Angles(0.08 * math.sin(t * 1.1), 0, 0.1 * math.sin(t * 0.9 + 1))
	end,
	-- Banig: sways side to side, like a mat being woven
	weave = function(now, seed)
		local t = now + seed
		return CFrame.new(0.18 * math.sin(t * 0.9), 0.05, 0) * CFrame.Angles(0, 0.15 * math.sin(t * 0.9 + 0.8), 0)
	end,
	-- Spooky: haunted, it floats and wobbles, and every few seconds it shivers
	haunt = function(now, seed)
		local t = now + seed
		local jolt = if (t % 5) < 0.4 then 0.05 * math.sin(now * 55) else 0
		return CFrame.new(jolt, 0.55 + 0.12 * math.sin(t * 1.7), 0) * CFrame.Angles(0.1 * math.sin(t * 1.3), 0.2 * math.sin(t * 0.7), jolt * 2)
	end,
	-- Winter: skates a tiny circle on the ice while spinning
	skate = function(now, seed)
		local t = now + seed
		return CFrame.new(0.15 * math.cos(t * 0.9), 0.08, 0.15 * math.sin(t * 0.9)) * CFrame.Angles(0, t * 1.2, 0)
	end,
}

local function styleOf(skin: any): string?
	local look = skin and skin.look
	if look == nil then
		return nil
	end
	if type(look.itemStyle) == "string" and STYLES[look.itemStyle] then
		return look.itemStyle
	end
	return if look.floatItems then "float" else nil
end

local function plotOfSlot(slot: Instance): Instance?
	local plots = workspace:FindFirstChild("Plots")
	local node: Instance? = slot.Parent
	while node and node.Parent ~= plots do
		node = node.Parent
	end
	return node
end

-- Which item style does this plot's shelf / pedestal skin have (nil = none)? Rescanned every 2 s (skins change rarely).
local function floatsOn(slot: BasePart): string?
	local plot = plotOfSlot(slot)
	if plot == nil or slot.Parent == nil then
		return nil
	end
	local entry = plotFloats[plot]
	local now = os.clock()
	if entry == nil or now - entry.at > 2 then
		entry = { at = now, Display = nil, Exhibit = nil }
		-- only the shelf pieces and pedestals carry the skin (SkinModelController hooks the same two folders); scanning the
		-- whole plot every 2 s was a small hitch on phones
		local pieces = {}
		for _, name in { "Shelves", "ExhibitSlots" } do
			local f = plot:FindFirstChild(name)
			if f then
				for _, c in f:GetChildren() do
					table.insert(pieces, c)
				end
			end
		end
		for _, d in pieces do
			local id = d:GetAttribute("Skin") or d:GetAttribute("SkinId")
			local skin = if type(id) == "string" then Skins.BY_ID[id] else nil
			local style = styleOf(skin)
			if style then
				if skin.kind == "Shelf" then
					entry.Display = style
				elseif skin.kind == "Pedestal" then
					entry.Exhibit = style
				end
			end
			if skin and skin.look.itemFx then
				if skin.kind == "Shelf" then
					entry.DisplaySkin = skin
				elseif skin.kind == "Pedestal" then
					entry.ExhibitSkin = skin
				end
			end
		end
		plotFloats[plot] = entry
	end
	return if slot.Parent.Name == "DisplaySlots" then entry.Display elseif slot.Parent.Name == "ExhibitSlots" then entry.Exhibit else nil
end

-- The premium item effect of this slot's skin (look.itemFx), or nil. Uses the same 2 s cache as floatsOn.
local function itemFxOf(slot: BasePart): any?
	floatsOn(slot) -- refreshes the plot's cache entry
	local plot = plotOfSlot(slot)
	local entry = plot and plotFloats[plot]
	if entry == nil or slot.Parent == nil then
		return nil
	end
	local skin = if slot.Parent.Name == "DisplaySlots" then entry.DisplaySkin elseif slot.Parent.Name == "ExhibitSlots" then entry.ExhibitSkin else nil
	return skin and skin.look.itemFx
end

-- ===== Item showcase (look.itemFx: Relic / Mythic skins; redone 2026-12-04, Ace: "make it wow, the old one was annoying") =====
-- ONE calm signature effect per set, built around the item instead of a pile of beams, halos and particles:
--   runes  (Runic, Relic)    "Rune Seal": a violet arcane circle turning slowly under the item, its ring breathing
--   stars  (Cosmic, Mythic)  "Event Horizon": a tilted nebula ring orbiting the item, a comet bead running round it with a trail
--   petals (Sakura, Mythic)  "Hanami Bloom": a glowing five-petal flower opening and closing under the item, one petal falling now and then
-- Plus a soft light on the item. Built only on the ITEM_FX_MAX nearest items within ITEM_FX_STUDS (phones), off with Reduce
-- effects; moved in animateItemFx (a few CFrame writes per item, no re-layout).
local ITEM_FX_MAX = 12
local ITEM_FX_STUDS = 45
local PETAL = "rbxassetid://92667698474654" -- the sakura petal (same as SkinModelController)

type ShowFx = { kind: string, parts: { Instance }, anchor: BasePart, offset: Vector3, pad: CFrame, seed: number,
	disc: BasePart?, ring: BasePart?, bead: BasePart?, radius: number, petals: { Frame }?,
	beads: { BasePart }?, moon: BasePart?, shadow: Frame?, corona: Frame?,
	burst: ParticleEmitter?, flashCycle: number?, -- Kitsune "kyubi" below
	tailRoot: BasePart?, tailK: number?, tails: { { a0: Attachment, a1: Attachment, beams: { Beam }, w: { number } } }?,
	fire: ParticleEmitter?, ringImage: ImageLabel? }

local function flatDisc(name: string, size: number): (Part, SurfaceGui)
	local d = Instance.new("Part")
	d.Name = name
	d.Size = Vector3.new(size, 0.05, size)
	d.Transparency = 1
	d.Anchored = true
	d.CanCollide = false
	d.CanQuery = false
	d.CanTouch = false
	d.CastShadow = false
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Top
	gui.CanvasSize = Vector2.new(512, 512)
	gui.LightInfluence = 0
	gui.Brightness = 2.4
	gui.Adornee = d
	gui.Parent = d
	d.Parent = visualsFolder
	return d, gui
end

local function guiRing(gui: Instance, inset: number, thickness: number, color: Color3, transparency: number, square: boolean?, rotation: number?): UIStroke
	local f = Instance.new("Frame")
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.Position = UDim2.fromScale(0.5, 0.5)
	f.Size = UDim2.new(1, -inset * 2, 1, -inset * 2)
	f.Rotation = rotation or 0
	f.BackgroundTransparency = 1
	f.Parent = gui
	if not square then
		local round = Instance.new("UICorner")
		round.CornerRadius = UDim.new(0.5, 0)
		round.Parent = f
	end
	local st = Instance.new("UIStroke")
	st.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	st.Thickness = thickness
	st.Color = color
	st.Transparency = transparency
	st.Parent = f
	return st
end

local function guiDot(gui: Instance, size: UDim2, pos: UDim2, rotation: number, color: Color3, transparency: number, round: boolean?): Frame
	local f = Instance.new("Frame")
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.Size = size
	f.Position = pos
	f.Rotation = rotation
	f.BackgroundColor3 = color
	f.BackgroundTransparency = transparency
	f.BorderSizePixel = 0
	f.Parent = gui
	if round then
		local c = Instance.new("UICorner")
		c.CornerRadius = UDim.new(0.5, 0)
		c.Parent = f
	end
	return f
end

local function buildItemFx(slot: BasePart, fx: any): ShowFx?
	local spot = fxSpots[slot]
	if spot == nil or spot.anchor.Parent == nil then
		return nil
	end
	local width = math.clamp(math.max(spot.size.X, spot.size.Z), 0.8, 2.6)
	local padSize = math.clamp(math.min(slot.Size.X, slot.Size.Z), 1.2, 3.2) -- the seal / bloom stay on the pad, not hanging in the air
	local color, light = fx.color, fx.light or fx.color
	local made: { Instance } = {}
	-- the surface you SEE under the item: a skin model (SkinModelController: SkinModels.Skin_<slot path>) can sit above the slot
	-- block (Sakura's cap). Its parts don't take raycasts, so take the top of its widest part that covers the pad centre.
	local pad = spot.pad
	local skins = workspace:FindFirstChild("SkinModels")
	local model = skins and skins:FindFirstChild("Skin_" .. string.gsub(slot:GetFullName(), "%.", "_"))
	if model then
		local best, bestWidth, bestArea = nil, padSize, padSize * padSize * 0.4
		for _, part in model:GetDescendants() do
			if part:IsA("BasePart") then
				local rel = part.CFrame:PointToObjectSpace(pad.Position)
				local half = part.Size / 2
				local area = part.Size.X * part.Size.Z
				if part.Size.Y >= 0.3 and math.abs(rel.X) <= half.X and math.abs(rel.Z) <= half.Z and area >= bestArea then -- thin rims float
					local top = part.Position.Y + half.Y
					if best == nil or top > best then
						best = top
						bestWidth = math.min(part.Size.X, part.Size.Z)
					end
				end
			end
		end
		if best and best > pad.Position.Y - 0.5 and best < spot.centre.Y then
			pad = CFrame.new(pad.Position.X, best, pad.Position.Z)
			padSize = math.min(padSize, bestWidth) -- and no wider than that surface
		end
	end
	local show: ShowFx = { kind = fx.kind, parts = made, anchor = spot.anchor, offset = spot.centre - spot.anchor.Position,
		pad = pad, seed = (slot.Position.X * 7 + slot.Position.Z * 13) % 10, radius = 0 }
	-- the soft light on the item
	local core = Instance.new("Attachment")
	core.Name = "ItemFxCore"
	core.Parent = spot.anchor
	core.WorldPosition = spot.centre
	table.insert(made, core)
	local glow = Instance.new("PointLight")
	glow.Color = light
	glow.Range = 5
	glow.Brightness = 0.9
	glow.Shadows = false
	glow.Parent = core
	if fx.kind == "runes" then
		local size = padSize * 1.08
		local disc, gui = flatDisc("RuneSeal", size)
		gui.Brightness = 3.5
		local pool = guiDot(gui, UDim2.fromScale(0.96, 0.96), UDim2.fromScale(0.5, 0.5), 0, color, 0.62, true) -- a glowing pool under the lines
		local poolFade = Instance.new("UIGradient")
		poolFade.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.5), NumberSequenceKeypoint.new(0.5, 0), NumberSequenceKeypoint.new(1, 0.5) })
		poolFade.Parent = pool
		guiRing(gui, 10, 16, color, 0)
		guiRing(gui, 22, 4, Color3.new(1, 1, 1), 0.2)
		guiRing(gui, 70, 6, color, 0.2)
		guiRing(gui, 128, 9, light, 0, true, 0)
		guiRing(gui, 128, 9, light, 0, true, 45)
		for i = 0, 11 do -- rune marks between the rings: bars and diamonds in turn
			local ang = math.rad(i * 30 + 15)
			local pos = UDim2.fromScale(0.5 + 0.41 * math.sin(ang), 0.5 - 0.41 * math.cos(ang))
			if i % 2 == 0 then
				guiDot(gui, UDim2.fromOffset(14, 40), pos, i * 30 + 15, Color3.new(1, 1, 1), 0)
			else
				guiDot(gui, UDim2.fromOffset(24, 24), pos, 45, Color3.new(1, 1, 1), 0)
			end
		end
		guiDot(gui, UDim2.fromOffset(46, 46), UDim2.fromScale(0.5, 0.5), 45, Color3.new(1, 1, 1), 0.2)
		table.insert(made, disc)
		show.disc = disc
	elseif fx.kind == "stars" then
		local size = width * 1.7 + 0.8
		local ring, gui = flatDisc("HorizonRing", size)
		gui.Face = Enum.NormalId.Top
		local st = guiRing(gui, 14, 24, Color3.new(1, 1, 1), 0)
		local tint = Instance.new("UIGradient") -- the nebula colours run round the ring as it turns
		tint.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 140, 220)),
			ColorSequenceKeypoint.new(0.35, Color3.fromRGB(150, 120, 255)),
			ColorSequenceKeypoint.new(0.65, Color3.fromRGB(140, 232, 232)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 140, 220)),
		})
		tint.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.5, 0.3), NumberSequenceKeypoint.new(1, 0) })
		tint.Parent = st
		guiRing(gui, 40, 2, Color3.fromRGB(255, 242, 204), 0.55)
		-- the second face so the ring shows from below too
		local under = gui:Clone()
		under.Face = Enum.NormalId.Bottom
		under.Parent = ring
		table.insert(made, ring)
		show.ring = ring
		show.radius = size / 2 - size * 26 / 512
		local bead = Instance.new("Part")
		bead.Name = "HorizonBead"
		bead.Shape = Enum.PartType.Ball
		bead.Size = Vector3.new(0.26, 0.26, 0.26)
		bead.Material = Enum.Material.Neon
		bead.Color = Color3.fromRGB(255, 250, 235)
		bead.Anchored = true
		bead.CanCollide = false
		bead.CanQuery = false
		bead.CanTouch = false
		bead.CastShadow = false
		local a0 = Instance.new("Attachment")
		a0.Position = Vector3.new(0, 0.07, 0)
		a0.Parent = bead
		local a1 = Instance.new("Attachment")
		a1.Position = Vector3.new(0, -0.07, 0)
		a1.Parent = bead
		local trail = Instance.new("Trail")
		trail.Attachment0, trail.Attachment1 = a0, a1
		trail.Lifetime = 0.45
		trail.LightEmission = 1
		trail.LightInfluence = 0
		trail.FaceCamera = true
		trail.Color = ColorSequence.new(Color3.fromRGB(255, 242, 204), Color3.fromRGB(150, 120, 255))
		trail.Transparency = NumberSequence.new(0, 1)
		trail.WidthScale = NumberSequence.new(1, 0)
		trail.Parent = bead
		bead.Parent = visualsFolder
		table.insert(made, bead)
		show.bead = bead
	elseif fx.kind == "compass" then
		-- Galleon: a gold compass rose inlaid on the pad, turning slowly like a ship's compass card, an amber lantern glow
		local size = padSize * 1.04
		local disc, gui = flatDisc("CompassRose", size)
		gui.Brightness = 1.6
		local gold, ivory = Color3.fromRGB(240, 196, 92), Color3.fromRGB(246, 236, 210)
		guiDot(gui, UDim2.fromScale(0.94, 0.94), UDim2.fromScale(0.5, 0.5), 0, Color3.fromRGB(30, 42, 74), 0.25, true)
		guiRing(gui, 12, 10, gold, 0)
		guiRing(gui, 40, 3, gold, 0.3)
		for i = 0, 7 do -- the 8 points: long N / E / S / W, short diagonals
			local long = i % 2 == 0
			local ang = math.rad(i * 45)
			local len = if long then 0.36 else 0.22
			guiDot(gui, UDim2.fromScale(if long then 0.07 else 0.05, len), UDim2.fromScale(0.5 + math.sin(ang) * len / 2, 0.5 - math.cos(ang) * len / 2),
				i * 45, if i == 0 then Color3.fromRGB(220, 70, 50) else gold, 0)
		end
		guiDot(gui, UDim2.fromScale(0.14, 0.14), UDim2.fromScale(0.5, 0.5), 0, ivory, 0, true)
		table.insert(made, disc)
		show.disc = disc
	elseif fx.kind == "pearl" then
		-- Perlas: a ring of pearls circling the item like a necklace in the water, a moonlit sheen, a pearl bubble now and then
		local beads = {}
		for i = 1, 10 do
			local b = Instance.new("Part")
			b.Name = "PearlBead"
			b.Shape = Enum.PartType.Ball
			b.Size = Vector3.new(0.2, 0.2, 0.2)
			b.Material = Enum.Material.SmoothPlastic
			b.Reflectance = 0.35
			b.Color = if i % 5 == 0 then Color3.fromRGB(255, 214, 230) else Color3.fromRGB(252, 250, 255)
			b.Anchored = true
			b.CanCollide = false
			b.CanQuery = false
			b.CanTouch = false
			b.CastShadow = false
			b.Parent = visualsFolder
			table.insert(made, b)
			table.insert(beads, b)
		end
		show.beads = beads
		show.radius = width * 0.75 + 0.35
		local e = Instance.new("ParticleEmitter")
		e.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		e.Rate = 1.2
		e.Lifetime = NumberRange.new(1.6, 2.4)
		e.Speed = NumberRange.new(0.5, 0.9)
		e.EmissionDirection = Enum.NormalId.Top
		e.SpreadAngle = Vector2.new(25, 25)
		e.Color = ColorSequence.new(Color3.fromRGB(255, 255, 255), Color3.fromRGB(200, 236, 255))
		e.LightEmission = 0.5
		e.Size = NumberSequence.new(0.22, 0.08)
		e.Transparency = NumberSequence.new(0.1, 1)
		e.Parent = core
	elseif fx.kind == "kyubi" then
		-- Kitsune Shrine (Sean 2026-12-06: "a nine-tails aura of the items ... make it red then add tails"; it replaced a torii per
		-- item, which Sean didn't like): the item burns with its own CRIMSON fox fire, so it stands apart from the piece's blue
		-- aura: nine red fox-fire tails fanning out behind it (always behind it as you look, gold-hot cores), red flames licking
		-- up round its base, a crimson glow ring on the pad; every 6 s the tails flare and a burst of embers flies off.
		local CRIMSON, RED, EMBER, GOLD = Color3.fromRGB(230, 20, 30), Color3.fromRGB(255, 52, 36), Color3.fromRGB(255, 140, 50), Color3.fromRGB(255, 220, 130)
		local itemH = math.clamp(spot.size.Y, 0.6, 3.5)
		local k = math.clamp((width * 0.75 + itemH * 0.5 + 0.9) / 4, 0.45, 0.95) -- tail scale: 1 = a 4-stud tail (2026-12-06: bigger, they read as a small smudge)
		show.radius = width / 2
		show.tailK = k
		local root = Instance.new("Part")
		root.Name = "KyubiTails"
		root.Size = Vector3.new(0.1, 0.1, 0.1)
		root.Transparency = 1
		root.Anchored = true
		root.CanCollide = false
		root.CanQuery = false
		root.CanTouch = false
		root.CastShadow = false
		root.Parent = visualsFolder
		table.insert(made, root)
		local tails = {}
		for i = 1, 9 do
			local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
			a0.Parent, a1.Parent = root, root
			local beams, widths = {}, {}
			for layer = 1, 2 do
				local hot = layer == 2
				local bm = Instance.new("Beam")
				bm.Attachment0, bm.Attachment1 = a0, a1
				bm.Texture = SecretFx.TEX.ray
				bm.TextureMode = Enum.TextureMode.Stretch
				bm.FaceCamera = true
				bm.Segments = 10
				bm.LightEmission = 1
				bm.LightInfluence = 0
				bm.Width0 = (if hot then 0.14 else 0.4) * k
				bm.Width1 = (if hot then 0.55 else 1.45) * k
				bm.Color = if hot then ColorSequence.new(GOLD, EMBER) else ColorSequence.new({ ColorSequenceKeypoint.new(0, CRIMSON), ColorSequenceKeypoint.new(0.55, RED), ColorSequenceKeypoint.new(1, EMBER) })
				bm.Transparency = if hot
					then NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.6), NumberSequenceKeypoint.new(0.5, 0.3), NumberSequenceKeypoint.new(1, 0.75) })
					else NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.3), NumberSequenceKeypoint.new(0.5, 0.05), NumberSequenceKeypoint.new(1, 0.45) })
				bm.ZOffset = if hot then 0.05 else 0
				bm.Parent = root
				table.insert(beams, bm)
				table.insert(widths, bm.Width0)
				table.insert(widths, bm.Width1)
			end
			table.insert(tails, { a0 = a0, a1 = a1, beams = beams, w = widths })
		end
		show.tailRoot, show.tails = root, tails
		-- the fire aura: a flat bed the size of the item's footprint, red flames rising off it round the item
		local bed = Instance.new("Part")
		bed.Name = "KyubiFire"
		bed.Size = Vector3.new(width * 0.9, 0.1, width * 0.9)
		bed.Transparency = 1
		bed.Anchored = true
		bed.CanCollide = false
		bed.CanQuery = false
		bed.CanTouch = false
		bed.CastShadow = false
		bed.CFrame = CFrame.new(pad.Position + Vector3.new(0, 0.1, 0))
		bed.Parent = visualsFolder
		table.insert(made, bed)
		local fire = Instance.new("ParticleEmitter")
		fire.Texture = SecretFx.TEX.ember
		fire.Shape = Enum.ParticleEmitterShape.Box
		fire.EmissionDirection = Enum.NormalId.Top
		fire.Rate = 16
		fire.Lifetime = NumberRange.new(0.6, 1.1)
		fire.Speed = NumberRange.new(1.2, 2.4)
		fire.SpreadAngle = Vector2.new(8, 8)
		fire.Drag = 1
		fire.LightEmission = 1
		fire.LightInfluence = 0
		fire.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.32 * k + 0.12), NumberSequenceKeypoint.new(0.4, 0.42 * k + 0.15), NumberSequenceKeypoint.new(1, 0) })
		fire.Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, GOLD), ColorSequenceKeypoint.new(0.3, EMBER), ColorSequenceKeypoint.new(0.7, RED), ColorSequenceKeypoint.new(1, CRIMSON) })
		fire.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.6), NumberSequenceKeypoint.new(0.2, 0.15), NumberSequenceKeypoint.new(1, 1) })
		fire.Parent = bed
		show.fire = fire
		local burst = Instance.new("ParticleEmitter") -- the flare's embers
		burst.Texture = SecretFx.TEX.ember
		burst.Rate = 0
		burst.Lifetime = NumberRange.new(0.8, 1.4)
		burst.Speed = NumberRange.new(2, 4)
		burst.SpreadAngle = Vector2.new(70, 70)
		burst.EmissionDirection = Enum.NormalId.Top
		burst.Acceleration = Vector3.new(0, 1.5, 0)
		burst.Drag = 2
		burst.LightEmission = 1
		burst.LightInfluence = 0
		burst.Size = NumberSequence.new(0.18, 0)
		burst.Color = ColorSequence.new(GOLD, RED)
		burst.Transparency = NumberSequence.new(0, 1)
		burst.Parent = bed
		show.burst = burst
		-- a crimson glow ring on the pad
		local ringSize = math.min(padSize * 1.05, width + 0.9)
		local disc, gui = flatDisc("KyubiRing", ringSize)
		gui.Brightness = 1.8
		table.insert(made, disc)
		local ring = Instance.new("ImageLabel")
		ring.Size = UDim2.fromScale(1, 1)
		ring.BackgroundTransparency = 1
		ring.Image = SecretFx.TEX.corona
		ring.ImageColor3 = RED
		ring.ImageTransparency = 0.2
		ring.Parent = gui
		show.disc, show.ringImage = disc, ring
	elseif fx.kind == "eclipse" then
		-- Bakunawa: the blood moon hangs behind the item (always facing you); the serpent's shadow slides over it and back
		local board = Instance.new("BillboardGui")
		board.Name = "EclipseMoon"
		board.Size = UDim2.fromScale(width * 1.5 + 0.8, width * 1.5 + 0.8)
		board.LightInfluence = 0
		board.Brightness = 1.4
		board.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
		local holder = Instance.new("Part") -- the board's anchor, just behind the item
		holder.Name = "EclipseAnchor"
		holder.Size = Vector3.new(0.1, 0.1, 0.1)
		holder.Transparency = 1
		holder.Anchored = true
		holder.CanCollide = false
		holder.CanQuery = false
		holder.CanTouch = false
		holder.Parent = visualsFolder
		board.Adornee = holder
		board.Parent = holder
		local function circle(scale: number, color: Color3, transparency: number, z: number): Frame
			local f = Instance.new("Frame")
			f.AnchorPoint = Vector2.new(0.5, 0.5)
			f.Position = UDim2.fromScale(0.5, 0.5)
			f.Size = UDim2.fromScale(scale, scale)
			f.BackgroundColor3 = color
			f.BackgroundTransparency = transparency
			f.BorderSizePixel = 0
			f.ZIndex = z
			local r = Instance.new("UICorner")
			r.CornerRadius = UDim.new(0.5, 0)
			r.Parent = f
			f.Parent = board
			return f
		end
		local corona = circle(1, Color3.fromRGB(255, 60, 40), 0.45, 1)
		local glowFade = Instance.new("UIGradient")
		glowFade.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.6), NumberSequenceKeypoint.new(0.5, 0), NumberSequenceKeypoint.new(1, 0.6) })
		glowFade.Parent = corona
		circle(0.8, Color3.fromRGB(255, 232, 184), 0, 2)
		local shadow = circle(0.8, Color3.fromRGB(14, 10, 16), 0, 3)
		local ringF = circle(0.86, Color3.new(1, 1, 1), 1, 4)
		local ringStroke = Instance.new("UIStroke")
		ringStroke.Color = Color3.fromRGB(226, 176, 74)
		ringStroke.Thickness = 2
		ringStroke.Parent = ringF
		table.insert(made, holder)
		show.moon = holder
		show.shadow = shadow
		show.corona = corona
	else -- petals
		local size = padSize * 1.0
		local disc, gui = flatDisc("HanamiBloom", size)
		gui.Brightness = 1.15 -- brighter washes pink to white on Sakura's white cap
		local deep = Color3.fromRGB(236, 72, 150)
		local petals = {}
		for i = 0, 4 do
			local ang = math.rad(i * 72)
			local pf = guiDot(gui, UDim2.fromScale(0.3, 0.5), UDim2.fromScale(0.5 + 0.24 * math.sin(ang), 0.5 - 0.24 * math.cos(ang)), i * 72, deep, 0.1, true)
			local shade = Instance.new("UIGradient") -- deep pink at the heart, pale at the tips
			shade.Rotation = 90
			shade.Color = ColorSequence.new(Color3.fromRGB(255, 190, 220), deep)
			shade.Parent = pf
			table.insert(petals, pf)
		end
		guiDot(gui, UDim2.fromScale(0.16, 0.16), UDim2.fromScale(0.5, 0.5), 0, Color3.fromRGB(255, 196, 70), 0, true)
		guiRing(gui, 6, 5, deep, 0.35)
		table.insert(made, disc)
		show.disc = disc
		show.petals = petals
		local e = Instance.new("ParticleEmitter") -- one petal falling now and then
		e.Texture = PETAL
		e.Rate = 0.7
		e.Lifetime = NumberRange.new(2.2, 3)
		e.Speed = NumberRange.new(0.1, 0.3)
		e.SpreadAngle = Vector2.new(180, 180)
		e.Acceleration = Vector3.new(0, -0.5, 0)
		e.RotSpeed = NumberRange.new(-90, 90)
		e.Rotation = NumberRange.new(0, 360)
		e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.15, 0.28), NumberSequenceKeypoint.new(1, 0.22) })
		e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.15, 0.1), NumberSequenceKeypoint.new(1, 1) })
		e.LightInfluence = 0.5
		e.Parent = core
	end
	return show
end

-- Every frame, for the few items that have a showcase: turn the seal / bloom, orbit the ring and its comet with the item.
local function animateItemFx(now: number)
	for _, show in itemFx do
		if show.anchor.Parent == nil then
			continue
		end
		local t = now + show.seed
		local centre = show.anchor.Position + show.offset
		local padAt = show.pad.Position + Vector3.new(0, 0.07, 0)
		if show.kind == "runes" and show.disc then
			show.disc.CFrame = CFrame.new(padAt) * CFrame.Angles(0, t * 0.35, 0)
		elseif show.kind == "stars" and show.ring then
			local tilt = CFrame.new(centre) * CFrame.Angles(0, t * 0.25, 0) * CFrame.Angles(math.rad(22), 0, 0)
			show.ring.CFrame = tilt * CFrame.Angles(0, t * 0.6, 0)
			if show.bead then
				show.bead.CFrame = tilt * CFrame.Angles(0, -t * 2.2, 0) * CFrame.new(show.radius, 0, 0)
			end
		elseif show.kind == "compass" and show.disc then
			-- a compass card settles back and forth round north
			show.disc.CFrame = CFrame.new(padAt) * CFrame.Angles(0, 0.5 * math.sin(t * 0.4) + 0.15 * math.sin(t * 1.3), 0)
		elseif show.kind == "pearl" and show.beads then
			local n = #show.beads
			for i, b in show.beads do
				local a = t * 0.5 + (i - 1) * (math.pi * 2 / n)
				local y = 0.15 * math.sin(a * 2 + t)
				b.CFrame = CFrame.new(centre + Vector3.new(math.cos(a) * show.radius, y, math.sin(a) * show.radius))
			end
		elseif show.kind == "kyubi" and show.tailRoot and show.tails then
			local PERIOD, FLASH = 6, 1.2
			local phase = t % PERIOD
			local flash = if phase < FLASH then math.sin(phase / FLASH * math.pi) else 0
			local cycle = math.floor(t / PERIOD)
			if cycle ~= show.flashCycle then
				if show.flashCycle ~= nil and show.burst then
					show.burst:Emit(14)
				end
				show.flashCycle = cycle
			end
			-- the fan sits just behind the item as seen from the camera, its root low on the item, facing the camera
			local cam = workspace.CurrentCamera
			local away = if cam then centre - cam.CFrame.Position else Vector3.new(0, 0, 1)
			away = Vector3.new(away.X, 0, away.Z)
			away = if away.Magnitude > 0.01 then away.Unit else Vector3.new(0, 0, 1)
			local rootAt = centre + away * (show.radius * 0.6 + 0.15) - Vector3.new(0, (centre.Y - padAt.Y) * 0.45, 0)
			show.tailRoot.CFrame = CFrame.lookAt(rootAt, rootAt - away)
			local k = show.tailK or 0.5
			for i, tail in show.tails do
				local f = (i - 1) / 8 * 2 - 1
				local ang = math.rad(74 * f) + 0.1 * math.sin(t * 1.3 + i * 0.8)
				local curl = 0.55 * f + 0.25 * math.sin(t * 0.9 + i * 1.3)
				local len = (4.0 - 0.9 * math.abs(f)) * k * (1 + 0.07 * math.sin(t * 2 + i) + 0.22 * flash)
				local dir0 = Vector3.new(math.sin(ang), math.cos(ang), 0)
				local dir1 = Vector3.new(math.sin(ang + curl), math.cos(ang + curl), 0)
				local back = Vector3.new(0, 0, 0.03 * (i % 3))
				tail.a0.CFrame = CFrame.fromMatrix(back, dir0, Vector3.zAxis:Cross(dir0))
				local tip = back + dir0 * len * 0.6 + dir1 * len * 0.4
				tail.a1.CFrame = CFrame.fromMatrix(tip, dir1, Vector3.zAxis:Cross(dir1))
				local grow = 1 + 0.3 * flash
				for j, bm in tail.beams do
					bm.CurveSize0 = len * 0.38
					bm.CurveSize1 = len * 0.3
					bm.Width0 = tail.w[j * 2 - 1] * grow
					bm.Width1 = tail.w[j * 2] * grow
					bm.Brightness = (if j == 2 then 2.4 else 2) + 1.5 * flash
				end
			end
			if show.fire then
				show.fire.Rate = 16 + 24 * flash
			end
			if show.disc then
				show.disc.CFrame = CFrame.new(padAt) * CFrame.Angles(0, t * 0.4, 0)
			end
			if show.ringImage then
				show.ringImage.ImageTransparency = 0.25 - 0.2 * flash
			end
		elseif show.kind == "eclipse" and show.moon then
			-- behind the item as you see it: pushed away from the camera a little
			local cam = workspace.CurrentCamera
			local away = if cam then (centre - cam.CFrame.Position) * Vector3.new(1, 0, 1) else Vector3.new(0, 0, 1)
			away = if away.Magnitude > 0.01 then away.Unit else Vector3.new(0, 0, 1)
			show.moon.CFrame = CFrame.new(centre + away * 0.9 + Vector3.new(0, 0.1, 0))
			-- the eclipse: the shadow slides across (12 s cycle), the corona flares while the moon is covered
			local k = math.sin(t * math.pi * 2 / 12)
			if show.shadow then
				show.shadow.Position = UDim2.fromScale(0.5 + 0.55 * k, 0.5 - 0.08 * k)
			end
			if show.corona then
				show.corona.BackgroundTransparency = 0.25 + 0.4 * math.abs(k)
			end
		elseif show.kind == "petals" and show.disc then
			local open = 0.85 + 0.15 * math.sin(t * 1.2)
			show.disc.CFrame = CFrame.new(padAt) * CFrame.Angles(0, t * 0.15, 0)
			if show.petals then
				for i, pf in show.petals do
					local ang = math.rad((i - 1) * 72)
					local r = 0.24 * open
					pf.Position = UDim2.fromScale(0.5 + r * math.sin(ang), 0.5 - r * math.cos(ang))
					pf.Size = UDim2.fromScale(0.3 * open, 0.5 * open)
				end
			end
		end
	end
end

-- Every ~0.4 s: the nearest items on an itemFx skin get their effect, the rest lose it (also follows skin changes and Reduce effects).
local function updateItemFx()
	local reduce = ClientState.Get("settings.reduceEffects") == true
	local cam = workspace.CurrentCamera
	local camPos = if cam then cam.CFrame.Position else Vector3.zero
	local want = {}
	if not reduce then
		for slot in fxSpots do
			local d = (slot.Position - camPos).Magnitude
			if d <= ITEM_FX_STUDS then
				local fx = itemFxOf(slot)
				if fx then
					table.insert(want, { slot = slot, d = d, fx = fx })
				end
			end
		end
		table.sort(want, function(a, b)
			return a.d < b.d
		end)
	end
	local keep = {}
	for i, w in want do
		if i > ITEM_FX_MAX then
			break
		end
		keep[w.slot] = true
		local have = itemFx[w.slot]
		if have == nil or have.kind ~= w.fx.kind then
			dropItemFx(w.slot)
			itemFx[w.slot] = buildItemFx(w.slot, w.fx)
		end
	end
	for slot in itemFx do
		if not keep[slot] then
			dropItemFx(slot)
		end
	end
end

local function animateFloaters(now: number)
	local reduce = ClientState.Get("settings.reduceEffects") == true
	local cam = workspace.CurrentCamera
	local camPos = if cam then cam.CFrame.Position else Vector3.zero
	local body = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	local bodyPos = if body and body:IsA("BasePart") then body.Position else camPos -- near me or near my camera (both are fine)
	for slot, visual in visuals do
		local base = bases[slot]
		if base == nil or visual.Parent == nil then
			continue
		end
		local near = (slot.Position - camPos).Magnitude < 70 or (slot.Position - bodyPos).Magnitude < 70
		local style = if not reduce and near then floatsOn(slot) else nil
		if style then
			local seed = slot.Position.X * 0.7 + slot.Position.Z * 1.3
			visual:PivotTo(base * STYLES[style](now, seed))
			floating[slot] = true
		elseif floating[slot] then
			visual:PivotTo(base) -- back on the pad
			floating[slot] = nil
		end
	end
end

-- ===== Name tags + item details (2026-12-04) =====
local FONT_TAG = Font.new("rbxasset://fonts/families/Oswald.json", Enum.FontWeight.Bold)
local FONT_BODY = Font.new("rbxasset://fonts/families/TitilliumWeb.json", Enum.FontWeight.SemiBold)
-- pill colours per rarity: top, bottom (same family as the skin shop's tier cards)
local TAG_BG = {
	Common = { Color3.fromRGB(110, 116, 128), Color3.fromRGB(52, 56, 66) },
	Uncommon = { Color3.fromRGB(52, 168, 96), Color3.fromRGB(18, 70, 40) },
	Rare = { Color3.fromRGB(52, 124, 232), Color3.fromRGB(16, 40, 110) },
	Epic = { Color3.fromRGB(156, 80, 236), Color3.fromRGB(56, 22, 110) },
	Legendary = { Color3.fromRGB(240, 170, 40), Color3.fromRGB(120, 60, 8) },
	Relic = { Color3.fromRGB(236, 96, 60), Color3.fromRGB(100, 24, 18) },
	Mythic = { Color3.fromRGB(240, 80, 196), Color3.fromRGB(70, 30, 150) },
	Secret = { Color3.fromRGB(200, 30, 40), Color3.fromRGB(20, 6, 10) },
}

local function rarityOf(def: any): string
	local r = def and def.rarity
	return if type(r) == "string" and TAG_BG[r] then r else "Common"
end

-- The tag is sized in PIXELS every frame from the camera distance (2026-12-04, Ace: far away the edge swallowed the text, close up
-- the text went tiny). Stud-sized tags shrink to nothing far away while their pixel-thick edge stays the same; this keeps the
-- name between TAG_MIN_PX and TAG_MAX_PX tall, with the edge and text outline scaled to match.
local TextService = game:GetService("TextService")
local TAG_MIN_PX, TAG_MAX_PX = 26, 46 -- pill height on screen: far .. close
local TAG_FONT = Enum.Font.LuckiestGuy -- chunky, playful: reads at small sizes on a phone
-- per rarity: rim (edge) colours, inner glass colours top/bottom, gem colour, and which effects run
local TAG_LOOK = {
	Common = { rim = { Color3.fromRGB(214, 210, 200), Color3.fromRGB(150, 146, 140) }, glass = { Color3.fromRGB(74, 74, 84), Color3.fromRGB(38, 38, 46) } },
	Uncommon = { rim = { Color3.fromRGB(150, 255, 160), Color3.fromRGB(40, 170, 80) }, glass = { Color3.fromRGB(30, 110, 60), Color3.fromRGB(12, 50, 28) }, gemPulse = true },
	Rare = { rim = { Color3.fromRGB(150, 210, 255), Color3.fromRGB(40, 110, 230) }, glass = { Color3.fromRGB(30, 80, 170), Color3.fromRGB(12, 30, 84) }, shine = 4.5, gemPulse = true },
	Epic = { rim = { Color3.fromRGB(226, 170, 255), Color3.fromRGB(130, 60, 230) }, glass = { Color3.fromRGB(100, 46, 180), Color3.fromRGB(40, 14, 84) }, shine = 3.5, glow = 0.8, gemPulse = true },
	Legendary = { rim = { Color3.fromRGB(255, 240, 160), Color3.fromRGB(230, 150, 20), Color3.fromRGB(255, 220, 110) }, glass = { Color3.fromRGB(170, 100, 16), Color3.fromRGB(80, 40, 6) }, shine = 2.6, glow = 0.7, spin = 0.35, gemPulse = true },
	Relic = { rim = { Color3.fromRGB(255, 200, 140), Color3.fromRGB(230, 70, 40), Color3.fromRGB(255, 150, 80) }, glass = { Color3.fromRGB(150, 44, 26), Color3.fromRGB(64, 14, 10) }, shine = 3, glow = 0.65, ember = true, spin = 0.5, gemPulse = true },
	Mythic = { rim = { Color3.fromRGB(255, 92, 190), Color3.fromRGB(168, 102, 255), Color3.fromRGB(90, 214, 255), Color3.fromRGB(255, 214, 110), Color3.fromRGB(255, 92, 190) }, glass = { Color3.fromRGB(150, 40, 140), Color3.fromRGB(40, 24, 110) }, shine = 2.2, glow = 0.6, spin = 0.9, rainbow = true, gemPulse = true },
	Secret = { rim = { Color3.fromRGB(255, 70, 70), Color3.fromRGB(90, 0, 10), Color3.fromRGB(255, 210, 120) }, glass = { Color3.fromRGB(34, 6, 10), Color3.fromRGB(8, 2, 4) }, shine = 3.2, glow = 0.55, spin = 0.6, glitch = true, gemPulse = true },
}
local GOLD_RIM = { Color3.fromRGB(255, 250, 200), Color3.fromRGB(240, 180, 40), Color3.fromRGB(255, 230, 130) }
type TagFx = { tag: BillboardGui, look: any, ratio: number, pill: Frame, rim: UIStroke, rimGrad: UIGradient, glassGrad: UIGradient,
	text: TextLabel, textStroke: UIStroke, gem: Frame, glow: Frame?, shine: UIGradient?, seed: number, maxDist: number, lastSize: number?, vis: number? }
local tagFx: { [BillboardGui]: TagFx } = {}

local function seqOf(colors: { Color3 }): ColorSequence
	local kp = {}
	for i, c in colors do
		kp[i] = ColorSequenceKeypoint.new((i - 1) / math.max(1, #colors - 1), c)
	end
	return ColorSequence.new(kp)
end

local function corner(parent: Instance, radius: UDim)
	local c = Instance.new("UICorner")
	c.CornerRadius = radius
	c.Parent = parent
end

buildTag = function(parent: Instance, offsetY: number, def: any, itemId: string, slot: BasePart, golden: boolean)
	local rarity = rarityOf(def)
	local look = TAG_LOOK[rarity] or TAG_LOOK.Common
	local onPedestal = slot.Parent ~= nil and slot.Parent.Name == "ExhibitSlots"
	local mutation = Mutations.BY_ID[slot:GetAttribute("Mutation") or ""]
	local name = `{if mutation then mutation.icon .. " " elseif golden then "🌟 " else ""}{def and def.name or itemId}`

	local tag = Instance.new("BillboardGui")
	tag.Name = "ItemTag"
	tag.Size = UDim2.fromOffset(120, 28) -- replaced every frame by updateTags
	tag.StudsOffsetWorldSpace = Vector3.new(0, offsetY + 0.15, 0) -- world up, even if the item is rotated
	tag.MaxDistance = if onPedestal then 34 else 24 -- shelves are crowded: their names only show when near
	tag.LightInfluence = 0 -- same look in the bright town and inside the shop
	tag.ClipsDescendants = false
	tag.Parent = parent

	local glow: Frame? = nil
	if look.glow then -- a soft halo behind the pill that breathes
		local g = Instance.new("Frame")
		g.Name = "Glow"
		g.AnchorPoint = Vector2.new(0.5, 0.5)
		g.Position = UDim2.fromScale(0.5, 0.5)
		g.Size = UDim2.new(1, 10, 1, 10)
		g.BackgroundColor3 = look.rim[2]
		g.BackgroundTransparency = look.glow
		g.BorderSizePixel = 0
		g.ZIndex = 0
		corner(g, UDim.new(1, 0))
		g.Parent = tag
		glow = g
	end

	local pill = Instance.new("Frame")
	pill.Name = "Pill"
	pill.Size = UDim2.fromScale(1, 1)
	pill.BackgroundColor3 = Color3.new(1, 1, 1)
	pill.BorderSizePixel = 0
	pill.ZIndex = 1
	corner(pill, UDim.new(1, 0))
	pill.Parent = tag
	local glassGrad = Instance.new("UIGradient") -- the coloured glass: lighter at the top like a sweet
	glassGrad.Rotation = 90
	glassGrad.Color = ColorSequence.new(look.glass[1], look.glass[2])
	glassGrad.Parent = pill
	local rim = Instance.new("UIStroke")
	rim.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	rim.Color = Color3.new(1, 1, 1)
	rim.Thickness = 2
	rim.Parent = pill
	local rimGrad = Instance.new("UIGradient") -- a UIGradient under a UIStroke colours the edge
	rimGrad.Color = seqOf(if golden then GOLD_RIM else look.rim)
	rimGrad.Rotation = 35
	rimGrad.Parent = rim

	local gloss = Instance.new("Frame") -- a pale highlight across the top half: the "candy" look
	gloss.Name = "Gloss"
	gloss.AnchorPoint = Vector2.new(0.5, 0)
	gloss.Position = UDim2.fromScale(0.5, 0.08)
	gloss.Size = UDim2.fromScale(0.9, 0.42)
	gloss.BackgroundColor3 = Color3.new(1, 1, 1)
	gloss.BackgroundTransparency = 0.82
	gloss.BorderSizePixel = 0
	gloss.ZIndex = 2
	corner(gloss, UDim.new(1, 0))
	local glossFade = Instance.new("UIGradient")
	glossFade.Rotation = 90
	glossFade.Transparency = NumberSequence.new(0, 1)
	glossFade.Parent = gloss
	gloss.Parent = pill

	local shine: UIGradient? = nil
	if look.shine then -- a thin bright band that sweeps across now and then
		local band = Instance.new("Frame")
		band.Name = "Shine"
		band.Size = UDim2.fromScale(1, 1)
		band.BackgroundColor3 = Color3.new(1, 1, 1)
		band.BackgroundTransparency = 0
		band.BorderSizePixel = 0
		band.ZIndex = 4
		corner(band, UDim.new(1, 0))
		local g = Instance.new("UIGradient")
		g.Rotation = 20
		g.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.42, 1), NumberSequenceKeypoint.new(0.5, 0.55),
			NumberSequenceKeypoint.new(0.58, 1), NumberSequenceKeypoint.new(1, 1),
		})
		g.Offset = Vector2.new(-1, 0)
		g.Parent = band
		band.Parent = pill
		shine = g
	end

	local gem = Instance.new("Frame") -- a little rarity gem on the left
	gem.Name = "Gem"
	gem.AnchorPoint = Vector2.new(0.5, 0.5)
	gem.SizeConstraint = Enum.SizeConstraint.RelativeYY
	gem.Size = UDim2.fromScale(0.38, 0.38)
	gem.Rotation = 45
	gem.BackgroundColor3 = if golden then Color3.fromRGB(255, 214, 90) else UiTheme.rarityColor(rarity)
	gem.BorderSizePixel = 0
	gem.ZIndex = 3
	corner(gem, UDim.new(0.2, 0))
	local gemEdge = Instance.new("UIStroke")
	gemEdge.Color = Color3.new(1, 1, 1)
	gemEdge.Transparency = 0.15
	gemEdge.Thickness = 1
	gemEdge.Parent = gem
	gem.Parent = pill

	local text = Instance.new("TextLabel")
	text.Name = "Name"
	text.BackgroundTransparency = 1
	text.AnchorPoint = Vector2.new(0, 0.5)
	text.Size = UDim2.fromScale(1, 1)
	text.TextYAlignment = Enum.TextYAlignment.Center
	text.Font = TAG_FONT
	text.TextScaled = false -- TextScaled did not follow the per-frame resize (stayed 8 px): updateTags sets TextSize itself
	text.TextSize = 14
	text.TextWrapped = false
	text.TextXAlignment = Enum.TextXAlignment.Left
	text.TextColor3 = Color3.new(1, 1, 1)
	text.Text = name
	text.ZIndex = 3
	text.Parent = pill
	local textStroke = Instance.new("UIStroke") -- a dark outline that scales with the tag (TextStroke is fixed at 1 px)
	textStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
	textStroke.Color = look.glass[2]:Lerp(Color3.new(0, 0, 0), 0.5)
	textStroke.Thickness = 1.5
	textStroke.Parent = text
	local textGrad = Instance.new("UIGradient") -- white to a hint of the rarity colour at the bottom
	textGrad.Rotation = 90
	textGrad.Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.new(1, 1, 1):Lerp(look.rim[1], 0.45))
	textGrad.Parent = text

	-- width per pixel of text height, measured once
	local bounds = TextService:GetTextSize(name, 100, TAG_FONT, Vector2.new(10000, 200))
	tagFx[tag] = {
		tag = tag, look = look, ratio = bounds.X / 100, pill = pill, rim = rim, rimGrad = rimGrad, -- ratio: text width per 1 px of TextSize (first frame only)
		glassGrad = glassGrad, text = text, textStroke = textStroke, gem = gem, glow = glow, shine = shine,
		seed = (slot:GetAttribute("SlotIndex") or 0) * 0.77, maxDist = tag.MaxDistance,
	}
	return tag
end

-- Every frame: size each visible tag for its distance, hide the farther of two tags that overlap on screen, and run each
-- rarity's little effects.
local function updateTags(now: number)
	local cam = workspace.CurrentCamera
	if cam == nil then
		return
	end
	local camPos = cam.CFrame.Position
	local calm = ClientState.Get("settings.reduceEffects") == true
	local shown = {}
	for tag, fx in tagFx do
		local adornee = tag.Parent
		if adornee == nil then
			tagFx[tag] = nil
			continue
		end
		local base = if adornee:IsA("BasePart") then adornee.Position elseif adornee:IsA("Model") then adornee:GetPivot().Position else nil
		if base == nil then
			continue
		end
		local world = base + tag.StudsOffsetWorldSpace
		local dist = (world - camPos).Magnitude
		if dist > fx.maxDist then
			tag.Enabled = false
			continue
		end
		local screen, onScreen = cam:WorldToViewportPoint(world)
		if not onScreen then
			continue
		end
		tag.Enabled = true
		-- size: big and readable close up, never smaller than TAG_MIN_PX far away
		local h = math.clamp(18 + 230 / math.max(dist, 1), TAG_MIN_PX, TAG_MAX_PX)
		local textSize = math.floor(h * 0.56 + 0.5)
		local gemW = h * 0.62
		fx.text.TextSize = textSize
		-- the label's real width at this size (TextBounds), scaled from the last frame's measure; the estimate only until then
		local measured = fx.text.TextBounds.X
		local textW = if measured > 0 and fx.lastSize and fx.lastSize > 0 then measured * textSize / fx.lastSize else textSize * fx.ratio
		fx.lastSize = textSize
		local w = textW + gemW + h * 0.75
		tag.Size = UDim2.fromOffset(math.floor(w + 0.5), math.floor(h + 0.5))
		fx.gem.Position = UDim2.new(0, h * 0.5, 0.5, 0)
		fx.text.Position = UDim2.new(0, gemW + h * 0.28, 0.5, 0)
		fx.text.Size = UDim2.new(0, textW + 4, 1, 0)
		fx.rim.Thickness = math.max(1.5, h / 14)
		fx.textStroke.Thickness = math.max(1, h / 22)
		table.insert(shown, { fx = fx, dist = dist, x = screen.X, y = screen.Y, w = w, h = h })
	end
	-- declutter: nearest first; a tag that overlaps a nearer one fades out (hover / tap still shows its details)
	table.sort(shown, function(p, q)
		return p.dist < q.dist
	end)
	local kept = {}
	local dt = 1 / 60
	for _, e in shown do
		local clash = false
		for _, k in kept do
			if math.abs(e.x - k.x) < (e.w + k.w) / 2 - 4 and math.abs(e.y - k.y) < (e.h + k.h) / 2 - 2 then
				clash = true
				break
			end
		end
		if not clash then
			table.insert(kept, e)
		end
		local fx = e.fx
		local target = if clash then 0 else 1
		fx.vis = (fx.vis or target) + (target - (fx.vis or target)) * math.min(1, dt * 10)
		-- also fade out over the last few studs instead of popping
		local fade = math.min(fx.vis, math.clamp((fx.maxDist - e.dist) / 4, 0, 1))
		fx.text.TextTransparency = 1 - fade
		fx.pill.BackgroundTransparency = 0.04 + 0.96 * (1 - fade)
		fx.rim.Transparency = 1 - fade
		fx.textStroke.Transparency = 1 - fade
		fx.gem.BackgroundTransparency = 1 - fade
		fx.tag.Enabled = fade > 0.02
		if fx.glow then
			fx.glow.Visible = fade > 0.99
		end
		if calm or fade < 0.02 then
			continue
		end
		local look = fx.look
		local t = now + fx.seed
		if look.spin then
			fx.rimGrad.Rotation = (t * 60 * look.spin) % 360
		end
		if look.rainbow then
			fx.rimGrad.Offset = Vector2.new(math.sin(t * 0.8) * 0.3, 0)
		end
		if fx.shine and look.shine then
			local phase = (t % look.shine) / 0.9 -- the sweep takes 0.9 s, then rests
			fx.shine.Offset = Vector2.new(if phase < 1 then -1 + phase * 2 else 2, 0)
		end
		if fx.glow and look.glow then
			local pulse = 0.5 + 0.5 * math.sin(t * (if look.ember then 3.1 else 1.6))
			if look.ember then
				pulse = pulse * (0.75 + 0.25 * math.sin(t * 11.3)) -- a little flicker, like coals
			end
			fx.glow.BackgroundTransparency = look.glow + (1 - look.glow) * 0.55 * (1 - pulse)
			fx.glow.Size = UDim2.new(1, 6 + 6 * pulse, 1, 6 + 6 * pulse)
		end
		if look.gemPulse then
			fx.gem.Rotation = 45 + 8 * math.sin(t * 1.3)
		end
		if look.glitch then -- Secret: every few seconds a two-frame jolt sideways with a red flash on the edge
			local g = t % 3.7
			if g < 0.09 then
				fx.pill.Position = UDim2.fromOffset(if g < 0.045 then 2 else -2, 0)
				fx.rim.Color = Color3.fromRGB(255, 60, 60)
			else
				fx.pill.Position = UDim2.fromOffset(0, 0)
				fx.rim.Color = Color3.new(1, 1, 1)
			end
		end
	end
end

local function renderSlot(slot: BasePart)
	clearVisual(slot)
	local itemId = slot:GetAttribute("ItemId")
	if type(itemId) ~= "string" or visualsFolder == nil then
		return
	end
	local golden = slot:GetAttribute("Golden") == true
	local visual, anchorPart = makeItemVisual(itemId, golden)

	-- Sit on top of the slot part (shelf pad or pedestal top), facing the slot's front.
	-- Models are measured as a whole (bounding box), so the LOWEST part touches the pad
	-- even if the pivot isn't at the bottom (Item Model Contract: pivot at Base's centre).
	local slotTop = slot.CFrame * CFrame.new(0, slot.Size.Y / 2, 0)
	-- Shelf pads all face the plot's front, but shelves run along the side walls, so a shaped item would stand
	-- sideways to the customer. Turn shelf items to face out of their shelf, toward the middle of the shop floor.
	if slot.Parent and slot.Parent.Name == "DisplaySlots" then
		local floor: Instance? = nil
		local node: Instance? = slot.Parent
		while node and not floor do
			floor = node:FindFirstChild("Floor")
			node = node.Parent
		end
		if floor and floor:IsA("BasePart") then
			local out = slot.CFrame.RightVector
			if out:Dot(floor.Position - slot.Position) < 0 then
				out = -out
			end
			slotTop = CFrame.lookAt(slotTop.Position, slotTop.Position + out, slot.CFrame.UpVector)
		end
	end
	local boxCFrame, boxSize
	if visual:IsA("Model") then
		visual:PivotTo(slotTop)
		boxCFrame, boxSize = visual:GetBoundingBox()
		local bottom = slotTop:PointToObjectSpace(boxCFrame.Position).Y - boxSize.Y / 2
		visual:PivotTo(slotTop * CFrame.new(0, -bottom, 0))
		boxCFrame, boxSize = visual:GetBoundingBox()
	else
		local block = visual :: BasePart
		block.CFrame = slotTop * CFrame.new(0, block.Size.Y / 2, 0)
		boxCFrame, boxSize = block.CFrame, block.Size
	end
	-- Name tag floats 1 stud above the top of the whole item, whatever its shape.
	local topY = boxCFrame.Position.Y + boxSize.Y / 2
	local tagOffsetY = topY - (anchorPart and anchorPart.Position.Y or boxCFrame.Position.Y) + 1

	-- Name tag (2026-12-04, Ace: "plain white transparent backgrounds and stock fonts"): just the name, on a pill in the item's
	-- rarity colours so Mythic / Relic / Legendary read apart at a glance. Stars, mutation and value are in the details card
	-- (hover with the mouse, tap on a phone: see Item details below).
	local def = Items[itemId]
	buildTag(anchorPart or visual, tagOffsetY, def, itemId, slot, golden)
	if slot:GetAttribute("Keep") then
		local lock = Instance.new("BillboardGui") -- visitors see it too
		lock.Name = "KeepMark"
		lock.Size = UDim2.fromOffset(22, 22)
		lock.StudsOffsetWorldSpace = Vector3.new(0, tagOffsetY + 0.9, 0)
		lock.MaxDistance = 30
		local icon = Instance.new("TextLabel")
		icon.Size = UDim2.fromScale(1, 1)
		icon.BackgroundTransparency = 1
		icon.TextScaled = true
		icon.Text = "🔒"
		icon.Parent = lock
		lock.Parent = anchorPart or visual -- destroyed with the item's visual
	end
	infoSpots[slot] = { centre = boxCFrame.Position, radius = math.max(boxSize.X, boxSize.Y, boxSize.Z) / 2 + 0.3 }

	visual.Name = "Item_" .. slot.Name
	visual.Parent = visualsFolder
	visuals[slot] = visual
	if anchorPart then
		fxSpots[slot] = { anchor = anchorPart, centre = boxCFrame.Position, size = boxSize, pad = slotTop }
	end
	bases[slot] = visual:GetPivot()
	floating[slot] = nil
end

-- ===== Prompts (my plot only) =====

local function isMine(plot: Instance): boolean
	return plot:GetAttribute("OwnerUserId") == player.UserId
end

local function updatePrompt(slot: BasePart, prompt: ProximityPrompt, plot: Instance, info)
	local index = slot:GetAttribute("SlotIndex")
	local occupied = type(slot:GetAttribute("ItemId")) == "string"
	prompt.ObjectText = `{info.label} {index or "?"}`
	prompt.ActionText = "Place item"
	-- Only in my shop, only unlocked, EMPTY slots (Enabled is set by PlotService from my upgrades). A full slot has no prompt
	-- (2026-12-04): on a crowded shelf the nearest full slot's "Take back" used to steal the E press meant for an empty one.
	-- Taking an item back is now in the Inventory (tap an "On shelf" item -> Take back).
	prompt.Enabled = isMine(plot)
		and not occupied
		and slot:GetAttribute("Enabled") == true
		and type(index) == "number"
		and os.clock() >= (removeCooldownUntil[slot] or 0)
end

local function hookSlot(slot: BasePart, plot: Instance, info)
	renderSlot(slot)

	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "SlotPrompt"
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 8
	prompt.RequiresLineOfSight = false
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.Parent = slot
	local function refresh()
		updatePrompt(slot, prompt, plot, info)
	end
	refresh()

	-- Keep / For sale on my full shelf slots: its own key (F), so it never steals the E meant for an empty slot
	if info.kind == "Display" then
		local keep = Instance.new("ProximityPrompt")
		keep.Name = "KeepPrompt"
		keep.HoldDuration = 0.3
		keep.MaxActivationDistance = 6
		keep.RequiresLineOfSight = false
		keep.KeyboardKeyCode = Enum.KeyCode.F
		keep.GamepadKeyCode = Enum.KeyCode.ButtonY
		keep.Parent = slot
		local function refreshKeep()
			local occupied = type(slot:GetAttribute("ItemId")) == "string"
			keep.ObjectText = if slot:GetAttribute("Keep") then "Not for sale" else "For sale"
			keep.ActionText = if slot:GetAttribute("Keep") then "Sell it" else "Keep"
			keep.Enabled = isMine(plot) and occupied and slot:GetAttribute("Reserved") ~= true
		end
		refreshKeep()
		for _, attribute in { "ItemId", "Keep", "Reserved" } do
			slot:GetAttributeChangedSignal(attribute):Connect(refreshKeep)
		end
		plot:GetAttributeChangedSignal("OwnerUserId"):Connect(refreshKeep)
		keep.Triggered:Connect(function()
			local index = slot:GetAttribute("SlotIndex")
			if isMine(plot) and type(index) == "number" then
				Remotes.RequestSetKeep:FireServer(index, slot:GetAttribute("Keep") ~= true)
			end
		end)
	end

	prompt.Triggered:Connect(function()
		local index = slot:GetAttribute("SlotIndex")
		if not isMine(plot) or type(index) ~= "number" then
			return
		end
		if type(slot:GetAttribute("ItemId")) == "string" then
			-- Take back: the server returns it to my inventory (refused if a customer reserved it or I'm full).
			removeCooldownUntil[slot] = os.clock() + REMOVE_COOLDOWN
			refresh()
			DeclineConfirm.TakeBack(info.kind, index)
			log("asked to take back", info.kind, index)
			task.delay(REMOVE_COOLDOWN, refresh)
		else
			local inventory = others and others.InventoryController
			if inventory and inventory.OpenPicker then
				inventory.OpenPicker(info.kind, index, `{info.label} {index}`)
			end
		end
	end)

	for _, attribute in { "ItemId", "Golden", "Stars", "Mutation", "Keep" } do
		slot:GetAttributeChangedSignal(attribute):Connect(function()
			renderSlot(slot)
			refresh()
		end)
	end
	slot:GetAttributeChangedSignal("Enabled"):Connect(refresh)
	-- a pedestal can move (Exhibit1 goes upstairs with the Showroom, PlotService MoveWithExpansion): redraw its item there
	slot:GetPropertyChangedSignal("CFrame"):Connect(function()
		renderSlot(slot)
	end)
	plot:GetAttributeChangedSignal("OwnerUserId"):Connect(refresh)
end

-- Streaming-safe: a slot part can arrive after we start (player spawned away from the shop) and is a NEW instance each
-- time it streams back in (its prompt/visual went with the old one). So hook every slot whenever it appears, and drop
-- our bookkeeping when it leaves.
local hooked: { [BasePart]: boolean } = {}

local function tryHookSlot(slot: Instance, plot: Instance)
	if not slot:IsA("BasePart") or hooked[slot] then
		return
	end
	local folder = slot.Parent
	local info = folder and KINDS[folder.Name]
	if not info then
		return
	end
	hooked[slot] = true
	hookSlot(slot, plot, info)
	slot.AncestryChanged:Connect(function(_, parent)
		if parent == nil or not slot:IsDescendantOf(workspace) then
			hooked[slot] = nil
			clearVisual(slot)
			removeCooldownUntil[slot] = nil
		end
	end)
end

local function hookPlot(plot: Instance)
	for _, inst in plot:GetDescendants() do
		tryHookSlot(inst, plot)
	end
	plot.DescendantAdded:Connect(function(inst)
		tryHookSlot(inst, plot)
	end)
end

-- ===== Lifecycle =====

function DisplayController.Init(otherControllers)
	others = otherControllers
	log("Init")
end

-- ===== Item details card =====
-- Hover an item on a shelf or pedestal with the mouse (or tap it on a phone) to see its rarity, stars, mutation and value.
-- Picked by where items are on SCREEN (no raycast: item models don't need CanQuery). Only reads slot attributes: changes nothing.
local DETAILS_STUDS = 40 -- items further than this from the camera can't be picked
local TAP_HOLD_SECONDS = 5 -- a tapped card stays this long (or until you tap somewhere else)
local details: Frame? = nil
local detailsRows: { [string]: TextLabel } = {}
local detailsGrad: UIGradient? = nil
local detailsEdge: UIStroke? = nil
local shownSlot: BasePart? = nil
local tappedUntil = 0

local function plotOf(slot: Instance): Instance?
	local node = slot.Parent
	while node and node ~= workspace do
		if node:GetAttribute("OwnerUserId") ~= nil then
			return node
		end
		node = node.Parent
	end
	return nil
end

-- What a customer would pay for it here (before a wish bonus or tip): the same parts as InventoryService.SalePrice.
local function valueOf(slot: BasePart, itemId: string): number
	local stars = slot:GetAttribute("Stars")
	local price = Formulas.sellPrice(itemId, if type(stars) == "number" then stars else 1, slot:GetAttribute("Golden") == true)
	local plot = plotOf(slot)
	if plot and plot:GetAttribute("OwnerUserId") == player.UserId then
		price *= Formulas.displayLightsMult(ClientState.Get("upgrades.DisplayLights")) -- my own Display Lights (unknown for others)
	end
	price *= Mutations.Mult(slot:GetAttribute("Mutation"))
	return math.max(0, math.floor(price + 0.5))
end

local function buildDetails()
	local gui = Instance.new("ScreenGui")
	gui.Name = "ItemDetails"
	gui.IgnoreGuiInset = true -- positions are viewport pixels, same as WorldToViewportPoint
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 5
	gui.Parent = player:WaitForChild("PlayerGui")
	local card = Instance.new("Frame")
	card.Name = "DetailsCard" -- not "Card": HudSkinController restyles any ScreenGui child named Card as a window
	card.Size = UDim2.fromOffset(240, 0)
	card.AutomaticSize = Enum.AutomaticSize.Y
	card.BackgroundColor3 = Color3.new(1, 1, 1)
	card.BorderSizePixel = 0
	card.Visible = false
	card.Parent = gui
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 12)
	corner.Parent = card
	local grad = Instance.new("UIGradient")
	grad.Name = "Bg"
	grad.Rotation = 90
	grad.Parent = card
	detailsGrad = grad
	local stroke = Instance.new("UIStroke")
	stroke.Name = "Edge"
	stroke.Thickness = 3
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Parent = card
	detailsEdge = stroke
	local pad = Instance.new("UIPadding")
	for _, k in { "PaddingLeft", "PaddingRight", "PaddingTop", "PaddingBottom" } do
		(pad :: any)[k] = UDim.new(0, 10)
	end
	pad.Parent = card
	local list = Instance.new("UIListLayout")
	list.Padding = UDim.new(0, 2)
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Parent = card
	local function row(name: string, order: number, size: number, font: Font)
		local t = Instance.new("TextLabel")
		t.Name = name
		t.LayoutOrder = order
		t.BackgroundTransparency = 1
		t.Size = UDim2.new(1, 0, 0, size + 4)
		t.FontFace = font
		t.TextSize = size
		t.TextWrapped = true
		t.AutomaticSize = Enum.AutomaticSize.Y
		t.TextXAlignment = Enum.TextXAlignment.Left
		t.TextColor3 = Color3.new(1, 1, 1)
		t.TextStrokeColor3 = Color3.fromRGB(16, 12, 24)
		t.TextStrokeTransparency = 0.4
		t.RichText = true
		t.Parent = card
		detailsRows[name] = t
	end
	local chunky = Font.fromEnum(Enum.Font.LuckiestGuy) -- same face as the name tags
	row("Name", 1, 22, chunky)
	row("Rarity", 2, 15, chunky)
	row("Stars", 3, 18, FONT_BODY)
	row("Mutation", 4, 15, FONT_BODY)
	row("Golden", 5, 15, FONT_BODY)
	row("Value", 6, 20, chunky)
	details = card
end

local function fillDetails(slot: BasePart): boolean
	local itemId = slot:GetAttribute("ItemId")
	local card = details
	if type(itemId) ~= "string" or card == nil then
		return false
	end
	local def = Items[itemId]
	local rarity = rarityOf(def)
	local bg = TAG_BG[rarity]
	local tint = UiTheme.rarityColor(rarity)
	local golden = slot:GetAttribute("Golden") == true
	local mutation = Mutations.BY_ID[slot:GetAttribute("Mutation") or ""]
	local stars = slot:GetAttribute("Stars")
	local bgGrad = detailsGrad :: UIGradient
	bgGrad.Color = ColorSequence.new(bg[1]:Lerp(Color3.new(0, 0, 0), 0.25), bg[2]:Lerp(Color3.new(0, 0, 0), 0.35))
	local edge = detailsEdge :: UIStroke
	edge.Color = if golden then Color3.fromRGB(255, 214, 90) else tint:Lerp(Color3.new(1, 1, 1), 0.3)
	detailsRows.Name.Text = Mutations.Name(slot:GetAttribute("Mutation"), def and def.name or itemId)
	detailsRows.Rarity.Text = string.upper(rarity)
	detailsRows.Rarity.TextColor3 = tint:Lerp(Color3.new(1, 1, 1), 0.45)
	local n = if type(stars) == "number" then math.clamp(math.floor(stars), 0, 3) else 0
	detailsRows.Stars.Text = `<font color="#FFD25A">{string.rep("★", n)}</font><font color="#8A8090">{string.rep("☆", 3 - n)}</font>  {n} of 3 stars`
	if mutation then
		detailsRows.Mutation.Visible = true
		detailsRows.Mutation.Text = `{mutation.icon} {mutation.name}  <font color="#9CFFB4">x{mutation.mult}</font>`
	else
		detailsRows.Mutation.Visible = true
		detailsRows.Mutation.Text = `<font color="#B8B0C0">No mutation</font>`
	end
	detailsRows.Golden.Visible = golden
	detailsRows.Golden.Text = `🌟 Golden  <font color="#9CFFB4">x{Economy.GoldenValueMult}</font>`
	detailsRows.Value.Text = `Value  <font color="#7DFFA0">{UiTheme.formatCash(valueOf(slot, itemId))}</font>`
	return true
end

-- the item nearest to a screen point (within its own size on screen, at least 36 px)
local function pickAt(point: Vector2): BasePart?
	local cam = workspace.CurrentCamera
	if cam == nil then
		return nil
	end
	local best, bestD = nil, math.huge
	for slot, spot in infoSpots do
		local camDist = (spot.centre - cam.CFrame.Position).Magnitude
		if camDist <= DETAILS_STUDS then
			local p, onScreen = cam:WorldToViewportPoint(spot.centre)
			if onScreen then
				local edge = cam:WorldToViewportPoint(spot.centre + cam.CFrame.RightVector * spot.radius)
				local reach = math.max(36, (Vector2.new(edge.X, edge.Y) - Vector2.new(p.X, p.Y)).Magnitude)
				local d = (Vector2.new(p.X, p.Y) - point).Magnitude
				if d <= reach and d < bestD then
					best, bestD = slot, d
				end
			end
		end
	end
	return best
end

local function showAt(slot: BasePart?, point: Vector2)
	local card = details
	if card == nil then
		return
	end
	if slot == nil or not fillDetails(slot) then
		card.Visible = false
		shownSlot = nil
		return
	end
	shownSlot = slot
	local cam = workspace.CurrentCamera
	local vp = if cam then cam.ViewportSize else Vector2.new(1280, 720)
	local w, h = card.AbsoluteSize.X, math.max(card.AbsoluteSize.Y, 120)
	-- beside the pointer, flipped to stay on screen
	local x = if point.X + 24 + w > vp.X then point.X - 24 - w else point.X + 24
	local y = math.clamp(point.Y - h / 2, 8, vp.Y - h - 8)
	card.Position = UDim2.fromOffset(x, y)
	card.Visible = true
end

local function setupDetails()
	buildDetails()
	-- mouse: follow the pointer (not over UI, not while the camera is being dragged)
	RunService.RenderStepped:Connect(function()
		if os.clock() < tappedUntil then
			if shownSlot and infoSpots[shownSlot] == nil then -- the tapped item left the slot
				showAt(nil, Vector2.zero)
			end
			return
		end
		if not UserInputService.MouseEnabled or UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton2) then
			if shownSlot then
				showAt(nil, Vector2.zero)
			end
			return
		end
		local point = UserInputService:GetMouseLocation()
		local overUi = false
		local inset = GuiService:GetGuiInset() -- GetMouseLocation counts the top bar; GetGuiObjectsAtPosition does not
		for _, g in player.PlayerGui:GetGuiObjectsAtPosition(point.X, point.Y - inset.Y) do
			if g.Visible and g.BackgroundTransparency < 0.95 and not g:IsDescendantOf(details :: Frame) and g:FindFirstAncestorWhichIsA("ScreenGui") then
				overUi = true
				break
			end
		end
		showAt(if overUi then nil else pickAt(point), point)
	end)
	-- phone: tap an item to open its card, tap anywhere else to close it
	UserInputService.TouchTapInWorld:Connect(function(position: Vector2, processedByUI: boolean)
		if processedByUI then
			return
		end
		position += Vector2.new(0, GuiService:GetGuiInset().Y) -- tap positions skip the top bar; viewport points include it
		local slot = pickAt(position)
		if slot and slot ~= shownSlot then
			tappedUntil = os.clock() + TAP_HOLD_SECONDS
			showAt(slot, position)
		else
			tappedUntil = 0
			showAt(nil, position)
		end
	end)
	-- the card's numbers follow the slot (a Don Kritiko mutation, a sale) while it is open
	task.spawn(function()
		while true do
			task.wait(0.5)
			if shownSlot and details and details.Visible then
				if not fillDetails(shownSlot) then
					showAt(nil, Vector2.zero)
				end
			elseif os.clock() >= tappedUntil and not UserInputService.MouseEnabled and details and details.Visible then
				showAt(nil, Vector2.zero)
			end
		end
	end)
end

function DisplayController.Start()
	log("Start")
	setupDetails()
	task.spawn(function()
		-- Streaming-safe (Phase 2.1): Plots only exists on the client once a plot streams in; keep retrying.
		local plots = workspace:WaitForChild("Plots", 10)
		while plots == nil do
			task.wait(5)
			plots = workspace:WaitForChild("Plots", 10)
		end
		visualsFolder = Instance.new("Folder")
		visualsFolder.Name = "ShelfItems" -- client-side drawings; the truth is the server's slot attributes
		visualsFolder.Parent = workspace
		for _, plot in plots:GetChildren() do
			hookPlot(plot)
		end
		plots.ChildAdded:Connect(hookPlot) -- a plot model that streams in later
		RunService.Heartbeat:Connect(function()
			animateFloaters(os.clock())
			animateItemFx(os.clock())
			updateTags(os.clock())
		end)
		task.spawn(function()
			while true do
				task.wait(0.4)
				updateItemFx()
			end
		end)
		log(`ready: {#plots:GetChildren()} plots hooked (slots hook as they stream in)`)
	end)
end

return DisplayController

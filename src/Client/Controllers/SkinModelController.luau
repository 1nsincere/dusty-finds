-- SkinModelController.luau (StarterPlayerScripts.Client.Controllers.SkinModelController)
-- Purpose: draws MODEL skins (Config.Skins look.model, e.g. Runic Antique) on every shop's shelves and pedestals, on
-- this screen. The server (SkinService) only sets the piece's Skin attribute and a fallback colour; here the classic
-- block is hidden locally (LocalTransparencyModifier) and the model from ReplicatedStorage.Assets.Skins sits exactly
-- where the block is: it follows the block when it moves (edit mode, pedestals going to the Back Room) and disappears
-- while the block is hidden (locked pedestals). Adds the skin's light and its dark aura mist (mist off with Settings
-- "Reduce effects"). Purely visual: no remotes.
-- Owner: Dev 3 (Sean). Depends on: Shared.Config.Skins, ReplicatedStorage.Assets.Skins.<model> (Models with their
-- WorldPivot at the bottom centre, front = pivot LookVector, length along pivot RightVector), ClientState (settings),
-- Workspace.Plots (Shelves / ExhibitSlots parts with PieceId and the Skin attribute; ShopProps.CashCounter.Body with
-- the Skin attribute for cashier skins: the counter's Body and Register are hidden, the model is fitted to the Body's
-- width via the template's FitWidth attribute).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Skins = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Skins"))
local ClientState = require(script.Parent.Parent:WaitForChild("ClientState"))
local SecretFx = require(script.Parent.Parent:WaitForChild("SecretFx")) -- look.secret: the Secret skins' own effects (2026-12-04)
local PremiumFx = require(script.Parent.Parent:WaitForChild("PremiumFx")) -- look.premium: Relic / Mythic effects (2026-12-05)

local SkinModelController = {}
local DEBUG = game:GetService("RunService"):IsStudio() -- logs only in Studio, silent in the live game

-- how each kind's block faces: a shelf's room side is the part's +X (its length runs along Z); a pedestal faces -Z
local FRAME = {
	Shelf = CFrame.Angles(0, math.rad(-90), 0),
	Pedestal = CFrame.identity,
	-- the cash counter's Body faces the customer with -Z (its LookVector), width along X: same as the model's frame
	Cashier = CFrame.identity,
}
local SMOKE = "rbxasset://textures/particles/smoke_main.dds"
local SPARKLE = "rbxasset://textures/particles/sparkles_main.dds"

local drawn: { [BasePart]: Model } = {}
local folder: Folder? = nil
-- moving companion pieces per drawn model (look.motif, and Sakura's diamonds), moved every frame in Start.
-- mode: "hover" (bob + spin in place, x/y/z), "rise" (loops up from y by `rise`, negative = falls; sway), "wander"
-- (Lissajous path round x/y/z with radii ax/ay/az), "swing" (a pendulum hanging `len` below x/y/z). fade: "twinkle",
-- "blink" or "ends" (fade in and out over a rise loop). step = snap time and position for a retro 8-bit hop.
type Orb = {
	part: BasePart, mode: string, phase: number, speed: number, x: number, y: number, z: number,
	ax: number?, ay: number?, az: number?, rise: number?, sway: number?, len: number?, amp: number?,
	spin: number?, fade: string?, base: number?, step: number?, diamond: boolean?, flip: number?,
}
local orbits: { [Model]: { Orb } } = {}
local buildMotif: (Model, any, string, Vector3) -> ()
local ORBIT_DRAW_STUDS = 200 -- companions further than this from the camera don't move (saves phones)
local MODEL_DRAW_STUDS = 320 -- a model skin further than this from the camera is not drawn (the plain block shows instead): 16 shelves + 14 pedestals
-- of a themed shop can be 150k+ triangles and StreamingTargetRadius is 1024, so without a limit every shop in range would draw its skins
local FAR_CHECK_SECONDS = 1.5
-- Smooth on every device (2026-12-04: arriving at a shop full of Mythic skins froze the screen for a frame or more):
-- (1) skin models are built from a queue, a few milliseconds' worth per frame, never all in one frame;
-- (2) only the EFFECT_MAX nearest pieces within EFFECT_STUDS run their effects (particles, trails, beams, lights, moving
--     companions). The others still show their model, just still and without particles.
local BUILD_BUDGET_SECONDS = 0.004
-- 2026-12-04 (Ace: "i want all the effects to show"): was 10 pieces within 60 studs, so zooming out stopped the effects.
-- 40 pieces (~4 full shops) within 200 studs keeps them running when zoomed out; Reduce effects is still the switch for weak phones.
local EFFECT_MAX = 40
local EFFECT_STUDS = 200
local EFFECT_CHECK_SECONDS = 0.25
local fxOn: { [Model]: boolean } = {}

local function log(...)
	if DEBUG then
		print("[SkinModelController]", ...)
	end
end

local PETAL = "rbxassetid://92667698474654" -- a soft pink sakura petal (alpha PNG, uploaded 2026-11-26)

local function reduceEffects(): boolean
	return ClientState.Get("settings.reduceEffects") == true
end

local function templateFor(skin: any): Model?
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local skinsFolder = assets and assets:FindFirstChild("Skins")
	local t = skinsFolder and skin and skin.look and skin.look.model and skinsFolder:FindFirstChild(skin.look.model)
	return if t and t:IsA("Model") then t else nil
end

-- the cash counter's skin sits on Plots.PlotN.ShopProps.CashCounter.Body (SkinService sets its Skin attribute)
local function isCounterBody(part: Instance): boolean
	return part.Name == "Body" and part:IsA("BasePart") and part.Parent ~= nil and part.Parent.Name == "CashCounter"
end

local function kindOf(part: BasePart): string
	if isCounterBody(part) then
		return "Cashier"
	end
	return if part:GetAttribute("PieceKind") == "Shelf" then "Shelf" else "Pedestal"
end

-- what gets hidden under a drawn skin: the block itself, and for the counter also its Register mesh
local function hideUnder(part: BasePart, hidden: boolean)
	local value = if hidden then 1 else 0
	part.LocalTransparencyModifier = value
	-- the server's fallback light on the block (SkinService) would stack on the model's own SkinLight: two lights on one
	-- piece made model skins far too bright (2026-12-04). Off on this screen while the model covers the block.
	local blockLight = part:FindFirstChild("SkinLight")
	if blockLight and blockLight:IsA("PointLight") then
		blockLight.Enabled = not hidden and part.Transparency < 0.99
	end
	if isCounterBody(part) then
		for _, sibling in (part.Parent :: Instance):GetChildren() do
			if sibling ~= part and sibling:IsA("BasePart") then
				sibling.LocalTransparencyModifier = value
			end
		end
	end
end

local function farAway(part: BasePart): boolean
	local cam = workspace.CurrentCamera
	return cam ~= nil and (part.Position - cam.CFrame.Position).Magnitude > MODEL_DRAW_STUDS
end

local function clear(part: BasePart)
	local m = drawn[part]
	if m then
		orbits[m] = nil
		fxOn[m] = nil
		m:Destroy()
		drawn[part] = nil
	end
	hideUnder(part, false)
end

local function place(part: BasePart, model: Model)
	model:PivotTo(part.CFrame * CFrame.new(0, -part.Size.Y / 2, 0) * FRAME[kindOf(part)])
end

-- ===== motifs (look.motif = { kind = ..., colors = {...} }): each skin set's own moving companions =====
-- Every piece is named OrbitStar (Reduce effects hides it); emitters SkinAura, so the same switch covers them.

local function piece(model: Model, shape: Enum.PartType, size: Vector3, colour: Color3, material: Enum.Material?): Part
	local p = Instance.new("Part")
	p.Name = "OrbitStar"
	p.Shape = shape
	p.Size = size
	p.Material = material or Enum.Material.Neon
	p.Color = colour
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Transparency = if reduceEffects() then 1 else 0
	p.CFrame = model:GetPivot()
	p.Parent = model
	return p
end

local function glints(parent: Instance, colour: Color3, rate: number, sz: number)
	local e = Instance.new("ParticleEmitter")
	e.Name = "SkinAura"
	e.Texture = SPARKLE
	e.Color = ColorSequence.new(colour, Color3.new(1, 1, 1))
	e.LightEmission = 1
	e.LightInfluence = 0
	e.Rate = rate
	e.Lifetime = NumberRange.new(0.5, 0.9)
	e.Speed = NumberRange.new(0, 0.2)
	e.SpreadAngle = Vector2.new(180, 180)
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, sz), NumberSequenceKeypoint.new(1, 0) })
	e.Enabled = not reduceEffects()
	e.Parent = parent
end

local function attach(part: BasePart, pos: Vector3?): Attachment
	local a = Instance.new("Attachment")
	a.Position = pos or Vector3.zero
	a.Parent = part
	return a
end

local function beam(a0: Attachment, a1: Attachment, colour: Color3, width: number, transparency: number)
	local b = Instance.new("Beam")
	b.Attachment0 = a0
	b.Attachment1 = a1
	b.Color = ColorSequence.new(colour)
	b.LightEmission = 1
	b.LightInfluence = 0
	b.Width0, b.Width1 = width, width
	b.Transparency = NumberSequence.new(transparency)
	b.FaceCamera = true
	b.Segments = 1
	b.Enabled = not reduceEffects()
	b.Parent = a0.Parent
end

local function counts(kind: string, shelf: number, cashier: number, pedestal: number): number
	return if kind == "Shelf" then shelf elseif kind == "Cashier" then cashier else pedestal
end

-- a spread of n x positions across the piece's width (evenly, with a little jitter so it doesn't look gridded)
local function spread(n: number, width: number, i: number, rnd: Random): number
	local step = width / n
	return -width / 2 + step * (i - 0.5) + rnd:NextNumber(-0.25, 0.25) * step
end

local MOTIFS = {}

-- Cosmic Harmony: a constellation above the piece: twinkling stars joined by faint star-lines
function MOTIFS.constellation(model: Model, colors: { Color3 }, kind: string, size: Vector3, list: { Orb }, rnd: Random)
	local n = counts(kind, 6, 5, 4)
	local prev: Attachment? = nil
	for i = 1, n do
		local c = colors[(i - 1) % #colors + 1]
		local star = piece(model, Enum.PartType.Ball, Vector3.one * 0.26, c)
		glints(star, c, 2.5, 0.45)
		local a = attach(star)
		if prev then
			beam(prev, a, colors[#colors], 0.05, 0.55)
		end
		prev = a
		table.insert(list, {
			part = star, mode = "hover", phase = rnd:NextNumber(0, 6.28), speed = rnd:NextNumber(0.8, 1.3),
			x = spread(n, size.X - 0.6, i, rnd), y = size.Y + 0.9 + (if i % 2 == 0 then 0.7 else 0) + rnd:NextNumber(0, 0.4),
			z = rnd:NextNumber(-0.25, 0.25) * size.Z, amp = 0.12, fade = "twinkle",
		})
	end
end

-- Retro Arcade: little neon pixel cubes hopping up in 8-bit steps
function MOTIFS.pixels(model: Model, colors: { Color3 }, kind: string, size: Vector3, list: { Orb }, rnd: Random)
	local n = counts(kind, 7, 5, 4)
	for i = 1, n do
		local cube = piece(model, Enum.PartType.Block, Vector3.one * 0.32, colors[(i - 1) % #colors + 1])
		table.insert(list, {
			part = cube, mode = "rise", phase = rnd:NextNumber(0, 1), speed = rnd:NextNumber(0.28, 0.4),
			x = spread(n, size.X - 0.4, i, rnd), y = size.Y + 0.2, z = rnd:NextNumber(-0.3, 0.3) * size.Z,
			rise = 2.6, sway = 0, step = 0.14, fade = "ends",
		})
	end
end

-- Cozy Cabin: hearth embers flickering up off the top and swaying in the warm air
function MOTIFS.embers(model: Model, colors: { Color3 }, kind: string, size: Vector3, list: { Orb }, rnd: Random)
	local n = counts(kind, 8, 6, 4)
	for i = 1, n do
		local ember = piece(model, Enum.PartType.Ball, Vector3.one * rnd:NextNumber(0.12, 0.2), colors[(i - 1) % #colors + 1])
		table.insert(list, {
			part = ember, mode = "rise", phase = rnd:NextNumber(0, 1), speed = rnd:NextNumber(0.25, 0.4),
			x = spread(n, size.X - 0.4, i, rnd), y = size.Y + 0.05, z = rnd:NextNumber(-0.3, 0.3) * size.Z,
			rise = 3.2, sway = 0.35, fade = "ends", base = 0.1,
		})
	end
end

-- Pasko: glowing parol stars hanging on strings, gently swinging
function MOTIFS.parols(model: Model, colors: { Color3 }, kind: string, size: Vector3, list: { Orb }, rnd: Random)
	local n = counts(kind, 3, 2, 1)
	for i = 1, n do
		local c = colors[(i - 1) % #colors + 1]
		local x = if n == 1 then 0 else -size.X / 2 + size.X * (i - 0.5) / n
		local hook = piece(model, Enum.PartType.Block, Vector3.one * 0.05, c)
		hook.Transparency = 1
		hook.Name = "ParolHook" -- never shown, so Reduce effects leaves it alone
		hook.CFrame = model:GetPivot() * CFrame.new(x, size.Y + 2.6, 0)
		local star = piece(model, Enum.PartType.Block, Vector3.new(0.5, 0.5, 0.08), c)
		local tail = piece(model, Enum.PartType.Block, Vector3.new(0.06, 0.5, 0.04), c) -- the parol's tassel tail
		glints(star, c, 2, 0.35)
		beam(attach(hook), attach(star, Vector3.new(0, 0.32, 0)), Color3.fromRGB(240, 225, 190), 0.03, 0.2)
		local phase = rnd:NextNumber(0, 6.28)
		table.insert(list, { part = hook, mode = "hover", phase = 0, speed = 0, x = x, y = size.Y + 2.6, z = 0, amp = 0 }) -- follows the piece
		table.insert(list, { part = star, mode = "swing", phase = phase, speed = 1.3, x = x, y = size.Y + 2.6, z = 0, len = 1.2, amp = 0.25, diamond = true })
		table.insert(list, { part = tail, mode = "swing", phase = phase, speed = 1.3, x = x, y = size.Y + 2.6, z = 0, len = 1.65, amp = 0.25 })
	end
end

-- Beach House: glassy bubbles wobbling up from the front and fading out
function MOTIFS.bubbles(model: Model, colors: { Color3 }, kind: string, size: Vector3, list: { Orb }, rnd: Random)
	local n = counts(kind, 7, 5, 3)
	for i = 1, n do
		local d = rnd:NextNumber(0.3, 0.5)
		local bubble = piece(model, Enum.PartType.Ball, Vector3.one * d, colors[(i - 1) % #colors + 1]) -- soft see-through neon: glass reads as grey dots at this size
		table.insert(list, {
			part = bubble, mode = "rise", phase = rnd:NextNumber(0, 1), speed = rnd:NextNumber(0.12, 0.2),
			x = spread(n, size.X, i, rnd), y = 0.6, z = -size.Z / 2 - 0.35, rise = size.Y + 2.2, sway = 0.25,
			fade = "ends", base = 0.55,
		})
	end
end

-- Banig Weave: fireflies wandering round the piece, blinking on and off
function MOTIFS.fireflies(model: Model, colors: { Color3 }, kind: string, size: Vector3, list: { Orb }, rnd: Random)
	local n = counts(kind, 7, 5, 3)
	for i = 1, n do
		local fly = piece(model, Enum.PartType.Ball, Vector3.one * 0.15, colors[(i - 1) % #colors + 1])
		glints(fly, fly.Color, 1, 0.25)
		table.insert(list, {
			part = fly, mode = "wander", phase = rnd:NextNumber(0, 6.28), speed = rnd:NextNumber(0.25, 0.45),
			x = spread(n, size.X, i, rnd), y = size.Y * rnd:NextNumber(0.6, 1.2), z = -size.Z / 2 - 0.3,
			ax = rnd:NextNumber(0.6, 1.1), ay = rnd:NextNumber(0.3, 0.6), az = rnd:NextNumber(0.2, 0.5), fade = "blink",
		})
	end
end

-- Spooky Parlor: ghost wisps looping figure-eights over the piece, fading in and out, with a faint tail
function MOTIFS.wisps(model: Model, colors: { Color3 }, kind: string, size: Vector3, list: { Orb }, rnd: Random)
	local n = counts(kind, 3, 2, 2)
	for i = 1, n do
		local c = colors[(i - 1) % #colors + 1]
		local wisp = piece(model, Enum.PartType.Ball, Vector3.one * 0.34, c)
		local a0, a1 = attach(wisp, Vector3.new(0, 0.15, 0)), attach(wisp, Vector3.new(0, -0.15, 0))
		local trail = Instance.new("Trail")
		trail.Attachment0, trail.Attachment1 = a0, a1
		trail.Color = ColorSequence.new(c)
		trail.LightEmission = 1
		trail.Lifetime = 0.9
		trail.Transparency = NumberSequence.new(0.4, 1)
		trail.WidthScale = NumberSequence.new(1, 0)
		trail.FaceCamera = true
		trail.Enabled = not reduceEffects()
		trail.Parent = wisp
		table.insert(list, {
			part = wisp, mode = "wander", phase = (i - 1) / n * 6.28, speed = 0.55,
			x = if n == 1 then 0 else spread(n, size.X * 0.6, i, rnd), y = size.Y + 0.9, z = 0,
			ax = math.min(size.X * 0.3, 2.4), ay = 0.35, az = math.min(size.Z * 0.5, 1.2), fade = "twinkle", base = 0.15,
		})
	end
end

-- Winter Lodge: snowflakes spinning down past the piece
function MOTIFS.snow(model: Model, colors: { Color3 }, kind: string, size: Vector3, list: { Orb }, rnd: Random)
	local n = counts(kind, 9, 6, 4)
	for i = 1, n do
		local flake = piece(model, Enum.PartType.Block, Vector3.new(0.3, 0.3, 0.03), colors[(i - 1) % #colors + 1])
		table.insert(list, {
			part = flake, mode = "rise", phase = rnd:NextNumber(0, 1), speed = rnd:NextNumber(0.12, 0.18),
			x = spread(n, size.X + 0.6, i, rnd), y = size.Y + 2.6, z = -size.Z / 2 - 0.3 + rnd:NextNumber(0, 0.3),
			rise = -(size.Y + 2.3), sway = 0.4, spin = rnd:NextNumber(1, 2) * (if i % 2 == 0 then 1 else -1), fade = "ends",
		})
	end
end

-- Gilded Showcase: gold-leaf flakes fluttering down past the piece, catching the light
function MOTIFS.goldleaf(model: Model, colors: { Color3 }, kind: string, size: Vector3, list: { Orb }, rnd: Random)
	local n = counts(kind, 8, 6, 4)
	for i = 1, n do
		local leaf = piece(model, Enum.PartType.Block, Vector3.new(0.26, 0.02, 0.2), colors[(i - 1) % #colors + 1], Enum.Material.Foil)
		leaf.Reflectance = 0.3
		glints(leaf, Color3.fromRGB(255, 236, 170), 1.2, 0.3)
		table.insert(list, {
			part = leaf, mode = "rise", phase = rnd:NextNumber(0, 1), speed = rnd:NextNumber(0.1, 0.15),
			x = spread(n, size.X + 0.4, i, rnd), y = size.Y + 2.4, z = -size.Z / 2 - 0.25 + rnd:NextNumber(0, 0.3),
			rise = -(size.Y + 2.2), sway = 0.45, spin = rnd:NextNumber(1.5, 2.5) * (if i % 2 == 0 then 1 else -1), fade = "ends",
		})
	end
end

-- Runic Antique: glowing rune stones hovering in a row above the piece, turning and lighting up one after another
function MOTIFS.runes(model: Model, colors: { Color3 }, kind: string, size: Vector3, list: { Orb }, rnd: Random)
	local n = counts(kind, 5, 4, 3)
	for i = 1, n do
		local c = colors[(i - 1) % #colors + 1]
		local stone = piece(model, Enum.PartType.Block, Vector3.new(0.42, 0.55, 0.08), Color3.fromRGB(46, 40, 58), Enum.Material.Slate)
		stone.Name = "OrbitStar"
		-- the carved glyph: a thin neon cross on the stone's face, moved with it (welded would need unanchoring)
		local glyph = piece(model, Enum.PartType.Block, Vector3.new(0.08, 0.36, 0.1), c)
		local bar = piece(model, Enum.PartType.Block, Vector3.new(0.26, 0.07, 0.1), c)
		glints(glyph, c, 1.5, 0.3)
		local x = spread(n, size.X - 0.4, i, rnd)
		local y = size.Y + 1 + 0.3 * math.sin(i * 1.3)
		local phase = (i - 1) * 0.9 -- they light in sequence
		for _, part in { stone, glyph, bar } do
			table.insert(list, {
				part = part, mode = "hover", phase = phase, speed = 0.9, x = x, y = y, z = 0, amp = 0.12, spin = 0.5,
				fade = if part ~= stone then "twinkle" else nil,
			})
		end
	end
end

-- Celestial Ascension: shafts of warm light rising from the top, and motes of light drifting up through them
function MOTIFS.ascension(model: Model, colors: { Color3 }, kind: string, size: Vector3, list: { Orb }, rnd: Random)
	local shafts = counts(kind, 3, 2, 1)
	for i = 1, shafts do
		local x = if shafts == 1 then 0 else -size.X * 0.35 + size.X * 0.7 * (i - 1) / (shafts - 1)
		local foot = piece(model, Enum.PartType.Block, Vector3.one * 0.05, colors[1])
		foot.Name = "LightFoot" -- never shown
		foot.Transparency = 1
		local head = piece(model, Enum.PartType.Block, Vector3.one * 0.05, colors[1])
		head.Name = "LightFoot"
		head.Transparency = 1
		local b = Instance.new("Beam")
		b.Attachment0 = attach(foot)
		b.Attachment1 = attach(head)
		b.Color = ColorSequence.new(colors[1])
		b.LightEmission = 1
		b.LightInfluence = 0
		b.Width0, b.Width1 = 1.2, 0.5
		b.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(0.7, 0.6), NumberSequenceKeypoint.new(1, 1) })
		b.FaceCamera = true
		b.Enabled = not reduceEffects()
		b.Parent = foot
		table.insert(list, { part = foot, mode = "hover", phase = 0, speed = 0, x = x, y = size.Y, z = 0, amp = 0 })
		table.insert(list, { part = head, mode = "hover", phase = i, speed = 0.6, x = x, y = size.Y + 3.2, z = 0, amp = 0.3 })
	end
	local n = counts(kind, 8, 6, 4)
	for i = 1, n do
		local mote = piece(model, Enum.PartType.Ball, Vector3.one * rnd:NextNumber(0.16, 0.26), colors[(i - 1) % #colors + 1])
		table.insert(list, {
			part = mote, mode = "rise", phase = rnd:NextNumber(0, 1), speed = rnd:NextNumber(0.15, 0.22),
			x = spread(n, size.X * 0.8, i, rnd), y = size.Y * 0.3, z = -size.Z / 2 - 0.2, rise = size.Y + 2.5, sway = 0.2,
			fade = "ends", base = 0.1,
		})
	end
end

-- Machuca Tiles: little cement tiles in the colourway's colours hovering above the piece and flipping over, like a mosaic being laid
function MOTIFS.tiles(model: Model, colors: { Color3 }, kind: string, size: Vector3, list: { Orb }, rnd: Random)
	local n = counts(kind, 6, 5, 3)
	for i = 1, n do
		local c = colors[(i - 1) % #colors + 1]
		local tile = piece(model, Enum.PartType.Block, Vector3.new(0.6, 0.07, 0.6), c, Enum.Material.SmoothPlastic)
		local inlay = piece(model, Enum.PartType.Block, Vector3.new(0.28, 0.09, 0.28), colors[i % #colors + 1])
		inlay.CFrame = tile.CFrame
		local x = spread(n, size.X - 0.4, i, rnd)
		local y = size.Y + 0.9 + 0.35 * (i % 2)
		local phase = rnd:NextNumber(0, 6.28)
		for _, part in { tile, inlay } do
			table.insert(list, { part = part, mode = "hover", phase = phase, speed = 0.8, x = x, y = y, z = 0, amp = 0.15, spin = 0.4, flip = 0.6 })
		end
	end
end

buildMotif = function(model: Model, look: any, kind: string, size: Vector3)
	local m = look.motif
	local fn = type(m) == "table" and MOTIFS[m.kind]
	if not fn then
		return
	end
	local list = orbits[model] or {}
	-- seeded by the skin id + position so every piece looks a little different but stays the same each time it is drawn
	local p = model:GetPivot().Position
	local rnd = Random.new(math.floor(p.X * 7 + p.Z * 13) + #tostring(model:GetAttribute("SkinId")))
	fn(model, m.colors or { look.light or Color3.new(1, 1, 1) }, kind, size, list, rnd)
	orbits[model] = list
end

-- where a companion piece is at time t (in the model's own frame), and how see-through (nil = leave it)
local function motifFrame(o: Orb, t: number): (CFrame, number?)
	local base = o.base or 0
	if o.mode == "rise" then
		local tt = if o.step then math.floor(t / o.step) * o.step else t
		local p = (tt * o.speed + o.phase) % 1
		local y = o.y + p * (o.rise or 2)
		if o.step then
			y = math.floor(y / 0.25) * 0.25 -- snap to a pixel grid
		end
		local sway = (o.sway or 0) * math.sin(p * 6.28 * 1.5 + o.phase * 6.28)
		local spin = if o.spin then CFrame.Angles(0, t * o.spin, t * o.spin * 0.5) else CFrame.identity
		local alpha = base
		if o.fade == "ends" then
			alpha = base + (1 - base) * math.max(0, 1 - math.min(p, 1 - p) * 6) -- in over the first 1/6, out over the last
		end
		return CFrame.new(o.x + sway, y, o.z) * spin, alpha
	elseif o.mode == "wander" then
		local a = t * o.speed + o.phase
		local x = o.x + (o.ax or 1) * math.sin(a)
		local y = o.y + (o.ay or 0.3) * math.sin(a * 1.7 + 1)
		local z = o.z + (o.az or 0.5) * math.sin(a * 2) -- double frequency: a figure-eight
		local alpha: number? = nil
		if o.fade == "blink" then
			local b = (math.sin(t * 2.2 + o.phase * 3) + 1) / 2
			alpha = 1 - math.clamp((b - 0.35) * 2.2, 0, 1) -- dark most of the time, a soft flash now and then
		elseif o.fade == "twinkle" then
			alpha = base + 0.5 * (1 - (math.sin(t * 1.4 + o.phase) + 1) / 2)
		end
		return CFrame.new(x, y, z), alpha
	elseif o.mode == "swing" then
		local ang = (o.amp or 0.25) * math.sin(t * o.speed + o.phase)
		local len = o.len or 1
		local turn = if o.diamond then CFrame.Angles(0, 0, math.pi / 4) else CFrame.identity
		return CFrame.new(o.x, o.y, o.z) * CFrame.Angles(ang, 0, ang * 0.4) * CFrame.new(0, -len, 0) * turn, nil
	end
	-- hover: bob gently in place, maybe turning (spin) or flipping over (flip, round its own X axis)
	local y = o.y + (o.amp or 0.15) * math.sin(t * o.speed + o.phase)
	local spin = if o.spin then CFrame.Angles(0, t * o.spin, 0) else CFrame.identity
	if o.flip then
		spin *= CFrame.Angles(t * o.flip + o.phase, 0, 0)
	end
	local alpha: number? = nil
	if o.fade == "twinkle" then
		alpha = 0.6 * (1 - (math.sin(t * 2.6 * o.speed + o.phase * 2) + 1) / 2) ^ 2
	end
	return CFrame.new(o.x, y, o.z) * spin, alpha
end

-- Neon on skins was too bright (2026-12-04, Ace): Neon glows by its colour's brightness and the town's Bloom (threshold 1.5)
-- turns bright Neon into big halos. Every Neon part of a drawn skin keeps its hue but loses some brightness; large Neon
-- surfaces lose more (they bloom the most). Colours set every frame (Nebula) go through neonTone too.
local NEON_DIM, NEON_DIM_BIG, NEON_BIG_AREA = 0.86, 0.72, 6 -- 0.78 / 0.62 read too dull (Ace 2026-12-04: "light but not too bright")
local function neonTone(c: Color3, area: number?): Color3
	local h, sat, v = c:ToHSV()
	return Color3.fromHSV(h, sat, v * (if area and area > NEON_BIG_AREA then NEON_DIM_BIG else NEON_DIM))
end
local function dimNeon(model: Model)
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") and d.Material == Enum.Material.Neon then
			local sz = d.Size
			d.Color = neonTone(d.Color, math.max(sz.X * sz.Y, sz.Y * sz.Z, sz.X * sz.Z))
		end
	end
end

-- A soft near-white light just above every skin model, aimed down (2026-12-04, Ace: "more lighting ... so the kids will be able
-- to enjoy the colors"). It lights the paint itself in its true colours instead of tinting it like SkinLight does, so it is not
-- an effect: it stays on when the piece is still or far, and with Reduce effects (setFx skips it).
local FILL_COLOR = Color3.fromRGB(255, 244, 228)
local function addFill(model: Model, kind: string)
	local cf, size = model:GetBoundingBox()
	local holder = model.PrimaryPart or model:FindFirstChildWhichIsA("BasePart", true)
	if holder == nil then
		return
	end
	local att = Instance.new("Attachment")
	att.Name = "SkinFillSpot"
	att.Parent = holder -- parent first: WorldCFrame needs the part to measure from
	att.WorldCFrame = CFrame.lookAt(cf.Position + Vector3.new(0, size.Y / 2 + 2.2, 0), cf.Position - Vector3.new(0, size.Y, 0))
	local fill = Instance.new("SpotLight")
	fill.Name = "SkinFill"
	fill.Face = Enum.NormalId.Front
	fill.Angle = 120
	fill.Color = FILL_COLOR
	fill.Brightness = if kind == "Pedestal" then 0.7 else 0.85
	fill.Range = size.Y + 4
	fill.Shadows = false
	fill.Parent = att
end

local function addAura(model: Model, look: any, kind: string)
	local _, size = model:GetBoundingBox()
	if look.light then
		local glow = model:FindFirstChild("Glow", true) or model.PrimaryPart or model:FindFirstChildWhichIsA("BasePart", true)
		if glow then
			local light = Instance.new("PointLight")
			light.Name = "SkinLight"
			light.Color = look.light
			light.Range = if kind ~= "Pedestal" then 12 else 9 -- was 14 / 10 and 1.4 (too bright), then 11 / 8 and 0.75 (too dull)
			light.Brightness = 0.95
			light.Shadows = false
			light.Parent = glow
		end
	end
	if look.pulse then
		model:SetAttribute("Pulse", true) -- the Heartbeat loop in Start breathes its light and neon
	end
	if look.aura then
		-- a low invisible plate round the base that breathes out dark, slowly rising mist
		local plate = Instance.new("Part")
		plate.Name = "AuraEmitter"
		plate.Anchored = true
		plate.CanCollide = false
		plate.CanQuery = false
		plate.CanTouch = false
		plate.CastShadow = false
		plate.Transparency = 1
		-- wider than the piece, so the mist starts round it (mist that starts inside is hidden by the stone)
		plate.Size = Vector3.new(size.X + 2.4, 0.4, size.Z + 2.4)
		plate.CFrame = model:GetPivot() * CFrame.new(0, 0.3, 0)
		plate.Parent = model
		local mist = Instance.new("ParticleEmitter")
		mist.Name = "SkinAura"
		mist.Texture = SMOKE
		-- a dark purple mist (Sean, 2026-11-24): low light emission so it stays dark, clearly visible in daylight
		mist.Color = ColorSequence.new(look.aura, look.aura:Lerp(look.light or look.aura, 0.25))
		-- the smoke texture is very soft: a DARK aura needs near-solid puffs and some emission to read (tested in Play);
		-- a LIGHT aura (gold) at that strength blows the whole room out, so it gets a thin, see-through haze instead
		local c = look.aura
		-- three strengths by how bright the colour is (2026-12-04: a mid colour such as Sakura's rose pink got the near-solid,
		-- glowing dark-mist setting and fogged the whole shop pink): dark = near-solid puffs, mid = a soft veil, light = a thin haze
		local lum = c.R * 0.3 + c.G * 0.59 + c.B * 0.11
		local tier = if lum > 0.5 then "light" elseif lum > 0.22 then "mid" else "dark"
		mist.LightEmission = if tier == "dark" then 0.35 elseif tier == "mid" then 0.12 else 0.08
		mist.LightInfluence = 0.4
		mist.Brightness = if tier == "dark" then 2 elseif tier == "mid" then 1 else 0.8
		local t1, t2 = 0, 0.25
		if tier == "mid" then
			t1, t2 = 0.55, 0.75
		elseif tier == "light" then
			t1, t2 = 0.7, 0.86
		end
		mist.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.2, t1),
			NumberSequenceKeypoint.new(0.7, t2),
			NumberSequenceKeypoint.new(1, 1),
		})
		mist.Size = if tier ~= "dark"
			then NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.4), NumberSequenceKeypoint.new(1, 3) })
			else NumberSequence.new({ NumberSequenceKeypoint.new(0, 2), NumberSequenceKeypoint.new(1, 4.2) })
		mist.Lifetime = NumberRange.new(2.5, 3.5)
		mist.Speed = NumberRange.new(0.4, 0.8)
		mist.EmissionDirection = Enum.NormalId.Top
		mist.SpreadAngle = Vector2.new(20, 20)
		mist.Rotation = NumberRange.new(0, 360)
		mist.RotSpeed = NumberRange.new(-15, 15)
		mist.Rate = (if kind ~= "Pedestal" then 16 else 8) * (if tier == "dark" then 1 elseif tier == "mid" then 0.6 else 0.4)
		mist.Enabled = not reduceEffects()
		mist.Parent = plate
	end
	if look.sparkle then
		-- gentle starlight twinkles: one emitter round the top rim, one on the glowing wings (Glow part)
		local function sparkle(parent: Instance, rate: number)
			local s = Instance.new("ParticleEmitter")
			s.Name = "SkinAura" -- same name as the mist so the Reduce effects switch covers it
			s.Texture = SPARKLE
			s.Color = ColorSequence.new(look.sparkle, look.light or look.sparkle)
			s.LightEmission = 1
			s.LightInfluence = 0
			s.Size = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0),
				NumberSequenceKeypoint.new(0.5, 0.35),
				NumberSequenceKeypoint.new(1, 0),
			})
			s.Transparency = NumberSequence.new(0.1)
			s.Lifetime = NumberRange.new(0.8, 1.4)
			s.Speed = NumberRange.new(0.1, 0.4)
			s.SpreadAngle = Vector2.new(180, 180)
			s.Rotation = NumberRange.new(0, 360)
			s.RotSpeed = NumberRange.new(-90, 90)
			s.Rate = rate
			s.Enabled = not reduceEffects()
			s.Parent = parent
		end
		local rim = Instance.new("Part")
		rim.Name = "SparkleRim"
		rim.Anchored = true
		rim.CanCollide = false
		rim.CanQuery = false
		rim.CanTouch = false
		rim.CastShadow = false
		rim.Transparency = 1
		rim.Size = Vector3.new(size.X, 0.2, size.Z)
		rim.CFrame = model:GetPivot() * CFrame.new(0, size.Y + 0.1, 0)
		rim.Parent = model
		sparkle(rim, if kind ~= "Pedestal" then 6 else 3)
		local glow = model:FindFirstChild("Glow", true)
		if glow then
			sparkle(glow, if kind ~= "Pedestal" then 5 else 3)
		end
	end
	if look.swirl then
		model:SetAttribute("Swirl", true) -- the 20 Hz loop in Start shifts the Nebula / NebulaCore colours
	end
	if look.starDust then
		-- tiny stars drifting up from round the base (galaxy skins; instead of the mist)
		local plate = Instance.new("Part")
		plate.Name = "StarDustEmitter"
		plate.Anchored = true
		plate.CanCollide = false
		plate.CanQuery = false
		plate.CanTouch = false
		plate.CastShadow = false
		plate.Transparency = 1
		plate.Size = Vector3.new(size.X + 1.2, 0.2, size.Z + 1.2)
		plate.CFrame = model:GetPivot() * CFrame.new(0, 0.2, 0)
		plate.Parent = model
		local dust = Instance.new("ParticleEmitter")
		dust.Name = "SkinAura" -- covered by the Reduce effects switch
		dust.Texture = SPARKLE
		dust.Color = ColorSequence.new(look.starDust, look.light or look.starDust)
		dust.LightEmission = 1
		dust.LightInfluence = 0
		dust.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0),
			NumberSequenceKeypoint.new(0.3, 0.22),
			NumberSequenceKeypoint.new(1, 0),
		})
		dust.Transparency = NumberSequence.new(0.15)
		dust.Lifetime = NumberRange.new(2.5, 4)
		dust.Speed = NumberRange.new(0.8, 1.5)
		dust.EmissionDirection = Enum.NormalId.Top
		dust.SpreadAngle = Vector2.new(12, 12)
		dust.Rotation = NumberRange.new(0, 360)
		dust.RotSpeed = NumberRange.new(-60, 60)
		dust.Rate = if kind ~= "Pedestal" then 14 else 6
		dust.Enabled = not reduceEffects()
		dust.Parent = plate
	end
	if look.motif then
		buildMotif(model, look, kind, size)
	end
	-- floating diamonds (look.gems = their colour): the model's hidden Gem mesh is cloned into glowing cut diamonds
	-- that drift slowly round the piece, bobbing and spinning, each with soft sparkles (all off with Reduce effects)
	local source = model:FindFirstChild("Gem")
	if look.gems and source and source:IsA("BasePart") then
		local list = orbits[model] or {}
		local count = if kind == "Shelf" then 4 elseif kind == "Cashier" then 3 else 2
		for i = 1, count do
			local g = source:Clone()
			g.Name = "OrbitStar" -- hidden with Reduce effects like the star orbs
			g.Material = Enum.Material.Neon
			g.Color = look.gems
			g.CastShadow = false
			g.Transparency = if reduceEffects() then 1 else 0
			local s = Instance.new("ParticleEmitter")
			s.Name = "SkinAura"
			s.Texture = SPARKLE
			s.Color = ColorSequence.new(look.gems, Color3.new(1, 1, 1))
			s.LightEmission = 1
			s.LightInfluence = 0
			s.Rate = 3
			s.Lifetime = NumberRange.new(0.8, 1.4)
			s.Speed = NumberRange.new(0.2, 0.6)
			s.SpreadAngle = Vector2.new(180, 180)
			s.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.3), NumberSequenceKeypoint.new(1, 0) })
			s.Enabled = not reduceEffects()
			s.Parent = g
			-- a pink light trail as each diamond bobs (off with Reduce effects)
			local half = g.Size.Y * 0.3
			local a0 = Instance.new("Attachment")
			a0.Position = Vector3.new(0, half, 0)
			a0.Parent = g
			local a1 = Instance.new("Attachment")
			a1.Position = Vector3.new(0, -half, 0)
			a1.Parent = g
			local trail = Instance.new("Trail")
			trail.Attachment0 = a0
			trail.Attachment1 = a1
			trail.Color = ColorSequence.new(look.gems, look.light or look.gems)
			trail.LightEmission = 1
			trail.Lifetime = 1.2
			trail.Transparency = NumberSequence.new(0.2, 1)
			trail.WidthScale = NumberSequence.new(1, 0.2)
			trail.FaceCamera = true
			trail.Enabled = not reduceEffects()
			trail.Parent = g
			g.Parent = model
			-- they hover and turn in place over the piece (no more circling): spread across the width, alternating heights
			table.insert(list, {
				part = g,
				mode = "hover",
				phase = (i - 1) * 1.7,
				speed = 0.9,
				x = if count == 1 then 0 else -size.X * 0.36 + size.X * 0.72 * (i - 1) / (count - 1),
				y = size.Y + 0.7 + 0.45 * ((i - 1) % 2),
				z = 0,
				amp = 0.22,
				spin = 1.2,
			})
		end
		orbits[model] = list
	end
	-- falling petals (look.petals, Sakura Starlight): a thin invisible field above the piece drops soft pink petals that sway
	-- down past the shelf and fade (named SkinAura, so Reduce effects turns them off like the rest)
	if look.petals then
		local field = Instance.new("Part")
		field.Name = "PetalField"
		field.Anchored = true
		field.CanCollide = false
		field.CanQuery = false
		field.CanTouch = false
		field.CastShadow = false
		field.Transparency = 1
		field.Size = Vector3.new(size.X + 1.5, 0.2, size.Z + 1.5)
		field.CFrame = model:GetPivot() * CFrame.new(0, size.Y + 3.2, 0)
		field.Parent = model
		local petals = Instance.new("ParticleEmitter")
		petals.Name = "SkinAura"
		petals.Texture = PETAL
		petals.Color = ColorSequence.new(Color3.fromRGB(255, 255, 255), Color3.fromRGB(255, 196, 224))
		petals.LightEmission = 0.35
		petals.LightInfluence = 0.3
		petals.Rate = 2.4
		petals.Lifetime = NumberRange.new(4.5, 6)
		petals.EmissionDirection = Enum.NormalId.Bottom
		petals.Speed = NumberRange.new(0.3, 0.8)
		petals.SpreadAngle = Vector2.new(25, 25)
		petals.Acceleration = Vector3.new(0.35, -0.5, 0.15) -- a gentle drift down and sideways
		petals.Drag = 0.7
		petals.RotSpeed = NumberRange.new(-70, 70)
		petals.Rotation = NumberRange.new(0, 360)
		petals.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.12, 0.42), NumberSequenceKeypoint.new(1, 0.3) })
		petals.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.12, 0.1), NumberSequenceKeypoint.new(0.8, 0.2), NumberSequenceKeypoint.new(1, 1) })
		petals.Enabled = not reduceEffects()
		petals.Parent = field
	end
	if source then
		source:Destroy() -- the hidden template piece itself never shows
	end
end

-- Paintable templates (attribute Paint, e.g. CashierClassic): the colour skins paint its Body / Frame / Top / Trim
-- parts from the look (see Config.Skins, cashier section); everything else keeps the template's own colours.
local function paint(model: Model, look: any)
	local frame = look.frame or look.color:Lerp(Color3.new(0, 0, 0), 0.35)
	local plan = {
		Body = { look.color, look.material, look.reflectance or 0 },
		Frame = { frame, look.material, 0 },
		Top = { look.top or frame, look.topMaterial or look.material, look.reflectance or 0 },
		Trim = { look.trim or frame, look.trimMaterial or look.material, 0 },
		-- the Epic shapes' glow strips take the skin's light colour; without one they keep the template's warm white
		Glow = if look.light then { look.light, Enum.Material.Neon, 0 } else nil,
	}
	for name, p in plan do
		local target = model:FindFirstChild(name)
		if target and target:IsA("BasePart") then
			target.Color, target.Material, target.Reflectance = p[1], p[2], p[3]
		end
	end
end

-- A skin that reuses another skin's model in new colours (look.recolor, Sean 2026-12-09: the Emerald Vault set on the
-- Gilded shapes): { [part name] = { colour, material } }, applied to every part with that name, any template. A part's
-- SurfaceAppearance (painted texture) would hide the new colour, so a recoloured part drops it and shows the material.
local function recolor(model: Model, look: any)
	local map = look and look.recolor
	if type(map) ~= "table" then
		return
	end
	for _, d in model:GetDescendants() do
		local p = d:IsA("BasePart") and map[d.Name]
		if p then
			local painted = d:FindFirstChildOfClass("SurfaceAppearance")
			if painted then
				painted:Destroy()
			end
			d.Color = p[1]
			if p[2] then
				d.Material = p[2]
			end
		end
	end
end

-- Effects on or off for one drawn model (see EFFECT_MAX). Emitters / trails / beams / lights the template itself had off stay off.
local function setFx(model: Model, on: boolean)
	if fxOn[model] == on then
		return
	end
	fxOn[model] = on
	local reduce = reduceEffects()
	model:SetAttribute("FxOn", on and not reduce) -- SecretFx animates only while this is true
	for _, d in model:GetDescendants() do
		if d:IsA("ParticleEmitter") or d:IsA("Trail") or d:IsA("Beam") then
			d.Enabled = on and not reduce and d:GetAttribute("FxAlwaysOff") ~= true
		elseif d:IsA("Light") and d.Name ~= "SkinFill" then
			d.Enabled = on and d:GetAttribute("FxAlwaysOff") ~= true -- the glow light stays with Reduce effects (it isn't motion)
		elseif d:IsA("BasePart") and d.Name == "OrbitStar" then
			d.Transparency = if on and not reduce then 0 else 1
		end
	end
end

local function renderNow(part: BasePart)
	local id = part:GetAttribute("Skin")
	local skin = if type(id) == "string" then Skins.BY_ID[id] else nil
	local template = templateFor(skin)
	local visible = part.Transparency < 0.99
	if not (template and visible) or farAway(part) then
		clear(part)
		return
	end
	local current = drawn[part]
	if current and current:GetAttribute("SkinId") == id then
		place(part, current) -- same skin: just follow the block
		hideUnder(part, true)
		return
	end
	clear(part)
	local model = template:Clone()
	model:SetAttribute("SkinId", id)
	for _, d in model:GetDescendants() do -- the template's own effects that are meant to be off stay off (setFx)
		if (d:IsA("ParticleEmitter") or d:IsA("Trail") or d:IsA("Beam") or d:IsA("Light")) and not d.Enabled then
			d:SetAttribute("FxAlwaysOff", true)
		end
	end
	if template:GetAttribute("Paint") then
		paint(model, skin.look)
	end
	recolor(model, skin.look)
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
		end
	end
	-- fit the block's height (a scaled shop scales its pieces too); a template with a FitWidth attribute (the cash
	-- counter: its register sticks up above the Body) is fitted to the block's width instead. A template with FitHeight
	-- (a crown or spires above the top: Sakura, the 2026-12-05 Relic / Mythic crowns) fits that height, not its whole
	-- height: before, the Sakura shelf was drawn at 71% size and its pedestal at 78% because its spires counted.
	local _, size = model:GetBoundingBox()
	local fitWidth = template:GetAttribute("FitWidth")
	local fitHeight = template:GetAttribute("FitHeight")
	if type(fitWidth) == "number" and fitWidth > 0 then
		if math.abs(fitWidth - part.Size.X) > 0.02 then
			model:ScaleTo(model:GetScale() * part.Size.X / fitWidth)
		end
	elseif type(fitHeight) == "number" and fitHeight > 0 then
		if math.abs(fitHeight - part.Size.Y) > 0.02 then
			model:ScaleTo(model:GetScale() * part.Size.Y / fitHeight)
		end
	elseif size.Y > 0.01 and math.abs(size.Y - part.Size.Y) > 0.02 then
		model:ScaleTo(model:GetScale() * part.Size.Y / size.Y)
	end
	place(part, model)
	addFill(model, kindOf(part))
	addAura(model, skin.look, kindOf(part))
	if skin.look.secret then
		SecretFx.Build(model, skin.look.secret)
	end
	if skin.look.premium then
		local kind = kindOf(part)
		-- the block in the model's own frame: a shelf's length runs along the part's Z (see FRAME)
		local block = if kind == "Shelf" then Vector3.new(part.Size.Z, part.Size.Y, part.Size.X) else part.Size
		PremiumFx.Build(model, skin.look.premium, block, kind)
	end
	dimNeon(model)
	fxOn[model] = true
	setFx(model, false) -- starts still; the effect check turns it on within EFFECT_CHECK_SECONDS if it is one of the nearest
	model.Name = "Skin_" .. part:GetFullName():gsub("%.", "_")
	model.Parent = folder
	drawn[part] = model
	hideUnder(part, true)
end

-- render() only queues: the Heartbeat in Start builds queued pieces within BUILD_BUDGET_SECONDS a frame, nearest first.
local pending: { [BasePart]: boolean } = {}
local function render(part: BasePart)
	pending[part] = true
end

local hooked: { [BasePart]: boolean } = {}

local function hook(part: Instance)
	if not part:IsA("BasePart") or hooked[part] or (part:GetAttribute("PieceId") == nil and not isCounterBody(part)) then
		return
	end
	hooked[part] = true
	part:GetAttributeChangedSignal("Skin"):Connect(function()
		render(part)
	end)
	part:GetPropertyChangedSignal("Transparency"):Connect(function()
		render(part)
	end)
	part:GetPropertyChangedSignal("CFrame"):Connect(function()
		local m = drawn[part]
		if m then
			place(part, m)
		end
	end)
	part.AncestryChanged:Connect(function()
		if part.Parent == nil then
			clear(part)
			hooked[part] = nil
		end
	end)
	render(part)
end

local function hookPlot(plot: Instance)
	for _, name in { "Shelves", "ExhibitSlots" } do
		task.spawn(function()
			local f = plot:WaitForChild(name, 30)
			if not f then
				return
			end
			for _, p in f:GetChildren() do
				hook(p)
			end
			f.ChildAdded:Connect(hook)
		end)
	end
	-- the cash counter (ShopProps.CashCounter.Body); DescendantAdded also catches it streaming back in
	task.spawn(function()
		local props = plot:WaitForChild("ShopProps", 30)
		if not props then
			return
		end
		for _, d in props:GetDescendants() do
			if isCounterBody(d) then
				hook(d)
			end
		end
		props.DescendantAdded:Connect(function(d)
			if isCounterBody(d) then
				hook(d)
			end
		end)
	end)
end

-- A piece outside the shops (the Warehouse showroom, SkinShowroomController): drawn exactly like a shop piece (model, light, aura,
-- motifs, Secret effects) and counted in the same EFFECT_MAX / distance limits. The part needs a PieceId and a PieceKind (Shelf /
-- Pedestal), or must be a part named Body inside a model named CashCounter; its Skin attribute says what to draw.
function SkinModelController.Track(part: BasePart)
	hook(part)
end

-- A still copy of a skin for a 3D card picture (SkinShopController, 2026-12-04, Ace: "show the look of the skin like the
-- inventory"). The same template and paint as in the shop, with the effects stripped (a ViewportFrame draws no particles
-- or lights). A colour-only skin (no look.model) is the plain block in its colour / material, as SkinService paints it;
-- skin = nil is the Classic piece. Returned unparented, pivot at the bottom centre, length along the pivot's X, front =
-- the pivot's LookVector (the template convention); the caller frames the camera from the bounding box.
local CLASSIC_BLOCK = {
	Shelf = { size = Vector3.new(11.2, 4.2, 4.2), color = Color3.fromRGB(216, 185, 138), material = Enum.Material.WoodPlanks },
	Pedestal = { size = Vector3.new(2.8, 4.2, 2.8), color = Color3.fromRGB(217, 210, 197), material = Enum.Material.Concrete },
}
function SkinModelController.Preview(skin: any, kind: string): Model?
	local look = skin and skin.look
	local template = if look then templateFor(skin) else nil
	if template == nil and kind == "Cashier" then
		template = templateFor({ look = { model = "CashierClassic" } }) -- the Classic counter (its template's own colours)
	end
	local model: Model
	if template then
		model = template:Clone()
		if look and template:GetAttribute("Paint") then
			paint(model, look)
		end
		recolor(model, look)
		for _, d in model:GetDescendants() do
			if d:IsA("ParticleEmitter") or d:IsA("Beam") or d:IsA("Trail") or d:IsA("Light") or d:IsA("Script") or d:IsA("LocalScript") then
				d:Destroy()
			end
		end
	else
		local block = CLASSIC_BLOCK[kind]
		if block == nil then
			return nil
		end
		model = Instance.new("Model")
		local body = Instance.new("Part")
		body.Name = "Body"
		body.Size = block.size
		body.CFrame = CFrame.new(0, block.size.Y / 2, 0)
		body.Color = if look then look.color else block.color
		body.Material = if look and look.material then look.material else block.material
		body.Reflectance = if look and look.reflectance then look.reflectance else 0
		body.Parent = model
		if look and look.trim then -- the rim SkinService puts round the top
			local rim = Instance.new("Part")
			rim.Name = "Trim"
			rim.Size = Vector3.new(block.size.X + 0.2, 0.25, block.size.Z + 0.2)
			rim.CFrame = CFrame.new(0, block.size.Y - 0.1, 0)
			rim.Color = look.trim
			rim.Material = look.trimMaterial or Enum.Material.Metal
			rim.Parent = model
		end
		model.WorldPivot = CFrame.new()
	end
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
			if d.Name == "OrbitStar" then
				d.Transparency = 0
			end
		end
	end
	return model
end

function SkinModelController.Init(_others) end

function SkinModelController.Start()
	local f = Instance.new("Folder")
	f.Name = "SkinModels"
	f.Parent = workspace
	folder = f
	task.spawn(function()
		-- Streaming-safe (Phase 2.1): Plots only exists on the client once a plot streams in, so keep
		-- retrying instead of giving up after one timed wait (ChildAdded below covers plots that come later).
		local plots = workspace:WaitForChild("Plots", 30)
		while not plots do
			task.wait(5)
			plots = workspace:WaitForChild("Plots", 30)
		end
		for _, plot in plots:GetChildren() do
			hookPlot(plot)
		end
		plots.ChildAdded:Connect(hookPlot)
		log("ready")
	end)
	-- the camera moves: draw skins that came within range, drop the ones that left it (checked every FAR_CHECK_SECONDS, not every frame)
	task.spawn(function()
		while true do
			task.wait(FAR_CHECK_SECONDS)
			for part in hooked do
				if part.Parent ~= nil then
					local skinId = part:GetAttribute("Skin")
					local has = drawn[part] ~= nil
					local far = farAway(part)
					if has and far then
						render(part)
					elseif not has and not far and type(skinId) == "string" and skinId ~= "" then
						render(part)
					end
				end
			end
		end
	end)
	-- the build queue: nearest pieces first, a few milliseconds of work per frame
	RunService.Heartbeat:Connect(function()
		if next(pending) == nil then
			return
		end
		local cam = workspace.CurrentCamera
		local camPos = if cam then cam.CFrame.Position else Vector3.zero
		local list = {}
		for part in pending do
			table.insert(list, part)
		end
		table.sort(list, function(a, b)
			return (a.Position - camPos).Magnitude < (b.Position - camPos).Magnitude
		end)
		local stop = os.clock() + BUILD_BUDGET_SECONDS
		for _, part in list do
			pending[part] = nil
			if part.Parent ~= nil then
				renderNow(part)
			end
			if os.clock() > stop then
				break -- the rest wait for the next frame
			end
		end
	end)
	-- effects only on the EFFECT_MAX nearest pieces within EFFECT_STUDS
	local function effectCheck()
		local cam = workspace.CurrentCamera
		local camPos = if cam then cam.CFrame.Position else Vector3.zero
		local near = {}
		for _, model in drawn do
			local d = (model:GetPivot().Position - camPos).Magnitude
			if d <= EFFECT_STUDS then
				table.insert(near, { model = model, d = d })
			else
				setFx(model, false)
			end
		end
		table.sort(near, function(a, b)
			return a.d < b.d
		end)
		for i, e in near do
			setFx(e.model, i <= EFFECT_MAX)
		end
	end
	task.spawn(function()
		while true do
			task.wait(EFFECT_CHECK_SECONDS)
			effectCheck()
		end
	end)
	ClientState.OnChanged("settings", function()
		table.clear(fxOn) -- re-apply every model with the new Reduce effects setting
		for _, model in drawn do
			fxOn[model] = true
			setFx(model, false)
		end
		effectCheck()
	end)
	-- moving companions (look.motif, Sakura's diamonds): moved every frame for smooth motion, only near the camera, not with Reduce effects
	RunService.RenderStepped:Connect(function()
		if next(orbits) == nil or reduceEffects() then
			return
		end
		local cam = workspace.CurrentCamera
		local camPos = if cam then cam.CFrame.Position else Vector3.zero
		local t = os.clock()
		local parts, cframes = {}, {}
		for model, list in orbits do
			local pivot = model:GetPivot()
			if fxOn[model] and (pivot.Position - camPos).Magnitude <= ORBIT_DRAW_STUDS then
				for _, o in list do
					local cf, alpha = motifFrame(o, t)
					table.insert(parts, o.part)
					table.insert(cframes, pivot * cf)
					if alpha and math.abs(o.part.Transparency - alpha) > 0.02 then
						o.part.Transparency = alpha
					end
				end
			end
		end
		if #parts > 0 then
			workspace:BulkMoveTo(parts, cframes, Enum.BulkMoveMode.FireCFrameChanged)
		end
	end)
	-- pulse skins (look.pulse): the light and the neon glow slowly breathe (~4 s); steady with Reduce effects on
	local since = 0
	RunService.Heartbeat:Connect(function(dt)
		since += dt
		if since < 1 / 20 then
			return
		end
		since = 0
		local wave = (math.sin(os.clock() * 1.6) + 1) / 2
		local still = reduceEffects()
		for _, model in drawn do
			local swirl = Skins.BY_ID[model:GetAttribute("SkinId")]
			swirl = swirl and model:GetAttribute("Swirl") and swirl.look.swirl
			if swirl then
				-- nebula colour drifts round the swirl colours (~4 s each); first colour only with Reduce effects
				local pos = if still then 0 else (os.clock() / 4) % #swirl
				local i = math.floor(pos)
				local colour = swirl[i + 1]:Lerp(swirl[(i + 1) % #swirl + 1], pos - i)
				local nebula = model:FindFirstChild("Nebula")
				if nebula and nebula:IsA("BasePart") then
					nebula.Color = neonTone(colour, 99)
				end
				local core = model:FindFirstChild("NebulaCore")
				if core and core:IsA("BasePart") then
					core.Color = neonTone(colour:Lerp(Color3.new(1, 1, 1), 0.4))
				end
			end
			if model:GetAttribute("Pulse") then
				local glow = model:FindFirstChild("Glow")
				if glow and glow:IsA("BasePart") then
					glow.Transparency = if still then 0 else 0.3 * (1 - wave)
					local light = glow:FindFirstChild("SkinLight")
					if light and light:IsA("PointLight") then
						light.Brightness = if still then 0.75 else 0.5 + 0.5 * wave
					end
				end
			end
		end
	end)
end

return SkinModelController

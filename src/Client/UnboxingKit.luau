-- UnboxingKit.luau (StarterPlayerScripts.Client.UnboxingKit)
-- Purpose: the tap-to-open show that plays before the Discovery card. A full-screen overlay with a Blender-rendered wooden
-- crate (tools/blender/unbox_crate.py): every tap hits it (squash, jolt, camera shake, sparks) and more light leaks out of its
-- gaps (real renders of the crate at rising glow, so the light comes from the wood, not a circle behind it). 1 tap for a
-- Common, 3 for Uncommon, 4 for Rare+. The last tap blasts the lid off, and every tier adds one moment (docs/39 §3):
-- Common = a dust pop and a bouncy hop, no rays; Uncommon + a sparkle trail and a ring at its feet; Rare + a floor
-- shockwave, one fast spin and a rim outline; Epic + HUD hidden, the overlay in its colour, lightning, a zoom punch and a
-- slow float; Legendary + hit-stop, slow motion, coins, a LEGENDARY stamp and the shop's lamps flickering gold (others see
-- a gold beam over the shop: FindBeamController); golden + a sheen and gold dust. Taps react on the same frame.
-- Sprites: Blender-made white light textures (tools/blender/unbox_vfx.py), tinted per rarity. Client only: the server already
-- rolled the item (DiscoveryController asks for it first); this only decides how the result is shown.
-- Owner: Dev 1 (Ace) with Claude. Depends on: Shared.Config.Rarities, UiTheme.rarityColor, UiSkin.Art, Lighting (blur).
-- API: Unboxing.Play(info, opts) -> "done" | "skip". info = { itemId, name, rarity, golden }, opts = { quick, reduce, sfx }.

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Rarities = require(Shared:WaitForChild("Config"):WaitForChild("Rarities"))
local Items = require(Shared.Config:WaitForChild("Items"))
local UiSkin = require(Shared.Config:WaitForChild("UiSkin"))
local UiTheme = require(script.Parent:WaitForChild("UiTheme"))

local Unboxing = {}
local DEBUG = game:GetService("RunService"):IsStudio() -- logs only in Studio, silent in the live game

local FX = {
	glow = "rbxassetid://93831669035461",
	flare = "rbxassetid://111849707739506",
	star = "rbxassetid://70480965980346",
	rays = "rbxassetid://135275527744049",
	ring = "rbxassetid://119128261946876",
	puff = "rbxassetid://99671732803183",
	bokeh = "rbxassetid://85365306515317",
	shard = "rbxassetid://98894193057604",
	ember = "rbxassetid://85800166901274",
	vignette = "rbxassetid://114364691516249",
}
-- Sean's crate (the same art as the loading screen): the whole closed crate, the crate below its lid, and the lid alone.
-- (A Blender-built wooden crate was tried first and dropped: it read as military. The Blender light/bloom sprites stay.)
local CRATE = {
	closed = "rbxassetid://76804381828872",
	body = "rbxassetid://78407116327087",
	lid = "rbxassetid://129376966282150",
}
local ASPECT = 962 / 845 -- crate picture width / height
local BODY_TOP, BODY_H = 0.3325, 0.6675 -- where the body starts under the lid (fraction of the closed picture)
local LID_ASPECT = 1024 / 322
local CRATE_W = 0.7 -- crate width as a fraction of the stage (docs/39 stage 1: bigger, it was 0.62)
local CRATE_H = CRATE_W / ASPECT
local CRATE_POS = Vector2.new(0.5, 0.62) -- its centre
local MOUTH = Vector2.new(0.5, CRATE_POS.Y - CRATE_H / 2 + CRATE_H * BODY_TOP) -- the seam: where the light comes out
local MAX_PARTICLES = 140

local FONT_TITLE = Font.new("rbxasset://fonts/families/Oswald.json", Enum.FontWeight.Bold)
local FONT_TEXT = Font.new("rbxasset://fonts/families/TitilliumWeb.json", Enum.FontWeight.Bold)
local INK = Color3.fromRGB(43, 27, 20)
local CREAM = Color3.fromRGB(255, 241, 214)
local WHITE = Color3.new(1, 1, 1)

local gui: ScreenGui? = nil

local function log(...)
	if DEBUG then
		print("[UnboxingKit]", ...)
	end
end

local function new(class: string, props: { [string]: any }, parent: Instance?): any
	local o = Instance.new(class)
	for k, v in props do
		(o :: any)[k] = v
	end
	o.Parent = parent
	return o
end

local function tween(o: Instance, seconds: number, props: { [string]: any }, style: Enum.EasingStyle?, dir: Enum.EasingDirection?)
	local t = TweenService:Create(o, TweenInfo.new(seconds, style or Enum.EasingStyle.Quad, dir or Enum.EasingDirection.Out), props)
	t:Play()
	return t
end

local function lerp(a: number, b: number, t: number): number
	return a + (b - a) * t
end

local function sprite(parent: Instance, image: string, x: number, y: number, size: number, color: Color3, transparency: number, z: number): ImageLabel
	return new("ImageLabel", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(x, y),
		Size = UDim2.fromScale(size, size),
		BackgroundTransparency = 1,
		Image = image,
		ImageColor3 = color,
		ImageTransparency = transparency,
		ZIndex = z,
	}, parent)
end

local function ensureGui(): ScreenGui
	if gui and gui.Parent then
		return gui
	end
	gui = new("ScreenGui", {
		Name = "Unboxing",
		IgnoreGuiInset = true,
		ScreenInsets = Enum.ScreenInsets.None,
		ResetOnSpawn = false,
		DisplayOrder = 700, -- over the HUD and the Discovery card, under the title menu
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		Enabled = false,
	}, Players.LocalPlayer:WaitForChild("PlayerGui"))
	return gui :: ScreenGui
end

-- A ViewportFrame showing the item's model from ReplicatedStorage.Assets.Items (the model name is Items[itemId].model, every
-- item has one). Returns the viewport and a function(angle) that orbits the camera round the model (call it every frame to
-- make it turn). nil when the model is missing. Also used by the Discovery card.
local function itemViewport(parent: Instance, itemId: string): (ViewportFrame?, ((number) -> ())?)
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local items = assets and assets:FindFirstChild("Items")
	local def = Items[itemId]
	local template = items and (items:FindFirstChild(def and def.model or itemId) or items:FindFirstChild(itemId))
	if not template then
		return nil, nil
	end
	local vp = new("ViewportFrame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		LightColor = Color3.fromRGB(255, 240, 215),
		Ambient = Color3.fromRGB(140, 120, 110),
		LightDirection = Vector3.new(-0.6, -1, -0.5),
		ZIndex = 20,
	}, parent)
	local model = template:Clone()
	if not model:IsA("Model") then
		local wrap = Instance.new("Model")
		model.Parent = wrap
		model = wrap
	end
	model.Parent = vp
	local cf, size = model:GetBoundingBox()
	local cam = Instance.new("Camera")
	cam.FieldOfView = 35
	cam.Parent = vp
	vp.CurrentCamera = cam
	local dist = math.max(size.X, size.Y, size.Z) * 2.5
	local function orbit(angle: number)
		local eye = cf.Position + Vector3.new(math.sin(angle) * dist, size.Y * 0.35, math.cos(angle) * dist)
		cam.CFrame = CFrame.lookAt(eye, cf.Position)
	end
	orbit(0.5)
	return vp, orbit
end

Unboxing.ItemViewport = itemViewport

-- ===== The real crate in 3D (2026-12-04, Ace: "use the actual crate models ... that exact crate will be the one opened") =====
-- ReplicatedStorage.Assets.UnboxCrates.<boxModel>: the same crate as at the door, cut by tools/blender/crates.py (DF_SPLIT=1)
-- into body parts, Lid_* (a board / dome hinged at the back), FlapL_* / FlapR_* (cardboard flaps hinged at the sides) and
-- Prop_* (things resting on top, which pop off on the first tap). Attributes on the model: Style (flaps | lid | chest | open)
-- and Cut (height of the lid line, studs above the base). Drawn in a ViewportFrame inside the crate frame, so every 2D effect
-- (squash, jolt, light slivers, rays) still works on top. nil when the model is missing: the 2D crate is used instead.
type Crate3D = {
	vp: ViewportFrame,
	style: string,
	setOpen: (amount: number) -> (), -- 0 shut .. 1 wide open (flaps fold right back)
	crack: (amount: number) -> (), -- a small lift of the lid on a tap (0..1), springs back by itself
	popProps: () -> (),
	setGlow: (color: Color3, strength: number) -> (), -- the light inside the crate, seen through the gap
	step: (dt: number) -> (),
	mouth: Vector2, -- where the lid line's front edge is, as a fraction of the crate frame
}

-- Mirrors LIDS in tools/blender/crates.py (style, cut height in studs). Used when the model has no Style / Cut attributes.
local CRATE_LIDS = {
	CrateFree = { "flaps", 1.39 }, CrateStarter = { "open", 1.36 }, CrateYardSale = { "flaps", 1.83 },
	CrateFlea = { "lid", 2.06 }, CrateAntique = { "lid", 2.14 }, CrateEstate = { "chest", 1.585 },
	CrateRoyalAuction = { "lid", 1.45 }, CrateClockwork = { "lid", 1.60 }, CratePorcelain = { "chest", 1.475 },
	CrateGrandMuseum = { "lid", 1.58 }, CrateSovereign = { "chest", 1.585 },
}

local function crateViewport(parent: Instance, crateName: string?, aspect: number): Crate3D?
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local folder = assets and assets:FindFirstChild("UnboxCrates")
	local template = folder and crateName and folder:FindFirstChild(crateName)
	if not (template and template:IsA("Model")) then
		return nil
	end
	-- the viewport is VP_PAD times the crate frame (centred) so props hopping off and the open lid are not clipped at its edge;
	-- the camera backs off by the same factor, so the crate keeps its size on screen
	local VP_PAD = 1.8
	local vp = new("ViewportFrame", {
		Name = "Crate3D", Size = UDim2.fromScale(VP_PAD, VP_PAD), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
		BackgroundTransparency = 1, ZIndex = 11,
		LightColor = Color3.fromRGB(255, 244, 228), LightDirection = Vector3.new(-0.5, -1, -0.7), Ambient = Color3.fromRGB(150, 138, 128),
	}, parent)
	local model = template:Clone()
	model.Parent = vp
	local spec = CRATE_LIDS[crateName :: string] or { "lid", nil }
	local style = tostring(model:GetAttribute("Style") or spec[1])
	-- stand it on the origin, front (+Z) toward the camera
	local bcf, bsize = model:GetBoundingBox()
	local base = Vector3.new(bcf.Position.X, bcf.Position.Y - bsize.Y / 2, bcf.Position.Z)
	model:PivotTo(model:GetPivot() - base)
	local cut = tonumber(model:GetAttribute("Cut")) or spec[2] or bsize.Y * 0.8
	local lids, flapsL, flapsR, props = {}, {}, {}, {}
	local lo, hi = Vector3.new(math.huge, math.huge, math.huge), Vector3.new(-math.huge, -math.huge, -math.huge)
	for _, p in model:GetDescendants() do
		if p:IsA("BasePart") then
			p.Anchored = true
			local n = p.Name
			local entry = { part = p, home = p.CFrame }
			local isProp = n:find("Prop_", 1, true) ~= nil -- names may keep the crate prefix (CrateFree_FlapL_Tape)
			if n:find("Lid_", 1, true) then
				table.insert(lids, entry)
			elseif n:find("FlapL_", 1, true) then
				table.insert(flapsL, entry)
			elseif n:find("FlapR_", 1, true) then
				table.insert(flapsR, entry)
			elseif isProp then
				entry.vel = Vector3.zero
				entry.spin = Vector3.zero
				table.insert(props, entry)
			end
			if not isProp and p.Transparency < 1 then
				local c0, s0 = p.CFrame.Position, p.Size / 2
				lo = Vector3.new(math.min(lo.X, c0.X - s0.X), math.min(lo.Y, c0.Y - s0.Y), math.min(lo.Z, c0.Z - s0.Z))
				hi = Vector3.new(math.max(hi.X, c0.X + s0.X), math.max(hi.Y, c0.Y + s0.Y), math.max(hi.Z, c0.Z + s0.Z))
			end
		end
	end
	-- the light inside: a glowing slab just under the lid line (only seen through the gap / once open)
	local glow = new("Part", {
		Name = "InnerGlow", Anchored = true, Material = Enum.Material.Neon, Color = Color3.fromRGB(255, 226, 150), Transparency = 1,
		Size = Vector3.new((hi.X - lo.X) * 0.86, 0.05, (hi.Z - lo.Z) * 0.86), CFrame = CFrame.new((lo.X + hi.X) / 2, cut - 0.04, (lo.Z + hi.Z) / 2),
	}, model)
	local glowHalo = new("Part", { -- a second, fainter sheet just under the rim: inside the walls so its edges never show
		Name = "InnerHalo", Anchored = true, Material = Enum.Material.Neon, Color = Color3.fromRGB(255, 226, 150), Transparency = 1,
		Size = Vector3.new((hi.X - lo.X) * 0.92, 0.02, (hi.Z - lo.Z) * 0.92), CFrame = CFrame.new((lo.X + hi.X) / 2, cut - 0.015, (lo.Z + hi.Z) / 2),
	}, model)
	-- camera: three-quarter view from the front, a little above, fitted to the crate's size
	local cam = Instance.new("Camera")
	cam.FieldOfView = 30
	cam.Parent = vp
	vp.CurrentCamera = cam
	local centre = Vector3.new((lo.X + hi.X) / 2, (lo.Y + hi.Y) / 2 + 0.15, (lo.Z + hi.Z) / 2)
	local radius = (hi - lo).Magnitude / 2
	local dist = radius / math.tan(math.rad(cam.FieldOfView / 2)) * 1.12 * VP_PAD
	local dir = (CFrame.Angles(0, math.rad(-24), 0) * CFrame.Angles(math.rad(-20), 0, 0)).LookVector * -1 -- from the front-right, above
	cam.CFrame = CFrame.lookAt(centre + dir * dist, centre)
	-- the front edge of the lid line on screen (light slivers and rays come from here)
	local function toFrame(world: Vector3): Vector2
		local p = cam.CFrame:PointToObjectSpace(world)
		local th = math.tan(math.rad(cam.FieldOfView / 2))
		local ny = p.Y / (-p.Z * th)
		local nx = p.X / (-p.Z * th * aspect)
		return Vector2.new(0.5 + nx / 2 * VP_PAD, 0.5 - ny / 2 * VP_PAD) -- in the crate frame's 0-1 space, not the padded viewport's
	end
	local mouth = toFrame(Vector3.new((lo.X + hi.X) / 2, cut, hi.Z))
	-- hinges: lid / dome on the back edge (-Z), flaps on the left / right edges
	local hingeBack = Vector3.new(0, cut, lo.Z)
	local open, crackAmt = 0, 0
	local function pose()
		local a = math.clamp(open + crackAmt, 0, 1.2)
		if #lids > 0 then
			local swing = CFrame.new(hingeBack) * CFrame.Angles(-math.rad(112) * a, 0, 0) * CFrame.new(-hingeBack)
			for _, e in lids do
				e.part.CFrame = swing * e.home
			end
		end
		local hl, hr = Vector3.new(lo.X, cut, 0), Vector3.new(hi.X, cut, 0)
		local fold = math.rad(200) * a
		for _, e in flapsL do
			e.part.CFrame = CFrame.new(hl) * CFrame.Angles(0, 0, fold) * CFrame.new(-hl) * e.home
		end
		for _, e in flapsR do
			e.part.CFrame = CFrame.new(hr) * CFrame.Angles(0, 0, -fold) * CFrame.new(-hr) * e.home
		end
	end
	local popped = false
	local glowStrength = 0
	local c3d: Crate3D = {
		vp = vp,
		style = style,
		mouth = mouth,
		setOpen = function(amount)
			open = amount
			pose()
		end,
		crack = function(amount)
			crackAmt = math.max(crackAmt, amount)
			pose()
		end,
		popProps = function()
			if popped then
				return
			end
			popped = true
			for i, e in props do -- each one hops off in its own direction, spinning
				local side = if i % 2 == 0 then 1 else -1
				e.vel = Vector3.new(side * (2 + math.random() * 2), 5 + math.random() * 2, 1 + math.random() * 2)
				e.spin = Vector3.new(math.random() * 6 - 3, math.random() * 8 - 4, side * (3 + math.random() * 4))
			end
		end,
		setGlow = function(color, strength)
			glowStrength = strength
			glow.Color = color
			glowHalo.Color = color
			glow.Transparency = 1 - math.clamp(strength, 0, 1)
			glowHalo.Transparency = 1 - math.clamp(strength * 0.45, 0, 0.6)
		end,
		step = function(dt)
			if crackAmt > 0 then -- the lid springs back down after a hit
				crackAmt = math.max(0, crackAmt - dt * 0.9)
				pose()
			end
			if popped then
				for _, e in props do
					e.vel += Vector3.new(0, -26, 0) * dt
					local p = e.part
					p.CFrame = (p.CFrame + e.vel * dt) * CFrame.Angles(e.spin.X * dt, e.spin.Y * dt, e.spin.Z * dt)
					p.Transparency = math.min(1, p.Transparency + dt * 1.4)
				end
			end
			if glowStrength > 0 then -- the light inside flickers a little
				local n = math.noise(os.clock() * 6.3, 1.7) * 0.25
				glow.Transparency = math.clamp(1 - glowStrength * (0.85 + n), 0, 1)
			end
		end,
	}
	pose()
	return c3d
end

-- No spoilers (Ace + Sean): the colour of the light climbs a rarity ladder tap by tap but never past gold (Legendary). A Relic,
-- Mythic or Secret only shows itself as a glitch in the light on the last tap; its own colour waits for the burst.
local LADDER = { "Common", "Uncommon", "Rare", "Epic", "Legendary" }
local function tapTint(rarityIndex: number, n: number, taps: number): Color3
	local top = math.clamp(rarityIndex, 1, #LADDER)
	local step = math.clamp(math.ceil(top * n / taps), 1, top)
	local c = UiTheme.rarityColor(LADDER[step])
	return if step == 1 then Color3.fromRGB(255, 226, 150) else c:Lerp(WHITE, 0.25) -- Common: the plain warm light
end
Unboxing.FX = FX

-- docs/39 stage 1-3: every tier adds one moment. How long the find holds on screen after the burst, by power (rarity index,
-- +1 for golden): Common is a quick pop, Legendary gets a real beat.
local HOLD_BY_POWER = { 0.9, 1.2, 1.45, 2.1, 2.9, 3.1, 3.3, 3.5 }
local GOLD = Color3.fromRGB(255, 200, 58)

-- the same item model again, flat in one colour, drawn just behind it a little bigger: reads as a rim outline (Rare+) or,
-- in front with a moving band, as a sheen (golden). Viewports cannot use Highlight, so this fakes it.
local function silhouette(parent: Instance, itemId: string, color: Color3, scale: number, z: number): (ViewportFrame?, ((number) -> ())?)
	local vp, orbitFn = itemViewport(parent, itemId)
	if not vp then
		return nil, nil
	end
	vp.AnchorPoint = Vector2.new(0.5, 0.5)
	vp.Position = UDim2.fromScale(0.5, 0.5)
	vp.Size = UDim2.fromScale(scale, scale)
	vp.ZIndex = z
	vp.Ambient = Color3.new(1, 1, 1)
	vp.LightColor = Color3.new(0, 0, 0)
	for _, d in vp:GetDescendants() do
		if d:IsA("BasePart") then
			d.Color = color
			d.Material = Enum.Material.SmoothPlastic
			if d:IsA("MeshPart") then
				d.TextureID = ""
			end
		elseif d:IsA("Decal") or d:IsA("Texture") or d:IsA("SurfaceAppearance") then
			d:Destroy()
		end
	end
	return vp, orbitFn
end

-- a jagged bolt of light between two points of the stage (scale coordinates; the stage is square). Returns its segments.
local function bolt(parent: Instance, ax: number, ay: number, bx: number, by: number, color: Color3, z: number): { Frame }
	local segs = {}
	local n = 7
	local px, py = ax, ay
	local dx, dy = bx - ax, by - ay
	local len = math.sqrt(dx * dx + dy * dy)
	local nx, ny = -dy / math.max(len, 1e-4), dx / math.max(len, 1e-4) -- the side direction, for the zig-zag
	for i = 1, n do
		local t = i / n
		local off = if i == n then 0 else (math.random() - 0.5) * len * 0.22
		local qx, qy = ax + dx * t + nx * off, ay + dy * t + ny * off
		local mx, my = (px + qx) / 2, (py + qy) / 2
		local sl = math.sqrt((qx - px) ^ 2 + (qy - py) ^ 2)
		local f = new("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(mx, my), Size = UDim2.new(sl, 0, 0, 3),
			Rotation = math.deg(math.atan2(qy - py, qx - px)), BackgroundColor3 = color:Lerp(WHITE, 0.55), BorderSizePixel = 0, ZIndex = z,
		}, parent)
		new("UIStroke", { Color = color, Thickness = 2.5, Transparency = 0.35 }, f)
		table.insert(segs, f)
		px, py = qx, qy
	end
	return segs
end

-- Plays the show. Yields until it is over. Returns "skip" if the player pressed Skip all.
function Unboxing.Play(info: { itemId: string, name: string?, rarity: string?, golden: boolean? }, opts: { quick: boolean?, reduce: boolean?, sfx: ((string) -> ())?, autoTap: number?, crate: string? }?): string
	opts = opts or {}
	local quick = opts.quick == true
	local reduce = opts.reduce == true
	local function sfx(name: string)
		if opts.sfx then
			opts.sfx(name)
		end
	end

	local rarityName = info.rarity or "Common"
	local def = Rarities[rarityName]
	local power = math.clamp((def and def.index or 1) + (if info.golden then 1 else 0), 1, 8) -- 1 (Common) .. 8
	local color = UiTheme.rarityColor(rarityName)
	local hot = color:Lerp(WHITE, 0.45)
	-- a Common is one tap (docs/39 stage 1: a quick pop, ≤ 1.5 s); Uncommon 3; Rare and up 4
	local taps = if quick or reduce or power <= 1 then 1 elseif power >= 3 then 4 else 3
	local intensity = if quick then 0.65 else 1

	local screen = ensureGui()
	screen.Enabled = true
	local root = new("Frame", { Name = "Root", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Active = true }, screen)
	local dim = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromRGB(10, 6, 5), BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = 1 }, root)
	local vig = new("ImageLabel", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Image = FX.vignette, ImageColor3 = Color3.new(0, 0, 0), ImageTransparency = 1, ZIndex = 2 }, root)
	local holder = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.9, 0.9), BackgroundTransparency = 1, ZIndex = 3 }, root)
	local punchScale = new("UIScale", {}, holder) -- the "FOV punch" of the overlay (Epic+)
	local stage = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 }, holder)
	new("UIAspectRatioConstraint", { AspectRatio = 1 }, stage)
	local flash = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = WHITE, BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = 60 }, root)

	local blur = Lighting:FindFirstChild("DfUnboxBlur") or new("BlurEffect", { Name = "DfUnboxBlur", Size = 0 }, Lighting)
	tween(blur, 0.2, { Size = if reduce then 6 else 12 })
	tween(dim, 0.2, { BackgroundTransparency = 0.3 })
	tween(vig, 0.2, { ImageTransparency = 0.25 })

	-- layers (low to high): rays, crate, particles / rings / flare, reveal
	local rays = sprite(stage, FX.rays, MOUTH.X, MOUTH.Y, 1.7, color, 1, 5)
	local crate = new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(CRATE_POS.X, CRATE_POS.Y), Size = UDim2.fromScale(CRATE_W, CRATE_H),
		BackgroundTransparency = 1, ZIndex = 10,
	}, stage)
	local crateScale = new("UIScale", {}, crate)
	local shadow = new("ImageLabel", {
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 1.02), Size = UDim2.fromScale(1.15, 0.2), BackgroundTransparency = 1,
		Image = FX.glow, ImageColor3 = Color3.new(0, 0, 0), ImageTransparency = 0.4, ZIndex = 9,
	}, crate)
	-- the open crate's dark inside, with a pool of light in it (shown after the burst)
	local inside = new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, BODY_TOP + 0.012), Size = UDim2.fromScale(0.9, 0.1), BackgroundColor3 = Color3.fromRGB(58, 36, 22),
		BorderSizePixel = 0, ZIndex = 10, Visible = false,
	}, crate)
	new("UICorner", { CornerRadius = UDim.new(0, 6) }, inside)
	local insideLight = new("ImageLabel", {
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, BODY_TOP + 0.01), Size = UDim2.fromScale(1.1, 0.5), BackgroundTransparency = 1,
		Image = FX.glow, ImageColor3 = Color3.fromRGB(255, 220, 140), ImageTransparency = 1, ZIndex = 12,
	}, crate)
	local crateImg = new("ImageLabel", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Image = CRATE.closed, ZIndex = 11 }, crate)
	local lit = new("ImageLabel", { -- the same crate again in hot light, faded in tap by tap: the wood itself gets brighter
		Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Image = CRATE.closed, ImageColor3 = Color3.fromRGB(255, 226, 150), ImageTransparency = 1, ZIndex = 13,
	}, crate)
	local openImg = new("ImageLabel", { Position = UDim2.fromScale(0, BODY_TOP), Size = UDim2.fromScale(1, BODY_H), BackgroundTransparency = 1, Image = CRATE.body, ZIndex = 11, Visible = false }, crate)
	local lid = new("ImageLabel", {
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.2), Size = UDim2.fromScale(1.12, 1.12 * ASPECT / LID_ASPECT),
		BackgroundTransparency = 1, Image = CRATE.lid, ZIndex = 14, Visible = false,
	}, crate)
	-- the real crate, if its unboxing model exists: replaces the flat picture (the 2D light effects stay on top of it)
	local c3d = crateViewport(crate, opts.crate, ASPECT)
	local MOUTH = MOUTH
	if c3d then
		crateImg.Visible = false
		lit.Image = ""
		MOUTH = Vector2.new(CRATE_POS.X - CRATE_W / 2 + CRATE_W * c3d.mouth.X, CRATE_POS.Y - CRATE_H / 2 + CRATE_H * c3d.mouth.Y)
	end
	local rarityIndex = def and def.index or 1
	local tint = Color3.fromRGB(255, 226, 150) -- the light's colour right now (climbs with the taps, see tapTint)
	-- light leaking out along the lid seam: a soft wide bloom, a hot thin line, and beams that grow with every tap
	local seamBloom = new("ImageLabel", {
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, BODY_TOP), Size = UDim2.fromScale(1.15, 0.32), BackgroundTransparency = 1,
		Image = FX.glow, ImageColor3 = Color3.fromRGB(255, 205, 110), ImageTransparency = 1, ZIndex = 15,
	}, crate)
	local seamLine = new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, BODY_TOP + 0.003), Size = UDim2.fromScale(0.9, 0.012), BackgroundColor3 = Color3.fromRGB(255, 240, 190),
		BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = 16,
	}, crate)
	new("UICorner", { CornerRadius = UDim.new(1, 0) }, seamLine)
	new("UIGradient", { Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.2, 0), NumberSequenceKeypoint.new(0.8, 0), NumberSequenceKeypoint.new(1, 1) }) }, seamLine)
	-- No static beams: the light is alive. `leak` is how hard it is trying to get out; every frame the bloom and the seam line
	-- flicker with noise, light slivers squirt out of the cracks and die, and a glint sweeps across the lid (all driven by leak).
	local sheenClip = new("Frame", { Name = "SheenClip", Size = UDim2.fromScale(1, BODY_TOP + 0.03), BackgroundTransparency = 1, ClipsDescendants = true, ZIndex = 16 }, crate)
	local fxLayer = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 20 }, stage)
	local revealLayer = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 30 }, stage)
	-- the lens streak along the seam (flares on every tap)
	local streak = sprite(fxLayer, FX.flare, MOUTH.X, MOUTH.Y, 0.3, WHITE, 1, 22)
	if c3d then -- the seam light sits on the real lid line
		local my = c3d.mouth.Y
		rays.Position = UDim2.fromScale(MOUTH.X, MOUTH.Y)
		seamBloom.Position = UDim2.fromScale(0.5, my)
		seamLine.Position = UDim2.fromScale(0.5, my + 0.003)
		insideLight.Position = UDim2.fromScale(0.5, my)
		sheenClip.Visible = false
	end

	local hint = new("TextLabel", {
		AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.93), Size = UDim2.fromScale(0.5, 0.05), BackgroundTransparency = 1,
		FontFace = FONT_TITLE, Text = "TAP THE CRATE!", TextColor3 = CREAM, TextScaled = true, ZIndex = 40,
	}, stage)
	new("UIStroke", { Color = INK, Thickness = 3 }, hint)
	local pips = {}
	for i = 1, taps do
		local p = new("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5 + (i - (taps + 1) / 2) * 0.055, 0.08), Size = UDim2.fromScale(0.03, 0.03),
			BackgroundColor3 = Color3.fromRGB(90, 59, 40), BorderSizePixel = 0, ZIndex = 40, Visible = not (quick or reduce),
		}, stage)
		new("UICorner", { CornerRadius = UDim.new(1, 0) }, p)
		new("UIAspectRatioConstraint", { AspectRatio = 1 }, p)
		new("UIStroke", { Color = INK, Thickness = 2 }, p)
		pips[i] = p
	end
	local skipBtn = new("TextButton", {
		Name = "SkipButton", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -20, 0, 20), Size = UDim2.fromOffset(120, 40), BackgroundColor3 = INK, BackgroundTransparency = 0.15,
		FontFace = FONT_TEXT, Text = "SKIP ALL ▶", TextColor3 = CREAM, TextSize = 17, AutoButtonColor = true, ZIndex = 70,
	}, root)
	new("UICorner", { CornerRadius = UDim.new(0, 20) }, skipBtn)
	new("UIStroke", { Color = Color3.fromRGB(90, 59, 40), Thickness = 2.5 }, skipBtn)
	new("UIScale", { Scale = math.clamp((workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize.Y or 720) / 720, 0.7, 1.25) }, skipBtn)

	-- ===== particles + shake: one Heartbeat =====
	local particles = {}
	local rayFade = 0
	local shake = 0
	local t0 = os.clock()
	local function spawn(image: string, x: number, y: number, vx: number, vy: number, gravity: number, life: number, s0: number, s1: number, a0: number, tint: Color3, spin: number?, z: number?)
		if reduce or #particles >= MAX_PARTICLES then
			return
		end
		local o = sprite(fxLayer, image, x, y, s0, tint, 1, z or 1)
		table.insert(particles, { o = o, x = x, y = y, vx = vx, vy = vy, g = gravity, life = life, age = 0, s0 = s0, s1 = s1, a0 = a0, spin = spin or 0, rot = math.random() * 360 })
	end
	-- ----- the living light at the seam -----
	local leak, leakTarget = 0.12, 0.12 -- 0 = nothing .. ~1 = blazing; taps push it up, it settles back toward the target
	local seamActive = true -- false once the lid has gone (the burst takes over)
	local burstDone = false -- after the burst: the open crate's light keeps flickering and shooting slivers
	local emitAcc, sweepAcc = 0, 0.5
	local slivers = {}
	local WARM = Color3.fromRGB(255, 226, 150)
	local function spawnSliver(big: number?)
		if reduce or #slivers >= 45 then
			return
		end
		local x = MOUTH.X + (math.random() - 0.5) * CRATE_W * 0.82
		local h = (0.1 + math.random() * 0.22) * (0.55 + 0.6 * leak) * (big or 1)
		local w = 0.018 + math.random() * 0.03
		local o = new("ImageLabel", {
			AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(x, MOUTH.Y + 0.012), Size = UDim2.fromScale(w, h * 0.3), BackgroundTransparency = 1,
			Image = FX.ember, ImageColor3 = if math.random() < 0.3 then WHITE else WARM, ImageTransparency = 1, ZIndex = 21,
		}, fxLayer)
		table.insert(slivers, { o = o, x = x, y = MOUTH.Y + 0.012, w = w, h = h, age = 0, life = 0.28 + math.random() * 0.45, sway = math.random() * 6.28, vy = -(0.04 + math.random() * 0.14) })
	end
	local function sweep()
		-- a bright glint slides across the lid, like light catching the wood as it flexes
		local bar = new("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(-0.15, 0.5), Size = UDim2.fromScale(0.13, 1.7), Rotation = 18,
			BackgroundColor3 = Color3.fromRGB(255, 244, 210), BackgroundTransparency = 0, BorderSizePixel = 0, ZIndex = 17,
		}, sheenClip)
		new("UIGradient", { Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, math.clamp(0.7 - 0.4 * leak, 0.2, 0.8)), NumberSequenceKeypoint.new(1, 1) }) }, bar)
		tween(bar, 0.5 - 0.15 * math.min(leak, 1), { Position = UDim2.fromScale(1.15, 0.5) }, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
		task.delay(0.6, function()
			bar:Destroy()
		end)
	end

	local timeScale = 1 -- < 1 = the Legendary slow-motion beat (particles only)
	local conn = RunService.Heartbeat:Connect(function(realDt)
		local dt = realDt * timeScale
		for i = #particles, 1, -1 do
			local p = particles[i]
			p.age += dt
			local t = p.age / p.life
			if t >= 1 then
				p.o:Destroy()
				table.remove(particles, i)
			else
				p.vy += p.g * dt
				p.x += p.vx * dt
				p.y += p.vy * dt
				if p.floor and p.y > p.floor and p.vy > 0 then -- coins bounce on the floor line
					p.y = p.floor
					p.vy = -p.vy * 0.42
					p.vx *= 0.7
					p.spin *= 0.6
				end
				local s = lerp(p.s0, p.s1, t)
				p.rot += p.spin * dt
				p.o.Position = UDim2.fromScale(p.x, p.y)
				p.o.Size = UDim2.fromScale(s, s)
				p.o.Rotation = p.rot
				p.o.ImageTransparency = 1 - p.a0 * math.min(t / 0.06, 1) * (if p.floor then math.min(1, (1 - t) * 4) else (1 - t) ^ 0.6)
			end
		end
		rays.Rotation = (os.clock() - t0) * 16
		rays.ImageTransparency = 1 - rayFade
		-- the light at the seam: flickers with noise (never the same twice), settles toward its target after every tap
		local tNow = os.clock() - t0
		leak += (leakTarget - leak) * math.min(1, dt * 5)
		if c3d then
			c3d.step(dt)
			if seamActive then
				c3d.setGlow(tint, math.clamp(leak * 0.7, 0, 0.9))
			end
		end
		if seamActive then
			local n = math.clamp(0.5 + math.noise(tNow * 7.3, 0.5) * 0.9 + math.noise(tNow * 19.7, 4.2) * 0.4, 0, 1)
			local lv = math.min(leak, 1.3)
			seamBloom.ImageTransparency = math.clamp(0.9 - 0.7 * lv * (0.65 + 0.55 * n), 0.05, 1)
			seamBloom.Size = UDim2.fromScale(1.1 + 0.25 * lv, 0.24 + 0.22 * lv * (0.8 + 0.4 * n))
			seamLine.BackgroundTransparency = math.clamp(1 - lv * (0.45 + 0.65 * n), 0, 1)
			seamLine.Size = UDim2.fromScale(0.9, 0.005 + 0.024 * lv * (0.5 + 0.9 * n))
			lit.ImageTransparency = math.clamp(0.93 - 0.5 * lv * (0.7 + 0.5 * n), 0.2, 1)
			emitAcc += dt * (1.5 + 22 * lv)
			while emitAcc >= 1 do
				emitAcc -= 1
				spawnSliver()
			end
			sweepAcc -= dt
			if sweepAcc <= 0 and not reduce then
				sweepAcc = math.max(0.3, 2.0 - 1.5 * math.min(lv, 1)) + math.random() * 0.5
				sweep()
			end
		end
		if burstDone then
			local n2 = math.clamp(0.5 + math.noise(tNow * 6.1, 9.3) * 0.9 + math.noise(tNow * 21.3, 2.2) * 0.4, 0, 1)
			insideLight.ImageTransparency = math.clamp(0.28 - 0.3 * n2, 0, 1)
			emitAcc += dt * (6 + 10 * math.min(leak, 1))
			while emitAcc >= 1 do
				emitAcc -= 1
				spawnSliver(1.5)
			end
		end
		for i = #slivers, 1, -1 do
			local s = slivers[i]
			s.age += dt
			local t = s.age / s.life
			if t >= 1 then
				s.o:Destroy()
				table.remove(slivers, i)
			else
				s.y += s.vy * dt
				local grow = 0.3 + 0.7 * math.min(t / 0.3, 1)
				s.o.Position = UDim2.fromScale(s.x, s.y)
				s.o.Size = UDim2.fromScale(s.w * (1 - 0.3 * t), s.h * grow)
				s.o.Rotation = math.sin(t * 9 + s.sway) * 8
				s.o.ImageTransparency = 1 - 0.95 * math.min(t / 0.1, 1) * (1 - t) ^ 1.3
			end
		end
		if shake > 0.0004 then
			stage.Position = UDim2.fromScale(0.5 + (math.random() - 0.5) * shake, 0.5 + (math.random() - 0.5) * shake)
			shake *= 0.8
		elseif stage.Position ~= UDim2.fromScale(0.5, 0.5) then
			stage.Position = UDim2.fromScale(0.5, 0.5)
		end
	end)

	-- the crate drops in and lands with a thud and a puff of dust, then breathes while it waits for the first tap
	local count = 0 -- taps so far
	if not reduce then
		local home = UDim2.fromScale(CRATE_POS.X, CRATE_POS.Y)
		crate.Position = UDim2.fromScale(CRATE_POS.X, CRATE_POS.Y - 0.55)
		tween(crate, 0.4, { Position = home }, Enum.EasingStyle.Bounce)
		task.delay(0.24, function()
			sfx("unboxLand")
			shake = 0.012
			for _ = 1, 4 do
				spawn(FX.puff, CRATE_POS.X + (math.random() - 0.5) * CRATE_W, CRATE_POS.Y + CRATE_H / 2, (math.random() - 0.5) * 0.3, -0.03 - math.random() * 0.03, 0, 0.8 + math.random() * 0.4, 0.08, 0.2, 0.45, Color3.fromRGB(235, 222, 200), (math.random() - 0.5) * 20, 8)
			end
		end)
		task.delay(0.5, function()
			while crate.Parent and count == 0 do
				tween(crateScale, 0.7, { Scale = 1.025 }, Enum.EasingStyle.Sine)
				task.wait(0.7)
				if count > 0 or not crate.Parent then
					break
				end
				tween(crateScale, 0.7, { Scale = 1 }, Enum.EasingStyle.Sine)
				task.wait(0.7)
			end
		end)
	end

	-- ===== input =====
	local tapEvent = Instance.new("BindableEvent")
	local phase = Instance.new("BindableEvent") -- "burst" | "skip"
	local skipped = false
	local tapZone = new("TextButton", { Name = "TapZone", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Text = "", AutoButtonColor = false, ZIndex = 50 }, root)
	tapZone.Activated:Connect(function()
		tapEvent:Fire()
	end)
	local keyConn = UserInputService.InputBegan:Connect(function(input, processed)
		if not processed and (input.KeyCode == Enum.KeyCode.Space or input.KeyCode == Enum.KeyCode.Return or input.KeyCode == Enum.KeyCode.ButtonA) then
			tapEvent:Fire()
		end
	end)
	skipBtn.Activated:Connect(function()
		skipped = true
		phase:Fire("skip")
		tapEvent:Fire()
	end)

	local restores: { () -> () } = {} -- undo world / HUD changes (Epic+ hides the HUD, Legendary flickers the shop lamps)
	local function cleanup()
		conn:Disconnect()
		keyConn:Disconnect()
		for _, fn in restores do
			pcall(fn)
		end
		table.clear(restores)
		tween(blur, 0.2, { Size = 0 })
		tween(dim, 0.2, { BackgroundTransparency = 1 })
		task.delay(0.25, function()
			root:Destroy()
			screen.Enabled = false
			if blur.Parent and blur.Size < 0.5 then
				blur:Destroy()
			end
		end)
	end

	task.spawn(function() -- hint pulse
		while hint.Parent and hint.Visible do
			tween(hint, 0.5, { TextTransparency = 0.4 }, Enum.EasingStyle.Sine)
			task.wait(0.5)
			if not hint.Parent then
				break
			end
			tween(hint, 0.5, { TextTransparency = 0 }, Enum.EasingStyle.Sine)
			task.wait(0.5)
		end
	end)

	-- ===== a tap: reacts on the same frame, never blocks the next tap =====
	local jolt = 0 -- bumped every tap so an older shake stops when a newer one starts
	local function onTap(n: number)
		local t = n / taps
		sfx("unboxTap" .. math.min(n, 4))
		-- the light climbs the rarity ladder but never past gold (no spoilers); Relic+ glitch on the last tap
		tint = tapTint(rarityIndex, n, taps)
		seamBloom.ImageColor3 = tint
		seamLine.BackgroundColor3 = tint:Lerp(WHITE, 0.5)
		pips[n].BackgroundColor3 = tint
		if c3d then
			c3d.crack(0.05 + 0.07 * t)
			if n == 1 then
				c3d.popProps()
			end
		end
		if n == taps and rarityIndex >= 6 and not reduce then
			task.spawn(function()
				local glitch = { WHITE, Color3.fromRGB(255, 60, 90), Color3.fromRGB(80, 230, 255), Color3.new(0.1, 0.1, 0.1) }
				for _ = 1, 7 do
					tint = glitch[math.random(1, #glitch)]
					seamBloom.ImageColor3 = tint
					seamLine.BackgroundColor3 = tint
					shake = math.max(shake, 0.012)
					task.wait(0.05 + math.random() * 0.05)
				end
				tint = tapTint(rarityIndex, n, taps)
				seamBloom.ImageColor3 = tint
			end)
		end
		-- more light leaks out of the seam: the target rises, and every hit makes it flare up and then settle back (it flickers
		-- by itself every frame, see the Heartbeat above); a burst of slivers squirts out on the hit
		local lv = if taps == 1 then 0.85 else t
		leakTarget = 0.3 + 0.75 * lv
		leak = leakTarget + 0.55
		if not reduce then
			for _ = 1, 5 + n * 3 do
				spawnSliver(1.3)
			end
			sweepAcc = 0 -- a glint right away
		end
		if reduce then
			return
		end
		jolt += 1
		local mine = jolt
		shake = 0.006 + 0.014 * t
		crateScale.Scale = 0.9 - 0.03 * t -- the hit: squash down at once, then spring back past 1
		tween(crateScale, 0.2, { Scale = 1 }, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
		task.spawn(function()
			local dir = if n % 2 == 1 then 1 else -1
			for _, r in { 4 + 5 * t, -3 - 4 * t, 2 + 2 * t, 0 } do
				if jolt ~= mine then
					return
				end
				tween(crate, 0.04, { Rotation = r * dir })
				task.wait(0.045)
			end
		end)
		-- sparks squirting out of the cracks
		for _ = 1, 3 + n * 2 do
			local x = MOUTH.X + (math.random() - 0.5) * CRATE_W * 0.6
			local a = math.rad(-90 + (math.random() - 0.5) * 60)
			local sp = 0.25 + math.random() * 0.35 * (0.6 + t)
			spawn(FX.ember, x, MOUTH.Y + 0.02, math.cos(a) * sp, math.sin(a) * sp, 0.8, 0.5 + math.random() * 0.4, 0.035, 0.012, 1, if math.random() < 0.6 then Color3.fromRGB(255, 226, 150) else WHITE, 0, 23)
		end
		for _ = 1, 1 + n do
			local x = MOUTH.X + (math.random() - 0.5) * CRATE_W * 0.7
			local g = sprite(fxLayer, FX.star, x, MOUTH.Y + 0.03 + math.random() * 0.12, 0.03, WHITE, 1, 24)
			local s = 0.06 + 0.07 * math.random() * (0.5 + t)
			g.Rotation = math.random(-15, 15)
			tween(g, 0.07, { ImageTransparency = 0, Size = UDim2.fromScale(s, s) })
			task.delay(0.07, function()
				tween(g, 0.25, { ImageTransparency = 1, Size = UDim2.fromScale(s * 0.3, s * 0.3), Rotation = g.Rotation + 35 })
				task.delay(0.3, function()
					g:Destroy()
				end)
			end)
		end
	end
	local tapConn = tapEvent.Event:Connect(function()
		if skipped or count >= taps then
			return
		end
		count += 1
		local ok, err = pcall(onTap, count) -- a visual hiccup must never stop the crate from opening
		if not ok then
			warn("[UnboxingKit] tap effect failed:", err)
		end
		if count == taps then
			phase:Fire("burst")
		end
	end)
	if opts.autoTap then -- test hook (DevTools / console): seconds between automatic taps
		task.spawn(function()
			while root.Parent and count < taps and not skipped do
				task.wait(opts.autoTap :: number)
				if root.Parent then
					tapEvent:Fire()
				end
			end
		end)
	end

	if phase.Event:Wait() == "skip" then
		tapConn:Disconnect()
		cleanup()
		return "skip"
	end
	tapZone.Visible = false
	hint.Visible = false

	-- ===== the burst: hit-stop, then everything at once =====
	sfx("unboxBurst")
	local epic = power >= 4 and not quick -- (a quick one, later in the same box, stays small)
	local legendary = power >= 5 and not quick
	if not reduce then
		tween(crateScale, 0.07, { Scale = 0.86 })
		task.wait(if legendary then 0.2 else 0.08) -- Legendary: a longer hit-stop before it blows
	end
	if epic then
		-- the HUD steps aside (docs/39: hidden from Epic up), the overlay takes on the find's colour, and the view punches in
		local playerGui = Players.LocalPlayer:FindFirstChild("PlayerGui")
		if playerGui then
			for _, g in playerGui:GetChildren() do
				if g:IsA("ScreenGui") and g ~= screen and g.Enabled and g.DisplayOrder < 700 then
					g.Enabled = false
					table.insert(restores, function()
						if g.Parent then
							g.Enabled = true
						end
					end)
				end
			end
		end
		tween(dim, 0.25, { BackgroundColor3 = color:Lerp(Color3.new(0, 0, 0), 0.78), BackgroundTransparency = 0.12 })
		if not reduce then
			punchScale.Scale = 1.09
			tween(punchScale, 0.45, { Scale = 1 }, Enum.EasingStyle.Quart)
		end
	end
	if legendary and not reduce then
		timeScale = 0.3 -- a slow-motion beat, then back to speed
		task.delay(0.55, function()
			timeScale = 1
		end)
		-- the shop's own lamps flicker gold behind the overlay (client only, put back after)
		task.spawn(function()
			local plots = workspace:FindFirstChild("Plots")
			local mine
			for _, plot in (if plots then plots:GetChildren() else {}) do
				if plot:GetAttribute("OwnerUserId") == Players.LocalPlayer.UserId then
					mine = plot
					break
				end
			end
			if not mine then
				return
			end
			local lights = {}
			for _, d in mine:GetDescendants() do
				if d:IsA("Light") and d.Enabled and #lights < 24 then
					table.insert(lights, { l = d, c = d.Color, b = d.Brightness })
				end
			end
			local function putBack()
				for _, e in lights do
					if e.l.Parent then
						e.l.Color = e.c
						e.l.Brightness = e.b
					end
				end
			end
			table.insert(restores, putBack)
			for _, level in { 2.2, 0.2, 1.6, 0.4, 2.6, 1.2, 1.8 } do
				for _, e in lights do
					if e.l.Parent then
						e.l.Color = GOLD
						e.l.Brightness = e.b * level
					end
				end
				task.wait(0.09)
			end
			for _, e in lights do
				if e.l.Parent then
					tween(e.l, 1.2, { Color = e.c, Brightness = e.b })
				end
			end
		end)
	end
	local revealAt = os.clock()
	crateImg.Visible = false
	lit.Visible = false
	seamBloom.ImageColor3 = Color3.fromRGB(255, 205, 110)
	if c3d then -- the real lid swings open (flaps fold back) and the light inside takes the find's own colour
		c3d.popProps()
		c3d.setGlow(color, 1)
		tint = color
		task.spawn(function()
			local dur = if reduce then 0.2 else 0.42
			local t1 = os.clock()
			while os.clock() - t1 < dur do
				local k = (os.clock() - t1) / dur
				c3d.setOpen(TweenService:GetValue(k, Enum.EasingStyle.Back, Enum.EasingDirection.Out))
				task.wait()
			end
			c3d.setOpen(1)
		end)
	else
		openImg.Visible = true
		inside.Visible = true
		lid.Visible = true
	end
	-- the seam light turns into the pool of light pouring out of the open crate
	tween(insideLight, 0.12, { ImageTransparency = 0.05, Size = UDim2.fromScale(1.4, 0.7) })
	tween(seamBloom, 0.2, { ImageTransparency = 0.25, Size = UDim2.fromScale(1.5, 0.55) })
	tween(seamLine, 0.15, { BackgroundTransparency = 1 })
	seamActive = false -- the lid is gone: from here the open crate's light flickers instead (burstDone, in the Heartbeat)
	burstDone = true
	sheenClip.Visible = false
	if not reduce then
		for _ = 1, 16 do
			spawnSliver(2.2) -- a fan of long light slivers shoots out of the opening
		end
	end
	tween(crateScale, 0.35, { Scale = 1 }, Enum.EasingStyle.Elastic)
	if reduce then
		tween(lid, 0.25, { ImageTransparency = 1 })
	else
		-- the lid is torn off: up and to the side, spinning, then gone
		tween(lid, 0.6, { Position = UDim2.fromScale(1.15, -0.55), Rotation = 62 }, Enum.EasingStyle.Quad)
		task.delay(0.3, function()
			tween(lid, 0.3, { ImageTransparency = 1 })
		end)
	end
	flash.BackgroundColor3 = hot
	flash.BackgroundTransparency = 1 - (if reduce then 0.2 else (0.4 + power * 0.07) * intensity)
	tween(flash, 0.32, { BackgroundTransparency = 1 }, Enum.EasingStyle.Quad)
	shake = 0.035 * intensity * (0.6 + power * 0.1)
	rayFade = if power <= 1 then 0 else (0.5 + power * 0.07) * intensity -- a Common gets no god rays (docs/39 stage 1)
	rays.ImageColor3 = color
	rays.Size = UDim2.fromScale(0.25, 0.25)
	tween(rays, 0.5, { Size = UDim2.fromScale(1.7 + power * 0.1, 1.7 + power * 0.1) }, Enum.EasingStyle.Quint)
	if not reduce then
		streak.ImageColor3 = hot
		streak.Size = UDim2.fromScale(0.3, 0.3)
		streak.ImageTransparency = 0
		tween(streak, 0.5, { Size = UDim2.fromScale(1.5 * intensity + power * 0.06, 1.5 * intensity + power * 0.06), ImageTransparency = 1 }, Enum.EasingStyle.Quad)
		-- shockwave rings: none for a Common (just the dust), one for Uncommon / Rare, two from Epic
		for k = 1, (if power >= 4 then 2 elseif power >= 2 then 1 else 0) do
			task.delay((k - 1) * 0.09, function()
				local r = sprite(fxLayer, FX.ring, MOUTH.X, MOUTH.Y, 0.15, if k == 1 then hot else color, 0.05, 22)
				tween(r, 0.55 + 0.12 * k, { Size = UDim2.fromScale(1.7 * intensity + 0.3, 1.7 * intensity + 0.3), ImageTransparency = 1 }, Enum.EasingStyle.Quad)
				task.delay(0.9, function()
					r:Destroy()
				end)
			end)
		end
		for _ = 1, math.floor((16 + power * 6) * intensity) do -- embers: fast, hot, with gravity
			local a = math.rad(-90 + (math.random() - 0.5) * 150)
			local sp = 0.5 + math.random() * 0.8
			spawn(FX.ember, MOUTH.X, MOUTH.Y, math.cos(a) * sp, math.sin(a) * sp, 1.1, 0.7 + math.random() * 0.7, 0.055, 0.02, 1, if math.random() < 0.5 then hot else color, 0, 26)
		end
		for _ = 1, 5 do
			spawn(FX.puff, MOUTH.X + (math.random() - 0.5) * 0.3, MOUTH.Y + 0.04, (math.random() - 0.5) * 0.3, -0.06 - math.random() * 0.1, 0, 1.1 + math.random() * 0.5, 0.12, 0.3 + math.random() * 0.15, 0.5, Color3.fromRGB(235, 222, 200), (math.random() - 0.5) * 20, 8)
		end
		if power >= 3 then
			local cols = { color, hot, Color3.fromRGB(255, 200, 58), WHITE }
			for _ = 1, math.floor(power * 8 * intensity) do
				local a = math.rad(-90 + (math.random() - 0.5) * 120)
				local sp = 0.6 + math.random() * 0.9
				spawn(FX.shard, MOUTH.X, MOUTH.Y, math.cos(a) * sp, math.sin(a) * sp, 1.5, 1.2 + math.random() * 0.9, 0.035, 0.035, 1, cols[math.random(1, #cols)], (math.random() - 0.5) * 600, 25)
			end
		end
		if power >= 5 then
			for _ = 1, 14 do
				spawn(FX.bokeh, math.random(), 0.45 + math.random() * 0.5, (math.random() - 0.5) * 0.04, -0.06 - math.random() * 0.06, 0, 2.2 + math.random() * 1.2, 0.05 + math.random() * 0.1, 0.07 + math.random() * 0.1, 0.45, hot, 0, 6)
			end
		end
		if power >= 3 and not quick then
			-- Rare+: a flat shockwave races out along the floor (a squashed ring, so it reads as lying on the ground)
			local wave = sprite(fxLayer, FX.ring, MOUTH.X, CRATE_POS.Y + CRATE_H / 2 - 0.02, 0.2, color:Lerp(WHITE, 0.3), 0.05, 7)
			wave.Size = UDim2.fromScale(0.2, 0.05)
			tween(wave, 0.7, { Size = UDim2.fromScale(1.9, 0.38), ImageTransparency = 1 }, Enum.EasingStyle.Quart)
			task.delay(0.75, function()
				wave:Destroy()
			end)
		end
		if epic then
			-- Epic+: lightning between the crate's top corners and up into the light, flickering a few times
			task.spawn(function()
				local L, R = CRATE_POS.X - CRATE_W * 0.46, CRATE_POS.X + CRATE_W * 0.46
				local top = MOUTH.Y
				for flick = 1, (if legendary then 6 else 4) do
					if not root.Parent then
						return
					end
					local all = {}
					for _, pair in { { L, top, MOUTH.X, 0.3 }, { R, top, MOUTH.X, 0.3 }, { L, top + 0.05, R, top + 0.03 } } do
						for _, s in bolt(fxLayer, pair[1], pair[2], pair[3], pair[4], color, 27) do
							table.insert(all, s)
						end
					end
					if flick == 1 then
						sfx("unboxCrack")
					end
					task.wait(0.06 + math.random() * 0.05)
					for _, s in all do
						s:Destroy()
					end
					task.wait(0.05 + math.random() * 0.12)
				end
			end)
		end
		if legendary then
			-- Legendary: gold coins spill out and bounce on the floor line, and a gold "LEGENDARY" stamp slams down
			sfx("coins")
			local floorY = CRATE_POS.Y + CRATE_H / 2 + 0.01
			for _ = 1, 22 do
				local a = math.rad(-90 + (math.random() - 0.5) * 140)
				local sp = 0.55 + math.random() * 0.75
				local s = 0.035 + math.random() * 0.02
				local o = sprite(fxLayer, UiSkin.Art("Coin"), MOUTH.X, MOUTH.Y, s, WHITE, 1, 26)
				table.insert(particles, {
					o = o, x = MOUTH.X + (math.random() - 0.5) * 0.1, y = MOUTH.Y, vx = math.cos(a) * sp, vy = math.sin(a) * sp, g = 2.2,
					life = 2.4 + math.random() * 0.8, age = 0, s0 = s, s1 = s, a0 = 1, spin = (math.random() - 0.5) * 500, rot = math.random() * 360,
					floor = floorY + (math.random() - 0.5) * 0.04,
				})
			end
			for _, p in pips do
				p.Visible = false
			end
			task.delay(0.65, function()
				if not root.Parent then
					return
				end
				local stamp = new("TextLabel", {
					AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.77, 0.4), Size = UDim2.fromScale(0.42, 0.085), Rotation = -10, -- beside the find, like an ink stamp
					BackgroundTransparency = 1, FontFace = FONT_TITLE, Text = "LEGENDARY", TextColor3 = GOLD, TextScaled = true, ZIndex = 45,
				}, stage)
				new("UIStroke", { Color = INK, Thickness = 4 }, stamp)
				new("UIGradient", { Color = ColorSequence.new(Color3.fromRGB(255, 244, 190), GOLD), Rotation = 90 }, stamp)
				local sc = new("UIScale", { Scale = 2.6 }, stamp)
				stamp.TextTransparency = 1
				tween(stamp, 0.12, { TextTransparency = 0 })
				tween(sc, 0.22, { Scale = 1 }, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
				task.delay(0.2, function()
					shake = math.max(shake, 0.02)
					sfx("unboxLand")
					for _ = 1, 10 do
						spawn(FX.puff, 0.77 + (math.random() - 0.5) * 0.4, 0.42, (math.random() - 0.5) * 0.2, (math.random() - 0.5) * 0.05, 0, 0.7, 0.04, 0.12, 0.4, GOLD, 0, 44)
					end
				end)
			end)
		end
	end

	-- the find rises out of the light
	local item = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.42, 0.42), BackgroundTransparency = 1, ZIndex = 30 }, revealLayer)
	local itemScale = new("UIScale", { Scale = 0.2 }, item)
	sprite(item, FX.glow, 0.5, 0.5, 1.9, color, 0.1, 1)
	local viewport, orbit = itemViewport(item, info.itemId)
	if not viewport then
		sprite(item, UiSkin.Art("Star"), 0.5, 0.5, 0.62, WHITE, 0, 20) -- no real model yet (Dev 2): a star badge
	end
	if not reduce and power >= 2 then
		for i = 1, 3 + power do
			local a = (i / (3 + power)) * math.pi * 2
			local g = sprite(item, FX.star, 0.5 + math.cos(a) * 0.55, 0.5 + math.sin(a) * 0.55, 0.12 + math.random() * 0.1, if i % 2 == 0 then WHITE else hot, 1, 21)
			task.delay(0.15 + i * 0.04, function()
				tween(g, 0.15, { ImageTransparency = 0.1 })
				task.delay(0.4 + math.random() * 0.3, function()
					tween(g, 0.3, { ImageTransparency = 1, Rotation = 60 })
				end)
			end)
		end
	end
	-- Rare+: a rim in the rarity colour (the model again, flat, a little bigger, behind it)
	local rimOrbit
	if power >= 3 and not reduce then
		local rim
		rim, rimOrbit = silhouette(item, info.itemId, color:Lerp(WHITE, 0.2), 1.07, 19)
		if rim then
			rim.ImageTransparency = 1
			tween(rim, 0.3, { ImageTransparency = 0.15 })
		end
	end
	-- golden: a gold copy in front with a bright band sliding across it (a sheen), plus gold dust drifting down
	local sheenOrbit, sheenGrad
	if info.golden and not reduce then
		local sheen
		sheen, sheenOrbit = silhouette(item, info.itemId, Color3.fromRGB(255, 236, 160), 1, 22)
		if sheen then
			sheen.ImageTransparency = 0.25
			sheenGrad = new("UIGradient", {
				Rotation = 25, Offset = Vector2.new(-1, 0),
				Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.42, 1), NumberSequenceKeypoint.new(0.5, 0), NumberSequenceKeypoint.new(0.58, 1), NumberSequenceKeypoint.new(1, 1) }),
			}, sheen)
			task.spawn(function()
				for _ = 1, 2 do
					task.wait(0.35)
					if not sheenGrad.Parent then
						return
					end
					sheenGrad.Offset = Vector2.new(-1, 0)
					tween(sheenGrad, 0.55, { Offset = Vector2.new(1, 0) }, Enum.EasingStyle.Sine)
					task.wait(0.55)
				end
			end)
		end
		for _ = 1, 18 do
			spawn(FX.ember, math.random(), -0.02 - math.random() * 0.2, (math.random() - 0.5) * 0.03, 0.12 + math.random() * 0.1, 0, 2.2 + math.random(), 0.02, 0.012, 0.9, GOLD, (math.random() - 0.5) * 90, 6)
		end
	end
	local rise = if reduce then 0.25 elseif legendary then 0.9 else 0.5
	local REST_Y = 0.25 -- high and big, clear of the (bigger) crate; the name sits below it (docs/39 stage 1)
	local REST = UDim2.fromScale(0.5, REST_Y)
	if power <= 1 and not reduce then
		-- a Common hops out and lands with a soft bounce (docs/39 stage 1)
		tween(item, 0.22, { Position = UDim2.fromScale(0.5, REST_Y - 0.06) }, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
		tween(itemScale, 0.22, { Scale = 1 }, Enum.EasingStyle.Back)
		task.delay(0.22, function()
			tween(item, 0.4, { Position = REST }, Enum.EasingStyle.Bounce, Enum.EasingDirection.Out)
		end)
	else
		tween(item, rise, { Position = REST }, Enum.EasingStyle.Back)
		tween(itemScale, rise, { Scale = 1 }, Enum.EasingStyle.Back)
	end
	if power >= 2 and not reduce then
		-- Uncommon+: a sparkle trail behind the rising find, then a small ring of light at its feet when it settles
		task.spawn(function()
			local t1 = os.clock()
			while os.clock() - t1 < rise and root.Parent do
				local p = item.Position
				spawn(FX.star, p.X.Scale + (math.random() - 0.5) * 0.08, p.Y.Scale + 0.06, (math.random() - 0.5) * 0.05, 0.05, 0, 0.45 + math.random() * 0.3, 0.05, 0.01, 1, if math.random() < 0.5 then color else hot, 120, 3)
				task.wait(0.025)
			end
			if not root.Parent then
				return
			end
			local feet = sprite(fxLayer, FX.ring, 0.5, REST_Y + 0.19, 0.1, color, 0.1, 4)
			feet.Size = UDim2.fromScale(0.1, 0.025)
			tween(feet, 0.6, { Size = UDim2.fromScale(0.42, 0.1), ImageTransparency = 1 }, Enum.EasingStyle.Quad)
			task.delay(0.65, function()
				feet:Destroy()
			end)
		end)
	end
	if power >= 3 and not reduce then
		sfx("notifyGood") -- Rare+: a light "ting" as it turns
	end
	sfx("unboxReveal")
	-- the sound of a chest really coming open: wood cracking, then a shimmer; rarer finds get a bright rising chime on top
	sfx("unboxCrack")
	task.delay(0.12, function()
		sfx("unboxShimmer")
	end)
	if power >= 4 then
		task.delay(0.3, function()
			sfx("levelUp")
		end)
	end
	-- the leftover seam light dims slowly instead of staying frozen
	task.delay(0.4, function()
		leakTarget = 0.45 -- the pouring light settles into a steady, flickering glow
		tween(seamBloom, 1.2, { ImageTransparency = 0.7 })
	end)

	local label = new("TextLabel", {
		AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.55), Size = UDim2.fromScale(0.9, 0.09), BackgroundTransparency = 1,
		FontFace = FONT_TITLE, Text = string.upper(info.name or info.itemId), TextColor3 = WHITE, TextScaled = true, TextTransparency = 1, ZIndex = 36,
	}, revealLayer)
	new("UIGradient", { Color = ColorSequence.new(WHITE, hot), Rotation = 90 }, label)
	local lstroke = new("UIStroke", { Color = INK, Thickness = 4, Transparency = 1 }, label)
	local pill = new("Frame", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.66), Size = UDim2.fromScale(0.26, 0.06), BackgroundColor3 = color, BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = 36 }, revealLayer)
	new("UICorner", { CornerRadius = UDim.new(1, 0) }, pill)
	local pstroke = new("UIStroke", { Color = INK, Thickness = 3, Transparency = 1 }, pill)
	local ptext = new("TextLabel", {
		Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, FontFace = FONT_TITLE, Text = string.upper(rarityName) .. (if info.golden then "  ·  GOLDEN" else ""),
		TextColor3 = INK, TextScaled = true, TextTransparency = 1, ZIndex = 37,
	}, pill)
	new("UIPadding", { PaddingTop = UDim.new(0.12, 0), PaddingBottom = UDim.new(0.12, 0) }, ptext)
	task.delay(if reduce then 0.05 else 0.22, function()
		tween(label, 0.22, { TextTransparency = 0 }, Enum.EasingStyle.Back)
		tween(lstroke, 0.22, { Transparency = 0 })
		tween(pill, 0.22, { BackgroundTransparency = 0 })
		tween(pstroke, 0.22, { Transparency = 0 })
		tween(ptext, 0.22, { TextTransparency = 0 })
	end)
	if not quick then
		local starCount = math.min(def and def.index or 1, 8)
		for i = 1, starCount do
			local s = sprite(revealLayer, UiSkin.Art("Star"), 0.5 + (i - (starCount + 1) / 2) * 0.06, 0.78, 0, WHITE, 0, 36)
			task.delay(0.35 + i * 0.07, function()
				tween(s, 0.2, { Size = UDim2.fromScale(0.055, 0.055) }, Enum.EasingStyle.Back)
			end)
		end
	end

	local spinConn
	if orbit then
		local started = os.clock()
		local spinOnce = power >= 3 and not reduce -- Rare+: one fast full turn as it arrives, then the normal slow turn
		local speed = if epic then 0.7 else 1.3 -- Epic+ turns slowly and floats
		spinConn = RunService.Heartbeat:Connect(function()
			local e = os.clock() - started
			local a = 0.5 + e * speed
			if spinOnce then
				a += math.pi * 2 * TweenService:GetValue(math.min(e / 0.8, 1), Enum.EasingStyle.Quart, Enum.EasingDirection.Out)
			end
			orbit(a)
			if rimOrbit then
				rimOrbit(a)
			end
			if sheenOrbit then
				sheenOrbit(a)
			end
			if epic and not reduce and e > rise then
				item.Position = UDim2.fromScale(0.5, REST_Y + math.sin((e - rise) * 2.4) * 0.012)
			end
		end)
	end

	-- hold, then hand over to the Discovery card (a tap after a moment, or Skip all, shortens it)
	local hold = if reduce then 0.6 elseif quick then 0.7 else HOLD_BY_POWER[power] + (if info.golden then 0.5 else 0)
	if DEBUG and Players.LocalPlayer:GetAttribute("DF_UnboxHold") then -- Studio test hook: hold longer, for screenshots
		hold += tonumber(Players.LocalPlayer:GetAttribute("DF_UnboxHold")) or 0
	end
	local early = false
	local holdConn = tapEvent.Event:Connect(function()
		if os.clock() - revealAt > 0.45 then
			early = true
		end
	end)
	local holdTap = UserInputService.InputBegan:Connect(function(input)
		if (input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch) and os.clock() - revealAt > 0.45 then
			early = true
		end
	end)
	while os.clock() - revealAt < hold and not early and not skipped do
		task.wait(0.03)
	end
	holdConn:Disconnect()
	holdTap:Disconnect()
	tapConn:Disconnect()
	if spinConn then
		spinConn:Disconnect()
	end
	tween(item, 0.15, { Position = UDim2.fromScale(0.5, REST_Y - 0.04) })
	tween(itemScale, 0.15, { Scale = 1.12 })
	cleanup()
	log("played:", info.itemId, rarityName, "power", power, "taps", taps, if quick then "(quick)" else "", if skipped then "(skip all)" else "")
	return if skipped then "skip" else "done"
end

return Unboxing

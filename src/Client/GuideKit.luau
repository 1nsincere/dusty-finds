-- GuideKit.luau (StarterPlayerScripts.Client.GuideKit)
-- Purpose: the "show me exactly where" kit for Tutorial 3.0 (docs/24 section 9): gold footprints along a real walking path,
-- a gold outline + arrow on the thing to use, a spotlight (dim + ring + hand + hint bubble) on the ONE button to press, and
-- Lola's speech bubble with her face. Visual only: what counts as done is decided by Shared.Tutorial / TutorialController.
-- Layout rule (Ace 2026-12-08, "nothing awkward"): never cover the HUD or a window. Lola hides while a window is spotlit,
-- the hint bubble picks the side of the button that has room, arrows sit above the object's real top, footprints snap to floors.
-- Owner: Dev 3 (Sean), built by Claude. Depends on: NpcKit + Config.Intro (Lola's look), PathfindingService. Client only.

local Players = game:GetService("Players")
local PathfindingService = game:GetService("PathfindingService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Intro = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Intro"))
local NpcKit = require(script.Parent:WaitForChild("NpcKit"))

local GuideKit = {}

local LOCAL_PLAYER = Players.LocalPlayer
local INK = Color3.fromRGB(28, 22, 18)
local CREAM = Color3.fromRGB(255, 246, 228)
local GOLD = Color3.fromRGB(255, 200, 90)
local BROWN = Color3.fromRGB(150, 90, 40)
local FONT = Font.fromEnum(Enum.Font.GothamMedium)
local FONT_BOLD = Font.fromEnum(Enum.Font.GothamBold)

local PRINT_GAP = 2.6 -- studs between footprints
local MAX_PRINTS = 60
local MAX_PATH = 420 -- longer than this (across town): a simple glowing line instead of footprints

local calm = false -- reduce effects: no pulsing / bobbing

local function make(className: string, parent: Instance?, props: { [string]: any }): any
	local o = Instance.new(className)
	if o:IsA("GuiObject") then
		o.BorderSizePixel = 0
	end
	for k, v in props do
		(o :: any)[k] = v
	end
	o.Parent = parent
	return o
end

local function myRoot(): BasePart?
	local character = LOCAL_PLAYER.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root else nil
end

function GuideKit.SetCalm(on: boolean)
	calm = on
end

-- ===== footprints along a real path =====

local pathFolder: Folder? = nil
local prints: { BasePart } = {}
local shownPrints = 0
local pathTarget: BasePart? = nil
local pathLoop = false
local beam: Beam? = nil
local beamFrom: Attachment? = nil
local beamTo: Attachment? = nil

local function folder(): Folder
	if pathFolder == nil or pathFolder.Parent == nil then
		pathFolder = make("Folder", workspace, { Name = "TutorialPath" }) -- client-only parts: never replicate
	end
	return pathFolder :: Folder
end

local function footprint(i: number): BasePart
	local p = prints[i]
	if p == nil then
		p = make("Part", folder(), {
			Name = "Step", Size = Vector3.new(0.42, 0.05, 0.8), Anchored = true, CanCollide = false, CanQuery = false,
			CanTouch = false, CastShadow = false, Material = Enum.Material.Neon, Color = GOLD, Transparency = 1,
		})
		make("SpecialMesh", p, { MeshType = Enum.MeshType.Sphere }) -- an oval sole, not a brick
		prints[i] = p
	end
	return p
end

local function hidePrints(from: number)
	for i = from, #prints do
		prints[i].Transparency = 1
	end
	shownPrints = math.min(shownPrints, from - 1)
end

local function hideBeam()
	if beam then
		beam.Enabled = false
	end
end

local function showBeam(part: BasePart)
	local root = myRoot()
	if root == nil then
		return
	end
	if beamFrom == nil or beamFrom.Parent ~= root then
		if beamFrom then
			beamFrom:Destroy()
		end
		beamFrom = make("Attachment", root, { Name = "GuideFrom", Position = Vector3.new(0, -2.2, 0) })
	end
	beamTo = beamTo or make("Attachment", nil, { Name = "GuideTo" })
	;(beamTo :: Attachment).Parent = part
	;(beamTo :: Attachment).WorldPosition = part.Position
	if beam == nil then
		beam = make("Beam", workspace.Terrain, {
			Name = "TutorialTrail", FaceCamera = true, Width0 = 0.6, Width1 = 0.9, LightEmission = 0.8, LightInfluence = 0,
			Segments = 12, Color = ColorSequence.new(GOLD),
			Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.75), NumberSequenceKeypoint.new(0.3, 0.35), NumberSequenceKeypoint.new(1, 0.2) }),
		})
	end
	local b = beam :: Beam
	b.Attachment0, b.Attachment1, b.Enabled = beamFrom, beamTo, true
end

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude

-- Puts the footprint flat on whatever floor is under `point` (stairs, rugs, the pier), or nil if there is none.
local function floorAt(point: Vector3): Vector3?
	local ignore = { folder() }
	if LOCAL_PLAYER.Character then
		table.insert(ignore, LOCAL_PLAYER.Character)
	end
	rayParams.FilterDescendantsInstances = ignore
	local hit = workspace:Raycast(point + Vector3.new(0, 2.5, 0), Vector3.new(0, -7, 0), rayParams)
	return hit and Vector3.new(point.X, hit.Position.Y + 0.05, point.Z)
end

local function layPath(points: { Vector3 })
	local count = 0
	local side = 1
	local carry = 3 -- the first print 3 studs ahead of my feet (not under me)
	for i = 1, #points - 1 do
		local a, b = points[i], points[i + 1]
		local seg = b - a
		local flat = Vector3.new(seg.X, 0, seg.Z)
		local length = seg.Magnitude
		if length > 0.05 and flat.Magnitude > 0.05 then
			local dir = flat.Unit
			local across = Vector3.new(-dir.Z, 0, dir.X)
			local d = carry
			while d < length and count < MAX_PRINTS do
				local floor = floorAt(a + seg * (d / length))
				if floor then
					count += 1
					side = -side
					local p = footprint(count)
					local at = floor + across * (0.32 * side)
					p.CFrame = CFrame.lookAt(at, at + dir)
				end
				d += PRINT_GAP
			end
			carry = d - length
		end
	end
	-- the last couple of prints would walk into the object: stop short of it
	count = math.max(0, count - 1)
	for i = 1, count do
		if prints[i].Transparency >= 1 then
			prints[i].Transparency = 0.35
		end
	end
	hidePrints(count + 1)
	shownPrints = count
end

local function computePath()
	local target = pathTarget
	local root = myRoot()
	if target == nil or root == nil then
		return
	end
	local goal = target.Position
	local straight = (Vector3.new(goal.X, 0, goal.Z) - Vector3.new(root.Position.X, 0, root.Position.Z)).Magnitude
	if straight < 5 then -- already there: the outline does the talking
		hidePrints(1)
		hideBeam()
		return
	end
	local points: { Vector3 }? = nil
	if straight < MAX_PATH then
		local path = PathfindingService:CreatePath({ AgentRadius = 1.5, AgentHeight = 5, AgentCanJump = true, WaypointSpacing = 3 })
		local ok = pcall(function()
			path:ComputeAsync(root.Position - Vector3.new(0, 2.5, 0), goal)
		end)
		if ok and (path.Status == Enum.PathStatus.Success or path.Status == Enum.PathStatus.ClosestNoPath) then
			local list = {}
			for _, w in path:GetWaypoints() do
				table.insert(list, w.Position)
			end
			if #list >= 2 then
				points = list
			end
		end
	end
	if pathTarget ~= target then
		return -- the target changed while the path was being worked out
	end
	if points then
		hideBeam()
		layPath(points)
	else
		hidePrints(1)
		showBeam(target)
	end
end

-- Footprints from me to `part` (refreshed every second), or off (nil).
function GuideKit.Path(part: BasePart?)
	if part == pathTarget then
		return
	end
	pathTarget = part
	if part == nil then
		hidePrints(1)
		hideBeam()
		return
	end
	if not pathLoop then
		pathLoop = true
		task.spawn(function()
			while pathTarget do
				computePath()
				task.wait(1)
			end
			pathLoop = false
		end)
	end
end

-- a soft band of light runs along the prints toward the target
RunService.RenderStepped:Connect(function()
	if shownPrints == 0 then
		return
	end
	local t = os.clock() * 9
	for i = 1, shownPrints do
		local p = prints[i]
		if calm then
			p.Transparency = 0.35
		else
			local glow = math.max(0, 1 - ((t - i) % 12) / 3)
			p.Transparency = 0.6 - 0.45 * glow
		end
	end
end)

-- ===== outline + arrow on the thing to use =====

local highlight: Highlight? = nil
local highlightTween: Tween? = nil
local arrow: BillboardGui? = nil
local arrowTween: Tween? = nil
local markPart: BasePart? = nil

-- The small model a part belongs to (a bench, a counter), never a whole plot or district.
local function ownModel(part: BasePart): Model?
	local model = part:FindFirstAncestorOfClass("Model")
	if model == nil or model:GetAttribute("OwnerUserId") ~= nil or model.Parent == workspace or #model:GetChildren() > 80 then
		return nil
	end
	local _, size = model:GetBoundingBox()
	return if size.Magnitude < 40 then model else nil
end

-- The top of what the player sees (a bench model, a shelf), so the arrow never sits inside the object.
local function topAbove(part: BasePart): number
	local model = ownModel(part)
	if model then
		local cf, size = model:GetBoundingBox()
		return cf.Position.Y + size.Y / 2 - part.Position.Y
	end
	return part.Size.Y / 2
end

function GuideKit.Mark(part: BasePart?)
	if part == markPart and (part == nil or (arrow and arrow.Enabled)) then
		return
	end
	markPart = part
	if highlightTween then
		highlightTween:Cancel()
		highlightTween = nil
	end
	if arrowTween then
		arrowTween:Cancel()
		arrowTween = nil
	end
	if part == nil then
		if highlight then
			highlight.Adornee = nil
			highlight.Enabled = false
		end
		if arrow then
			arrow.Enabled = false
			arrow.Adornee = nil
		end
		return
	end
	local outlineTarget = ownModel(part) or part
	highlight = highlight or make("Highlight", folder(), {
		Name = "TutorialOutline", FillColor = GOLD, FillTransparency = 0.82, OutlineColor = GOLD, OutlineTransparency = 0,
		DepthMode = Enum.HighlightDepthMode.Occluded, -- not through walls: the footprints lead you round them
	})
	local h = highlight :: Highlight
	h.Adornee = outlineTarget
	h.Enabled = true
	if not calm then
		highlightTween = TweenService:Create(h, TweenInfo.new(0.8, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), { OutlineTransparency = 0.55 })
		highlightTween:Play()
	end
	if arrow == nil then
		local b = make("BillboardGui", LOCAL_PLAYER:WaitForChild("PlayerGui"), {
			Name = "TutorialArrow", Size = UDim2.fromOffset(56, 56), AlwaysOnTop = false, LightInfluence = 0, ResetOnSpawn = false,
		})
		make("TextLabel", b, {
			Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Text = "▼", TextScaled = true, FontFace = FONT_BOLD,
			TextColor3 = GOLD, TextStrokeTransparency = 0.2, TextStrokeColor3 = INK,
		})
		arrow = b
	end
	local a = arrow :: BillboardGui
	local height = topAbove(part) + 2.2
	a.Adornee = part
	a.StudsOffsetWorldSpace = Vector3.new(0, height, 0)
	a.Enabled = true
	if not calm then
		arrowTween = TweenService:Create(a, TweenInfo.new(0.6, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), {
			StudsOffsetWorldSpace = Vector3.new(0, height + 0.9, 0),
		})
		arrowTween:Play()
	end
end

-- ===== spotlight on one button =====

local spotGui: ScreenGui? = nil -- the spotlight (over windows)
local dims: { Frame } = {}
local ring: Frame? = nil
local hand: TextLabel? = nil
local callout: Frame? = nil
local spotTarget: GuiObject? = nil
local spotDim = false
local lolaFrame: Frame? = nil
local lolaUntil = 0
local pausedFor: number? = nil -- seconds left of a line a popup interrupted

local function shown(object: GuiObject): boolean
	local node: Instance? = object
	while node and not node:IsA("ScreenGui") do
		if node:IsA("GuiObject") and not node.Visible then
			return false
		end
		node = node.Parent
	end
	return node ~= nil and (node :: ScreenGui).Enabled and object.AbsoluteSize.X > 4
end

local function buildSpot()
	local playerGui = LOCAL_PLAYER:WaitForChild("PlayerGui")
	local gui = make("ScreenGui", playerGui, {
		Name = "TutorialSpotlight", ResetOnSpawn = false, DisplayOrder = 60, ZIndexBehavior = Enum.ZIndexBehavior.Sibling, IgnoreGuiInset = true,
	})
	for i = 1, 4 do
		local d = make("Frame", gui, { Name = "Dim" .. i, BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 0.5, Active = false, Visible = false })
		pcall(function()
			(d :: any).Interactable = false -- dimmed buttons stay pressable underneath (never trap the player)
		end)
		dims[i] = d
	end
	local r = make("Frame", gui, { Name = "Ring", BackgroundTransparency = 1, Active = false, Visible = false, ZIndex = 3 })
	make("UICorner", r, { CornerRadius = UDim.new(0, 14) })
	local stroke = make("UIStroke", r, { Color = GOLD, Thickness = 3.5, ApplyStrokeMode = Enum.ApplyStrokeMode.Border })
	TweenService:Create(stroke, TweenInfo.new(0.7, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), { Thickness = 6, Transparency = 0.35 }):Play()
	ring = r
	hand = make("TextLabel", gui, {
		Name = "Hand", BackgroundTransparency = 1, Size = UDim2.fromOffset(40, 40), Text = "👆", TextScaled = true, Visible = false, ZIndex = 4,
		AnchorPoint = Vector2.new(0.5, 0),
	})
	local c = make("Frame", gui, {
		Name = "Callout", BackgroundColor3 = INK, BackgroundTransparency = 0.08, Visible = false, ZIndex = 5, AutomaticSize = Enum.AutomaticSize.XY,
	})
	make("UICorner", c, { CornerRadius = UDim.new(0, 12) })
	make("UIStroke", c, { Color = GOLD, Thickness = 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border })
	make("UIPadding", c, { PaddingLeft = UDim.new(0, 12), PaddingRight = UDim.new(0, 12), PaddingTop = UDim.new(0, 8), PaddingBottom = UDim.new(0, 8) })
	make("TextLabel", c, {
		Name = "Text", BackgroundTransparency = 1, AutomaticSize = Enum.AutomaticSize.XY, Size = UDim2.fromOffset(0, 0), FontFace = FONT_BOLD,
		TextSize = 17, TextColor3 = CREAM, Text = "", ZIndex = 6, TextWrapped = false,
	})
	callout = c
	spotGui = gui
end

local function hideSpot()
	for _, d in dims do
		d.Visible = false
	end
	if ring then
		ring.Visible = false
	end
	if hand then
		hand.Visible = false
	end
	if callout then
		callout.Visible = false
	end
end

local function updateLolaVisible()
	if lolaFrame then
		lolaFrame.Visible = os.clock() < lolaUntil and not (spotTarget ~= nil and spotDim)
	end
end

-- Spotlight `target` with `text` beside it. `dim` darkens the rest of the screen (inside a window); HUD tiles are not dimmed
-- (the player is walking around). nil turns it off.
function GuideKit.Spotlight(target: GuiObject?, text: string?, dim: boolean?)
	if spotGui == nil then
		buildSpot()
	end
	spotTarget = target
	spotDim = dim == true
	if callout then
		(callout:FindFirstChild("Text") :: TextLabel).Text = text or ""
	end
	if target == nil then
		hideSpot()
	end
	updateLolaVisible()
end

local function placeSpot()
	local target = spotTarget
	local gui = spotGui
	if target == nil or gui == nil then
		return
	end
	if target.Parent == nil or not shown(target) then
		hideSpot()
		return
	end
	local owner = target:FindFirstAncestorOfClass("ScreenGui")
	if owner then
		gui.IgnoreGuiInset = owner.IgnoreGuiInset -- same coordinates as the button's own screen
		pcall(function()
			(gui :: any).ScreenInsets = (owner :: any).ScreenInsets
		end)
	end
	local view = gui.AbsoluteSize
	local pad = 6
	-- whole pixels: fractional edges left a thin bright/dark seam between the four dim frames
	-- AbsolutePosition starts below Roblox's top bar even on a full-screen gui: measure from this overlay's own corner
	local origin = gui.AbsolutePosition
	local at = target.AbsolutePosition - origin
	local x0 = math.floor(at.X - pad)
	local y0 = math.floor(at.Y - pad)
	local x1 = math.ceil(at.X + target.AbsoluteSize.X + pad)
	local y1 = math.ceil(at.Y + target.AbsoluteSize.Y + pad)
	local rects = {
		{ 0, 0, view.X, y0 }, { 0, y1, view.X, view.Y - y1 }, { 0, y0, x0, y1 - y0 }, { x1, y0, view.X - x1, y1 - y0 },
	}
	for i, d in dims do
		local r = rects[i]
		d.Position = UDim2.fromOffset(r[1], r[2])
		d.Size = UDim2.fromOffset(math.max(0, r[3]), math.max(0, r[4]))
		d.Visible = spotDim
	end
	local rg = ring :: Frame
	rg.Position = UDim2.fromOffset(x0, y0)
	rg.Size = UDim2.fromOffset(x1 - x0, y1 - y0)
	rg.Visible = true
	-- the hand under the button, or over it near the bottom edge
	local h = hand :: TextLabel
	local bob = if calm then 0 else math.sin(os.clock() * 6) * 4
	local cx = (x0 + x1) / 2
	if y1 + 48 < view.Y then
		h.Text, h.AnchorPoint = "👆", Vector2.new(0.5, 0)
		h.Position = UDim2.fromOffset(cx + 10, y1 - 6 + bob)
	else
		h.Text, h.AnchorPoint = "👇", Vector2.new(0.5, 1)
		h.Position = UDim2.fromOffset(cx + 10, y0 + 6 - bob)
	end
	h.Visible = true
	-- the hint bubble on the side that has room (right, left, then below/above the hand)
	local c = callout :: Frame
	local label = c:FindFirstChild("Text") :: TextLabel
	if label.Text == "" then
		c.Visible = false
		return
	end
	local w, ch = c.AbsoluteSize.X, c.AbsoluteSize.Y
	local cy = math.clamp((y0 + y1) / 2 - ch / 2, 8, view.Y - ch - 8)
	-- inside a window the bubble would cover the neighbouring buttons (a grid of cards): put it just outside the
	-- window instead, above it (the strip under the top chips, free while the tutorial card steps aside) or below it
	local panel: GuiObject? = nil
	if spotDim and owner then
		local node: Instance? = target
		while node and node.Parent ~= owner do
			node = node.Parent
		end
		panel = if node and node:IsA("GuiObject") then node else nil
	end
	if panel then
		local px0, py0 = panel.AbsolutePosition.X - origin.X, panel.AbsolutePosition.Y - origin.Y
		local px1, py1 = px0 + panel.AbsoluteSize.X, py0 + panel.AbsoluteSize.Y
		local x = math.clamp((px0 + px1) / 2 - w / 2, 8, view.X - w - 8)
		if py0 - 14 - ch >= 76 then
			c.Position = UDim2.fromOffset(x, py0 - 14 - ch)
			c.Visible = true
			return
		elseif py1 + 14 + ch <= view.Y - 8 then
			c.Position = UDim2.fromOffset(x, py1 + 14)
			c.Visible = true
			return
		end
	end
	if x1 + 14 + w < view.X - 8 then
		c.Position = UDim2.fromOffset(x1 + 14, cy)
	elseif x0 - 14 - w > 8 then
		c.Position = UDim2.fromOffset(x0 - 14 - w, cy)
	elseif y1 + 52 + ch < view.Y then
		c.Position = UDim2.fromOffset(math.clamp(cx - w / 2, 8, view.X - w - 8), y1 + 50)
	else
		c.Position = UDim2.fromOffset(math.clamp(cx - w / 2, 8, view.X - w - 8), math.max(8, y0 - 52 - ch))
	end
	c.Visible = true
end

RunService.RenderStepped:Connect(function()
	if spotTarget then
		placeSpot()
	end
	if lolaFrame and lolaFrame.Visible and os.clock() >= lolaUntil then
		updateLolaVisible()
	end
end)

-- ===== Lola's bubble (bottom centre, above the backpack bar; never while a window is spotlit) =====

local lolaText: TextLabel? = nil
local lolaSay = 0

local function buildLola()
	local playerGui = LOCAL_PLAYER:WaitForChild("PlayerGui")
	-- low DisplayOrder: any window opens on top of Lola, never under her
	local gui = make("ScreenGui", playerGui, { Name = "TutorialGuide", ResetOnSpawn = false, DisplayOrder = 7, IgnoreGuiInset = true })
	local f = make("TextButton", gui, { -- a button so a tap closes it; it only covers itself
		Name = "Lola", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -112), Size = UDim2.fromOffset(500, 86),
		BackgroundColor3 = CREAM, BackgroundTransparency = 0.04, Text = "", AutoButtonColor = false, Visible = false,
	})
	make("UICorner", f, { CornerRadius = UDim.new(0, 16) })
	make("UIStroke", f, { Color = Color3.fromRGB(150, 110, 70), Thickness = 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border })
	local scale = make("UIScale", f, {})
	local function fit()
		local v = workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize or Vector2.new(1280, 720)
		scale.Scale = math.clamp(math.min(v.X / 900, v.Y / 620), 0.6, 1)
	end
	fit()
	if workspace.CurrentCamera then
		workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(fit)
	end
	local face = make("ViewportFrame", f, {
		Name = "Face", Position = UDim2.fromOffset(10, 9), Size = UDim2.fromOffset(68, 68), BackgroundColor3 = Color3.fromRGB(240, 215, 170),
		Ambient = Color3.fromRGB(200, 190, 180), LightColor = Color3.new(1, 1, 1), LightDirection = Vector3.new(-1, -1, -1),
	})
	make("UICorner", face, { CornerRadius = UDim.new(1, 0) })
	make("UIStroke", face, { Color = GOLD, Thickness = 2.5, ApplyStrokeMode = Enum.ApplyStrokeMode.Border })
	make("TextLabel", f, {
		Name = "Name", Position = UDim2.fromOffset(90, 8), Size = UDim2.new(1, -100, 0, 22), BackgroundTransparency = 1,
		Text = Intro.Lola.name or "Lola", TextColor3 = BROWN, FontFace = FONT_BOLD, TextSize = 18, TextXAlignment = Enum.TextXAlignment.Left,
	})
	lolaText = make("TextLabel", f, {
		Name = "Line", -- not "Text": the bubble is a TextButton and .Text would hide a child of that name Position = UDim2.fromOffset(90, 32), Size = UDim2.new(1, -102, 1, -40), BackgroundTransparency = 1, Text = "",
		TextColor3 = INK, FontFace = FONT, TextSize = 17, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Top,
	})
	f.Activated:Connect(function()
		lolaUntil = 0 -- tapped away on purpose: not paused, gone
		pausedFor = nil
		updateLolaVisible()
	end)
	lolaFrame = f
	-- her face: a still copy of the same body the intro used (falls back to a little emoji if the looks are missing)
	task.spawn(function()
		local ok = NpcKit.LoadLooks()
		local person = table.clone(Intro.Lola) :: any
		person.lines = {}
		local body = ok and NpcKit.MakeBody(person)
		local head = body and body.model:FindFirstChild("Head")
		if body and head and head:IsA("BasePart") then
			body.model.Parent = face
			local cam = make("Camera", face, { FieldOfView = 28 })
			local front = head.Position + head.CFrame.LookVector * 3.4 + Vector3.new(0, 0.25, 0)
			cam.CFrame = CFrame.lookAt(front, head.Position + Vector3.new(0, 0.1, 0))
			face.CurrentCamera = cam
		else
			if body then
				body.model:Destroy()
			end
			make("TextLabel", face, { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Text = "👵", TextScaled = true })
		end
	end)
end

-- Lola says `text` (types out, stays a few seconds, tap to close). nil hides her.
function GuideKit.Lola(text: string?)
	if lolaFrame == nil then
		buildLola()
	end
	lolaSay += 1
	pausedFor = nil -- a new line replaces any paused one
	if text == nil or text == "" then
		lolaUntil = 0
		updateLolaVisible()
		return
	end
	local mine = lolaSay
	local label = lolaText :: TextLabel
	label.Text = text
	label.MaxVisibleGraphemes = 0
	local total = utf8.len(text) or #text
	lolaUntil = os.clock() + math.max(5, total * 0.075) + 1
	updateLolaVisible()
	task.spawn(function()
		for i = 1, total do
			if lolaSay ~= mine then
				return
			end
			label.MaxVisibleGraphemes = i
			task.wait(if calm then 0 else 0.02)
		end
		label.MaxVisibleGraphemes = -1
	end)
end

-- Hide Lola right now (a window opened, the restore screen took over). Her line is only paused: ResumeLola brings it back
-- for the time it had left (at least 3 s), so a popup never swallows what she was saying.
function GuideKit.QuietLola()
	local left = lolaUntil - os.clock()
	if left > 0.5 then
		pausedFor = left
	end
	lolaUntil = 0
	updateLolaVisible()
end

function GuideKit.ResumeLola()
	if pausedFor then
		lolaUntil = os.clock() + math.max(3, pausedFor)
		pausedFor = nil
		updateLolaVisible()
	end
end

-- A small happy bounce on a GuiObject (a sub-step done).
function GuideKit.Pop(object: GuiObject?)
	if object == nil or calm then
		return
	end
	local other = object:FindFirstChildOfClass("UIScale")
	if other and other.Name ~= "PopScale" then
		return -- one UIScale per object: never fight the screen-fit scale
	end
	local scale = object:FindFirstChild("PopScale") or make("UIScale", object, { Name = "PopScale" })
	scale.Scale = 1.07
	TweenService:Create(scale, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
end

-- Everything off (tutorial finished, skipped, a cutscene).
function GuideKit.Clear()
	GuideKit.Path(nil)
	GuideKit.Mark(nil)
	GuideKit.Spotlight(nil)
	GuideKit.QuietLola()
end

return GuideKit

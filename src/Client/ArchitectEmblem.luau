-- ArchitectEmblem.luau (StarterPlayerScripts.Client.ArchitectEmblem)
-- Purpose: Ace's personal mark for The Architect title (2026-12-04): a thin ring holding a sharp "Λ" (an A with no crossbar, like
-- two roof beams), a floating bar inside it, a foundation line under it and a small diamond keystone at the apex. Drawn from plain
-- Frames (no uploaded image), so it stays crisp at any size and works in a ScreenGui, BillboardGui or SurfaceGui.
-- Used by FlairController (title above the head, floor sigil) and ArchitectArrivalController (the join intro).
-- Owner: Dev 1 (Ace). Depends on: nothing.

local ArchitectEmblem = {}

local function bar(parent: Instance, name: string, size: UDim2, pos: UDim2, rotation: number, color: Color3): Frame
	local f = Instance.new("Frame")
	f.Name = name
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.Size = size
	f.Position = pos
	f.Rotation = rotation
	f.BackgroundColor3 = color
	f.BorderSizePixel = 0
	f.Active = false
	f.Parent = parent
	return f
end

-- Builds the emblem as one square Frame filling `parent` (set its Size / Position after). `pixels` = roughly how big it shows,
-- for the ring's stroke width. Every piece is a child named so callers can recolour or fade it (Ring, LegL, LegR, Bar, Base, Key).
function ArchitectEmblem.Build(parent: Instance, color: Color3, pixels: number): Frame
	local root = Instance.new("Frame")
	root.Name = "ArchitectEmblem"
	root.BackgroundTransparency = 1
	root.AnchorPoint = Vector2.new(0.5, 0.5)
	root.Position = UDim2.fromScale(0.5, 0.5)
	root.Size = UDim2.fromScale(1, 1)
	root.Active = false
	local aspect = Instance.new("UIAspectRatioConstraint")
	aspect.AspectRatio = 1
	aspect.Parent = root

	local ring = Instance.new("Frame")
	ring.Name = "Ring"
	ring.AnchorPoint = Vector2.new(0.5, 0.5)
	ring.Position = UDim2.fromScale(0.5, 0.5)
	ring.Size = UDim2.fromScale(0.94, 0.94)
	ring.BackgroundTransparency = 1
	ring.Active = false
	ring.Parent = root
	local round = Instance.new("UICorner")
	round.CornerRadius = UDim.new(0.5, 0)
	round.Parent = ring
	local stroke = Instance.new("UIStroke")
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Color = color
	stroke.Thickness = math.max(1, pixels * 0.045)
	stroke.Parent = ring

	-- the Λ: two beams leaning 22° that meet at the apex
	bar(root, "LegL", UDim2.fromScale(0.075, 0.56), UDim2.fromScale(0.5 - 0.105, 0.53), 22, color)
	bar(root, "LegR", UDim2.fromScale(0.075, 0.56), UDim2.fromScale(0.5 + 0.105, 0.53), -22, color)
	bar(root, "Bar", UDim2.fromScale(0.2, 0.045), UDim2.fromScale(0.5, 0.63), 0, color) -- floats between the legs, touching neither
	bar(root, "Base", UDim2.fromScale(0.52, 0.035), UDim2.fromScale(0.5, 0.85), 0, color)
	bar(root, "Key", UDim2.fromScale(0.11, 0.11), UDim2.fromScale(0.5, 0.2), 45, color)

	root.Parent = parent
	return root
end

-- Fades every piece of an emblem (0 = solid, 1 = gone).
function ArchitectEmblem.SetTransparency(emblem: Instance, t: number)
	for _, d in emblem:GetDescendants() do
		if d:IsA("UIStroke") then
			d.Transparency = t
		elseif d:IsA("Frame") and d.Name ~= "Ring" then
			d.BackgroundTransparency = t
		end
	end
end

return ArchitectEmblem

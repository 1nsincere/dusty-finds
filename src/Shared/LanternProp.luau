-- LanternProp.luau (ReplicatedStorage.Shared.LanternProp)
-- Purpose: builds the lit "Last Lantern" as a finished prop (docs/24): the real item model from Assets.Items.LastLantern
-- without its restoration helpers (same cleanup as DisplayController), or a simple brass-and-glass stand-in of plain parts
-- until the model is imported. Lit: neon flame + a warm PointLight. Anchored, no collisions, no clicks.
-- Owner: Dev 1 (Ace). Used by: IntroController (pedestal, client), IntroService (above the shop counter, server).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local LanternProp = {}

local GOLD = Color3.fromRGB(255, 200, 90)
local BRASS = Color3.fromRGB(184, 137, 58)
local IRON = Color3.fromRGB(43, 43, 46)

local function settle(model: Model)
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored, d.CanCollide, d.CanQuery, d.CanTouch = true, false, false, false
		end
	end
end

local function standIn(): Model
	local model = Instance.new("Model")
	local function part(name: string, shape: Enum.PartType, size: Vector3, y: number, color: Color3, material: Enum.Material, transparency: number?)
		local p = Instance.new("Part")
		p.Name, p.Shape, p.Size, p.Color, p.Material = name, shape, size, color, material
		p.Transparency = transparency or 0
		p.CFrame = CFrame.new(0, y, 0) * (if shape == Enum.PartType.Cylinder then CFrame.Angles(0, 0, math.rad(90)) else CFrame.identity)
		p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
		p.Parent = model
		return p
	end
	local base = part("Base", Enum.PartType.Cylinder, Vector3.new(0.3, 1.5, 1.5), 0.15, BRASS, Enum.Material.Metal)
	part("Glass", Enum.PartType.Cylinder, Vector3.new(1.3, 1.1, 1.1), 0.95, Color3.fromRGB(255, 244, 214), Enum.Material.Glass, 0.45)
	part("Flame", Enum.PartType.Ball, Vector3.new(0.4, 0.55, 0.4), 0.9, Color3.fromRGB(255, 179, 71), Enum.Material.Neon)
	part("Hood", Enum.PartType.Cylinder, Vector3.new(0.3, 1.4, 1.4), 1.75, BRASS, Enum.Material.Metal)
	part("Bail", Enum.PartType.Cylinder, Vector3.new(0.12, 0.7, 0.7), 2.1, IRON, Enum.Material.Metal)
	model.PrimaryPart = base
	return model
end

-- A new, unparented lit lantern; its pivot sits at the bottom centre. Parent it yourself.
function LanternProp.Build(itemId: string): Model
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local items = assets and assets:FindFirstChild("Items")
	local template = items and items:FindFirstChild(itemId)
	local model: Model
	if template and template:IsA("Model") then
		model = template:Clone()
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
			if folder then
				folder:Destroy()
			end
		end
	else
		model = standIn()
	end
	settle(model)
	local flame = model:FindFirstChild("Flame", true)
	if flame and flame:IsA("BasePart") then
		flame.Material = Enum.Material.Neon
	end
	local holder = (if flame and flame:IsA("BasePart") then flame else model.PrimaryPart) :: BasePart?
	if holder then
		local light = Instance.new("PointLight")
		light.Name = "LanternLight"
		light.Color, light.Brightness, light.Range, light.Shadows = GOLD, 2.5, 18, false
		light.Parent = holder
	end
	model.Name = "LastLanternProp"
	return model
end

-- Puts the model's bottom centre at `cf` (its PrimaryPart's bottom when it has one).
function LanternProp.PlaceAt(model: Model, cf: CFrame)
	local _, size = model:GetBoundingBox()
	local pivotToBottom = model:GetPivot().Position.Y - (model:GetBoundingBox().Position.Y - size.Y / 2)
	model:PivotTo(cf * CFrame.new(0, pivotToBottom, 0))
end

return LanternProp

-- BuildLanternStandIn.luau (run once in the Studio Command Bar, Edit mode; not synced, not a game script)
-- Purpose: a plain-parts stand-in for ReplicatedStorage.Assets.Items.LastLantern so the intro's restore minigames work
-- before the Blender model (tools/blender/last_lantern.py) is imported. Follows the Item Model Contract: Base PrimaryPart,
-- PolishSurfaces (Glass, Font, Hood), DirtSpots on the hood, RustSpots on the brass tank. Does nothing if a model exists.
-- When Ace imports LastLantern.glb and runs WrapImportedItem.luau (CONFIG in docs/24), the wrapper replaces this stand-in.
-- Owner: Dev 1 (Ace). File > Save afterwards.

local items = game.ReplicatedStorage:WaitForChild("Assets"):WaitForChild("Items")
if items:FindFirstChild("LastLantern") then
	print("[BuildLanternStandIn] Assets.Items.LastLantern already exists: nothing to do")
	return
end

local H = Color3.fromHex
local TEX = "rbxasset://textures/SpawnLocation.png" -- the decal texture the wrapper uses (known to render)
local model = Instance.new("Model")
model.Name = "LastLantern"
model:SetAttribute("StandIn", true)

local function part(name: string, shape: Enum.PartType, size: Vector3, cf: CFrame, color: string, material: Enum.Material, parent: Instance)
	local p = Instance.new("Part")
	p.Name, p.Shape, p.Size, p.CFrame, p.Color, p.Material = name, shape, size, cf, H(color), material
	p.Anchored, p.CanCollide, p.CanQuery = true, false, true
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end
local UP = CFrame.Angles(0, 0, math.rad(90)) -- cylinders lie along X: stand them up

local base = part("Base", Enum.PartType.Block, Vector3.new(1.6, 0.12, 1.6), CFrame.new(0, 0.06, 0), "9AA0A6", Enum.Material.SmoothPlastic, model)
model.PrimaryPart = base
local polish = Instance.new("Folder")
polish.Name = "PolishSurfaces"
polish.Parent = model
part("Font", Enum.PartType.Cylinder, Vector3.new(0.6, 1.4, 1.4), CFrame.new(0, 0.42, 0) * UP, "B8893A", Enum.Material.SmoothPlastic, polish)
local glass = part("Glass", Enum.PartType.Cylinder, Vector3.new(1.2, 1.1, 1.1), CFrame.new(0, 1.32, 0) * UP, "FFF4D6", Enum.Material.SmoothPlastic, polish)
glass.Reflectance = 0.3 -- not see-through: the Polish minigame (Rub) needs Transparency 0 to show its shine
part("Hood", Enum.PartType.Cylinder, Vector3.new(0.35, 1.4, 1.4), CFrame.new(0, 2.095, 0) * UP, "B8893A", Enum.Material.SmoothPlastic, polish)
part("Flame", Enum.PartType.Ball, Vector3.new(0.35, 0.5, 0.35), CFrame.new(0, 1.2, 0), "FFB347", Enum.Material.Neon, model)
for i, a in { 0, 90, 180, 270 } do -- the cage wires around the glass
	local r = math.rad(a)
	part("Cage" .. i, Enum.PartType.Block, Vector3.new(0.07, 1.2, 0.07), CFrame.new(math.cos(r) * 0.58, 1.32, math.sin(r) * 0.58), "2B2B2E", Enum.Material.Metal, model)
end
-- the handle: a thin arch of three bars (a cylinder disc rendered as a black ball on the bench)
part("BailL", Enum.PartType.Block, Vector3.new(0.07, 0.5, 0.07), CFrame.new(-0.35, 2.52, 0), "2B2B2E", Enum.Material.Metal, model)
part("BailR", Enum.PartType.Block, Vector3.new(0.07, 0.5, 0.07), CFrame.new(0.35, 2.52, 0), "2B2B2E", Enum.Material.Metal, model)
part("BailTop", Enum.PartType.Block, Vector3.new(0.77, 0.07, 0.07), CFrame.new(0, 2.77, 0), "2B2B2E", Enum.Material.Metal, model)

-- flat decal spots lying on a surface (same shape the wrapper makes)
local function spots(folderName: string, decalName: string, colorHex: string, list: { Vector3 }, layers: number?)
	local folder = Instance.new("Folder")
	folder.Name = folderName
	folder.Parent = model
	for i, at in list do
		local s = part(folderName:sub(1, -6) .. i, Enum.PartType.Block, Vector3.new(0.5, 0.02, 0.5), CFrame.new(at), "FFFFFF", Enum.Material.SmoothPlastic, folder)
		s.Transparency = 1
		local d = Instance.new("Decal")
		d.Name, d.Face, d.Texture, d.Color3 = decalName, Enum.NormalId.Top, TEX, H(colorHex)
		d.Parent = s
		if layers then
			local v = Instance.new("NumberValue")
			v.Name, v.Value = "Layers", layers
			v.Parent = s
		end
	end
end
spots("DirtSpots", "Dirt", "58361C", { Vector3.new(-0.3, 2.285, 0.15), Vector3.new(0.3, 2.285, -0.15) }) -- dust on the hood
spots("RustSpots", "Rust", "BE6428", { Vector3.new(-0.45, 0.735, -0.44), Vector3.new(0, 0.735, -0.63), Vector3.new(0.45, 0.735, -0.44) }, 3) -- rust on the tank's shoulder

model:PivotTo(CFrame.new(0, 0, 0))
model.Parent = items
print("[BuildLanternStandIn] built a stand-in Assets.Items.LastLantern (" .. #model:GetDescendants() .. " instances). File > Save.")

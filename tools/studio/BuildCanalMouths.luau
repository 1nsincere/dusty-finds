-- BuildCanalMouths.luau (Studio command bar / MCP, Edit mode)
-- West canal: water now fills wall to wall over a dark stone bed (grass used to show along both sides).
-- All three canal ends get a stone arch mouth with a dark tunnel and an iron grate, so the water clearly goes somewhere.
-- Water surface is y 2 (top terrain voxel at half occupancy). Re-run safe: rebuilds CanalTownWow.CanalMouths.

local town = workspace.CanalTownWow
local old = town:FindFirstChild("CanalMouths")
if old then old:Destroy() end
local folder = Instance.new("Folder")
folder.Name = "CanalMouths"
folder.Parent = town

local STONE, CAP = Color3.fromRGB(214, 203, 180), Color3.fromRGB(233, 225, 205)
local function part(name, size, cf, color, material)
	local p = Instance.new("Part")
	p.Name, p.Anchored, p.Size, p.CFrame, p.Color, p.Material = name, true, size, cf, color, material
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	p.Parent = folder
	return p
end

-- ===== west canal: full width + bed =====
local r = Region3.new(Vector3.new(-284, 0, -348), Vector3.new(-260, 4, 292)):ExpandToGrid(4)
local mats, occ = workspace.Terrain:ReadVoxels(r, 4)
for x = 1, mats.Size.X do
	for z = 1, mats.Size.Z do
		mats[x][1][z], occ[x][1][z] = Enum.Material.Water, 0.5
	end
end
workspace.Terrain:WriteVoxels(r, 4, mats, occ)
part("Bed", Vector3.new(12.4, 0.2, 640), CFrame.new(-272, 0.5, -28), Color3.fromRGB(44, 74, 70), Enum.Material.Slate)

-- ===== arch mouths. `at` = middle of the canal end at y 0, -Z looks back down the canal =====
local function mouth(at: CFrame)
	local function put(name, size, offset, color, material)
		return part(name, size, at * offset, color, material)
	end
	put("Backing", Vector3.new(15, 8.6, 0.6), CFrame.new(0, 4.3, 1), STONE, Enum.Material.Limestone)
	local dark = Color3.fromRGB(16, 24, 28)
	put("Tunnel", Vector3.new(9.6, 4.6, 0.3), CFrame.new(0, 2.3, 0.6), dark, Enum.Material.SmoothPlastic)
	for i = 1, 4 do -- rounded top of the dark opening
		local w = 9.6 * math.cos(math.asin((i - 0.5) / 4.2))
		put("Tunnel", Vector3.new(w, 0.62, 0.3), CFrame.new(0, 4.6 + (i - 0.5) * 0.6, 0.6), dark, Enum.Material.SmoothPlastic)
	end
	for _, x in { -6, 6 } do
		put("Pier", Vector3.new(2.4, 5.4, 1.4), CFrame.new(x, 2.3, 0.1), STONE, Enum.Material.Limestone)
		put("PierCap", Vector3.new(2.8, 0.5, 1.8), CFrame.new(x, 5.2, 0.1), CAP, Enum.Material.Limestone)
	end
	for i = 0, 8 do -- arch stones
		local a = math.rad(i * 22.5)
		local pos = Vector3.new(-math.cos(a) * 5.4, 4.5 + math.sin(a) * 3, 0.1)
		local slope = math.atan2(3 * math.cos(a), 5.4 * math.sin(a))
		put("ArchStone", Vector3.new(2.15, 1, 1.3), CFrame.new(pos) * CFrame.Angles(0, 0, slope), if i == 4 then CAP else STONE, Enum.Material.Limestone)
	end
	put("Coping", Vector3.new(15.6, 0.6, 1.4), CFrame.new(0, 8.9, 0.8), CAP, Enum.Material.Limestone)
	for x = -3.6, 3.7, 1.2 do -- iron grate
		put("Grate", Vector3.new(0.16, 5.4, 0.16), CFrame.new(x, 3.2, 0.3), Color3.fromRGB(54, 56, 58), Enum.Material.Metal)
	end
end

mouth(CFrame.lookAt(Vector3.new(-272, 0, -348), Vector3.new(-272, 0, 0))) -- west canal, pier end
mouth(CFrame.lookAt(Vector3.new(-272, 0, 291), Vector3.new(-272, 0, 0))) -- west canal, warehouse end
mouth(CFrame.lookAt(Vector3.new(328.4, 0, 16), Vector3.new(0, 0, 16))) -- east canal, outlet to the sea

game:GetService("ChangeHistoryService"):SetWaypoint("Canal mouths")
return "canal mouths built: " .. #folder:GetChildren()

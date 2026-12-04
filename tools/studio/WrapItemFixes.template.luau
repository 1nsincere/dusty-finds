-- WrapItemFixes.luau: turns the ONE import of assets/models/ItemFixes.glb (8 items, built by tools/blender/items_fix.py) into
-- the finished restore items in ReplicatedStorage.Assets.Items. GENERATED from WrapItemFixes.template.luau by items_fix.py:
-- edit the template or the Python, not the generated file.
-- HOW TO USE (Studio, EDIT mode): 1) Home > Import 3D > ItemFixes.glb (a Model appears in Workspace). 2) paste this whole file
-- into View > Command Bar, Enter. 3) File > Save.
-- Same layout as the shipped mesh items (CoronationChalice): an invisible Base slab = PrimaryPart and pivot, coloured
-- SmoothPlastic MeshParts, DirtSpots/RustSpots on the surface the bench camera sees, Sockets/<Part> = a glowing ghost of the
-- real repair part, LooseParts/<Part> = the real part on a tray in front (+ DecoyA/DecoyB for Replace), PolishSurfaces, TestPoint.
-- Nothing is deleted: the old greybox goes to ServerStorage.ItemGreyboxArchive as <Id>_preFix, the raw import to
-- ServerStorage.ItemImports. Owner: Dev 1 (Ace). Studio-only tool, never runs in the game.

local HttpService = game:GetService("HttpService")
local ServerStorage = game:GetService("ServerStorage")
local CONFIG = HttpService:JSONDecode([[__CONFIG_JSON__]])

local items = game.ReplicatedStorage.Assets.Items
local TEX = "rbxasset://textures/SpawnLocation.png" -- the decal the other items use
local BASE_H = 0.05
local H = Color3.fromHex

-- 1) find the import: the Model whose mesh names look like "<Id>__<Part>"
local function partName(mp: Instance): string?
	for _, n in { mp.Name, mp.Parent and mp.Parent.Name or "" } do
		local clean = n:gsub("_mesh$", ""):gsub("_geo$", "")
		if clean:find("__", 1, true) then
			return clean
		end
	end
	return nil
end
local scene
for _, m in workspace:GetChildren() do
	if m:IsA("Model") then
		for _, d in m:GetDescendants() do
			if d:IsA("MeshPart") and partName(d) and CONFIG[(partName(d) :: string):match("^(.-)__")] then
				scene = m
				break
			end
		end
	end
	if scene then
		break
	end
end
assert(scene, "Import assets/models/ItemFixes.glb first (Home > Import 3D)")

local byItem = {}
for _, d in scene:GetDescendants() do
	if d:IsA("MeshPart") then
		local full = partName(d)
		local id, pn = (full or ""):match("^(.-)__(.+)$")
		if id and CONFIG[id] then
			byItem[id] = byItem[id] or {}
			byItem[id][pn] = d
		end
	end
end

local function bounds(parts: { BasePart })
	local mn, mx = Vector3.one * math.huge, -Vector3.one * math.huge
	for _, p in parts do
		local h = p.Size / 2
		for _, sx in { -1, 1 } do
			for _, sy in { -1, 1 } do
				for _, sz in { -1, 1 } do
					local w = p.CFrame:PointToWorldSpace(Vector3.new(h.X * sx, h.Y * sy, h.Z * sz))
					mn, mx = mn:Min(w), mx:Max(w)
				end
			end
		end
	end
	return mn, mx
end

local function plainPart(name, size, cf)
	local p = Instance.new("Part")
	p.Name, p.Size, p.CFrame = name, size, cf
	p.Anchored, p.CanCollide, p.CanTouch = true, false, false
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	return p
end

local archive = ServerStorage:FindFirstChild("ItemGreyboxArchive") or Instance.new("Folder")
archive.Name = "ItemGreyboxArchive"
archive.Parent = ServerStorage
local rng = Random.new(7)
local report = {}

for id, cfg in CONFIG do
	local src = byItem[id]
	if not src then
		warn("[WrapItemFixes] " .. id .. ": not in the import, skipped")
		continue
	end
	local list = {}
	for _, p in src do
		table.insert(list, p)
	end
	local mn, mx = bounds(list)
	local shift = Vector3.new(-(mn.X + mx.X) / 2, BASE_H / 2 - mn.Y, -(mn.Z + mx.Z) / 2)
	local size = mx - mn

	local model = Instance.new("Model")
	model.Name = id
	local base = plainPart("Base", Vector3.new(math.clamp(size.X * 0.8, 0.6, 2.2), BASE_H, math.clamp(size.Z * 0.8, 0.6, 2.2)), CFrame.new())
	base.Transparency = 1
	base.Color = H("9AA0A6")
	base.Material = Enum.Material.SmoothPlastic
	base.Parent = model
	model.PrimaryPart = base

	local polishSet, repairSet = {}, {}
	for _, n in cfg.polish do
		polishSet[n] = true
	end
	for _, n in cfg.repair do
		repairSet[n] = true
	end
	local polish = Instance.new("Folder")
	polish.Name = "PolishSurfaces"
	local visuals, repairs = {}, {}
	for pn, mp in src do
		local c = mp:Clone()
		for _, ch in c:GetChildren() do
			ch:Destroy() -- importer extras (SurfaceAppearance, attachments): the colour comes from the table below
		end
		c.Name = pn
		c.CFrame = mp.CFrame + shift
		c.Anchored, c.CanCollide, c.CanTouch, c.CanQuery = true, false, false, true
		c.TextureID = ""
		c.Material = Enum.Material.SmoothPlastic
		local col = cfg.colors[pn]
		if col then
			c.Color = H(col[1])
			c.Reflectance = col[2]
		end
		local ov = cfg.overrides[pn]
		if ov then
			if ov.material then
				c.Material = Enum.Material[ov.material]
			end
			if ov.transparency then
				c.Transparency = ov.transparency
			end
		end
		if repairSet[pn] then
			repairs[pn] = c
		else
			c.Parent = if polishSet[pn] then polish else model
			table.insert(visuals, c)
		end
	end
	polish.Parent = model

	-- 2) dirt / rust spots: cast from the bench camera direction onto the front of the model
	model.Parent = workspace
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = visuals
	local dir = Vector3.new(0, -0.35, 1).Unit
	local function spots(folderName, prefix, decalName, colorHex, pts, layers)
		if #pts == 0 then
			return
		end
		local folder = Instance.new("Folder")
		folder.Name = folderName
		folder.Parent = model
		for i, xy in pts do
			local target = Vector3.new(xy[1], xy[2] + BASE_H, 0)
			local hit = workspace:Raycast(target - dir * 8, dir * 16, params)
			if not hit then
				hit = workspace:Raycast(Vector3.new(xy[1], 20, -0.3), Vector3.new(0, -40, 0), params)
			end
			if not hit then
				warn(`[WrapItemFixes] {id}: {prefix}{i} found no surface at {xy[1]}, {xy[2]}`)
				continue
			end
			local up = hit.Normal
			local right = up:Cross(Vector3.zAxis)
			if right.Magnitude < 0.1 then
				right = Vector3.xAxis
			end
			right = right.Unit
			local back = right:Cross(up).Unit
			local cf = CFrame.fromMatrix(hit.Position + up * 0.012, right, up, back) * CFrame.Angles(0, rng:NextNumber(0, math.pi * 2), 0)
			local s = plainPart(prefix .. i, Vector3.new(0.6, 0.02, 0.6), cf)
			s.Transparency, s.CanQuery = 1, true
			local d = Instance.new("Decal")
			d.Name, d.Face, d.Texture, d.Color3 = decalName, Enum.NormalId.Top, TEX, H(colorHex)
			d.Parent = s
			if layers then
				local v = Instance.new("NumberValue")
				v.Name, v.Value = "Layers", layers
				v.Parent = s
			end
			s.Parent = folder
		end
	end
	spots("DirtSpots", "Dirt", "Dirt", "58361C", cfg.dirt)
	spots("RustSpots", "Rust", "Rust", "BE6428", cfg.rust, 3)

	-- 3) repair parts: ghost in the socket, the real part on a tray in front, decoys either side for Replace
	if next(repairs) then
		local sockets, loose = Instance.new("Folder"), Instance.new("Folder")
		sockets.Name, loose.Name = "Sockets", "LooseParts"
		sockets.Parent, loose.Parent = model, model
		local frontZ = -size.Z / 2
		for pn, real in repairs do
			local ghost = real:Clone()
			ghost.Material, ghost.Color, ghost.Transparency, ghost.Reflectance = Enum.Material.Neon, H("FFFF00"), 0.55, 0
			ghost.Parent = sockets
			-- lay tall parts flat on the tray so they don't block the view of the item
			local isTall = real.Size.Y > 0.9 and math.min(real.Size.X, real.Size.Z) < 0.3 -- thin rings / plates only
			local flat = if isTall then CFrame.Angles(math.rad(90), 0, 0) else CFrame.identity
			local ext = real.Size
			local depth = if isTall then ext.Y else ext.Z -- lying flat, its height becomes its depth on the tray
			local trayZ = frontZ - 0.55 - depth / 2
			-- tall solid parts (the Sand) would hide the item's lower half from the camera: put them on side trays instead
			local sideTray = real.Size.Y > 0.9 and not isTall
			local sideX = size.X / 2 + 0.35 + ext.X / 2
			if sideTray then
				real.CFrame = CFrame.new(-sideX, 0, 0.15) * real.CFrame.Rotation
			else
				real.CFrame = CFrame.new(0, 0, trayZ) * flat * real.CFrame.Rotation
			end
			local rmn = bounds({ real })
			real.CFrame += Vector3.new(0, BASE_H + 0.03 - rmn.Y, 0)
			real.Parent = loose
			if cfg.decoys and sideTray then
				for _, spec in { { "DecoyA", 1.25, "9FB7E6", Vector3.new(sideX + 0.15, 0, -0.3) }, { "DecoyB", 0.78, "7FA37C", Vector3.new(-sideX, 0, -0.85) } } do
					local d = real:Clone()
					d.Name, d.Color, d.Material, d.Transparency = spec[1], H(spec[3]), Enum.Material.SmoothPlastic, 0
					d.Size *= spec[2]
					d.CFrame = CFrame.new(spec[4]) * real.CFrame.Rotation
					local dmn = bounds({ d })
					d.CFrame += Vector3.new(0, BASE_H + 0.03 - dmn.Y, 0)
					d.Parent = loose
				end
			elseif cfg.decoys then
				local w = math.max(ext.X, 0.4)
				for i, spec in { { "DecoyA", 1.25, "9FB7E6", -1 }, { "DecoyB", 0.78, "7FA37C", 1 } } do
					local d = real:Clone()
					d.Name = spec[1]
					d.Size *= spec[2]
					d.Color = H(spec[3])
					d.Material = Enum.Material.SmoothPlastic
					d.Transparency = 0
					d.CFrame = real.CFrame + Vector3.new(spec[4] * (w * 0.5 + w * spec[2] * 0.5 + 0.3), 0, 0)
					local dmn = bounds({ d })
					d.CFrame += Vector3.new(0, BASE_H + 0.03 - dmn.Y, 0)
					d.Parent = loose
				end
			end
		end
	end

	local _, top = bounds(visuals)
	local tp = plainPart("TestPoint", Vector3.new(0.3, 0.3, 0.3), CFrame.new(0, top.Y + 0.6, 0))
	tp.Transparency = 1
	tp.Parent = model

	model:SetAttribute("Hand", true) -- a real Blender model, not a placeholder block
	model.WorldPivot = base.CFrame
	local old = items:FindFirstChild(id)
	if old then
		old.Name = id .. "_preFix"
		old.Parent = archive
	end
	model.Parent = items
	local cnt = 0
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			cnt += 1
		end
	end
	table.insert(report, string.format("%s: %d parts, size %.2f x %.2f x %.2f", id, cnt, size.X, size.Y, size.Z))
end

local imports = ServerStorage:FindFirstChild("ItemImports") or Instance.new("Folder")
imports.Name = "ItemImports"
imports.Parent = ServerStorage
scene.Name = "ItemFixes_raw"
scene.Parent = imports
print("[WrapItemFixes] done\n" .. table.concat(report, "\n") .. "\nSave the place, then Play and test Restore.")

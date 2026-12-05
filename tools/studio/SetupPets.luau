-- SetupPets.luau: turns the imported Blender pets (tools/blender/pets.py) into the templates FlairController uses.
-- HOW TO USE (Studio, EDIT mode, not Play):
--   1) Home > Import 3D: import assets/models/Pet_Cat.glb, Pet_Bunny.glb and Pet_Pup.glb (one at a time, default settings).
--      Each appears in Workspace as a Model named "Scene".
--   2) Paste this whole file into View > Command Bar and press Enter. Output says what it built.
--   3) File > Save (the templates only exist in the place file).
-- What it makes: ReplicatedStorage.Assets.Pets.Cat / Bunny / Pup. Each is a Model whose PrimaryPart is an invisible "Root" at
-- the pet's bottom centre, facing -Z; every mesh sits relative to it. Ears and tails get a "Pivot" attribute (template space)
-- so FlairController can twitch / wag them around their base. Colours are set by the game (the fur is tinted at run time).
-- It only touches "Scene" models whose parts are all named Pet_*: other imports in Workspace are left alone. Running it again
-- replaces the old templates. Owner: Dev 3 (Sean). Studio-only tool, never runs in the game.

local KINDS = { Cat = true, Bunny = true, Pup = true }
local FIXED = { -- parts that keep their own colour (the rest are tinted by the game)
	Eyes = Color3.fromHex("2A2424"),
	Shine = Color3.fromHex("FFFFFF"),
	EarInL = Color3.fromHex("FFA3BC"),
	EarInR = Color3.fromHex("FFA3BC"),
	Tongue = Color3.fromHex("FF7F9A"),
	Teeth = Color3.fromHex("FFFFFF"),
}
local NOSE = { Cat = "FFA3BC", Bunny = "FFA3BC", Pup = "2A2424" }

local assets = game.ReplicatedStorage:WaitForChild("Assets")
local folder = assets:FindFirstChild("Pets") or Instance.new("Folder")
folder.Name = "Pets"
folder.Parent = assets

-- 1) collect every imported pet mesh: { Cat = { Fur = MeshPart, ... }, ... }
local found, scenes = {}, {}
for _, scene in workspace:GetChildren() do
	if scene:IsA("Model") and scene.Name == "Scene" then
		local all, any = true, false
		for _, sub in scene:GetChildren() do
			local kind, part = sub.Name:match("^Pet_(%a+)_(%w+)$")
			local mp = if sub:IsA("MeshPart") then sub else sub:FindFirstChildWhichIsA("MeshPart", true)
			if kind and KINDS[kind] and mp then
				found[kind] = found[kind] or {}
				found[kind][part] = mp
				any = true
			else
				all = false
			end
		end
		if any and all then
			table.insert(scenes, scene)
		end
	end
end

for kind in KINDS do
	local parts = found[kind]
	if not parts or not parts.Fur or not parts.Eyes then
		print("[SetupPets] " .. kind .. ": not imported (import assets/models/Pet_" .. kind .. ".glb first)")
		continue
	end
	local lo, hi = Vector3.one * math.huge, -Vector3.one * math.huge
	for _, p in parts do
		lo = lo:Min(p.Position - p.Size / 2)
		hi = hi:Max(p.Position + p.Size / 2)
	end
	local centre = (lo + hi) / 2
	-- the face (Eyes) must be on the -Z side: turn the pet 180° (or 90°) if the importer put it elsewhere
	local eyes = parts.Eyes.Position - centre
	local turn = CFrame.identity
	if math.abs(eyes.X) > math.abs(eyes.Z) then
		turn = CFrame.Angles(0, math.rad(if eyes.X > 0 then -90 else 90), 0)
	elseif eyes.Z > 0 then
		turn = CFrame.Angles(0, math.pi, 0)
	end
	local base = CFrame.new(centre.X, lo.Y, centre.Z) * turn -- imported space -> template space (bottom centre at origin)

	local old = folder:FindFirstChild(kind)
	if old then
		old:Destroy()
	end
	local model = Instance.new("Model")
	model.Name = kind
	local root = Instance.new("Part")
	root.Name = "Root"
	root.Size = Vector3.new(0.2, 0.2, 0.2)
	root.Transparency = 1
	root.CFrame = CFrame.identity
	root.Parent = model
	local count = 0
	for name, mp in parts do
		local p = mp:Clone()
		p.Name = name
		p.CFrame = base:ToObjectSpace(mp.CFrame)
		p.Material = Enum.Material.SmoothPlastic
		if FIXED[name] then
			p.Color = FIXED[name]
		elseif name == "Nose" then
			p.Color = Color3.fromHex(NOSE[kind])
		end
		if name == "Shine" then
			p.Material = Enum.Material.Neon -- the sparkle in the eyes stays bright at night
		end
		-- wobbly parts turn around their base: ears = bottom centre, tails = the end nearest the body
		local half = p.Size / 2
		if name:match("^Ear") then
			p:SetAttribute("Pivot", Vector3.new(p.Position.X, p.Position.Y - half.Y * 0.8, p.Position.Z))
		elseif name == "Tail" or name == "TailPuff" then
			p:SetAttribute("Pivot", Vector3.new(p.Position.X, p.Position.Y - half.Y * 0.8, p.Position.Z - half.Z * 0.8))
		end
		p.Parent = model
		count += 1
	end
	for _, p in model:GetDescendants() do
		if p:IsA("BasePart") then
			p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
		end
	end
	model.PrimaryPart = root
	model:SetAttribute("Source", "tools/blender/pets.py Pet_" .. kind)
	model.Parent = folder
	print(("[SetupPets] %s -> Assets.Pets.%s: %d meshes, %.1f studs tall%s"):format(kind, kind, count, hi.Y - lo.Y,
		if turn ~= CFrame.identity then " (turned to face -Z)" else ""))
end

for _, scene in scenes do
	scene:Destroy() -- only the Scene models that held nothing but pet meshes
end
print("[SetupPets] done. File > Save, then Play with a pet (VIP / Companion).")

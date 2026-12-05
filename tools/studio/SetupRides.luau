-- SetupRides.luau: turns the imported Blender rides (tools/blender/rides.py) into the templates RideController uses.
-- HOW TO USE (Studio, EDIT mode, not Play):
--   1) Home > Import 3D: import assets/models/Ride_Skateboard.glb, Ride_Hoverboard.glb and Ride_Skate.glb (one at a time,
--      default settings). Each appears in Workspace as a Model named "Scene".
--   2) Paste this whole file into View > Command Bar and press Enter. Output says what it built.
--   3) File > Save (the templates only exist in the place file).
-- What it makes: ReplicatedStorage.Assets.Rides.Board / Hover / Skate. Each is a Model whose PrimaryPart is an invisible
-- anchor ("Deck" for the boards, "Plate" for the skate) lying exactly where the soles go; every mesh sits relative to it.
-- RideController clones the template, puts the anchor where the old block deck / plate went and welds the meshes to it.
-- It only touches "Scene" models whose parts are all named Ride_*: other imports in Workspace are left alone. Running it
-- again replaces the old templates. Owner: Dev 3 (Sean). Studio-only tool, never runs in the game.

local RIDES = {
	-- prefix in Blender -> template name, anchor name + size (studs), standing height above the bottom (rides.py TOP),
	-- and the part that marks the FRONT (-Z) or BACK (+Z), so the template is turned the right way round
	Skateboard = { template = "Board", anchor = "Deck", size = Vector3.new(1.15, 0.16, 3.6), top = 0.52 },
	Hoverboard = { template = "Hover", anchor = "Deck", size = Vector3.new(1.2, 0.16, 3.8), top = 0.34, back = "GlowFin" },
	Skate = { template = "Skate", anchor = "Plate", size = Vector3.new(1.0, 0.07, 1.25), top = 0.34, front = "Toe" },
}
local NEON = { GlowRail = true, GlowPad = true, GlowFin = true }
local METAL = { Truck = true, Trim = true }
local PLAIN = { Wheel = true, StripeA = true, StripeB = true, Toe = true } -- recoloured by the game from the trail colours

local assets = game.ReplicatedStorage:WaitForChild("Assets")
local folder = assets:FindFirstChild("Rides") or Instance.new("Folder")
folder.Name = "Rides"
folder.Parent = assets

-- 1) collect every imported ride mesh: { Skateboard = { Deck = MeshPart, ... }, ... }
local found, scenes = {}, {}
for _, scene in workspace:GetChildren() do
	if scene:IsA("Model") and scene.Name == "Scene" then
		local all, any = true, false
		for _, sub in scene:GetChildren() do
			local ride, part = sub.Name:match("^Ride_(%a+)_(%w+)$")
			local mp = if sub:IsA("MeshPart") then sub else sub:FindFirstChildWhichIsA("MeshPart", true)
			if ride and RIDES[ride] and mp then
				found[ride] = found[ride] or {}
				found[ride][part] = mp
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

for ride, cfg in RIDES do
	local parts = found[ride]
	if not parts then
		print("[SetupRides] " .. ride .. ": not imported (import assets/models/Ride_" .. ride .. ".glb first)")
		continue
	end
	-- bounding box of the meshes (axis-aligned after import)
	local lo, hi = Vector3.one * math.huge, -Vector3.one * math.huge
	for _, p in parts do
		lo = lo:Min(p.Position - p.Size / 2)
		hi = hi:Max(p.Position + p.Size / 2)
	end
	local centre = (lo + hi) / 2
	local turn = CFrame.identity
	-- the long side must run along Z (the way the rider faces); turn 90° if the importer laid it along X
	if (hi.X - lo.X) > (hi.Z - lo.Z) + 0.05 then
		turn = CFrame.Angles(0, math.rad(90), 0)
	end
	-- front = -Z: check the marker part and turn 180° if it is on the wrong end
	local function zOf(p: BasePart): number
		return (turn:Inverse() * (p.Position - centre)).Z
	end
	if (cfg.front and parts[cfg.front] and zOf(parts[cfg.front]) > 0) or (cfg.back and parts[cfg.back] and zOf(parts[cfg.back]) < 0) then
		turn = turn * CFrame.Angles(0, math.pi, 0)
	end
	-- the template: anchor at the origin, lying where the soles go; meshes placed around it
	local old = folder:FindFirstChild(cfg.template)
	if old then
		old:Destroy()
	end
	local model = Instance.new("Model")
	model.Name = cfg.template
	local anchor = Instance.new("Part")
	anchor.Name = cfg.anchor
	anchor.Size = cfg.size
	anchor.Transparency = 1
	anchor.CFrame = CFrame.new(0, cfg.top - cfg.size.Y / 2, 0)
	anchor.Parent = model
	-- imported (bottom-centre) space -> template space (bottom centre at the origin)
	local base = CFrame.new(centre.X, lo.Y, centre.Z) * turn
	local count = 0
	for name, mp in parts do
		local p = mp:Clone()
		p.Name = if name == cfg.anchor then name .. "Mesh" else name
		p.CFrame = base:ToObjectSpace(mp.CFrame)
		if NEON[name] then
			p.Material = Enum.Material.Neon
		elseif METAL[name] then
			p.Material = Enum.Material.Metal
			p.Color = Color3.fromHex("B8BEC8")
		elseif PLAIN[name] then
			p.Material = Enum.Material.SmoothPlastic
		end
		p.Parent = model
		count += 1
	end
	for _, p in model:GetDescendants() do
		if p:IsA("BasePart") then
			p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.Massless = true, false, false, false, true
			p.CastShadow = p ~= anchor
		end
	end
	model.PrimaryPart = anchor
	model:SetAttribute("Source", "tools/blender/rides.py Ride_" .. ride)
	model.Parent = folder
	print(("[SetupRides] %s -> Assets.Rides.%s: %d meshes%s"):format(ride, cfg.template, count,
		if turn ~= CFrame.identity then " (turned to face -Z)" else ""))
end

for _, scene in scenes do
	scene:Destroy() -- only the Scene models that held nothing but ride meshes
end
print("[SetupRides] done. File > Save, then Play and ride (Q).")

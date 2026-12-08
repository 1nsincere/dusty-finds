-- FixDecorPlacement.luau (2026-12-08): re-seats every theme's shop-front decor on the CURRENT shop front, so nothing floats or sinks.
-- Studio EDIT mode only (Command Bar), then File > Save. Owner: Dev 1 (Ace). Never runs in the game.
-- Backup first: ServerStorage.DecorBackup_20261208. A plot already fixed is skipped (Facade attribute DecorSeated).
-- Plot-local landmarks: wall z -28.3, door frame z -29, window canopy front z -31.8 (underside ~14), porch edge z -32.8 (top 0.6),
-- street y -0.7, door columns x +-10.65 (front z -33.2). RUN AFTER BuildSetDecor if that is ever re-run.

local ServerStorage = game:GetService("ServerStorage")

-- [folder][model] = { dy, dz }
local MOVES = {
	Decor_Arcade = { Marquee = { 1, 2.6 }, PixelSprites = { 0, 0.4 }, Cabinets = { -1.35, 0 }, FloorGlow = { -1.45, 0 } },
	Decor_Beach = { Lanterns = { 2.2, 1.2 }, Umbrellas = { -1.3, 0 } },
	Decor_Cabin = {
		Shingles = { 1.4, 2.5 }, Lanterns = { 1.5, 2.9 }, PlaidBanners = { 0, 1.3 },
		Pines = { -1.6, 0 }, StumpAxe = { -1.6, 0 }, Woodpiles = { -1.3, 0 },
	},
	Decor_Pasko = {
		Garland = { 1.5, 3 }, ParolRow = { 1.5, 2.8 }, CapizPanels = { 0, 0.4 },
		TreeAndGifts = { -1.6, 0 }, Poinsettias = { -1.25, 0 }, Belen = { -1.4, -1.2 },
	},
	Decor_Winter = { Lanterns = { 1.8, 2.5 }, Icicles = { 1.4, 1.7 }, SnowCaps = { 2.7, 1.8 }, Snowmen = { -1.6, 0 } },
	Decor_Spooky = { Bats = { 0, 2.8 }, Valance = { 1.2, 2 }, Candles = { 0.6, 2.6 }, Cobwebs = { 0, 0.5 }, Pumpkins = { -1.4, 0 } },
	Decor_Banig = { Lanterns = { 1.7, 1.2 }, Baskets = { -1.3, 0 } },
	Decor_SetGilded = { GiltUrns = { 0, -1.9 }, Sconces = { 0, -0.45 } },
	Decor_SetCelestial = { OrbPillars = { 0, -1.9 }, StarGarland = { 1.1, 0 }, Crescents = { 0, 1.55 }, Clouds = { 1.3, 0 } },
	Decor_SetMachuca = { PalmPots = { 0, -2.1 }, Lanterns = { 0, -0.45 } },
	Decor_SetRunic = { RuneStones = { 0, -1.9 }, RuneBraziers = { 0, -2.8 } },
	Decor_SetGalleon = { Anchor = { 0, -2.2 }, Cargo = { 0, -2.4 }, ShipWheels = { 0, 1.8 }, ShipLanterns = { 0, -0.45 } },
	Decor_SetCosmic = { Planets = { 0, -2 } },
	Decor_SetSakura = { BlossomTrees = { 0, -2 }, PaperLanterns = { 1.1, 0 } },
	Decor_SetPerlas = { PearlClams = { 0, -2 }, CapizLanterns = { 0, -0.45 } },
	Decor_SetBakunawa = { SerpentPosts = { 0, -2 }, EmberBraziers = { 0, -2.8 }, Eclipses = { 0, 1.8 } },
}

local backup = ServerStorage:FindFirstChild("DecorBackup_20261208")
if not backup then
	backup = Instance.new("Folder")
	backup.Name = "DecorBackup_20261208"
	backup.Parent = ServerStorage
end

local moved, missing = 0, {}
for _, plot in workspace.Plots:GetChildren() do
	local facade = plot:FindFirstChild("Facade")
	if not facade or facade:GetAttribute("DecorSeated") then
		continue
	end
	local pv = plot:GetPivot()
	local keep = Instance.new("Folder")
	keep.Name = plot.Name
	keep.Parent = backup
	for folderName, models in MOVES do
		local folder = facade:FindFirstChild(folderName)
		if not folder then
			table.insert(missing, plot.Name .. "." .. folderName)
			continue
		end
		folder:Clone().Parent = keep
		for modelName, move in models do
			local model = folder:FindFirstChild(modelName)
			if not model then
				table.insert(missing, plot.Name .. "." .. folderName .. "." .. modelName)
				continue
			end
			local shift = CFrame.new(0, move[1], move[2])
			for _, part in model:GetDescendants() do
				if part:IsA("BasePart") then
					part.CFrame = pv * (shift * pv:ToObjectSpace(part.CFrame))
					moved += 1
				end
			end
		end
	end
	-- the Cosmic door arch hung in mid-air: stand it on two slim star posts on the steps
	local arch = facade:FindFirstChild("Decor_SetCosmic") and facade.Decor_SetCosmic:FindFirstChild("StarArch")
	if arch then
		for _, side in { -1, 1 } do
			local post = Instance.new("Part")
			post.Name = "StarArchPost"
			post.Anchored, post.CanCollide, post.CanTouch, post.CanQuery = true, false, false, false
			post.Material, post.Color = Enum.Material.Metal, Color3.fromRGB(150, 110, 230)
			post.Size = Vector3.new(0.25, 6.3, 0.25)
			post.CFrame = pv * CFrame.new(5.41 * side, 3.7, -33.4)
			local sample = arch:FindFirstChildWhichIsA("BasePart")
			if sample and sample.Transparency >= 1 then
				post:SetAttribute("SeasonShownTransparency", 0)
				post.Transparency = 1
			end
			post.Parent = arch
		end
	end
	facade:SetAttribute("DecorSeated", true)
end
return string.format("moved %d parts; missing: %s", moved, table.concat(missing, ", "))

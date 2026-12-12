-- IntroCheck.luau (ServerScriptService.Server.Tests.IntroCheck)
-- Purpose: tests IntroService (docs/24) on a COPY with fake DataService / InventoryService: beats only advance in order,
-- the lantern is given once, beat 3 needs a restored lantern, beat 4 needs the player by the pedestal, skip finishes,
-- and finishing takes the lantern out of the bag into the collection book (it stays on the plaza, movie cut 2026-12-12).
-- Owner: Dev 1 (Ace). Never touches saved data. Run while Playing (Server):
--   require(game.ServerScriptService.Server.Tests.IntroCheck).run()

local ServerScriptService = game:GetService("ServerScriptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local IntroCheck = {}

local function deepCopy(v)
	if type(v) ~= "table" then
		return v
	end
	local c = {}
	for k, x in v do
		c[k] = deepCopy(x)
	end
	return c
end

local function makeFakes()
	local store: { [any]: any } = {}
	local ds = { _store = store }
	function ds.Get(p)
		return store[p]
	end
	function ds.GetValue(p, path)
		local node = store[p]
		for _, part in string.split(path, ".") do
			if type(node) ~= "table" then
				return nil
			end
			node = node[part]
		end
		return deepCopy(node)
	end
	function ds.Set(p, path, value)
		local parts = string.split(path, ".")
		local node = store[p]
		if node == nil then
			return false
		end
		for i = 1, #parts - 1 do
			node = node[parts[i]]
			if type(node) ~= "table" then
				return false
			end
		end
		node[parts[#parts]] = deepCopy(value)
		return true
	end
	local inv = { full = false, n = 0 }
	function inv.Add(p, itemId, opts)
		if inv.full then
			return nil, "full"
		end
		inv.n += 1
		local uid = "U" .. inv.n
		store[p].inventory[uid] = { uid = uid, itemId = itemId, state = opts and opts.state or "Unopened" }
		return uid, nil
	end
	function inv.Update(p, uid, changes)
		for k, v in changes do
			store[p].inventory[uid][k] = v
		end
		return true
	end
	function inv.Remove(p, uid)
		store[p].inventory[uid] = nil
		return true
	end
	-- the collection book: what Finish records (the lantern becomes Collection #001)
	local book = { recorded = {} }
	function book.RecordRestored(p, itemId, stars, golden)
		book.recorded[p] = { itemId = itemId, stars = stars, golden = golden }
		return true
	end
	return ds, inv, book
end

local function newData()
	return { inventory = {}, intro = { done = false, beat = 0, lanternGiven = false } }
end

-- a stand-in for a Player whose character stands at `pos`
local function mockPlayer(id: number, pos: Vector3?)
	local root = if pos then { Position = pos, IsA = function(_, c) return c == "BasePart" end } else nil
	local character = { FindFirstChild = function(_, name) return if name == "HumanoidRootPart" then root else nil end }
	return { UserId = id, Name = "Mock" .. id, Character = character, Parent = nil }
end

function IntroCheck.run()
	local lines: { string } = {}
	local passCount, failCount = 0, 0
	local function check(name: string, cond: boolean, detail: any?)
		if cond then
			passCount += 1
			table.insert(lines, "PASS " .. name)
		else
			failCount += 1
			table.insert(lines, `FAIL {name}{if detail ~= nil then " -> " .. tostring(detail) else ""}`)
		end
	end

	local kit = Instance.new("Folder")
	kit.Name = "IntroCheckKit"
	ServerScriptService.Server.Lib:Clone().Parent = kit
	local services = Instance.new("Folder")
	services.Name = "Services"
	services.Parent = kit
	ServerScriptService.Server.Services.IntroService:Clone().Parent = services
	kit.Parent = ServerScriptService

	-- a temporary pedestal only if the real one is not built yet
	local Intro = require(ReplicatedStorage.Shared.Config.Intro)
	local made: Instance? = nil
	local node: Instance = workspace
	for i, name in Intro.PedestalPath do
		local child = node:FindFirstChild(name)
		if child == nil then
			child = if i == #Intro.PedestalPath then Instance.new("Part") else Instance.new("Folder")
			child.Name = name
			if child:IsA("BasePart") then
				child.Anchored = true
				child.CanCollide = false
				child.Transparency = 1
				child.Position = Vector3.new(0, -500, 0)
			end
			child.Parent = node
			made = made or child
		end
		node = child
	end
	-- the real pedestal is a Model (IntroService measures from its PrimaryPart); the stand-in is a Part
	local pedestalPos = if node:IsA("Model") and node.PrimaryPart then node.PrimaryPart.Position
		elseif node:IsA("BasePart") then node.Position
		else Vector3.zero

	local ok, err = pcall(function()
		local ds, inv, book = makeFakes()
		local IntroService = require(services.IntroService)
		IntroService.Init({ DataService = ds, InventoryService = inv, CollectionBookService = book })
		local B = Intro.Beat

		local p = mockPlayer(1, pedestalPos + Vector3.new(50, 0, 0))
		ds._store[p] = newData()
		local function data()
			return ds._store[p]
		end
		local function lanterns()
			local n = 0
			for _, item in data().inventory do
				if item.itemId == Intro.ItemId then
					n += 1
				end
			end
			return n
		end

		check("order: beat 2 before beat 1 is refused", select(2, IntroService.ReportBeat(p, B.Pier)) == "outOfOrder" and data().intro.beat == 0)
		check("order: beat 1 is accepted", IntroService.ReportBeat(p, B.Sea) == true and data().intro.beat == 1)
		check("order: skipping ahead to beat 4 is refused", select(2, IntroService.ReportBeat(p, B.Placed)) == "outOfOrder")
		check("pier: beat 2 gives the lantern, dirty", IntroService.ReportBeat(p, B.Pier) == true and lanterns() == 1 and data().intro.lanternGiven == true)
		check("pier: sending beat 2 again (rejoin) never gives a second lantern", IntroService.ReportBeat(p, B.Pier) == true and lanterns() == 1)
		check("restore: beat 3 is refused while the lantern is dirty", select(2, IntroService.ReportBeat(p, B.Restored)) == "notRestored" and data().intro.beat == 2)
		for _, item in data().inventory do
			item.state = "Restored"
		end
		check("restore: beat 3 is accepted once it is restored", IntroService.ReportBeat(p, B.Restored) == true and data().intro.beat == 3)
		check("place: beat 4 is refused 50 studs from the pedestal", select(2, IntroService.ReportBeat(p, B.Placed)) == "tooFar" and data().intro.beat == 3)
		p.Character = mockPlayer(1, pedestalPos + Vector3.new(3, 0, 0)).Character
		check("place: beat 4 is accepted next to the pedestal", IntroService.ReportBeat(p, B.Placed) == true and data().intro.beat == 4)
		check("done: beat 5 finishes the intro", IntroService.ReportBeat(p, B.Done) == true and data().intro.done == true)
		check("done: nothing is accepted after done", select(2, IntroService.ReportBeat(p, B.Sea)) == "alreadyDone")
		-- the movie cut (docs/24): the lantern stays on the plaza, so it leaves the bag and becomes Collection #001
		check("done: the lantern is out of the bag (it lives on the plaza)", lanterns() == 0)
		local rec = book.recorded[p]
		check("done: recorded in the collection book", rec ~= nil and rec.itemId == Intro.ItemId and rec.stars >= 1 and rec.stars <= 3)

		-- skip at the very start: no lantern in the bag, still Collection #001 (skip stars)
		local q = mockPlayer(2)
		ds._store[q] = newData()
		check("skip: beat 0 finishes the intro", IntroService.ReportBeat(q, B.Skip) == true and ds._store[q].intro.done == true)
		local qLeft = 0
		for _ in ds._store[q].inventory do
			qLeft += 1
		end
		check("skip: no lantern left in the bag", qLeft == 0)
		check("skip: recorded in the collection with the skip stars", book.recorded[q] ~= nil and book.recorded[q].stars == math.clamp(Intro.SkipStars, 1, 3))

		-- full inventory: the lantern can't be given, the flag stays false so a later try can still give it
		local r = mockPlayer(3)
		ds._store[r] = newData()
		ds._store[r].intro.beat = 1
		inv.full = true
		check("full bag: beat 2 is refused and lanternGiven stays false", IntroService.ReportBeat(r, B.Pier) == false and ds._store[r].intro.lanternGiven == false)
		inv.full = false

		-- the story item rules (Config/Items)
		local Items = require(ReplicatedStorage.Shared.Config.Items)
		local def = Items[Intro.ItemId]
		check("item: LastLantern exists, has no tier and is not sellable", def ~= nil and def.tier == nil and def.sellable == false and def.story == true)

		-- the tutorial after the intro (docs/24 section 9): the restored lantern is not proof of "open a box" / "restore"
		local Tutorial = require(ReplicatedStorage.Shared.Tutorial)
		local afterIntro = {
			inventory = { L = { uid = "L", itemId = Intro.ItemId, state = "Restored" } },
			collection = { [Intro.ItemId] = { bestStars = 3 } }, stats = { restored = 1 }, upgrades = {},
		}
		check("tutorial: after the intro the player still starts at step 1 (open a box)", Tutorial.CurrentStep(afterIntro) == 1)
		afterIntro.inventory.T = { uid = "T", itemId = "Teacup", state = "Dirty" }
		check("tutorial: a real box opened moves on to step 2 (restore)", Tutorial.CurrentStep(afterIntro) == 2)
		afterIntro.inventory.T.state = "Restored"
		afterIntro.stats.restored = 2
		check("tutorial: a real item restored moves on to step 3 (shelf)", Tutorial.CurrentStep(afterIntro) == 3)
		afterIntro.inventory.L.state = "Exhibited"
		afterIntro.inventory.T.state = "Restored"
		check("tutorial: the lantern on a pedestal is not proof of step 3", Tutorial.CurrentStep(afterIntro) == 3)
	end)

	kit:Destroy()
	if made then
		made:Destroy()
	end
	if not ok then
		failCount += 1
		table.insert(lines, "FAIL test runner crashed: " .. tostring(err))
	end
	for _, line in lines do
		print(line)
	end
	print(`[IntroCheck] {passCount} passed, {failCount} failed`)
	return lines, passCount, failCount
end

return IntroCheck

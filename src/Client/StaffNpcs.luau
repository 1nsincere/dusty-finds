-- StaffNpcs.luau (StarterPlayerScripts.Client.StaffNpcs)
-- Purpose: shows hired staff (docs/17 stages 3 + 6) as NPCs in every shop: the Restorer at the workbench, the Merchandiser by the
-- first shelf. Visual only. It reads the plot attributes StaffService sets (StaffRestorer / StaffRestorerItem / StaffMerchandiser),
-- so visitors see other players' staff too. One look per rarity; Taglish bubbles while working.
-- Owner: Dev 3 (Sean). Depends on: NpcKit, Config.Items. Started by StaffController.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Items = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Items"))
local NpcKit = require(script.Parent:WaitForChild("NpcKit"))

local StaffNpcs = {}

local DEBUG = RunService:IsStudio()
local TICK = 0.5
local SHOW_WITHIN = 140 -- studs from the camera; further shops don't draw their staff
local HIDE_NEAR_BENCH = 4.5 -- the Restorer steps away while the local player stands at the bench (keeps the minigame view clear)
local BUBBLE_EVERY = { 12, 20 } -- seconds between work lines
local BUBBLE_SECONDS = 4

-- one look per rarity (models in ReplicatedStorage.Assets.Townsfolk), so a better hire looks different
local LOOKS = {
	Restorer = { Common = "Student", Rare = "Jogger", Epic = "Vendor", Legendary = "Grandpa" },
	Merchandiser = { Common = "Teen", Rare = "Shopper", Epic = "Collector", Legendary = "Vendor" },
}
local ICON = { Restorer = "🧽", Merchandiser = "🏷️" }

-- {item} = the item being restored
local LINES = {
	RestorerBusy = {
		"Ako na bahala sa {item}, boss 💪",
		"Konting kuskos pa sa {item}...",
		"Grabe yung dumi nito, pero kaya 'to",
		"Ingat na ingat ako dito, promise",
		"Pag natapos 'to, parang bago na talaga",
	},
	RestorerIdle = {
		"Wala na akong lilinisin, boss 😅",
		"Sino next? Dala ka pa ng box",
		"Break muna ako ha, saglit lang",
	},
	RestorerDone = { "Tapos na, boss! ✨", "Ayan, ang linis na!", "Done na po! Check mo" },
	MerchandiserListed = { "Ayan, may bago sa shelf!", "Display ko 'to, sure benta", "Puno na ulit, boss 👌" },
	Merchandiser = {
		"Ayusin ko lang 'tong display",
		"Benta tayo today, boss!",
		"Dapat nasa harap yung maganda",
		"Sana may bumili na, sayang 'to",
	},
}

type Npc = { body: any, role: string, rarity: string, stand: CFrame, nextLine: number, bubbleUntil: number }

local folder: Folder
local rng = Random.new()
local sounds: any = nil -- SoundController, passed in by StaffController (nil = silent)

-- a short 3D sound at the NPC (only heard near the shop)
local function playAt(name: string, npc: any)
	local root = npc.body and npc.body.model and npc.body.model.PrimaryPart
	if sounds and root then
		sounds.Play(name, root)
	end
end
local staff: { [Model]: { Restorer: Npc?, Merchandiser: Npc?, lastItem: string } } = {}

local function log(...)
	if DEBUG then
		print("[StaffNpcs]", ...)
	end
end

local function line(kind: string, item: string?): string
	local pool = LINES[kind]
	local text = pool[rng:NextInteger(1, #pool)]
	return (string.gsub(text, "{item}", item or "item"))
end

local function seedOf(text: string): number
	local n = 7
	for i = 1, #text do
		n = (n * 31 + string.byte(text, i)) % 2147483647
	end
	return n
end

-- The floor under `pos` (ignores NPCs and the bench itself), or nil.
local function floorAt(pos: Vector3, ignore: { Instance }): Vector3?
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = ignore
	local hit = workspace:Raycast(pos + Vector3.new(0, 4, 0), Vector3.new(0, -10, 0), params)
	return hit and hit.Position
end

local function clear(pos: Vector3, ignore: Instance): boolean
	for _, part in workspace:GetPartBoundsInBox(CFrame.new(pos + Vector3.new(0, 3, 0)), Vector3.new(1.6, 4, 1.6)) do
		if part.CanCollide and part.Transparency < 1 and not part:IsDescendantOf(ignore) then
			return false
		end
	end
	return true
end

-- Where each role stands in `plot` (a CFrame on the floor, facing the work), or nil.
local function standFor(plot: Model, role: string): CFrame?
	if role == "Restorer" then
		local benches = plot:FindFirstChild("Benches")
		local bench = benches and benches:FindFirstChild("Bench1")
		if not (bench and bench:IsA("BasePart")) then
			return nil
		end
		local spot = (bench.CFrame * CFrame.new(0, 0, -3.2)).Position -- the side the bench camera looks from
		local floor = floorAt(spot, { bench, folder })
		if floor == nil then
			return nil
		end
		return CFrame.lookAt(floor, Vector3.new(bench.Position.X, floor.Y, bench.Position.Z))
	end
	local shelves = plot:FindFirstChild("Shelves")
	local shelf = shelves and shelves:FindFirstChild("Shelf1")
	if not (shelf and shelf:IsA("BasePart")) then
		return nil
	end
	-- beside the customers' StandSpot, slid along the shelf's long side so customers keep their spot
	local standSpot = shelf:FindFirstChild("StandSpot")
	if not (standSpot and standSpot:IsA("Attachment")) then
		return nil
	end
	local spot = standSpot.WorldPosition
	local along = if shelf.Size.X > shelf.Size.Z then shelf.CFrame.RightVector else shelf.CFrame.LookVector
	local toShelf = (shelf.Position - spot) * Vector3.new(1, 0, 1)
	local facing = (toShelf - along * toShelf:Dot(along)).Unit -- straight at the shelf front, not diagonal
	for _, slide in { 3.5, -3.5, 5 } do
		local pos = spot + along * slide
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Exclude
		params.FilterDescendantsInstances = { shelf, folder }
		-- from just above the spot (a high ray lands on shelf tops and price tags)
		local hit = workspace:Raycast(pos + Vector3.new(0, 1.5, 0), Vector3.new(0, -5, 0), params)
		if hit and clear(hit.Position, shelf) then
			return CFrame.lookAt(hit.Position, hit.Position + facing)
		end
	end
	return nil
end

local function remove(npc: Npc?)
	if npc then
		npc.body.model:Destroy()
	end
end

local function spawnNpc(plot: Model, role: string, rarity: string): Npc?
	local stand = standFor(plot, role)
	local look = LOOKS[role][rarity] or LOOKS[role].Common
	if stand == nil then
		log(plot.Name, role, "has no place to stand")
		return nil
	end
	local seed = Random.new(seedOf(plot.Name .. role .. rarity))
	local person = NpcKit.ExtraPerson(seed, { look }, `{ICON[role]} {role} · {rarity}`)
	local body = NpcKit.MakeBody(person)
	if body == nil then
		return nil
	end
	body.model:PivotTo(stand * CFrame.new(0, body.rootOffset, 0))
	return { body = body, role = role, rarity = rarity, stand = stand, nextLine = os.clock() + rng:NextNumber(3, 8), bubbleUntil = 0 }
end

local function say(npc: Npc, text: string, now: number)
	NpcKit.SetBubble(npc.body, text)
	npc.bubbleUntil = now + BUBBLE_SECONDS
	npc.nextLine = now + rng:NextNumber(BUBBLE_EVERY[1], BUBBLE_EVERY[2])
end

local function updateNpc(npc: Npc, show: boolean, now: number)
	local model = npc.body.model
	if show ~= (model.Parent ~= nil) then
		model.Parent = if show then folder else nil
		NpcKit.SetTag(npc.body, show)
		if show then
			NpcKit.Play(npc.body, "idle")
		end
	end
	if npc.bubbleUntil > 0 and now > npc.bubbleUntil then
		npc.bubbleUntil = 0
		NpcKit.SetBubble(npc.body, nil)
	end
end

local function syncPlot(plot: Model, camPos: Vector3, myRoot: BasePart?, now: number)
	local entry = staff[plot]
	if entry == nil then
		entry = { lastItem = "" }
		staff[plot] = entry
	end
	for _, role in { "Restorer", "Merchandiser" } do
		local rarity = plot:GetAttribute("Staff" .. role)
		rarity = if type(rarity) == "string" then rarity else ""
		local npc = entry[role]
		if npc and npc.rarity ~= rarity then
			remove(npc)
			npc = nil
			entry[role] = nil
		end
		if npc == nil and rarity ~= "" then
			npc = spawnNpc(plot, role, rarity)
			entry[role] = npc
			if npc then
				log(plot.Name, role, rarity, "on duty")
			end
		end
		if npc then
			local near = (npc.stand.Position - camPos).Magnitude < SHOW_WITHIN
			local show = near
			if role == "Restorer" and myRoot then
				-- flat distance: the root sits 3-7 studs above the floor point depending on the avatar
				local d = myRoot.Position - npc.stand.Position
				if Vector2.new(d.X, d.Z).Magnitude < HIDE_NEAR_BENCH and math.abs(d.Y) < 10 then
					show = false
				end
			end
			updateNpc(npc, show, now)
			if show then
				local item = plot:GetAttribute("StaffRestorerItem")
				item = if type(item) == "string" then item else ""
				if role == "Restorer" then
					if item == "" and entry.lastItem ~= "" then
						say(npc, line("RestorerDone"), now)
						NpcKit.Emote(npc.body, "cheer")
						playAt("restored", npc)
					elseif now > npc.nextLine then
						local def = Items[item]
						say(npc, if item ~= "" then line("RestorerBusy", def and def.name or item) else line("RestorerIdle"), now)
						if item ~= "" then
							NpcKit.Emote(npc.body, "point")
						end
					end
				else
					-- the server bumps StaffMerchandiserListed each time this Merchandiser puts an item out
					local listed = plot:GetAttribute("StaffMerchandiserListed")
					if type(listed) == "number" and entry.lastListed ~= nil and listed ~= entry.lastListed then
						say(npc, line("MerchandiserListed"), now)
						NpcKit.Emote(npc.body, "point")
						playAt("click", npc)
					elseif now > npc.nextLine then
						say(npc, line("Merchandiser"), now)
					end
				end
			end
		end
	end
	local item = plot:GetAttribute("StaffRestorerItem")
	entry.lastItem = if type(item) == "string" then item else ""
	local listed = plot:GetAttribute("StaffMerchandiserListed")
	entry.lastListed = if type(listed) == "number" then listed else 0
end

function StaffNpcs.Start(soundController: any?)
	sounds = soundController
	if not NpcKit.LoadLooks() then
		log("no looks: staff NPCs off")
		return
	end
	folder = Instance.new("Folder")
	folder.Name = "StaffNpcs"
	folder.Parent = workspace
	local plots = workspace:WaitForChild("Plots", 30)
	if plots == nil then
		return
	end
	task.spawn(function()
		while true do
			task.wait(TICK)
			local now = os.clock()
			local camPos = workspace.CurrentCamera.CFrame.Position
			local character = Players.LocalPlayer.Character
			local myRoot = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
			for _, plot in plots:GetChildren() do
				if plot:IsA("Model") then
					local ok, err = pcall(syncPlot, plot, camPos, myRoot, now)
					if not ok then
						warn("[StaffNpcs] plot", plot.Name, err)
					end
				end
			end
		end
	end)
	log("ready")
end

return StaffNpcs

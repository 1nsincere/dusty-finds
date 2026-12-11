-- MessService.luau (ServerScriptService.Server.Services.MessService)
-- Purpose: customers leave messes in front of stocked shelves; that shelf cannot sell until the owner sweeps it. A clean
-- shop earns the Spotless tip bonus. Nothing is saved. Cleaning is a server ProximityPrompt (no remote).
-- Owner: Dev 1 (Ace). Depends on: Config.Messes, DataService, EconomyService, PlotService, RobberService.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Messes = require(Shared.Config.Messes)
local Remotes = require(Shared.Remotes)

local DEBUG = RunService:IsStudio()

local MessService = {}

local DataService, EconomyService, PlotService, RobberService = nil, nil, nil, nil

type Mess = { shelf: BasePart, model: Model, prompt: ProximityPrompt, left: number, born: number, lastSwing: number }
type Shop = { list: { Mess }, nextAt: number, cleanSince: number, spotless: boolean, hinted: boolean }

local shops: { [Player]: Shop } = {}
local rng = Random.new()

local function log(...)
	if DEBUG then
		print("[MessService]", ...)
	end
end

local function shopOf(player: Player): Shop
	local shop = shops[player]
	if not shop then
		shop = { list = {}, nextAt = 0, cleanSince = os.clock(), spotless = false, hinted = false }
		shops[player] = shop
	end
	return shop
end

local function shelfOfSlot(plot: Instance, slotIndex: number): BasePart?
	local slots = plot:FindFirstChild("DisplaySlots")
	local slot = slots and slots:FindFirstChild("Slot" .. slotIndex)
	local shelves = plot:FindFirstChild("Shelves")
	local shelf = slot and shelves and shelves:FindFirstChild(tostring(slot:GetAttribute("Piece")))
	return if shelf and shelf:IsA("BasePart") then shelf else nil
end

-- the floor where customers stand to look at this shelf (follows the shelf in edit mode)
local function floorSpot(shelf: BasePart): Vector3?
	local spot = shelf:FindFirstChild("StandSpot")
	if not (spot and spot:IsA("Attachment")) then
		return nil
	end
	return Vector3.new(spot.WorldPosition.X, shelf.Position.Y - shelf.Size.Y / 2, spot.WorldPosition.Z)
end

-- Is the shelf holding display slot `slotIndex` dirty? (CustomerService: nobody can buy from it.)
function MessService.IsBlocked(player: any, slotIndex: number): boolean
	local shop = shops[player]
	if not shop or #shop.list == 0 then
		return false
	end
	local plot = PlotService.GetPlot(player)
	local shelf = plot and shelfOfSlot(plot, slotIndex)
	for _, mess in shop.list do
		if mess.shelf == shelf then
			return true
		end
	end
	return false
end

function MessService.Count(player: any): number
	local shop = shops[player]
	return if shop then #shop.list else 0
end

function MessService.TipBonus(player: any): number
	local shop = shops[player]
	return if shop and shop.spotless then Messes.Spotless.TipBonus else 0
end

local function remove(shop: Shop, mess: Mess)
	local index = table.find(shop.list, mess)
	if index then
		table.remove(shop.list, index)
	end
	mess.model:Destroy()
end

local function sweep(owner: Player, mess: Mess, who: Player)
	local shop = shops[owner]
	if who ~= owner or not shop or table.find(shop.list, mess) == nil or os.clock() - mess.lastSwing < 0.4 then
		return
	end
	local character = who.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local pile = mess.model.PrimaryPart
	if not (root and pile) or (root.Position - pile.Position).Magnitude > Messes.Reach then
		return
	end
	mess.lastSwing = os.clock()
	mess.left -= 1
	if RobberService then
		RobberService.ShowSweep(who)
	end
	if mess.left > 0 then
		mess.model:ScaleTo(0.4 + 0.6 * mess.left / Messes.Swings)
		mess.prompt.ActionText = `Sweep ({mess.left})`
		return
	end
	remove(shop, mess)
	EconomyService.AddXp(owner, Messes.SweepXp)
	Remotes.Notify:FireClient(owner, "Info", "🧹 All clean! That shelf is selling again.")
	log(`{owner.Name} swept a mess`)
end

local function build(owner: Player, shelf: BasePart, position: Vector3, typeId: string)
	local def = Messes.Types[typeId]
	local color = Color3.fromRGB(def.color[1], def.color[2], def.color[3])
	local model = Instance.new("Model")
	model.Name = "Mess"
	local function blob(size: Vector3, offset: Vector3): Part
		local part = Instance.new("Part")
		part.Shape = Enum.PartType.Cylinder
		part.Size = size
		part.CFrame = CFrame.new(position + offset) * CFrame.Angles(0, 0, math.rad(90))
		part.Color = color
		part.Material = Enum.Material.Sand
		part.Anchored = true
		part.CanCollide = false
		part.CanTouch = false
		part.CastShadow = false
		part.Parent = model
		return part
	end
	local core = blob(Vector3.new(0.3, 2.6, 2.6), Vector3.new(0, 0.16, 0))
	for _ = 1, 6 do
		local d = rng:NextNumber(0.5, 1.2)
		blob(Vector3.new(0.12, d, d), Vector3.new(rng:NextNumber(-1.8, 1.8), 0.08, rng:NextNumber(-1.8, 1.8)))
	end
	model.PrimaryPart = core
	model.WorldPivot = CFrame.new(position)

	local prompt = Instance.new("ProximityPrompt")
	prompt.ObjectText = def.name
	prompt.ActionText = `Sweep ({Messes.Swings})`
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = Messes.Reach - 2
	prompt.RequiresLineOfSight = false
	prompt.Parent = core

	local mess: Mess = { shelf = shelf, model = model, prompt = prompt, left = Messes.Swings, born = os.clock(), lastSwing = 0 }
	prompt.Triggered:Connect(function(who)
		sweep(owner, mess, who)
	end)
	model.Parent = Workspace
	table.insert(shopOf(owner).list, mess)
end

-- Puts a mess in front of a random stocked, clean shelf. Used by OnCustomerLeft and the /mess admin command.
function MessService.Spawn(player: Player, typeId: string?): (boolean, string?)
	local plot = PlotService.GetPlot(player)
	if not plot then
		return false, "noPlot"
	end
	local shop = shopOf(player)
	if #shop.list >= Messes.MaxActive then
		return false, "full"
	end
	local choices = {}
	-- any shelf showing an item (DisplayService.SyncSlots sets ItemId), also one a customer is about to buy from
	local slots = plot:FindFirstChild("DisplaySlots")
	for _, slot in if slots then slots:GetChildren() else {} do
		local index = slot:GetAttribute("SlotIndex")
		if slot:GetAttribute("ItemId") ~= nil and type(index) == "number" then
			local shelf = shelfOfSlot(plot, index)
			if shelf and floorSpot(shelf) and not table.find(choices, shelf) and not MessService.IsBlocked(player, index) then
				table.insert(choices, shelf)
			end
		end
	end
	if #choices == 0 then
		return false, "noShelf"
	end
	local shelf = choices[rng:NextInteger(1, #choices)]
	build(player, shelf, floorSpot(shelf) :: Vector3, typeId or Messes.Default)
	if not shop.hinted then
		shop.hinted = true
		Remotes.Notify:FireClient(player, "Problem", "🧹 A mess in your shop! Nobody can buy from that shelf until you sweep it.")
	end
	log(`mess at {player.Name}'s {shelf.Name}`)
	return true, nil
end

-- CustomerService calls this when a visit ends.
function MessService.OnCustomerLeft(player: any, typeId: string)
	if not Messes.Enabled or typeof(player) ~= "Instance" or not player:IsA("Player") then
		return
	end
	if Workspace:GetAttribute("ShopOpen") == false then
		return
	end
	local tutorial = DataService.GetValue(player, "tutorial")
	if (DataService.GetValue(player, "level") or 1) < Messes.MinLevel or not (tutorial and tutorial.done) then
		return
	end
	local shop = shopOf(player)
	if os.clock() < shop.nextAt or rng:NextNumber() >= Messes.ChancePerCustomer then
		return
	end
	if MessService.Spawn(player, Messes.ByCustomer[typeId] or Messes.Default) then
		shop.nextAt = os.clock() + Messes.CooldownSeconds
	end
end

local function tick()
	local now = os.clock()
	for player, shop in shops do
		local dirty = false
		for _, mess in shop.list do
			-- the shelf moved (edit mode): the mess moves with it
			local spot = floorSpot(mess.shelf)
			if spot and (mess.model:GetPivot().Position - spot).Magnitude > 0.5 then
				mess.model:PivotTo(CFrame.new(spot))
			end
			if now - mess.born > Messes.Spotless.GraceSeconds then
				dirty = true
			end
		end
		if dirty then
			if shop.spotless then
				Remotes.Notify:FireClient(player, "Problem", "Your Spotless bonus is gone. Sweep up to start again!")
			end
			shop.cleanSince, shop.spotless = now, false
		elseif not shop.spotless and now - shop.cleanSince >= Messes.Spotless.AfterSeconds then
			shop.spotless = true
			Remotes.Notify:FireClient(player, "Info", "✨ Spotless shop! Customers tip more while you keep it clean.")
		end
	end
end

function MessService.Init(services)
	DataService = services.DataService
	EconomyService = services.EconomyService
	PlotService = services.PlotService
	RobberService = services.RobberService
end

function MessService.Start()
	Players.PlayerRemoving:Connect(function(player)
		local shop = shops[player]
		if shop then
			for _, mess in shop.list do
				mess.model:Destroy()
			end
			shops[player] = nil
		end
	end)
	task.spawn(function()
		while true do
			task.wait(1)
			tick()
		end
	end)
end

return MessService

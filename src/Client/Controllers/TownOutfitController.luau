-- TownOutfitController.luau (StarterPlayerScripts.Client.Controllers)
-- Purpose: when an admin changes a townsfolk look (/admin > NPCs), re-clothe the town NPCs that already exist.
-- New ones are right by themselves: they are cloned from the templates the server redresses (NpcOutfitService).
-- Owner: Dev 1 (Ace). Depends on: CollectionService tag "DF_TownLook" (inherited by every clone of a look),
-- ReplicatedStorage.Assets.Townsfolk. Named characters are built from the untouched originals, so they have no tag.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local TownOutfitController = {}
local TAG = "DF_TownLook"
local CLOTHES = { "Shirt", "Pants", "ShirtGraphic", "BodyColors", "Accessory" }

local function templateFor(model: Instance): Instance?
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local looks = assets and assets:FindFirstChild("Townsfolk")
	local name = model:GetAttribute("TownLook")
	return looks and type(name) == "string" and looks:FindFirstChild(name) or nil
end

local function isClothing(child: Instance): boolean
	for _, class in CLOTHES do
		if child:IsA(class) then
			return true
		end
	end
	return false
end

local function redress(model: Instance)
	local template = templateFor(model)
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	if not (template and humanoid) or model.Parent == template.Parent or not model:IsDescendantOf(workspace) then
		return
	end
	local revision = template:GetAttribute("OutfitRevision")
	if model:GetAttribute("OutfitRevision") == revision then
		return
	end
	model:SetAttribute("OutfitRevision", revision)
	for _, child in model:GetChildren() do
		if isClothing(child) then
			child:Destroy()
		end
	end
	for _, child in template:GetChildren() do
		if isClothing(child) then
			local copy = child:Clone()
			if copy:IsA("Accessory") then
				local handle = copy:FindFirstChild("Handle")
				for _, d in copy:GetDescendants() do
					if d:IsA("Weld") then
						d:Destroy() -- it points at the template's body; AddAccessory makes a new one
					elseif d:IsA("BasePart") then
						d.Anchored, d.CanCollide, d.CanQuery, d.CanTouch, d.Massless = false, false, false, false, true
					end
				end
				if handle then
					humanoid:AddAccessory(copy)
				end
			else
				copy.Parent = model
			end
		end
	end
	for _, part in model:GetChildren() do
		local from = template:FindFirstChild(part.Name)
		if part:IsA("BasePart") and from and from:IsA("BasePart") then
			part.Color = from.Color
		end
	end
end

function TownOutfitController.Init(_controllers) end

function TownOutfitController.Start()
	local watched = {}
	local function watch(template: Instance)
		if watched[template] then
			return
		end
		watched[template] = true
		template:GetAttributeChangedSignal("OutfitRevision"):Connect(function()
			task.delay(0.5, function() -- let the new clothes arrive first
				for _, model in CollectionService:GetTagged(TAG) do
					if model:GetAttribute("TownLook") == template.Name then
						redress(model)
					end
				end
			end)
		end)
	end
	task.spawn(function()
		local assets = ReplicatedStorage:WaitForChild("Assets", 30)
		local looks = assets and assets:WaitForChild("Townsfolk", 30)
		if not looks then
			return
		end
		for _, template in looks:GetChildren() do
			watch(template)
		end
		looks.ChildAdded:Connect(watch)
		-- an NPC that was kept out of the world while its look changed catches up when it appears
		CollectionService:GetInstanceAddedSignal(TAG):Connect(function(model)
			task.defer(redress, model)
		end)
		for _, model in CollectionService:GetTagged(TAG) do
			redress(model)
		end
	end)
end

return TownOutfitController

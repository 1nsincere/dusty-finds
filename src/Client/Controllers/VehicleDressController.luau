-- VehicleDressController.luau (StarterPlayerScripts.Client.Controllers.VehicleDressController)
-- Purpose: the moving bits of the jeepneys and Ape taxis, drawn on each client: wheels that roll and a driver at the wheel.
-- The server moves each vehicle (anchored PivotTo in JeepneyService / TricycleService); here we only follow its Root.
-- Why client-side: spinning wheels and a seated driver would add ~20 parts per vehicle to what the server replicates
-- every frame; on the client they cost nothing on the network. Purely visual: nothing here can be clicked or touched.
-- Owner: Dev 1 (Ace), built by Claude 2026-12-12. Depends on: ReplicatedStorage.Assets.VehicleWheels (ApeWheel, JeepWheel),
-- NpcKit (driver bodies from the Townsfolk looks), and on each vehicle: attribute WheelKind, Root attachments Wheel_* (attribute
-- Radius) and Driver (seat top, facing the vehicle's front).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local NpcKit = require(script.Parent.Parent:WaitForChild("NpcKit"))

local VehicleDressController = {}
local DEBUG = RunService:IsStudio()

local DRIVE_LOOKS = { "Grandpa", "Collector", "Vendor", "Shopper", "Teen" } -- grown-up looks only: no kids driving
local NEAR = 220 -- studs: closer vehicles update every frame
local FAR_STEP = 0.25 -- seconds between updates for vehicles further away
local HIDE = 450 -- studs: past this, wheels and driver are hidden (the body is still there)
local SEATED_EXTRA = 0.43 -- measured 2026-12-12: a seated R15 root sits seat top + root.Size.Y / 2 + 0.43

type Dress = {
	model: Model,
	root: BasePart,
	wheels: { { part: BasePart, att: Attachment, radius: number } },
	angle: number,
	lastPos: Vector3,
	driver: any?, -- NpcKit Body
	driverAtt: Attachment?,
	lastUpdate: number,
	shown: boolean,
}

local folder: Folder? = nil
local dressed: { [Model]: Dress } = {}
local containers: { Instance } = {} -- Jeepneys / Tricycles: re-checked every few seconds for vehicles that streamed in late

local function debugPrint(...)
	if DEBUG then
		print("[VehicleDressController]", ...)
	end
end

local function seedFor(name: string): number
	local n = 0
	for i = 1, #name do
		n = (n * 31 + string.byte(name, i)) % 2147483647
	end
	return n
end

local function setShown(d: Dress, on: boolean)
	if d.shown == on then
		return
	end
	d.shown = on
	for _, w in d.wheels do
		w.part.Transparency = if on then 0 else 1
	end
	if d.driver then
		d.driver.model.Parent = if on then folder else nil
		if on then
			NpcKit.Play(d.driver, "sit")
		end
	end
end

local function dress(model: Model)
	if dressed[model] then
		return
	end
	local root = model.PrimaryPart or model:FindFirstChild("Root")
	local kind = model:GetAttribute("WheelKind")
	local templates = ReplicatedStorage:FindFirstChild("Assets") and ReplicatedStorage.Assets:FindFirstChild("VehicleWheels")
	local template = templates and type(kind) == "string" and templates:FindFirstChild(kind)
	if not (root and root:IsA("BasePart") and template and template:IsA("BasePart")) then
		return
	end
	local d: Dress = { model = model, root = root, wheels = {}, angle = 0, lastPos = root.Position, driver = nil,
		driverAtt = nil, lastUpdate = 0, shown = false }
	for _, a in root:GetChildren() do
		if a:IsA("Attachment") and string.sub(a.Name, 1, 6) == "Wheel_" then
			local part = template:Clone()
			part.Name = model.Name .. "_" .. a.Name
			part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch = true, false, false, false
			part.Transparency = 1
			part.Parent = folder
			table.insert(d.wheels, { part = part, att = a, radius = (a:GetAttribute("Radius") :: number?) or 1 })
		end
	end
	local att = root:FindFirstChild("Driver")
	if att and att:IsA("Attachment") and NpcKit.LoadLooks() then
		local rng = Random.new(seedFor(model.Name))
		local person = NpcKit.ExtraPerson(rng, DRIVE_LOOKS, nil)
		d.driver = NpcKit.MakeBody(person)
		d.driverAtt = att
	end
	dressed[model] = d
	debugPrint(model.Name, #d.wheels, "wheels,", if d.driver then "driver" else "no driver")
end

local function undress(model: Model)
	local d = dressed[model]
	if d == nil then
		return
	end
	dressed[model] = nil
	for _, w in d.wheels do
		w.part:Destroy()
	end
	if d.driver then
		d.driver.model:Destroy()
	end
end

local function update(d: Dress, now: number)
	local root = d.root
	local pos = root.Position
	-- roll by the distance moved along the vehicle's own forward direction (backwards would spin the other way)
	local moved = (pos - d.lastPos):Dot(root.CFrame.LookVector)
	d.lastPos = pos
	if math.abs(moved) < 50 then -- a teleport (route reset) must not spin the wheels wildly
		d.angle -= moved
	end
	-- the intro (IntroStage.EmptyTown) fades vehicles with LocalTransparencyModifier: the wheels follow the body
	local bodyModel = d.model:FindFirstChild("Body")
	local shell = bodyModel and bodyModel:FindFirstChild("Body")
	local fade = if shell and shell:IsA("BasePart") then shell.LocalTransparencyModifier else 0
	for _, w in d.wheels do
		w.part.LocalTransparencyModifier = fade
		-- forward is -Z, so rolling forward turns the top of the wheel toward the front: a negative X rotation
		w.part.CFrame = w.att.WorldCFrame * CFrame.Angles(d.angle / w.radius, 0, 0)
	end
	if d.driver and d.driverAtt then
		local body = d.driver
		local hrp = body.model.PrimaryPart
		local up = (if hrp then hrp.Size.Y / 2 else 1) + SEATED_EXTRA
		body.model:PivotTo(d.driverAtt.WorldCFrame * CFrame.new(0, up, 0))
	end
	d.lastUpdate = now
end

local function watch(container: Instance?)
	if container == nil then
		return
	end
	table.insert(containers, container)
	for _, m in container:GetChildren() do
		if m:IsA("Model") then
			dress(m)
		end
	end
	container.ChildAdded:Connect(function(m)
		if m:IsA("Model") then
			task.defer(dress, m) -- its Root and attachments may still be streaming in
		end
	end)
	container.ChildRemoved:Connect(function(m)
		if m:IsA("Model") then
			undress(m)
		end
	end)
end

function VehicleDressController.Init(_others) end

function VehicleDressController.Start()
	local f = Instance.new("Folder")
	f.Name = "VehicleDress"
	f.Parent = workspace
	folder = f
	task.spawn(function()
		local town = workspace:WaitForChild("TownT2", 30)
		local transit = town and town:WaitForChild("Transit", 30)
		if transit == nil then
			warn("[VehicleDressController] no TownT2.Transit: nothing to dress")
			return
		end
		watch(transit:WaitForChild("Jeepneys", 30))
		watch(transit:WaitForChild("Tricycles", 30))
		local count = 0
		for _ in dressed do
			count += 1
		end
		debugPrint("ready:", count, "vehicles dressed")
		-- StreamingEnabled: a vehicle can arrive before its Root / attachments do, so keep trying the undressed ones
		while true do
			task.wait(2)
			for _, c in containers do
				for _, m in c:GetChildren() do
					if m:IsA("Model") and dressed[m] == nil then
						dress(m)
					end
				end
			end
		end
	end)
	RunService.RenderStepped:Connect(function()
		local camera = workspace.CurrentCamera
		local eye = if camera then camera.CFrame.Position else Vector3.zero
		local now = os.clock()
		for model, d in dressed do
			if d.root.Parent == nil or not model:IsDescendantOf(workspace) then
				undress(model)
				continue
			end
			local dist = (d.root.Position - eye).Magnitude
			setShown(d, dist < HIDE)
			if d.shown and (dist < NEAR or now - d.lastUpdate >= FAR_STEP) then
				update(d, now)
			elseif not d.shown then
				d.lastPos = d.root.Position -- no catch-up spin when it comes back into view
			end
		end
	end)
end

return VehicleDressController

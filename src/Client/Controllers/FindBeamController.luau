-- FindBeamController.luau (StarterPlayerScripts.Client.Controllers.FindBeamController)
-- Purpose: the "brag moment" of the reveal cutscene (docs/20 stage 3). When someone on the server unearths a Relic, Mythic
-- or Secret, a column of light in the find's rarity colour rises from THEIR shop for a few seconds, so everyone nearby
-- looks and friends walk over. It shows after the finder's own cutscene: the server holds the Announcement back until then
-- (ShipmentService.holdFind / RequestAnnounceFind) and adds a third argument { find = true, userId, itemId }.
-- Client only, drawn on every screen (the coral banner itself is HudController's). Reduce effects = no pulse, no sparks.
-- Owner: Dev 1 (Ace) with Claude. Depends on: Shared.Remotes (Announcement), UiTheme (rarity colours), ClientState
-- (settings), Workspace.Plots (OwnerUserId attribute, Floor).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared:WaitForChild("Remotes"))
local UiTheme = require(script.Parent.Parent:WaitForChild("UiTheme"))
local ClientState = require(script.Parent.Parent:WaitForChild("ClientState"))

local FindBeamController = {}
local DEBUG = RunService:IsStudio() -- logs only in Studio, silent in the live game

-- per rarity: beam width (studs), how long it stands (seconds)
local BEAM = {
	Legendary = { width = 2, seconds = 6 }, -- docs/39 stage 3: a short gold beam, so the whole street sees a Legendary
	Relic = { width = 3, seconds = 8 },
	Mythic = { width = 4.5, seconds = 10 },
	Secret = { width = 6, seconds = 60 }, -- docs/39 stage 7: a Secret's beam stays up for a full minute
}
local HEIGHT = 420 -- studs: visible from across town
local SPARKS = "rbxassetid://85800166901274" -- the Blender ember sprite (tools/blender/unbox_vfx.py), same as the cutscene

local active: { [number]: Instance } = {} -- one beam per finder at a time

local function log(...)
	if DEBUG then
		print("[FindBeamController]", ...)
	end
end

local function plotOf(userId: number): Instance?
	local plots = workspace:FindFirstChild("Plots")
	for _, plot in (plots and plots:GetChildren() or {}) do
		if plot:GetAttribute("OwnerUserId") == userId then
			return plot
		end
	end
	return nil
end

local function tween(o: Instance, seconds: number, props: { [string]: any })
	TweenService:Create(o, TweenInfo.new(seconds, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut), props):Play()
end

local function showBeam(userId: number, rarity: string)
	local look = BEAM[rarity]
	local plot = plotOf(userId)
	local floor = plot and plot:FindFirstChild("Floor")
	if look == nil or floor == nil or not floor:IsA("BasePart") then
		log("no beam:", userId, rarity, "(plot not found or not streamed in)")
		return
	end
	if active[userId] then
		active[userId]:Destroy()
	end
	local reduce = ClientState.Get("settings.reduceEffects") == true
	local color = UiTheme.rarityColor(rarity)
	-- it rises from the ROOF (over the floor's centre), so it never fills the shop itself with coloured light
	local boxCf, boxSize = plot:GetBoundingBox()
	local base = Vector3.new(floor.Position.X, boxCf.Position.Y + boxSize.Y / 2, floor.Position.Z)

	local folder = Instance.new("Folder")
	folder.Name = "DF_FindBeam"
	active[userId] = folder
	local function part(name: string, size: Vector3, cf: CFrame, transparency: number): Part
		local p = Instance.new("Part")
		p.Name = name
		p.Shape = Enum.PartType.Cylinder
		p.Size = size
		p.CFrame = cf
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.CastShadow = false
		p.Material = Enum.Material.Neon
		p.Color = color
		p.Transparency = 1
		p.Parent = folder
		tween(p, 1.2, { Transparency = transparency })
		return p
	end
	local upright = CFrame.Angles(0, 0, math.rad(90)) -- a Cylinder's axis is X: stand it up
	-- a bright core inside a soft wide glow
	local core = part("Core", Vector3.new(HEIGHT, look.width * 0.45, look.width * 0.45), CFrame.new(base + Vector3.new(0, HEIGHT / 2, 0)) * upright, 0.15)
	local glow = part("Glow", Vector3.new(HEIGHT, look.width, look.width), CFrame.new(base + Vector3.new(0, HEIGHT / 2, 0)) * upright, 0.72)
	-- a ring of light on the roof where it starts
	local ring = part("Ring", Vector3.new(0.2, look.width * 3.2, look.width * 3.2), CFrame.new(base + Vector3.new(0, 0.15, 0)) * upright, 0.55)
	local light = Instance.new("PointLight")
	light.Color = color
	light.Range = 24
	light.Brightness = 0
	light.Shadows = false
	light.Parent = ring
	tween(light, 1.2, { Brightness = 2 })
	if not reduce then
		local sparks = Instance.new("ParticleEmitter")
		sparks.Texture = SPARKS
		sparks.Color = ColorSequence.new(color)
		sparks.LightEmission = 1
		sparks.LightInfluence = 0
		sparks.Rate = 30
		sparks.Lifetime = NumberRange.new(2, 4)
		sparks.Speed = NumberRange.new(20, 40)
		sparks.SpreadAngle = Vector2.new(8, 8)
		sparks.EmissionDirection = Enum.NormalId.Top
		sparks.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.5), NumberSequenceKeypoint.new(1, 0) })
		sparks.Parent = ring
	end
	folder.Parent = workspace

	-- a slow breathing pulse while it stands (not with Reduce effects)
	local born = os.clock()
	local conn
	conn = RunService.Heartbeat:Connect(function()
		if not folder.Parent then
			conn:Disconnect()
			return
		end
		if not reduce then
			local s = 1 + math.sin((os.clock() - born) * 2.4) * 0.08
			glow.Size = Vector3.new(HEIGHT, look.width * s, look.width * s)
		end
	end)
	task.delay(look.seconds, function()
		if active[userId] ~= folder then
			return
		end
		for _, p in { core, glow, ring } do
			tween(p, 1.5, { Transparency = 1 })
		end
		tween(light, 1.5, { Brightness = 0 })
		local emitter = ring:FindFirstChildOfClass("ParticleEmitter")
		if emitter then
			emitter.Enabled = false
		end
		task.delay(1.6, function()
			if active[userId] == folder then
				active[userId] = nil
			end
			folder:Destroy()
		end)
	end)
	log("beam for", userId, rarity)
end

-- Test hook (Studio command bar / MCP): FindBeamController.Preview("Secret") lights one over my own shop
function FindBeamController.Preview(rarity: string?)
	showBeam(Players.LocalPlayer.UserId, rarity or "Secret")
end

-- docs/39 stage 7: when anyone finds a Secret, every screen on the server gets a 1-second red glitch at its edges (the
-- banner itself is HudController's). Rides the same Announcement, so no new remote. Reduce effects = a soft red edge only.
local function secretGlitch()
	local playerGui = Players.LocalPlayer:FindFirstChild("PlayerGui")
	if not playerGui then
		return
	end
	local reduce = ClientState.Get("settings.reduceEffects") == true
	local g = Instance.new("ScreenGui")
	g.Name = "DF_SecretGlitch"
	g.IgnoreGuiInset = true
	g.ScreenInsets = Enum.ScreenInsets.None
	g.DisplayOrder = 650
	g.ResetOnSpawn = false
	local edge = Instance.new("UIStroke")
	local frame = Instance.new("Frame")
	frame.Size = UDim2.new(1, -16, 1, -16)
	frame.Position = UDim2.fromOffset(8, 8)
	frame.BackgroundTransparency = 1
	edge.Color = Color3.fromRGB(255, 30, 45)
	edge.Thickness = 16
	edge.Transparency = 0.2
	edge.Parent = frame
	frame.Parent = g
	local bars = {}
	if not reduce then
		for _ = 1, 8 do
			local b = Instance.new("Frame")
			b.BorderSizePixel = 0
			b.BackgroundTransparency = 1
			b.Parent = g
			table.insert(bars, b)
		end
	end
	g.Parent = playerGui
	local t0 = os.clock()
	local conn
	conn = RunService.RenderStepped:Connect(function()
		local t = os.clock() - t0
		if t > 1 then
			conn:Disconnect()
			g:Destroy()
			return
		end
		edge.Transparency = 0.2 + 0.8 * t + (if reduce then 0 else math.random() * 0.3)
		for _, b in bars do
			if math.random() < 0.5 then
				local onLeft = math.random() < 0.5
				b.Position = UDim2.fromScale(if onLeft then 0 else 0.75 + math.random() * 0.1, math.random())
				b.Size = UDim2.fromScale(0.15 + math.random() * 0.15, 0.005 + math.random() * 0.03)
				b.BackgroundColor3 = if math.random() < 0.6 then Color3.fromRGB(255, 40, 60) else Color3.fromRGB(40, 230, 255)
				b.BackgroundTransparency = 0.3 + math.random() * 0.4
			else
				b.BackgroundTransparency = 1
			end
		end
	end)
end

function FindBeamController.Init(_controllers) end

function FindBeamController.Start()
	Remotes.Announcement.OnClientEvent:Connect(function(_text, rarity, info)
		if type(info) ~= "table" or info.find ~= true or type(info.userId) ~= "number" or type(rarity) ~= "string" then
			return
		end
		if rarity == "Legendary" and info.userId == Players.LocalPlayer.UserId then
			-- a Legendary is announced as the box opens (not held like Relic+): the finder's own beam waits until their
			-- tap-to-open show is over, so they walk out into it
			task.delay(3, showBeam, info.userId, rarity)
		else
			showBeam(info.userId, rarity)
		end
		if rarity == "Secret" then
			secretGlitch()
		end
	end)
	log("ready")
end

return FindBeamController

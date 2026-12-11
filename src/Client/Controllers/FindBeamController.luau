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
	Relic = { width = 3, seconds = 8 },
	Mythic = { width = 4.5, seconds = 10 },
	Secret = { width = 6, seconds = 14 },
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

function FindBeamController.Init(_controllers) end

function FindBeamController.Start()
	Remotes.Announcement.OnClientEvent:Connect(function(_text, rarity, info)
		if type(info) ~= "table" or info.find ~= true or type(info.userId) ~= "number" or type(rarity) ~= "string" then
			return
		end
		showBeam(info.userId, rarity)
	end)
	log("ready")
end

return FindBeamController

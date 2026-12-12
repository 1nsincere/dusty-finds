-- StaffGuide.luau (StarterPlayerScripts.Client.StaffGuide)
-- Purpose: "Show me" for the staff stop (docs/17): one pin with the distance over the jeepney stop that has staff for hire. It is only
-- there after the player asks for it in the Staff window, slides along the screen edge while the stop is out of view, and goes
-- away by itself on arrival. The place comes from Workspace.StaffStockAt (StaffService), because the stop itself may not be streamed in.
-- Owner: Dev 3 (Sean). Depends on: HudKit, UiSkin. Used by StaffController. Client only, visual only.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Skin = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("UiSkin"))
local HudKit = require(script.Parent:WaitForChild("HudKit"))

local StaffGuide = {}

local ARRIVE = 22 -- studs: close enough, the pin goes away
local ABOVE = Vector3.new(0, 9, 0) -- over the shelter's roof
-- the part of the screen the pin may use (share of the width / height), so it never covers the HUD tiles at the sides
local LEFT, RIGHT, TOP, BOTTOM = 0.3, 0.82, 0.22, 0.74
local TIP = 25 -- pixels from the middle of the pin to its tip

local make = HudKit.make
local C = Skin.COLORS
local gui: ScreenGui? = nil
local connection: RBXScriptConnection? = nil
local changed: ((boolean) -> ())? = nil

function StaffGuide.IsOn(): boolean
	return connection ~= nil
end

-- Called with true / false when the pin appears or goes away (also by itself, on arrival).
function StaffGuide.OnChanged(callback: (boolean) -> ())
	changed = callback
end

function StaffGuide.Hide()
	if connection then
		connection:Disconnect()
		connection = nil
	end
	if gui then
		gui:Destroy()
		gui = nil
	end
	if changed then
		changed(false)
	end
end

function StaffGuide.Show()
	if connection or typeof(workspace:GetAttribute("StaffStockAt")) ~= "Vector3" then
		return
	end
	local screen = make("ScreenGui", { Name = "StaffGuide", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 2 }, Players.LocalPlayer:WaitForChild("PlayerGui"))
	gui = screen
	local pin = make("Frame", { Name = "Pin", AnchorPoint = Vector2.new(0.5, 0.5), BackgroundTransparency = 1, Size = UDim2.fromOffset(44, 44) }, screen)
	-- a turned square behind the round face: its corner is the tip
	local tip = make("Frame", { Name = "Tip", AnchorPoint = Vector2.new(0.5, 0.5), BackgroundColor3 = C.gold, BorderSizePixel = 0, Rotation = 45, Size = UDim2.fromOffset(20, 20), ZIndex = 1 }, pin)
	make("UIStroke", { Color = C.ink, Thickness = 2.5 }, tip)
	local face = make("Frame", { Name = "Face", BackgroundColor3 = C.gold, BorderSizePixel = 0, Size = UDim2.fromScale(1, 1), ZIndex = 2 }, pin)
	make("UICorner", { CornerRadius = UDim.new(1, 0) }, face)
	make("UIStroke", { Color = C.ink, Thickness = 2.5 }, face)
	make("TextLabel", { Name = "Icon", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Text = "🧳", TextSize = 24, ZIndex = 3 }, pin)
	local far = make("TextLabel", {
		Name = "Distance", AnchorPoint = Vector2.new(0.5, 1), BackgroundTransparency = 1, Position = UDim2.new(0.5, 0, 0, -4), Size = UDim2.fromOffset(90, 20),
		FontFace = Skin.FONT_TITLE, Text = "", TextColor3 = C.cream, TextSize = 17, ZIndex = 3,
	}, pin)
	make("UIStroke", { Color = C.ink, Thickness = 2 }, far)

	local shown: Vector2? = nil
	connection = RunService.RenderStepped:Connect(function(dt)
		local target = workspace:GetAttribute("StaffStockAt")
		local camera = workspace.CurrentCamera
		local character = Players.LocalPlayer.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if typeof(target) ~= "Vector3" or camera == nil or not (root and root:IsA("BasePart")) then
			pin.Visible = false
			return
		end
		local distance = (root.Position - target).Magnitude
		if distance < ARRIVE then
			StaffGuide.Hide()
			return
		end
		pin.Visible = true
		far.Text = `{math.floor(distance / 5 + 0.5) * 5} studs`

		local view = camera.ViewportSize
		local middle = Vector2.new((LEFT + RIGHT) / 2 * view.X, (TOP + BOTTOM) / 2 * view.Y)
		local half = Vector2.new((RIGHT - LEFT) / 2 * view.X, (BOTTOM - TOP) / 2 * view.Y)
		local seen = camera:WorldToViewportPoint(target + ABOVE)
		local at = Vector2.new(seen.X, seen.Y)
		local direction = Vector2.new(0, 1) -- in view: the tip points down at the stop
		local off = at - middle
		if seen.Z < 0 then
			off = -off -- behind the camera everything comes back mirrored
		end
		if seen.Z < 0 or math.abs(off.X) > half.X or math.abs(off.Y) > half.Y then
			if off.Magnitude < 1 then
				off = Vector2.new(0, 1)
			end
			direction = off.Unit
			at = middle + off * math.min(half.X / math.max(math.abs(off.X), 0.01), half.Y / math.max(math.abs(off.Y), 0.01))
		end
		shown = if shown then shown:Lerp(at, math.min(1, dt * 14)) else at
		pin.Position = UDim2.fromOffset((shown :: Vector2).X, (shown :: Vector2).Y)
		tip.Position = UDim2.new(0.5, direction.X * (TIP - 8), 0.5, direction.Y * (TIP - 8))
		tip.Rotation = 45 + math.deg(math.atan2(direction.Y, direction.X))
	end)
	if changed then
		changed(true)
	end
end

return StaffGuide

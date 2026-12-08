-- GroupRewardController.luau (StarterPlayerScripts.Client.Controllers.GroupRewardController)
-- Purpose: the Group Rewards booth in the Warehouse market hall (2026-12-08; it replaced the "Group" Menu cell) and the
-- COMMUNITY GROUP window it opens: a preview of the "Vault Insider" title, the 4 rewards as cards, two steps (join, claim)
-- with ticks, a Join Group button (Roblox's own prompt, GroupService:PromptJoinAsync), a Claim button
-- (RequestClaimGroupReward) and a friendly "please like and favorite" line with NO reward (Roblox has no way for a game
-- to check those). At the booth (decoration only, on each client): a floating "FREE REWARD!" sign until you claim, and
-- the REAL rewards on the 4 showcase plinths (the Insider pedestal skin, the title nameplate, the reward crate's box, the
-- cash amount), all read from Config so they always match what you get.
-- Look (Sean, 2026-11-28): the Figma "Main HUD — Windows" style (WindowKit shell, cards, chunky buttons), drawn at the
-- 560 x 325 design size and scaled to the screen by WindowKit.Fit.
-- Owner: Dev 3 (Sean). Depends on: Shared.Config (GroupReward, Skins, Crates, UiSkin), Shared.Daily (crateFor),
-- Shared.Remotes, ClientState (groupRewardClaimed, level), WindowKit + HudKit (look), SkinModelController.Preview,
-- ReplicatedStorage.Assets.Boxes, Workspace.GroupRewardsBooth (Counter.GroupPrompt, Beacon, Showcase.<Skin|Title|Crate|Cash>
-- + <name>Plaque, Booth.GroupBooth_Gift_Glow.CrestSparkles), the player attribute DF_Insider (GroupRewardService).
-- The server checks the membership; this only shows and asks.

local GroupService = game:GetService("GroupService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = Shared:WaitForChild("Config")
local Remotes = require(Shared:WaitForChild("Remotes"))
local Daily = require(Shared:WaitForChild("Daily"))
local GroupReward = require(Config:WaitForChild("GroupReward"))
local Skins = require(Config:WaitForChild("Skins"))
local Crates = require(Config:WaitForChild("Crates"))
local Skin = require(Config:WaitForChild("UiSkin"))
local ClientState = require(script.Parent.Parent:WaitForChild("ClientState"))
local OneWindow = require(script.Parent.Parent:WaitForChild("OneWindow")) -- one window at a time
local WindowKit = require(script.Parent.Parent:WaitForChild("WindowKit"))
local HudKit = require(script.Parent.Parent:WaitForChild("HudKit"))

local GroupRewardController = {}
local DEBUG = game:GetService("RunService"):IsStudio() -- logs only in Studio, silent in the live game

local C = Skin.COLORS
local make = HudKit.make
local player = Players.LocalPlayer

local DESIGN = Vector2.new(560, 325) -- px, like the other Figma windows
local VIOLET = Color3.fromRGB(145, 104, 255)
local GREEN = Color3.fromRGB(110, 214, 120)
local CLAIM_COOLDOWN = 2 -- the server checks with Roblox (a short wait); this stops double taps
local BOOTH_NAME = "GroupRewardsBooth"
local ANIMATE_STUDS = 90 -- the showcase only spins / bobs while the camera is this close
local SPIN_SPEED = 0.6 -- radians per second
local SIGN_GOLD = Color3.fromRGB(255, 213, 90)
local PLAQUE_FONT = Font.new("rbxasset://fonts/families/Merriweather.json", Enum.FontWeight.Bold)

local others: { [string]: any } = {}
local gui: ScreenGui? = nil
local ui: { [string]: any } = {}
local booth: { [string]: any } = {} -- what this client drew at the booth (rebuilt when the booth streams back in)
local joining = false
local joinedHere = false -- the join prompt said Joined / AlreadyMember on this screen
local lastClaimClick = 0

local function log(...)
	if DEBUG then
		print("[GroupRewardController]", ...)
	end
end

-- "Done" = has the CURRENT gift (2026-12-09: the Emerald Vault one). A player who claimed only the old gift can claim
-- again and gets the difference (GroupRewardService.ClaimKind "topUp").
local function claimed(): boolean
	return ClientState.Get("groupVaultGift") == true
end

local function commas(n: number): string
	local s = tostring(math.floor(n))
	local out = s:reverse():gsub("(%d%d%d)", "%1,"):reverse()
	return (out:gsub("^,", ""))
end

local function notify(text: string)
	local hud = others.HudController
	if hud and hud.Notify then
		hud.Notify("Info", text)
	end
end

-- A text label. props.MaxText (not a real property) caps the scaled text size.
local function label(parent: Instance, props: { [string]: any }): TextLabel
	local maxText = props.MaxText or 18
	props.MaxText = nil
	props.BackgroundTransparency = 1
	props.TextScaled = if props.TextScaled == nil then true else props.TextScaled
	props.FontFace = props.FontFace or Skin.FONT_TEXT
	props.TextColor3 = props.TextColor3 or C.text
	local l = make("TextLabel", props, parent)
	if props.TextScaled then
		make("UITextSizeConstraint", { MaxTextSize = maxText, MinTextSize = 7 }, l)
	end
	return l
end

local function medallion(parent: Instance, color: Color3, art: string?, position: UDim2, size: number): Frame
	local m = make("Frame", { Name = "Medallion", BackgroundColor3 = color, BorderSizePixel = 0, Position = position, Size = UDim2.fromOffset(size, size), ZIndex = 4 }, parent)
	make("UICorner", { CornerRadius = UDim.new(1, 0) }, m)
	make("UIStroke", { Color = C.ink, Thickness = 2.5, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, m)
	if art then
		make("ImageLabel", {
			Name = "Icon", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.72, 0.72),
			BackgroundTransparency = 1, Image = Skin.Art(art), ScaleType = Enum.ScaleType.Fit, ZIndex = 5,
		}, m)
	end
	return m
end

-- ===== the window =====

-- One reward card (2 x 2 grid on the right): medallion, big line, small line.
local function rewardCard(parent: Instance, name: string, order: number, color: Color3, art: string?, main: string, small: string): Frame
	local card = make("Frame", { Name = name, LayoutOrder = order, BackgroundColor3 = C.walnutLight, ZIndex = 3 }, parent)
	WindowKit.Card(card, C.walnutLight, 12)
	medallion(card, color, art, UDim2.fromOffset(10, 22), 46)
	label(card, {
		Name = "Main", Text = main, FontFace = Skin.FONT_NUMBER, MaxText = 20, TextColor3 = C.gold, ZIndex = 4,
		TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(64, 18), Size = UDim2.new(1, -72, 0, 26),
	})
	label(card, {
		Name = "Small", Text = small, FontFace = Skin.FONT_BODY, MaxText = 12, TextColor3 = C.textDim, ZIndex = 4,
		TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(64, 46), Size = UDim2.new(1, -72, 0, 30),
	})
	return card
end

-- One step line: a round number (or a green tick when done) and its text.
local function stepRow(parent: Instance, y: number, number: string, text: string): (Frame, TextLabel, TextLabel)
	local dot = make("Frame", { Name = "Step" .. number, BackgroundColor3 = C.ink, BorderSizePixel = 0, Position = UDim2.fromOffset(12, y), Size = UDim2.fromOffset(22, 22), ZIndex = 4 }, parent)
	make("UICorner", { CornerRadius = UDim.new(1, 0) }, dot)
	make("UIStroke", { Color = C.gold, Thickness = 1.5, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, dot)
	local mark = label(dot, { Name = "Mark", Text = number, FontFace = Skin.FONT_TITLE, MaxText = 14, TextColor3 = C.gold, ZIndex = 5, Size = UDim2.fromScale(1, 1) })
	local line = label(parent, {
		Name = "StepText" .. number, Text = text, FontFace = Skin.FONT_TEXT, MaxText = 14, ZIndex = 4, TextXAlignment = Enum.TextXAlignment.Left,
		Position = UDim2.fromOffset(42, y + 1), Size = UDim2.new(1, -50, 0, 20),
	})
	return dot, mark, line
end

local function setStep(dot: Frame, mark: TextLabel, line: TextLabel, number: string, done: boolean)
	dot.BackgroundColor3 = if done then GREEN else C.ink
	mark.Text = if done then "✓" else number
	mark.TextColor3 = if done then C.ink else C.gold
	line.TextColor3 = if done then GREEN else C.text
end

local function render()
	if gui == nil then
		return
	end
	local done = claimed()
	local insider = player:GetAttribute("DF_Insider") == true or done or joinedHere
	setStep(ui.step1Dot, ui.step1Mark, ui.step1Text, "1", insider)
	setStep(ui.step2Dot, ui.step2Mark, ui.step2Text, "2", done)

	local level = tonumber(ClientState.Get("level")) or 1
	local crateId = Daily.crateFor(GroupReward.Crate, level, Crates)
	local crate = crateId and Crates[crateId]
	ui.crateSmall.Text = `{if crate and crate.name then crate.name else "Mystery Crate"} · Rare or better`

	ui.join.Text = if insider then "✓ IN THE GROUP" elseif joining then "OPENING..." else "JOIN GROUP"
	WindowKit.Chunky(ui.join, if insider then WindowKit.BUTTON.Disabled else WindowKit.BUTTON.Violet, 17, 13)
	ui.join.Active = not insider

	ui.claim.Text = if done then "CLAIMED ✓" elseif ClientState.Get("groupRewardClaimed") == true then "CLAIM NEW GIFT" else "CLAIM REWARD"
	WindowKit.Chunky(ui.claim, if done then WindowKit.BUTTON.Disabled elseif insider then WindowKit.BUTTON.Gold else WindowKit.BUTTON.Walnut, 17, 13)
	ui.claim.Active = not done
	ui.ribbon.Visible = done
end

function GroupRewardController.Close()
	if gui then
		gui.Enabled = false
	end
end

function GroupRewardController.IsOpen(): boolean
	return gui ~= nil and gui.Enabled
end

local function promptJoin()
	if joining then
		return
	end
	joining = true
	render()
	local ok, result = pcall(function()
		return GroupService:PromptJoinAsync(GroupReward.GroupId)
	end)
	joining = false
	if ok and (result == Enum.GroupMembershipStatus.Joined or result == Enum.GroupMembershipStatus.AlreadyMember) then
		joinedHere = true -- show step 1 done now; the server only sets DF_Insider when the player joins the game
		notify("Welcome to the group! Now tap Claim Reward.")
	elseif ok and result == Enum.GroupMembershipStatus.JoinRequestPending then
		notify("Your join request is waiting for the group to accept it.")
	elseif not ok then
		log("join prompt failed:", result)
	end
	render()
end

local function build()
	local screen = make("ScreenGui", { Name = "GroupReward", ResetOnSpawn = false, Enabled = false, DisplayOrder = 20, IgnoreGuiInset = true })
	local window = make("Frame", {
		Name = "Window", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(DESIGN.X, DESIGN.Y),
		BackgroundColor3 = C.walnut,
	}, screen)
	window:SetAttribute("DfFigma", true) -- WindowKit: draw only the shell, this controller does the rest
	make("TextLabel", {
		Name = "Title", BackgroundTransparency = 1, Position = UDim2.fromOffset(16, 8), Size = UDim2.new(1, -70, 0, 36),
		FontFace = Skin.FONT_TITLE, Text = "COMMUNITY GROUP", TextColor3 = C.accent, TextScaled = true, TextXAlignment = Enum.TextXAlignment.Left,
	}, window)
	local close = make("TextButton", {
		Name = "CloseButton", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -10, 0, 5), Size = UDim2.fromOffset(38, 38),
		BackgroundColor3 = C.panelTop, Text = "X", TextColor3 = C.text, TextScaled = true,
	}, window)
	close.Activated:Connect(GroupRewardController.Close)
	WindowKit.Shell(window, { art = "Visit", color = VIOLET })
	WindowKit.Fit(window, DESIGN.Y)

	-- left: the title you get + the two steps
	local left = make("Frame", { Name = "TitleCard", Position = UDim2.fromOffset(16, 54), Size = UDim2.fromOffset(206, 200), BackgroundColor3 = C.walnutLight, ZIndex = 3 }, window)
	WindowKit.Card(left, C.walnutLight, 14)
	label(left, {
		Name = "Heading", Text = "YOUR NEW TITLE", FontFace = Skin.FONT_TITLE, MaxText = 13, TextColor3 = C.gold, ZIndex = 4,
		Position = UDim2.fromOffset(12, 8), Size = UDim2.new(1, -24, 0, 16), TextXAlignment = Enum.TextXAlignment.Left,
	})
	-- a little plaque like the one that floats above your head
	local plaque = make("Frame", { Name = "Plaque", BackgroundColor3 = Color3.fromRGB(28, 20, 30), BorderSizePixel = 0, Position = UDim2.fromOffset(12, 30), Size = UDim2.new(1, -24, 0, 40), ZIndex = 4 }, left)
	make("UICorner", { CornerRadius = UDim.new(0, 10) }, plaque)
	make("UIStroke", { Color = GroupReward.TitleColor, Thickness = 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, plaque)
	local titleText = label(plaque, {
		Name = "TitleText", Text = `{GroupReward.TitleIcon} {GroupReward.Title}`, FontFace = Font.fromEnum(Enum.Font.GothamBold), MaxText = 18,
		TextColor3 = GroupReward.TitleColor, ZIndex = 5, Position = UDim2.fromOffset(6, 4), Size = UDim2.new(1, -12, 1, -8),
	})
	titleText.TextStrokeTransparency = 0.4
	label(left, {
		Name = "TitleHint", Text = `Above your head and in the player list, plus +{math.floor(GroupReward.SaleBonus * 100 + 0.5)}% on every sale, while you're in the group.`,
		FontFace = Skin.FONT_BODY, MaxText = 12, TextColor3 = C.textDim, ZIndex = 4, TextWrapped = true,
		Position = UDim2.fromOffset(12, 76), Size = UDim2.new(1, -24, 0, 34), TextXAlignment = Enum.TextXAlignment.Left,
	})
	local s1Dot, s1Mark, s1Text = stepRow(left, 124, "1", "Join the group")
	local s2Dot, s2Mark, s2Text = stepRow(left, 156, "2", "Claim your welcome gift")

	-- right: the rewards, 2 x 2
	local grid = make("Frame", { Name = "Rewards", BackgroundTransparency = 1, Position = UDim2.fromOffset(230, 54), Size = UDim2.fromOffset(314, 200), ZIndex = 3 }, window)
	make("UIGridLayout", { CellSize = UDim2.fromOffset(153, 96), CellPadding = UDim2.fromOffset(8, 8), SortOrder = Enum.SortOrder.LayoutOrder }, grid)
	local skin = Skins.BY_ID[GroupReward.SkinId]
	rewardCard(grid, "Cash", 1, C.gold, "Cash", `${commas(GroupReward.Cash)}`, "Cash, yours to spend")
	local crateCard = rewardCard(grid, "Crate", 2, Color3.fromRGB(31, 194, 165), "Crate", `x{GroupReward.CrateCount or 1}`, "")
	local skinCard = rewardCard(grid, "Skin", 3, if skin and skin.look then skin.look.color else VIOLET, "Sparkles", "SKIN SET",
		`{GroupReward.SetName}: plinth, counter, showcase`)
	if skin and skin.look and skin.look.trim then
		local m = skinCard:FindFirstChild("Medallion")
		local ring = m and m:FindFirstChildOfClass("UIStroke")
		if ring then
			ring.Color = skin.look.trim -- the set's platinum trim, so the swatch looks like the skin
		end
	end
	-- the forever perk (the title is on the left card already)
	rewardCard(grid, "Perk", 4, GroupReward.TitleColor, "Star", `+{math.floor(GroupReward.SaleBonus * 100 + 0.5)}% SALES`, "Every sale, while in the group")

	-- claimed ribbon across the rewards (on the window, not in the grid: the grid layout would treat it as a fifth card)
	local ribbon = make("Frame", {
		Name = "ClaimedRibbon", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(387, 154), Size = UDim2.fromOffset(334, 34),
		BackgroundColor3 = GREEN, BorderSizePixel = 0, Rotation = -6, ZIndex = 8, Visible = false,
	}, window)
	make("UIStroke", { Color = C.ink, Thickness = 2.5, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, ribbon)
	label(ribbon, { Name = "Text", Text = "✓ CLAIMED · THANKS, INSIDER!", FontFace = Skin.FONT_TITLE, MaxText = 18, TextColor3 = C.ink, ZIndex = 9, Size = UDim2.fromScale(1, 1) })

	-- buttons
	local join = make("TextButton", {
		Name = "Join", Text = "JOIN GROUP", Position = UDim2.fromOffset(16, 262), Size = UDim2.fromOffset(206, 40),
		BackgroundColor3 = WindowKit.BUTTON.Violet.face, ZIndex = 3,
	}, window)
	WindowKit.Chunky(join, WindowKit.BUTTON.Violet, 17, 13)
	join.Activated:Connect(function()
		if join.Active then
			task.spawn(promptJoin)
		end
	end)
	local claim = make("TextButton", {
		Name = "Claim", Text = "CLAIM REWARD", Position = UDim2.fromOffset(230, 262), Size = UDim2.fromOffset(314, 40),
		BackgroundColor3 = WindowKit.BUTTON.Gold.face, ZIndex = 3,
	}, window)
	WindowKit.Chunky(claim, WindowKit.BUTTON.Gold, 17, 13)
	claim.Activated:Connect(function()
		if claimed() or os.clock() - lastClaimClick < CLAIM_COOLDOWN then
			return
		end
		lastClaimClick = os.clock()
		Remotes.RequestClaimGroupReward:FireServer()
	end)

	-- asked, never rewarded: Roblox gives games no way to check likes or favorites
	label(window, {
		Name = "Ask", Text = "Enjoying the shop? Please 👍 Like and ⭐ Favorite the game!", FontFace = Skin.FONT_BODY, MaxText = 12,
		TextColor3 = C.textDim, ZIndex = 3, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -6), Size = UDim2.new(1, -32, 0, 14),
	})

	screen.Parent = player:WaitForChild("PlayerGui")
	gui = screen
	ui = {
		window = window, join = join, claim = claim, ribbon = ribbon, crateSmall = crateCard:FindFirstChild("Small"),
		step1Dot = s1Dot, step1Mark = s1Mark, step1Text = s1Text, step2Dot = s2Dot, step2Mark = s2Mark, step2Text = s2Text,
	}
end

function GroupRewardController.Open()
	if gui == nil then
		build()
	end
	OneWindow.CloseOthers(others, GroupRewardController) -- one window at a time
	render();
	(gui :: ScreenGui).Enabled = true
end

-- ===== the booth (Workspace.GroupRewardsBooth) =====

-- Makes a model a still decoration: anchored, no collisions, no prompts / scripts / effects of its own.
local function decoration(model: Model)
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
		elseif d:IsA("ProximityPrompt") or d:IsA("ClickDetector") or d:IsA("BaseScript") or d:IsA("ParticleEmitter")
			or d:IsA("BillboardGui") then
			d:Destroy()
		end
	end
end

-- Scales a model to fit inside `fit` (studs) and stands it on `spot` (bottom centre on the spot's middle, facing the spot's front).
-- Returns the CFrame it was placed at, so it can spin around it.
local function standOn(model: Model, spot: BasePart, fit: Vector3): CFrame
	local _, size = model:GetBoundingBox()
	local scale = math.min(fit.X / size.X, fit.Y / size.Y, fit.Z / size.Z)
	if scale > 0 and scale ~= 1 then
		model:ScaleTo(model:GetScale() * scale)
	end
	local base = spot.CFrame.Rotation + spot.Position + Vector3.new(0, spot.Size.Y / 2, 0)
	model:PivotTo(base)
	local box, boxSize = model:GetBoundingBox()
	local bottom = box.Position - Vector3.new(0, boxSize.Y / 2, 0)
	local placed = model:GetPivot() + (base.Position - bottom) -- move by box, not pivot: a pivot can sit anywhere
	model:PivotTo(placed)
	return placed
end

-- Gold text on a plaque part's front face (the mesh draws the frame around it).
local function plaqueText(plaque: BasePart?, main: string, small: string?)
	if plaque == nil then
		return
	end
	local old = plaque:FindFirstChild("PlaqueGui")
	if old then
		old:Destroy()
	end
	local gui = make("SurfaceGui", {
		Name = "PlaqueGui", Face = Enum.NormalId.Front, SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud, PixelsPerStud = 80,
		LightInfluence = 0.3, MaxDistance = 80, ResetOnSpawn = false,
	}, plaque)
	local two = small ~= nil and plaque.Size.Y > 0.6
	local mainLabel = make("TextLabel", {
		Name = "Main", BackgroundTransparency = 1, Text = main, FontFace = PLAQUE_FONT, TextColor3 = SIGN_GOLD, TextScaled = true,
		Position = UDim2.fromScale(0.06, if two then 0.1 else 0.08), Size = UDim2.fromScale(0.88, if two then 0.5 else 0.84),
	}, gui)
	make("UIStroke", { Color = Color3.fromRGB(40, 22, 10), Thickness = 1.5 }, mainLabel)
	if two then
		make("TextLabel", {
			Name = "Small", BackgroundTransparency = 1, Text = small, FontFace = Skin.FONT_TEXT, TextColor3 = Color3.fromRGB(245, 230, 200),
			TextScaled = true, Position = UDim2.fromScale(0.08, 0.6), Size = UDim2.fromScale(0.84, 0.3),
		}, gui)
	end
end

-- The Vault Insider nameplate floating over its plinth, drawn like the one over a member's head.
local function nameplate(spot: BasePart): BillboardGui
	local bb = make("BillboardGui", {
		Name = "TitleShowcase", Adornee = spot, Size = UDim2.fromScale(4.2, 1.1), StudsOffset = Vector3.new(0, 1.1, 0),
		LightInfluence = 0, MaxDistance = 90, ResetOnSpawn = false,
	}, spot)
	local plate = make("Frame", { Name = "Plate", BackgroundColor3 = Color3.fromRGB(28, 20, 30), BorderSizePixel = 0, Size = UDim2.fromScale(1, 1) }, bb)
	make("UICorner", { CornerRadius = UDim.new(0.3, 0) }, plate)
	make("UIStroke", { Color = GroupReward.TitleColor, Thickness = 3, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, plate)
	local text = make("TextLabel", {
		Name = "Text", BackgroundTransparency = 1, Text = `{GroupReward.TitleIcon} {GroupReward.Title}`, FontFace = Font.fromEnum(Enum.Font.GothamBold),
		TextColor3 = GroupReward.TitleColor, TextScaled = true, Position = UDim2.fromScale(0.06, 0.14), Size = UDim2.fromScale(0.88, 0.72),
		TextStrokeTransparency = 0.4,
	}, plate)
	text.TextStrokeColor3 = Color3.new(0, 0, 0)
	return bb
end

-- The floating "FREE REWARD!" sign over the booth (until this player claims).
local function beaconSign(beacon: BasePart): BillboardGui
	local bb = make("BillboardGui", {
		Name = "FreeRewardSign", Adornee = beacon, Size = UDim2.fromScale(7.5, 1.9), StudsOffset = Vector3.zero,
		LightInfluence = 0, MaxDistance = 160, ResetOnSpawn = false, Enabled = false,
	}, beacon)
	local pill = make("Frame", { Name = "Pill", BackgroundColor3 = SIGN_GOLD, BorderSizePixel = 0, Size = UDim2.fromScale(1, 1) }, bb)
	make("UICorner", { CornerRadius = UDim.new(0.5, 0) }, pill)
	make("UIStroke", { Color = C.ink, Thickness = 3, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, pill)
	make("UIGradient", { Color = ColorSequence.new(Color3.fromRGB(255, 236, 160), Color3.fromRGB(240, 176, 50)), Rotation = 90 }, pill)
	make("TextLabel", {
		Name = "Text", BackgroundTransparency = 1, Text = "🎁 FREE REWARD!", FontFace = Skin.FONT_TITLE, TextColor3 = C.ink,
		TextScaled = true, Position = UDim2.fromScale(0.07, 0.12), Size = UDim2.fromScale(0.86, 0.76),
	}, pill)
	return bb
end

-- Shows / hides what depends on "have I claimed?": the FREE REWARD sign and the prompt's words.
local function updateBooth()
	if booth.sign then
		booth.sign.Enabled = ClientState.Get("groupVaultGift") == false -- nil = data not loaded yet: no sign
	end
	if booth.prompt then
		booth.prompt.ActionText = if claimed() then "View Group Rewards" else "Claim Group Rewards"
	end
	local crateId = Daily.crateFor(GroupReward.Crate, tonumber(ClientState.Get("level")) or 1, Crates)
	if booth.crateSpot and crateId ~= booth.crateId then -- the reward crate gets better with your level: show the one you'd get
		booth.crateId = crateId
		if booth.crate then
			booth.crate:Destroy()
			booth.crate = nil
		end
		local crate = crateId and Crates[crateId]
		local boxes = ReplicatedStorage:FindFirstChild("Assets") and ReplicatedStorage.Assets:FindFirstChild("Boxes")
		local template = crate and boxes and (boxes:FindFirstChild(crate.boxModel or "") or boxes:FindFirstChild("Box"))
		if template and template:IsA("Model") then
			local model = template:Clone()
			model.Name = "CrateShowcase"
			decoration(model)
			standOn(model, booth.crateSpot, booth.crateSpot:GetAttribute("Fit") or Vector3.new(2.2, 2.2, 2.2))
			model.Parent = booth.crateSpot
			booth.crate = model
		else
			log("no box model for crate", crateId)
		end
		plaqueText(booth.crateSpot.Parent:FindFirstChild("CratePlaque"), if crate and crate.name then crate.name else "Mystery Crate", `x{GroupReward.CrateCount or 1} · RARE OR BETTER`)
	end
end

local function setUpBooth(model: Model)
	booth = { model = model }
	local counter = model:WaitForChild("Counter", 10)
	local prompt = counter and counter:WaitForChild("GroupPrompt", 10)
	if prompt and prompt:IsA("ProximityPrompt") then
		booth.prompt = prompt
		prompt.Triggered:Connect(function()
			GroupRewardController.Open()
		end)
	else
		warn("[GroupRewardController] no GroupRewardsBooth.Counter.GroupPrompt: the booth can't open the window")
	end
	local beacon = model:FindFirstChild("Beacon")
	if beacon and beacon:IsA("BasePart") then
		booth.sign = beaconSign(beacon)
	end
	local gift = model:FindFirstChild("Booth") and model.Booth:FindFirstChild("GroupBooth_Gift_Glow")
	local crest = gift and gift:FindFirstChild("CrestSparkles")
	booth.sparkles = crest and crest:FindFirstChildOfClass("ParticleEmitter")

	local show = model:FindFirstChild("Showcase")
	if show then
		-- the pedestal skin, turning on its velvet stage
		local skinSpot = show:FindFirstChild("Skin")
		local skin = Skins.BY_ID[GroupReward.SkinId]
		local preview = others.SkinModelController and others.SkinModelController.Preview
		if skinSpot and skin and preview then
			local m = preview(skin, skin.kind or "Pedestal")
			if m then
				m.Name = "SkinShowcase"
				standOn(m, skinSpot, skinSpot:GetAttribute("Fit") or Vector3.new(2.4, 3.2, 2.4))
				m.Parent = skinSpot
				-- the skin's own glow (the Skins Booth shows it lit like this), so a dark skin still stands out
				local glow = skin.look and (skin.look.light or skin.look.trim)
				if glow then
					make("PointLight", { Name = "SkinGlow", Color = glow, Brightness = 2, Range = 7, Shadows = false }, skinSpot)
				end
				booth.skin, booth.skinBase = m, m:GetPivot()
			end
		end
		plaqueText(show:FindFirstChild("SkinPlaque"), `{GroupReward.SetName} Set`, "PLINTH · COUNTER · SHOWCASE")
		-- the title nameplate
		local titleSpot = show:FindFirstChild("Title")
		if titleSpot then
			booth.title = nameplate(titleSpot)
		end
		plaqueText(show:FindFirstChild("TitlePlaque"), `"{GroupReward.Title}"`, "TITLE · GROUP ONLY")
		-- the crate (picked in updateBooth: it depends on your level)
		booth.crateSpot = show:FindFirstChild("Crate")
		-- the cash pile is part of the booth mesh; the plaque says how much
		plaqueText(show:FindFirstChild("CashPlaque"), `${commas(GroupReward.Cash)}`, "CASH · YOURS TO SPEND")
	end
	updateBooth()

	local t, since = 0, 1
	booth.beat = RunService.Heartbeat:Connect(function(dt)
		since += dt
		local cam = workspace.CurrentCamera
		local near = cam ~= nil and booth.skinBase ~= nil and (cam.CFrame.Position - booth.skinBase.Position).Magnitude <= ANIMATE_STUDS
		local still = HudKit.Reduced()
		if since >= 0.5 then
			since = 0
			if booth.sparkles then
				booth.sparkles.Enabled = not still
			end
		end
		if not near or still then
			return
		end
		t += dt
		if booth.skin then
			booth.skin:PivotTo(booth.skinBase * CFrame.Angles(0, t * SPIN_SPEED, 0))
		end
		local bob = math.sin(t * 2) * 0.15
		if booth.title then
			booth.title.StudsOffset = Vector3.new(0, 1.1 + bob, 0)
		end
		if booth.sign then
			booth.sign.StudsOffset = Vector3.new(0, bob * 1.5, 0)
		end
	end)
	log("booth ready")
end

-- The booth streams in and out with the market hall: draw it each time it arrives.
local function watchBooth()
	while true do
		local model = workspace:WaitForChild(BOOTH_NAME, 30)
		if model and model:IsA("Model") then
			setUpBooth(model)
			while model.Parent ~= nil do
				model.AncestryChanged:Wait()
			end
			if booth.beat then
				booth.beat:Disconnect() -- a streamed-out model is unparented, not destroyed: stop the animation here
			end
			booth = {}
			log("booth streamed out")
		end
	end
end

function GroupRewardController.Init(controllers)
	others = controllers
end

function GroupRewardController.Start()
	ClientState.OnChanged("groupRewardClaimed", function()
		updateBooth()
		render()
	end)
	ClientState.OnChanged("groupVaultGift", function()
		local justClaimed = claimed() and gui ~= nil and gui.Enabled
		updateBooth()
		render()
		if justClaimed and ui.ribbon and not HudKit.Reduced() then
			local scale = ui.ribbon:FindFirstChildOfClass("UIScale") or make("UIScale", {}, ui.ribbon)
			scale.Scale = 1.4
			TweenService:Create(scale, TweenInfo.new(0.45, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
		end
	end)
	ClientState.OnChanged("level", function()
		render()
		updateBooth()
	end)
	player:GetAttributeChangedSignal("DF_Insider"):Connect(render)
	task.spawn(watchBooth)
	log("ready")
end

return GroupRewardController

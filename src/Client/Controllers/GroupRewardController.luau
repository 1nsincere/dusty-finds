-- GroupRewardController.luau (StarterPlayerScripts.Client.Controllers.GroupRewardController)
-- Purpose: the "Group" Menu cell (red dot until the reward is claimed) and the COMMUNITY GROUP window: a preview of the
-- "Shop Insider" title, the 4 rewards as cards, two steps (join, claim) with ticks, a Join Group button (Roblox's own
-- prompt, GroupService:PromptJoinAsync), a Claim button (RequestClaimGroupReward) and a friendly "please like and
-- favorite" line with NO reward (Roblox has no way for a game to check those).
-- Look (Sean, 2026-11-28): the Figma "Main HUD — Windows" style (WindowKit shell, cards, chunky buttons), drawn at the
-- 560 x 325 design size and scaled to the screen by WindowKit.Fit.
-- Owner: Dev 3 (Sean). Depends on: Shared.Config (GroupReward, Skins, Crates, UiSkin), Shared.Daily (crateFor),
-- Shared.Remotes, ClientState (groupRewardClaimed, level), WindowKit + HudKit (look), HUD.LeftButtons, the player
-- attribute DF_Insider (GroupRewardService). The server checks the membership; this only shows and asks.

local GroupService = game:GetService("GroupService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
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

local others: { [string]: any } = {}
local gui: ScreenGui? = nil
local ui: { [string]: any } = {}
local dots: { GuiObject } = {}
local joining = false
local joinedHere = false -- the join prompt said Joined / AlreadyMember on this screen
local lastClaimClick = 0

local function log(...)
	if DEBUG then
		print("[GroupRewardController]", ...)
	end
end

local function claimed(): boolean
	return ClientState.Get("groupRewardClaimed") == true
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

-- ===== red dot on the Menu cell =====

local function addDot(target: GuiObject)
	local dot = make("Frame", {
		Name = "GroupDot", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(1, -6, 0, 6), Size = UDim2.fromOffset(14, 14),
		BackgroundColor3 = Color3.fromRGB(235, 64, 52), BorderSizePixel = 0, ZIndex = 20, Visible = false,
	}, target)
	make("UICorner", { CornerRadius = UDim.new(1, 0) }, dot)
	make("UIStroke", { Color = C.ink, Thickness = 2 }, dot)
	table.insert(dots, dot)
end

local function updateDots()
	local show = ClientState.Get("groupRewardClaimed") == false -- nil = data not loaded yet: no dot
	for _, dot in dots do
		dot.Visible = show
	end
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
	ui.crateSmall.Text = if crate and crate.name then crate.name else "Mystery Crate"

	ui.join.Text = if insider then "✓ IN THE GROUP" elseif joining then "OPENING..." else "JOIN GROUP"
	WindowKit.Chunky(ui.join, if insider then WindowKit.BUTTON.Disabled else WindowKit.BUTTON.Violet, 17, 13)
	ui.join.Active = not insider

	ui.claim.Text = if done then "CLAIMED ✓" else "CLAIM REWARD"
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
		Name = "TitleText", Text = "🏷️ " .. GroupReward.Title, FontFace = Font.fromEnum(Enum.Font.GothamBold), MaxText = 18,
		TextColor3 = GroupReward.TitleColor, ZIndex = 5, Position = UDim2.fromOffset(6, 4), Size = UDim2.new(1, -12, 1, -8),
	})
	titleText.TextStrokeTransparency = 0.4
	label(left, {
		Name = "TitleHint", Text = "Shown above your head and in the player list while you're in the group.",
		FontFace = Skin.FONT_BODY, MaxText = 12, TextColor3 = C.textDim, ZIndex = 4, TextWrapped = true,
		Position = UDim2.fromOffset(12, 76), Size = UDim2.new(1, -24, 0, 34), TextXAlignment = Enum.TextXAlignment.Left,
	})
	local s1Dot, s1Mark, s1Text = stepRow(left, 124, "1", "Join the group")
	local s2Dot, s2Mark, s2Text = stepRow(left, 156, "2", "Claim your welcome gift")

	-- right: the rewards, 2 x 2
	local grid = make("Frame", { Name = "Rewards", BackgroundTransparency = 1, Position = UDim2.fromOffset(230, 54), Size = UDim2.fromOffset(314, 200), ZIndex = 3 }, window)
	make("UIGridLayout", { CellSize = UDim2.fromOffset(153, 96), CellPadding = UDim2.fromOffset(8, 8), SortOrder = Enum.SortOrder.LayoutOrder }, grid)
	local skin = Skins.BY_ID[GroupReward.SkinId]
	rewardCard(grid, "Cash", 1, C.gold, "Cash", `${GroupReward.Cash}`, "Cash, yours to spend")
	local crateCard = rewardCard(grid, "Crate", 2, Color3.fromRGB(31, 194, 165), "Crate", "x1", "")
	local skinCard = rewardCard(grid, "Skin", 3, if skin and skin.look then skin.look.color else VIOLET, "Sparkles", "SKIN",
		`{if skin then skin.name else "Insider"} (group only)`)
	if skin and skin.look and skin.look.trim then
		local m = skinCard:FindFirstChild("Medallion")
		local ring = m and m:FindFirstChildOfClass("UIStroke")
		if ring then
			ring.Color = skin.look.trim -- the pedestal's pink trim, so the swatch looks like the skin
		end
	end
	rewardCard(grid, "Title", 4, GroupReward.TitleColor, "Star", "TITLE", `"{GroupReward.Title}"`)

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
	-- one window at a time (like Settings / Visit / the Paint Bar)
	if others.ShopController and others.ShopController.CloseAll then
		others.ShopController.CloseAll()
	end
	if others.DailyRewardController and others.DailyRewardController.Close then
		others.DailyRewardController.Close()
	end
	render();
	(gui :: ScreenGui).Enabled = true
end

-- The Menu cell: HUD.LeftButtons.Group; HudLayoutController turns it into a Menu cell (CELLS.Group).
local function addHudButton()
	local hud = player:WaitForChild("PlayerGui"):WaitForChild("HUD", 15)
	local column = hud and hud:WaitForChild("LeftButtons", 15)
	if column == nil then
		warn("[GroupRewardController] HUD.LeftButtons not found: no Group button")
		return
	end
	if column:FindFirstChild("Group") then
		return
	end
	local b = make("ImageButton", { Name = "Group", Image = "", BackgroundTransparency = 1, Size = UDim2.fromOffset(84, 58) }, column)
	b.Activated:Connect(function()
		if GroupRewardController.IsOpen() then
			GroupRewardController.Close()
		else
			GroupRewardController.Open()
		end
	end)
	addDot(b)
	updateDots()
end

function GroupRewardController.Init(controllers)
	others = controllers
end

function GroupRewardController.Start()
	ClientState.OnChanged("groupRewardClaimed", function()
		local justClaimed = claimed() and gui ~= nil and gui.Enabled
		updateDots()
		render()
		if justClaimed and ui.ribbon and not HudKit.Reduced() then
			local scale = ui.ribbon:FindFirstChildOfClass("UIScale") or make("UIScale", {}, ui.ribbon)
			scale.Scale = 1.4
			TweenService:Create(scale, TweenInfo.new(0.45, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
		end
	end)
	ClientState.OnChanged("level", render)
	player:GetAttributeChangedSignal("DF_Insider"):Connect(render)
	task.spawn(addHudButton)
	log("ready")
end

return GroupRewardController

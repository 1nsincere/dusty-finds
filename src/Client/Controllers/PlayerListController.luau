-- PlayerListController.luau
-- Purpose: our own player list, shaped like Roblox's own (a slim panel at the top-right with one compact row per player) but in the
-- game's walnut / cream / gold look. Roblox's list is switched off. Each row: headshot, display name, ONE badge = the title they wear
-- (Sean 2026-11-29: Founder is a title too, with a gold shine) and the player's shop level and rating stars; tap the little house to visit their shop (the existing
-- RequestVisit, validated by the server). Always shown in the top-right corner like Roblox's (Sean 2026-11-25: no Players tile any more);
-- Tab hides / shows it, like Roblox's. Live as players join, leave and level up. HudLayoutController keeps the right rail under it.
-- Level and rating come from player attributes DF_Level / DF_Rating that the server publishes (EconomyService, CollectionBookService).
-- Owner: Dev 1 (Ace). Depends on: HudKit, Shared.Config.UiSkin, Shared.Remotes.RequestVisit.
-- Must start before HudLayoutController (which reads GetPanel to place the right rail).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Skin = require(Shared:WaitForChild("Config"):WaitForChild("UiSkin"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local HudKit = require(script.Parent.Parent:WaitForChild("HudKit"))
local ArchitectEmblem = require(script.Parent.Parent:WaitForChild("ArchitectEmblem")) -- the emblem on THE ARCHITECT badge
local Titles = require(Shared:WaitForChild("Titles")) -- Style(id): how the worn title looks

local PlayerListController = {}
local DEBUG = game:GetService("RunService"):IsStudio() -- logs only in Studio, silent in the live game
local C = Skin.COLORS
local make = HudKit.make
local player = Players.LocalPlayer
local others: { [string]: any } = {}

local WIDTH, ROW_H, MAX_ROWS = 260, 42, 3 -- always on screen, so it shows 3 rows and scrolls for the rest (6 players max)
local VISIT_COOLDOWN = 1.5 -- the server allows one RequestVisit per second

local gui: ScreenGui? = nil
local panel: Frame? = nil
local list: ScrollingFrame? = nil
local countLabel: TextLabel? = nil
local headshots: { [number]: string } = {}
local lastVisit = 0

-- How the worn title's badge looks, by style (Shared.Titles.Style). Founder also gets a gold gradient + moving glint.
local TITLE_BADGES = {
	Founder = { color = Color3.fromRGB(255, 255, 255), shine = true },
	OneOfOne = { color = Color3.fromRGB(214, 214, 220), emblem = true }, -- monochrome silver, matching the Ink Sovereign title (2026-12-03);
	-- 2026-12-04: THE ARCHITECT, with Ace's emblem (ArchitectEmblem) in front of the text
	Developer = { color = Color3.fromRGB(150, 196, 240), prefix = "⚙ " }, -- Lead Developer (2026-12-04): steel blue + gear
	ContentCreator = { color = Color3.fromRGB(255, 110, 126), prefix = "▶ " }, -- Content Creator (Sean 2026-12-08): video red + play button
	OG = { color = Color3.fromRGB(240, 150, 90) }, -- OG (Sean 2026-12-09): like VIP, old copper (the title text has its ◆)
	Leader = { color = Color3.fromRGB(120, 224, 255) }, -- leaderboard titles (Sean 2026-12-09): trophy cyan (the title text has its icon)
	VIP = { color = Color3.fromRGB(255, 214, 120) },
	Insider = { color = Color3.fromRGB(64, 214, 140) }, -- Vault Insider emerald (Config/GroupReward.TitleColor, 2026-12-09)
	Level = { color = Color3.fromRGB(255, 214, 120), prefix = "🏅 " },
}

local function log(...)
	if DEBUG then
		print("[PlayerListController]", ...)
	end
end

local function badge(parent: Instance, text: string, color: Color3, order: number): TextLabel
	local b = make("TextLabel", {
		Name = "Badge", LayoutOrder = order, BackgroundColor3 = color, AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, 15),
		FontFace = Skin.FONT_TITLE, Text = text, TextColor3 = C.ink, TextSize = 11,
	}, parent)
	make("UICorner", { CornerRadius = UDim.new(1, 0) }, b)
	make("UIPadding", { PaddingLeft = UDim.new(0, 6), PaddingRight = UDim.new(0, 6) }, b)
	return b
end

local function loadHeadshot(userId: number, into: ImageLabel)
	if headshots[userId] then
		into.Image = headshots[userId]
		return
	end
	task.spawn(function()
		local ok, img = pcall(function()
			return Players:GetUserThumbnailAsync(userId, Enum.ThumbnailType.HeadShot, Enum.ThumbnailSize.Size100x100)
		end)
		if ok then
			headshots[userId] = img
			if into.Parent then
				into.Image = img
			end
		end
	end)
end

-- The server size (6 since 2026-11-25, one per shop plot). Studio test servers report Roblox's default instead, so never
-- show more than there are plots.
local function maxPlayers(): number
	local plots = workspace:FindFirstChild("Plots")
	local plotCount = if plots then #plots:GetChildren() else 0
	return if plotCount > 0 then math.min(Players.MaxPlayers, plotCount) else Players.MaxPlayers
end

local function stars(n: number): string
	return string.rep("★", math.clamp(n, 0, 5))
end

local refresh

local function addRow(p: Player, order: number)
	local isMe = p == player
	local row = make("Frame", {
		Name = "Row_" .. p.UserId, LayoutOrder = order, Size = UDim2.new(1, -6, 0, ROW_H),
		BackgroundColor3 = if isMe then Color3.fromRGB(104, 72, 40) else C.walnutLight, BackgroundTransparency = 0.12,
	}, list)
	make("UICorner", { CornerRadius = UDim.new(0, 12) }, row)
	make("UIStroke", { Color = if isMe then C.accent else C.ink, Thickness = if isMe then 2 else 1.5, ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Transparency = if isMe then 0.1 else 0.3 }, row)
	local avatar = make("ImageLabel", { Name = "Avatar", Position = UDim2.fromOffset(6, 5), Size = UDim2.fromOffset(32, 32), BackgroundColor3 = Color3.fromRGB(63, 167, 255), BorderSizePixel = 0 }, row)
	make("UICorner", { CornerRadius = UDim.new(1, 0) }, avatar)
	make("UIStroke", { Color = C.ink, Thickness = 1.5, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, avatar)
	loadHeadshot(p.UserId, avatar)

	make("TextLabel", {
		Name = "DisplayName", BackgroundTransparency = 1, Position = UDim2.fromOffset(46, 3), Size = UDim2.new(1, -150, 0, 20), FontFace = Skin.FONT_TITLE,
		Text = string.upper(p.DisplayName), TextColor3 = if isMe then C.accent else C.text, TextSize = 15, TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
	}, row)
	-- badges under the name: team role, Premium, Friend
	local tags = make("Frame", { Name = "Tags", BackgroundTransparency = 1, Position = UDim2.fromOffset(46, 23), Size = UDim2.new(1, -150, 0, 15) }, row)
	make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder }, tags)
	-- ONE title, the one they wear (Sean, 2026-11-29): ProgressionService's DF_LevelTitle / DF_LevelTitleId. Founder, One of One,
	-- VIP and Shop Insider are titles too now (Config/Titles.Special), so no separate role / 1/1 / Insider / Premium / Friend badges.
	local worn = p:GetAttribute("DF_LevelTitle")
	if type(worn) == "string" and worn ~= "" then
		local style = Titles.Style(p:GetAttribute("DF_LevelTitleId"))
		local look = TITLE_BADGES[style] or TITLE_BADGES.Level
		local b = badge(tags, (look.prefix or "") .. string.upper(worn), look.color, 1)
		if look.emblem then
			local pad = b:FindFirstChildOfClass("UIPadding")
			if pad then
				pad.PaddingLeft = UDim.new(0, 19)
			end
			local holder = make("Frame", { Name = "Emblem", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0, 0.5),
				Position = UDim2.new(0, -14, 0.5, 0), Size = UDim2.fromOffset(12, 12) }, b)
			ArchitectEmblem.Build(holder, C.ink, 12)
		end
		if look.shine then -- the Founder badge: a gold gradient with a white glint (moved by the shine loop in Start)
			b.TextColor3 = Color3.fromRGB(58, 36, 8)
			make("UIGradient", {
				Name = "Shine",
				Color = ColorSequence.new({
					ColorSequenceKeypoint.new(0, Color3.fromRGB(214, 160, 52)),
					ColorSequenceKeypoint.new(0.45, Color3.fromRGB(255, 220, 120)),
					ColorSequenceKeypoint.new(0.5, Color3.fromRGB(255, 250, 230)),
					ColorSequenceKeypoint.new(0.55, Color3.fromRGB(255, 220, 120)),
					ColorSequenceKeypoint.new(1, Color3.fromRGB(214, 160, 52)),
				}),
			}, b)
			make("UIStroke", { Color = Color3.fromRGB(120, 78, 14), Thickness = 1, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, b)
		end
	end

	-- rank: shop level and rating stars (server attributes; hidden until the server has published them)
	local level = p:GetAttribute("DF_Level")
	local rating = p:GetAttribute("DF_Rating")
	make("TextLabel", {
		Name = "Level", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -44, 0, 3), Size = UDim2.fromOffset(60, 20), BackgroundTransparency = 1,
		FontFace = Skin.FONT_TITLE, Text = if type(level) == "number" then `LV {level}` else "", TextColor3 = C.accent, TextSize = 15, TextXAlignment = Enum.TextXAlignment.Right,
	}, row)
	make("TextLabel", {
		Name = "Rating", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -44, 0, 22), Size = UDim2.fromOffset(60, 16), BackgroundTransparency = 1,
		FontFace = Skin.FONT_TEXT, Text = if type(rating) == "number" then stars(rating) else "", TextColor3 = C.accent, TextSize = 12, TextXAlignment = Enum.TextXAlignment.Right,
	}, row)

	if not isMe then
		local visit = make("TextButton", {
			Name = "VisitButton", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -6, 0.5, 0), Size = UDim2.fromOffset(30, 30),
			BackgroundColor3 = Color3.fromRGB(255, 107, 142), FontFace = Skin.FONT_TEXT, Text = "🏠", TextColor3 = C.cream, TextSize = 16, AutoButtonColor = true,
		}, row)
		make("UICorner", { CornerRadius = UDim.new(0, 10) }, visit)
		make("UIStroke", { Color = C.ink, Thickness = 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, visit)
		visit.Activated:Connect(function()
			if os.clock() - lastVisit < VISIT_COOLDOWN then
				return
			end
			lastVisit = os.clock()
			Remotes.RequestVisit:FireServer(p.UserId)
			log("visit ->", p.Name)
		end)
	end
end

function refresh()
	if list == nil then
		return
	end
	for _, c in list:GetChildren() do
		if c:IsA("Frame") then
			c:Destroy()
		end
	end
	local all = Players:GetPlayers()
	table.sort(all, function(a, b)
		if (a == player) ~= (b == player) then
			return a == player -- me first
		end
		local la, lb = a:GetAttribute("DF_Level") or 0, b:GetAttribute("DF_Level") or 0
		if la ~= lb then
			return la > lb
		end
		return string.lower(a.DisplayName) < string.lower(b.DisplayName)
	end)
	for i, p in all do
		addRow(p, i)
	end
	if countLabel then
		countLabel.Text = `{#all} / {maxPlayers()}`
	end
	if panel then
		local rows = math.min(#all, MAX_ROWS)
		panel.Size = UDim2.fromOffset(WIDTH, 40 + rows * (ROW_H + 4) + 10)
	end
end

local function build()
	gui = make("ScreenGui", { Name = "PlayerList", ResetOnSpawn = false, DisplayOrder = 5, IgnoreGuiInset = true, Enabled = true })
	-- in the top-right corner, where Roblox's own list sits; the HUD's right rail (Travel, Visit) starts under it
	panel = make("Frame", {
		Name = "Panel", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -8, 0, 8), Size = UDim2.fromOffset(WIDTH, 120),
		BackgroundColor3 = C.walnut, BackgroundTransparency = 0.04,
	}, gui)
	make("UICorner", { CornerRadius = UDim.new(0, 16) }, panel)
	make("UIGradient", { Color = ColorSequence.new(C.panelTop, C.panelBottom), Rotation = 90 }, panel)
	make("UIStroke", { Color = C.ink, Thickness = 3, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, panel)
	local rim = make("Frame", { Position = UDim2.fromOffset(4, 4), Size = UDim2.new(1, -8, 1, -8), BackgroundTransparency = 1 }, panel)
	make("UICorner", { CornerRadius = UDim.new(0, 13) }, rim)
	make("UIStroke", { Color = C.edge, Thickness = 1, Transparency = 0.7 }, rim)
	make("TextLabel", {
		Name = "Title", BackgroundTransparency = 1, Position = UDim2.fromOffset(14, 6), Size = UDim2.fromOffset(150, 28), FontFace = Skin.FONT_TITLE,
		Text = "PLAYERS", TextColor3 = C.accent, TextSize = 22, TextXAlignment = Enum.TextXAlignment.Left,
	}, panel)
	countLabel = make("TextLabel", {
		Name = "Count", AnchorPoint = Vector2.new(1, 0), BackgroundTransparency = 1, Position = UDim2.new(1, -14, 0, 10), Size = UDim2.fromOffset(90, 22),
		FontFace = Skin.FONT_TEXT, Text = "", TextColor3 = C.textDim, TextSize = 15, TextXAlignment = Enum.TextXAlignment.Right,
	}, panel)
	list = make("ScrollingFrame", {
		Name = "List", BackgroundTransparency = 1, BorderSizePixel = 0, Position = UDim2.fromOffset(8, 38), Size = UDim2.new(1, -16, 1, -46),
		ScrollBarThickness = 4, ScrollBarImageColor3 = C.accent, AutomaticCanvasSize = Enum.AutomaticSize.Y, CanvasSize = UDim2.new(),
	}, panel)
	make("UIListLayout", { Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder }, list)
	make("UIScale", { Name = "Fit" }, panel)

	-- shrink on short screens (phones)
	local function fit()
		local view = workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize or Vector2.new(1280, 720)
		;(panel :: Frame):FindFirstChild("Fit").Scale = math.clamp(view.Y / 720, 0.6, 1.1)
	end
	fit()
	if workspace.CurrentCamera then
		workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(fit)
	end
	gui.Parent = player:WaitForChild("PlayerGui")
end

function PlayerListController.Toggle()
	if gui == nil then
		return
	end
	gui.Enabled = not gui.Enabled
	if gui.Enabled then
		refresh()
	end
end

function PlayerListController.Init(controllers)
	others = controllers
end

local function watch(p: Player)
	for _, attr in { "DF_Level", "DF_Rating", "DF_LevelTitle", "DF_LevelTitleId" } do
		p:GetAttributeChangedSignal(attr):Connect(function()
			if gui and gui.Enabled then
				refresh()
			end
		end)
	end
end

function PlayerListController.Start()
	-- switch Roblox's own list off (CoreGui can reject the call until it is ready, so retry)
	task.spawn(function()
		for _ = 1, 20 do
			local ok = pcall(function()
				StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.PlayerList, false)
			end)
			if ok then
				break
			end
			task.wait(0.5)
		end
	end)
	build()
	refresh()
	-- the title menu (MainMenuController) switches the list off and back on: changes that came in meanwhile (DF_Insider,
	-- DF_LevelTitle...) were skipped, so redraw whenever it comes back (Sean, 2026-11-29)
	if gui then
		gui:GetPropertyChangedSignal("Enabled"):Connect(function()
			if gui and gui.Enabled then
				refresh()
			end
		end)
	end
	for _, p in Players:GetPlayers() do
		watch(p)
	end
	Players.PlayerAdded:Connect(function(p)
		watch(p)
		if gui and gui.Enabled then
			refresh()
		end
	end)
	Players.PlayerRemoving:Connect(function()
		task.defer(function()
			if gui and gui.Enabled then
				refresh()
			end
		end)
	end)
	-- Tab hides / shows it (the key Roblox's own list used). No HUD tile any more: the list is always on screen.
	UserInputService.InputBegan:Connect(function(input, processed)
		if not processed and input.KeyCode == Enum.KeyCode.Tab then
			PlayerListController.Toggle()
		end
	end)
	-- the Founder badge's glint sweeps across every few seconds (cheap: only badges with a Shine gradient, ~10 times a second)
	task.spawn(function()
		while true do
			task.wait(0.1)
			if list and gui and gui.Enabled then
				local phase = (os.clock() % 3) / 3
				for _, shine in list:GetDescendants() do
					if shine:IsA("UIGradient") and shine.Name == "Shine" then
						shine.Offset = Vector2.new(-1 + 2 * phase, 0)
					end
				end
			end
		end
	end)
	log("ready: Roblox's list is off; ours is always shown top-right (Tab hides / shows it)")
end

-- The list's panel (HudLayoutController keeps the right-hand HUD tiles under it).
function PlayerListController.GetPanel(): Frame?
	return panel
end

return PlayerListController

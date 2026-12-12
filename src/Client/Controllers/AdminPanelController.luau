-- AdminPanelController.luau (StarterPlayerScripts.Client.Controllers)
-- Purpose: the admin panel. /admin (AdminService fires AdminPanel, ONLY at Config/Admins ids, with the command list) opens it.
-- Panel 2.0 (Sean 2026-12-06): tabs with buttons instead of copy-paste commands: 📢 Announce (every server, with your face +
-- name; DevAnnouncementController draws it), 🎉 Events (start / end a mini event, robber, clock), 📦 Items, 👤 Players,
-- 💰 Progress and 📜 Commands (the full list + a Run box). 🎁 Give (Sean 2026-12-08): pick ONE player (their face), then give or
-- take a title (/title, /untitle), a gamepass (/pass, /unpass) or an item (/give with stars + golden). Every button fires RequestAdminAction; the SERVER checks the
-- sender is an admin and runs the same chat commands, so nothing here is trusted. Running /admin again closes it.
-- 🧑 NPCs (Ace 2026-12-09): customer outfits (/npcoutfit); previews come from PlayerGui.AdminNpcData (NpcOutfitService).
-- Owner: Dev 1 (Ace) (panel 2.0: Sean). Depends on: Shared.Remotes (AdminPanel, RequestAdminAction), Shared.Config (Announce,
-- Events, Items, Crates, UiSkin), HudKit, UiTheme, DevAnnouncementController (Preview).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = Shared:WaitForChild("Config")
local Remotes = require(Shared:WaitForChild("Remotes"))
local Announce = require(Config:WaitForChild("Announce"))
local Events = require(Config:WaitForChild("Events"))
local Items = require(Config:WaitForChild("Items"))
local Crates = require(Config:WaitForChild("Crates"))
local Monetization = require(Config:WaitForChild("Monetization"))
local Outfits = require(Config:WaitForChild("CustomerOutfits"))
local TitleConfig = require(Config:WaitForChild("Titles"))
local Titles = require(Shared:WaitForChild("Titles"))
local Skin = require(Config:WaitForChild("UiSkin"))
local HudKit = require(script.Parent.Parent:WaitForChild("HudKit"))
local UiTheme = require(script.Parent.Parent:WaitForChild("UiTheme"))

local AdminPanelController = {}
local DEBUG = game:GetService("RunService"):IsStudio() -- logs only in Studio, silent in the live game

local C = Skin.COLORS
local make = HudKit.make
local WHITE = Color3.new(1, 1, 1)
local DANGER = Color3.fromRGB(224, 82, 77)
local GOOD = Color3.fromRGB(80, 200, 120)
local BLUE = Color3.fromRGB(77, 163, 255)
local CARD_W, CARD_H = 840, 560 -- design px; the UIScale fits it to the screen
local SIDE_W = 176
local HEADER_H = 70
local RARITIES = { "Common", "Uncommon", "Rare", "Epic", "Legendary", "Relic", "Mythic", "Secret" }
local TABS = {
	{ id = "Announce", icon = "📢", label = "Announce" },
	{ id = "Events", icon = "🎉", label = "Events" },
	{ id = "Items", icon = "📦", label = "Items" },
	{ id = "Players", icon = "👤", label = "Players" },
	{ id = "Give", icon = "🎁", label = "Give" },
	{ id = "Progress", icon = "💰", label = "Progress" },
	{ id = "NPCs", icon = "🧑", label = "NPCs" },
	{ id = "Commands", icon = "📜", label = "Commands" },
}

local player = Players.LocalPlayer
local others: { [string]: any } = {}
local panel: ScreenGui? = nil
local commandList: { { name: string, usage: string, cat: string? } } = {}

-- what the admin picked, kept while the panel is closed and reopened
local ui = {
	tab = "Announce",
	target = "me", -- "me" | "all" | "#userId"
	announceText = "",
	announceStyle = "Info",
	announceScope = "all",
	cooldownUntil = 0,
	eventScope = "server", -- admin events: "server" (only here) | "all" (every server)
	warning = "10", -- event warning seconds ("" = the event's normal warning)
	rarity = "Epic",
	count = "3",
	itemSearch = "",
	giveTitle = "ContentCreator", -- Give tab: the title / pass picked, the item search, stars and golden
	givePass = "VIP",
	giveSearch = "",
	giveStars = "3",
	giveGolden = false,
	commandSearch = "",
	runText = "",
	npcType = "Kid", -- NPCs tab
	npcGroup = "Customers", -- or "Town"
	npcName = "",
}

-- "/cash <who> <amount>  (negative takes money)" -> syntax + description (some commands have no description part)
local function parseUsage(usage: string): (string, string)
	local at = string.find(usage, "  (", 1, true)
	if at == nil then
		return usage, ""
	end
	local syntax = string.sub(usage, 1, at - 1)
	local desc = string.sub(usage, at + 3)
	return syntax, (string.gsub(desc, "%)$", ""))
end

local function send(action: string, ...)
	Remotes.RequestAdminAction:FireServer(action, ...)
end

local function cmd(name: string, ...: string)
	send("cmd", name, { ... })
end

local function playClick()
	if others.SoundController and others.SoundController.Play then
		pcall(others.SoundController.Play, "click")
	end
end

local function shade(color: Color3, k: number): Color3
	return Color3.new(color.R * k, color.G * k, color.B * k)
end

local function corner(parent: Instance, radius: number?)
	make("UICorner", { CornerRadius = if radius then UDim.new(0, radius) else UDim.new(1, 0) }, parent)
end

local function close()
	if panel then
		panel:Destroy()
		panel = nil
	end
end

-- ===== widgets =====

local function label(parent: Instance, text: string, props: { [string]: any }?): TextLabel
	local base = {
		Text = text, TextXAlignment = Enum.TextXAlignment.Left, TextWrapped = true, FontFace = Skin.FONT_BODY, TextSize = 15,
		TextColor3 = C.cream, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
	}
	for k, v in props or {} do
		base[k] = v
	end
	return HudKit.Label(parent, base)
end

local function section(parent: Instance, order: number, title: string): Frame
	local box = make("Frame", {
		Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundColor3 = Color3.new(0, 0, 0),
		BackgroundTransparency = 0.75, BorderSizePixel = 0, LayoutOrder = order,
	}, parent) :: Frame
	corner(box, 12)
	make("UIPadding", { PaddingLeft = UDim.new(0, 12), PaddingRight = UDim.new(0, 12), PaddingTop = UDim.new(0, 10), PaddingBottom = UDim.new(0, 12) }, box)
	make("UIListLayout", { FillDirection = Enum.FillDirection.Vertical, SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 8) }, box)
	label(box, title, { FontFace = Skin.FONT_TITLE, TextSize = 15, TextColor3 = C.gold, LayoutOrder = 0, Size = UDim2.new(1, 0, 0, 18), AutomaticSize = Enum.AutomaticSize.None })
	return box
end

-- a wrapping row of chips / buttons
local function flow(parent: Instance, order: number, gap: number?): Frame
	local row = make("Frame", {
		Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, LayoutOrder = order,
	}, parent) :: Frame
	make("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal, Wraps = true, SortOrder = Enum.SortOrder.LayoutOrder,
		Padding = UDim.new(0, gap or 8), VerticalAlignment = Enum.VerticalAlignment.Center,
	}, row)
	return row
end

-- A chunky button with a darker lip under it; `confirm` = the first tap only asks "Sure?" (3 s), the second one runs.
local function button(parent: Instance, text: string, face: Color3, width: number?, onClick: () -> (), opts: { [string]: any }?): TextButton
	opts = opts or {}
	local h = (opts :: any).height or 40
	local holder = make("Frame", {
		Size = if width then UDim2.fromOffset(width, h) else UDim2.fromOffset(0, h), AutomaticSize = if width then Enum.AutomaticSize.None else Enum.AutomaticSize.X,
		BackgroundColor3 = shade(face, 0.6), BorderSizePixel = 0, LayoutOrder = (opts :: any).order or 0,
	}, parent)
	corner(holder, 11)
	local textColor = if face == C.gold or face == C.cream then C.ink else WHITE
	local b = make("TextButton", {
		Text = text, FontFace = Skin.FONT_TITLE, TextSize = (opts :: any).textSize or 16, TextColor3 = textColor, AutoButtonColor = false,
		Size = if width then UDim2.new(1, 0, 1, -4) else UDim2.new(0, 0, 1, -4), AutomaticSize = if width then Enum.AutomaticSize.None else Enum.AutomaticSize.X,
		BackgroundColor3 = face, BorderSizePixel = 0,
	}, holder) :: TextButton
	corner(b, 11)
	make("UIGradient", { Rotation = 90, Color = ColorSequence.new(face:Lerp(WHITE, 0.22), face) }, b)
	make("UIStroke", { Color = C.ink, Thickness = 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, b)
	if not width then
		make("UIPadding", { PaddingLeft = UDim.new(0, 14), PaddingRight = UDim.new(0, 14) }, b)
	end
	b.MouseButton1Down:Connect(function()
		b.Position = UDim2.fromOffset(0, 3)
	end)
	b.MouseButton1Up:Connect(function()
		b.Position = UDim2.fromOffset(0, 0)
	end)
	b.MouseLeave:Connect(function()
		b.Position = UDim2.fromOffset(0, 0)
	end)
	local armedUntil = 0
	b.Activated:Connect(function()
		playClick()
		if (opts :: any).confirm then
			if os.clock() > armedUntil then
				armedUntil = os.clock() + 3
				b.Text = "Sure? Tap again"
				task.delay(3, function()
					if b.Parent and os.clock() >= armedUntil then
						b.Text = text
					end
				end)
				return
			end
			armedUntil = 0
			b.Text = text
		end
		onClick()
	end)
	return b
end

local function chip(parent: Instance, text: string, selected: boolean, color: Color3, onClick: () -> (), order: number?): TextButton
	local b = make("TextButton", {
		Text = text, FontFace = Skin.FONT_TITLE, TextSize = 14, AutoButtonColor = true, LayoutOrder = order or 0,
		TextColor3 = if selected then (if color == C.gold then C.ink else WHITE) else C.cream,
		BackgroundColor3 = if selected then color else Color3.new(0, 0, 0), BackgroundTransparency = if selected then 0 else 0.55,
		Size = UDim2.fromOffset(0, 32), AutomaticSize = Enum.AutomaticSize.X, BorderSizePixel = 0,
	}, parent) :: TextButton
	corner(b)
	make("UIPadding", { PaddingLeft = UDim.new(0, 13), PaddingRight = UDim.new(0, 13) }, b)
	make("UIStroke", {
		Color = if selected then C.gold else color, Thickness = if selected then 2 else 1.5, Transparency = if selected then 0 else 0.35,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
	}, b)
	b.Activated:Connect(function()
		playClick()
		onClick()
	end)
	return b
end

local function input(parent: Instance, placeholder: string, text: string, width: number?, height: number?, multi: boolean?): TextBox
	local box = make("TextBox", {
		PlaceholderText = placeholder, Text = text, ClearTextOnFocus = false, MultiLine = multi == true, TextWrapped = multi == true,
		FontFace = Skin.FONT_BODY, TextSize = 16, TextColor3 = WHITE, PlaceholderColor3 = C.textDim,
		TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = if multi then Enum.TextYAlignment.Top else Enum.TextYAlignment.Center,
		Size = if width then UDim2.fromOffset(width, height or 38) else UDim2.new(1, 0, 0, height or 38),
		BackgroundColor3 = Color3.fromRGB(28, 18, 12), BorderSizePixel = 0,
	}, parent) :: TextBox
	corner(box, 9)
	make("UIStroke", { Color = C.gold, Thickness = 1.5, Transparency = 0.5, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, box)
	make("UIPadding", { PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 10), PaddingTop = UDim.new(0, if multi then 8 else 0) }, box)
	return box
end

local function formatTime(seconds: number): string
	seconds = math.max(0, math.floor(seconds))
	return string.format("%d:%02d", seconds // 60, seconds % 60)
end

-- ===== the panel =====

local render: () -> ()
local page: ScrollingFrame? = nil
local tabButtons: { [string]: TextButton } = {}
local renderToken = 0

-- who Items / Progress act on: Me, All, or one player on this server
local function targetRow(parent: Instance, order: number)
	local box = section(parent, order, "🎯 WHO")
	local row = flow(box, 1)
	local function pick(value: string)
		ui.target = value
		render()
	end
	chip(row, "🙋 Me", ui.target == "me", C.gold, function() pick("me") end, 1)
	chip(row, "👥 Everyone", ui.target == "all", DANGER, function() pick("all") end, 2)
	local i = 2
	for _, p in Players:GetPlayers() do
		if p ~= player then
			i += 1
			local value = "#" .. p.UserId
			chip(row, p.DisplayName, ui.target == value, BLUE, function() pick(value) end, i)
		end
	end
	if ui.target ~= "me" and ui.target ~= "all" then
		local id = tonumber(string.sub(ui.target, 2))
		if id == nil or Players:GetPlayerByUserId(id) == nil then
			ui.target = "me" -- they left
		end
	end
end

local function pageAnnounce(root: Frame)
	local box = section(root, 1, "✏️ MESSAGE")
	local text = input(box, "What do you want to tell everyone? (e.g. New update! The Kitsune Shrine set is out now 🦊)", ui.announceText, nil, 92, true)
	text.LayoutOrder = 1
	local counter = label(box, "", { LayoutOrder = 2, TextXAlignment = Enum.TextXAlignment.Right, TextSize = 13, FontFace = Skin.FONT_TEXT })
	local function count()
		ui.announceText = text.Text
		local n = utf8.len(text.Text) or #text.Text
		counter.Text = `{n} / {Announce.MaxLength}`
		counter.TextColor3 = if n > Announce.MaxLength then DANGER else C.textDim
	end
	text:GetPropertyChangedSignal("Text"):Connect(count)
	count()

	local styleBox = section(root, 2, "🎨 STYLE")
	local styles = flow(styleBox, 1)
	for i, id in Announce.StyleOrder do
		local style = Announce.Styles[id]
		chip(styles, `{style.icon} {style.label}`, ui.announceStyle == id, style.color, function()
			ui.announceStyle = id
			render()
		end, i)
	end

	local scopeBox = section(root, 3, "📡 SEND TO")
	local scopes = flow(scopeBox, 1)
	chip(scopes, "🌍 Every server", ui.announceScope == "all", GOOD, function()
		ui.announceScope = "all"
		render()
	end, 1)
	chip(scopes, "📍 Only this server", ui.announceScope == "server", BLUE, function()
		ui.announceScope = "server"
		render()
	end, 2)
	label(scopeBox, `Everyone sees a big banner with your avatar, name and title. Roblox filters the text. One every {Announce.CooldownSeconds} s.`, {
		LayoutOrder = 2, TextSize = 13, TextColor3 = C.textDim,
	})

	local actions = flow(root, 4, 10)
	local function payload()
		return {
			id = "preview", userId = player.UserId, name = player.Name, displayName = player.DisplayName, text = text.Text,
			style = ui.announceStyle, title = Announce.Titles[player.UserId] or Announce.DefaultTitle,
		}
	end
	button(actions, "👁 Preview", C.cream, 150, function()
		if others.DevAnnouncementController and others.DevAnnouncementController.Preview then
			others.DevAnnouncementController.Preview(payload())
		end
	end, { order = 1 })
	local sendButton = button(actions, "📢 SEND ANNOUNCEMENT", C.gold, 260, function() end, { order = 2 })
	local token = renderToken
	local function refreshSend()
		local left = ui.cooldownUntil - os.clock()
		sendButton.Text = if left > 0 then `⏳ Wait {math.ceil(left)} s` else "📢 SEND ANNOUNCEMENT"
	end
	sendButton.Activated:Connect(function()
		if os.clock() < ui.cooldownUntil then
			return
		end
		local n = utf8.len(text.Text) or 0
		if n == 0 or n > Announce.MaxLength then
			return
		end
		send("announce", text.Text, ui.announceStyle, ui.announceScope)
		ui.cooldownUntil = os.clock() + Announce.CooldownSeconds
		text.Text = ""
		refreshSend()
	end)
	refreshSend()
	task.spawn(function()
		while token == renderToken and sendButton.Parent and os.clock() < ui.cooldownUntil + 1 do
			refreshSend()
			task.wait(0.5)
		end
	end)
end

local function pageEvents(root: Frame)
	-- what is running now
	local nowBox = section(root, 1, "📡 RIGHT NOW")
	local nowRow = make("Frame", { Size = UDim2.new(1, 0, 0, 40), BackgroundTransparency = 1, LayoutOrder = 1 }, nowBox)
	local status = label(nowRow, "", {
		FontFace = Skin.FONT_TITLE, TextSize = 18, TextColor3 = WHITE, Size = UDim2.new(1, -160, 1, 0), AutomaticSize = Enum.AutomaticSize.None,
		TextYAlignment = Enum.TextYAlignment.Center,
	})
	local endHolder = make("Frame", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0), Size = UDim2.fromOffset(150, 40), BackgroundTransparency = 1 }, nowRow)
	button(endHolder, "🛑 End event", DANGER, 150, function()
		send("endEvent")
	end, { confirm = true })
	local token = renderToken
	local function update()
		local id = workspace:GetAttribute("EventId")
		local phase = workspace:GetAttribute("EventPhase")
		local def = type(id) == "string" and Events.List[id] or nil
		if def and type(phase) == "string" then
			local endsAt = workspace:GetAttribute("EventPhaseEndsAt")
			local left = if type(endsAt) == "number" then endsAt - workspace:GetServerTimeNow() else 0
			local phaseText = if phase == "Warning" then "starting in" elseif phase == "LastOrders" then "last orders" else "on, ends in"
			status.Text = `{def.icon} {def.name} · {phaseText} {formatTime(left)}`
			status.TextColor3 = WHITE
		else
			local nextId = workspace:GetAttribute("EventNextId")
			local nextDef = type(nextId) == "string" and Events.List[nextId] or nil
			status.Text = if nextDef then `No event running · next: {nextDef.icon} {nextDef.name}` else "No event running"
			status.TextColor3 = C.textDim
		end
	end
	update()
	task.spawn(function()
		while token == renderToken and status.Parent do
			task.wait(1)
			if token == renderToken and status.Parent then
				update()
			end
		end
	end)

	local warnBox = section(root, 2, "⏱ WARNING BEFORE IT STARTS")
	local warnRow = flow(warnBox, 1)
	for i, choice in { { "10", "10 s" }, { "60", "1 min" }, { "", "Normal" } } do
		chip(warnRow, choice[2], ui.warning == choice[1], C.gold, function()
			ui.warning = choice[1]
			render()
		end, i)
	end

	-- admin events (docs/39): never come by themselves; on this server or on every server at once
	local adminBox = section(root, 3, "⭐ ADMIN EVENTS")
	local scopeRow = flow(adminBox, 1)
	for i, choice in { { "server", "📍 This server" }, { "all", "🌍 Every server" } } do
		chip(scopeRow, choice[2], ui.eventScope == choice[1], C.gold, function()
			ui.eventScope = choice[1]
			render()
		end, i)
	end
	label(adminBox, if ui.eventScope == "all"
		then "Every player in the game gets it! At least 20 s warning, one every 5 minutes. End event only stops it here."
		else "Only for the players on this server.", { FontFace = Skin.FONT_TEXT, TextSize = 13, LayoutOrder = 2 })
	local function eventGrid(box: Instance): Frame
		local frame = make("Frame", { Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, LayoutOrder = 3 }, box)
		make("UIGridLayout", { CellSize = UDim2.fromOffset(188, 112), CellPadding = UDim2.fromOffset(10, 10), SortOrder = Enum.SortOrder.LayoutOrder }, frame)
		return frame :: Frame
	end
	local adminGrid = eventGrid(adminBox)
	local grid = eventGrid(section(root, 4, "🎉 START AN EVENT"))
	local ids = {}
	for id in Events.List do
		table.insert(ids, id)
	end
	table.sort(ids, function(a, b)
		return Events.List[a].name < Events.List[b].name
	end)
	for i, id in ids do
		local def = Events.List[id]
		local mood = Events.Moods and def.mood and Events.Moods[def.mood]
		local accent = if mood and mood.color then mood.color else C.gold
		local card = make("Frame", { BackgroundColor3 = WHITE, BorderSizePixel = 0, LayoutOrder = i }, if def.adminOnly then adminGrid else grid)
		corner(card, 12)
		make("UIGradient", { Rotation = 90, Color = ColorSequence.new(shade(accent, 0.75), shade(accent, 0.38)) }, card)
		make("UIStroke", { Color = accent:Lerp(WHITE, 0.3), Thickness = 1.5, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, card)
		HudKit.Label(card, { Text = def.icon, TextSize = 28, Position = UDim2.fromOffset(8, 6), Size = UDim2.fromOffset(38, 38) })
		HudKit.Label(card, {
			Text = def.name, FontFace = Skin.FONT_TITLE, TextSize = 17, TextColor3 = WHITE, TextXAlignment = Enum.TextXAlignment.Left,
			Position = UDim2.fromOffset(50, 6), Size = UDim2.new(1, -56, 0, 22), TextTruncate = Enum.TextTruncate.AtEnd,
		})
		HudKit.Label(card, {
			Text = if def.adminOnly then "⏰ any time" elseif def.when == "night" then "🌙 night event" else "☀️ day event", FontFace = Skin.FONT_TEXT, TextSize = 13,
			TextColor3 = C.cream, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(50, 26), Size = UDim2.new(1, -56, 0, 18),
		})
		local holder = make("Frame", { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -8), Size = UDim2.new(1, -16, 0, 40), BackgroundTransparency = 1 }, card)
		button(holder, "▶ Start", C.gold, 172, function()
			send("startEvent", id, if ui.warning ~= "" then tonumber(ui.warning) else nil, if def.adminOnly then ui.eventScope else nil)
		end, { confirm = def.adminOnly and ui.eventScope == "all" })
	end

	local worldBox = section(root, 5, "🌙 ROBBER & CLOCK")
	local worldRow = flow(worldBox, 1, 10)
	button(worldRow, "🦹 Robber at my shop", Color3.fromRGB(112, 82, 190), nil, function() cmd("robber", "me") end, { order = 1 })
	button(worldRow, "☀️ Day", C.gold, nil, function() cmd("time", "day") end, { order = 2 })
	button(worldRow, "🌙 Night", BLUE, nil, function() cmd("time", "night") end, { order = 3 })
	button(worldRow, "🔄 Clock back to normal", C.cream, nil, function() cmd("time", "auto") end, { order = 4 })
end

local function pageItems(root: Frame)
	targetRow(root, 1)

	local rarityBox = section(root, 2, "💎 BY RARITY")
	local rarityRow = flow(rarityBox, 1)
	for i, rarity in RARITIES do
		chip(rarityRow, rarity, ui.rarity == rarity, UiTheme.rarityColor(rarity), function()
			ui.rarity = rarity
			render()
		end, i)
	end
	local countRow = flow(rarityBox, 2)
	label(countRow, "How many:", { Size = UDim2.fromOffset(80, 32), AutomaticSize = Enum.AutomaticSize.None, FontFace = Skin.FONT_TEXT, LayoutOrder = 0 })
	for i, n in { "1", "3", "5", "10" } do
		chip(countRow, n, ui.count == n, C.gold, function()
			ui.count = n
			render()
		end, i)
	end
	local giveRow = flow(rarityBox, 3, 10)
	button(giveRow, `🧽 Give dirty {ui.rarity}`, C.cream, nil, function() cmd("rawrarity", ui.target, ui.rarity, ui.count) end, { order = 1 })
	button(giveRow, `✨ Give restored {ui.rarity} 3★`, C.gold, nil, function() cmd("giverarity", ui.target, ui.rarity, ui.count) end, { order = 2 })

	local itemBox = section(root, 3, "🔎 ONE ITEM")
	local search = input(itemBox, "Search an item (name or id)...", ui.itemSearch)
	search.LayoutOrder = 1
	local list = make("Frame", { Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, LayoutOrder = 2 }, itemBox)
	make("UIListLayout", { FillDirection = Enum.FillDirection.Vertical, SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 6) }, list)
	local rank = {}
	for i, r in RARITIES do
		rank[r] = i
	end
	local function fill()
		ui.itemSearch = search.Text
		for _, child in list:GetChildren() do
			if child:IsA("GuiObject") then
				child:Destroy()
			end
		end
		local q = string.lower(search.Text)
		local found = {}
		for id, def in Items do
			if type(def) == "table" and (q == "" or string.find(string.lower(id), q, 1, true) or (def.name and string.find(string.lower(def.name), q, 1, true))) then
				table.insert(found, { id = id, def = def })
			end
		end
		table.sort(found, function(a, b)
			local ra, rb = rank[a.def.rarity] or 0, rank[b.def.rarity] or 0
			if ra ~= rb then
				return ra > rb
			end
			return (a.def.name or a.id) < (b.def.name or b.id)
		end)
		for i = 1, math.min(#found, 12) do
			local entry = found[i]
			local row = make("Frame", {
				Size = UDim2.new(1, 0, 0, 44), BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 0.6, BorderSizePixel = 0, LayoutOrder = i,
			}, list)
			corner(row, 9)
			local color = UiTheme.rarityColor(entry.def.rarity)
			local bar = make("Frame", { Size = UDim2.new(0, 5, 1, -12), Position = UDim2.fromOffset(6, 6), BackgroundColor3 = color, BorderSizePixel = 0 }, row)
			corner(bar, 3)
			HudKit.Label(row, {
				RichText = true, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(20, 0), Size = UDim2.new(1, -250, 1, 0),
				FontFace = Skin.FONT_TEXT, TextSize = 16, TextColor3 = WHITE, TextTruncate = Enum.TextTruncate.AtEnd,
				Text = `{entry.def.name or entry.id}  <font size="12" color="#D6BEA0">{entry.def.rarity or "?"} · {entry.id}</font>`,
			})
			local buttons = make("Frame", { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -6, 0.5, 0), Size = UDim2.fromOffset(220, 36), BackgroundTransparency = 1 }, row)
			make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Right, Padding = UDim.new(0, 6) }, buttons)
			button(buttons, "🧽 Dirty", C.cream, 96, function() cmd("giveraw", ui.target, entry.id) end, { height = 36, textSize = 14, order = 1 })
			button(buttons, "✨ Restored", C.gold, 110, function() cmd("give", ui.target, entry.id, "3") end, { height = 36, textSize = 14, order = 2 })
		end
		if #found > 12 then
			label(list, `+ {#found - 12} more: type to narrow it down`, { LayoutOrder = 99, TextSize = 13, TextColor3 = C.textDim })
		elseif #found == 0 then
			label(list, "No item matches.", { LayoutOrder = 99, TextSize = 13, TextColor3 = C.textDim })
		end
	end
	search:GetPropertyChangedSignal("Text"):Connect(fill)
	fill()

	local crateBox = section(root, 4, "📦 GIVE A CRATE (unopened)")
	local crateRow = flow(crateBox, 1)
	local crateIds = {}
	for id, def in Crates do
		if type(def) == "table" and def.price then
			table.insert(crateIds, id)
		end
	end
	table.sort(crateIds, function(a, b)
		return Crates[a].price < Crates[b].price
	end)
	for i, id in crateIds do
		chip(crateRow, Crates[id].name or id, false, C.gold, function() cmd("box", ui.target, id) end, i)
	end
end

local function pagePlayers(root: Frame)
	local box = section(root, 1, `👤 PLAYERS ON THIS SERVER ({#Players:GetPlayers()})`)
	local list = Players:GetPlayers()
	table.sort(list, function(a, b)
		if a == player then
			return true
		elseif b == player then
			return false
		end
		return a.DisplayName < b.DisplayName
	end)
	for i, p in list do
		local who = "#" .. p.UserId
		local row = make("Frame", {
			Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 0.55,
			BorderSizePixel = 0, LayoutOrder = i,
		}, box)
		corner(row, 10)
		make("UIPadding", { PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8), PaddingTop = UDim.new(0, 8), PaddingBottom = UDim.new(0, 8) }, row)
		make("UIListLayout", { FillDirection = Enum.FillDirection.Vertical, SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 8) }, row)
		local top = make("Frame", { Size = UDim2.new(1, 0, 0, 48), BackgroundTransparency = 1, LayoutOrder = 1 }, row)
		local face = make("ImageLabel", {
			Size = UDim2.fromOffset(48, 48), BackgroundColor3 = C.walnut, Image = `rbxthumb://type=AvatarHeadShot&id={p.UserId}&w=150&h=150`,
		}, top)
		corner(face)
		make("UIStroke", { Color = if p == player then C.gold else BLUE, Thickness = 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, face)
		local level = p:GetAttribute("DF_Level")
		HudKit.Label(top, {
			RichText = true, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(60, 0), Size = UDim2.new(1, -60, 1, 0),
			FontFace = Skin.FONT_TITLE, TextSize = 19, TextColor3 = WHITE,
			Text = `{p.DisplayName}{if p == player then " (you)" else ""}  <font size="13" color="#D6BEA0">@{p.Name}{if type(level) == "number" then " · Lv " .. level else ""}</font>`,
		})
		local actions = flow(row, 2, 6)
		local function act(order: number, text: string, color: Color3, name: string, confirm: boolean?)
			button(actions, text, color, nil, function() cmd(name, who) end, { order = order, height = 36, textSize = 14, confirm = confirm })
		end
		if p ~= player then
			act(1, "📍 Go to", BLUE, "goto")
			act(2, "🧲 Bring", BLUE, "bring")
		end
		act(3, "❤️ Heal", GOOD, "heal")
		act(4, "🛡 God", C.gold, "god")
		act(5, "🕊 Fly", C.cream, "fly")
		act(6, "🔄 Respawn", C.cream, "respawn")
		if p ~= player then
			act(7, "👢 Kick", DANGER, "kick", true)
		end
	end
end

local function pageProgress(root: Frame)
	targetRow(root, 1)
	local function numberRow(parent: Instance, order: number, placeholder: string, buttons: { { any } })
		local row = flow(parent, order, 8)
		local box = input(row, placeholder, "", 200)
		box.LayoutOrder = 0
		for i, b in buttons do
			button(row, b[1], b[2], nil, function()
				local n = tonumber(box.Text)
				if n then
					b[3](tostring(math.floor(n)))
				end
			end, { order = i })
		end
	end
	local cash = section(root, 2, "💵 CASH")
	numberRow(cash, 1, "Amount, e.g. 50000", {
		{ "➕ Add", GOOD, function(n) cmd("cash", ui.target, n) end },
		{ "🟰 Set to", C.gold, function(n) cmd("setcash", ui.target, n) end },
	})
	local levels = section(root, 3, "⭐ LEVEL & XP")
	numberRow(levels, 1, "Level, e.g. 20", { { "Set level", C.gold, function(n) cmd("level", ui.target, n) end } })
	numberRow(levels, 2, "XP, e.g. 500", { { "➕ Add XP", GOOD, function(n) cmd("xp", ui.target, n) end } })
	local presets = section(root, 4, "🚀 JUMP TO A STAGE (level + cash)")
	local presetRow = flow(presets, 1)
	for i, stage in { "start", "early", "mid", "late", "end" } do
		chip(presetRow, string.upper(string.sub(stage, 1, 1)) .. string.sub(stage, 2), false, C.gold, function() cmd("preset", ui.target, stage) end, i)
	end
	local big = section(root, 5, "🧰 BIG BUTTONS")
	local bigRow = flow(big, 1, 10)
	button(bigRow, "🔧 Max upgrades", C.gold, nil, function() cmd("maxupgrades", ui.target) end, { order = 1 })
	button(bigRow, "🔓 Unlock everything", C.gold, nil, function() cmd("unlockall", ui.target) end, { order = 2, confirm = true })
	button(bigRow, "🔒 Remove all looks", C.cream, nil, function() cmd("lockall", ui.target) end, { order = 3, confirm = true })
	button(bigRow, "🧹 Empty inventory", DANGER, nil, function() cmd("clearitems", ui.target) end, { order = 4, confirm = true })
		button(bigRow, "💣 Reset progress", DANGER, nil, function() cmd("reset", ui.target) end, { order = 5, confirm = true })
	local all = section(root, 6, "☢️ RESET EVERYONE (owner only)")
	label(all, "Every player on every server starts again; offline players when they next join. Settings and Robux purchases are kept. Can't be undone.", { LayoutOrder = 1, TextSize = 13, TextColor3 = C.textDim })
	local allRow = flow(all, 2)
	button(allRow, "☢️ Reset EVERYONE", DANGER, nil, function() cmd("resetall", "CONFIRM") end, { order = 1, confirm = true })
end

local function pageCommands(root: Frame)
	local runBox = section(root, 1, "⌨️ RUN A COMMAND")
	local runRow = make("Frame", { Size = UDim2.new(1, 0, 0, 40), BackgroundTransparency = 1, LayoutOrder = 1 }, runBox)
	local runText = input(runRow, "/give me TinRobot 3", ui.runText)
	runText.Size = UDim2.new(1, -120, 0, 40)
	runText.FontFace = Font.fromEnum(Enum.Font.Code)
	local runHolder = make("Frame", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0), Size = UDim2.fromOffset(110, 40), BackgroundTransparency = 1 }, runRow)
	local function runIt()
		local words = {}
		for word in string.gmatch(runText.Text, "%S+") do
			table.insert(words, word)
		end
		local name = words[1] and string.lower((string.gsub(words[1], "^/", "")))
		if name and name ~= "" then
			table.remove(words, 1)
			send("cmd", name, words)
		end
	end
	button(runHolder, "▶ Run", C.gold, 110, runIt)
	runText.FocusLost:Connect(function(enter)
		ui.runText = runText.Text
		if enter then
			runIt()
		end
	end)
	label(runBox, "<who> = me | all | others | a name.  Tap a command below to copy it into the box.", { LayoutOrder = 2, TextSize = 13, TextColor3 = C.textDim })

	local listBox = section(root, 2, "📜 EVERY COMMAND")
	local search = input(listBox, "Search commands (rarity, cash, fly...)", ui.commandSearch)
	search.LayoutOrder = 1
	local list = make("Frame", { Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, LayoutOrder = 2 }, listBox)
	make("UIListLayout", { FillDirection = Enum.FillDirection.Vertical, SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 6) }, list)
	local function fill()
		ui.commandSearch = search.Text
		for _, child in list:GetChildren() do
			if child:IsA("GuiObject") then
				child:Destroy()
			end
		end
		local q = string.lower(search.Text)
		local sorted = table.clone(commandList)
		table.sort(sorted, function(a, b)
			if (a.cat or "Other") ~= (b.cat or "Other") then
				return (a.cat or "Other") < (b.cat or "Other")
			end
			return a.name < b.name
		end)
		for i, entry in sorted do
			local syntax, desc = parseUsage(entry.usage)
			if q == "" or string.find(string.lower(entry.name), q, 1, true) or string.find(string.lower(desc), q, 1, true) then
				local row = make("TextButton", {
					Text = "", AutoButtonColor = true, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = i,
					BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 0.6, BorderSizePixel = 0,
				}, list)
				corner(row, 9)
				make("UIPadding", { PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 10), PaddingTop = UDim.new(0, 6), PaddingBottom = UDim.new(0, 6) }, row)
				make("UIListLayout", { FillDirection = Enum.FillDirection.Vertical, SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 2) }, row)
				local safe = (string.gsub(string.gsub(syntax, "<", "&lt;"), ">", "&gt;"))
				label(row, `<font color="#FFC83A">{safe}</font>  <font size="12" color="#D6BEA0">{entry.cat or "Other"}</font>`, {
					RichText = true, FontFace = Font.fromEnum(Enum.Font.Code), TextSize = 15, LayoutOrder = 1,
				})
				if desc ~= "" then
					label(row, desc, { TextSize = 13, TextColor3 = C.textDim, LayoutOrder = 2 })
				end
				row.Activated:Connect(function()
					playClick()
					runText.Text = syntax
					ui.runText = syntax
				end)
			end
		end
	end
	search:GetPropertyChangedSignal("Text"):Connect(fill)
	fill()
end

-- 🎁 Give (Sean 2026-12-08): one player at a time (big face cards), then titles, gamepasses and items. Every button runs a chat
-- command on the server (AdminService checks the admin); locked titles (Founder, The Architect, Lead Developer) are not offered.
local function playerPicker(root: Frame, order: number)
	local box = section(root, order, "🎯 GIVE TO")
	local row = flow(box, 1, 8)
	local list = Players:GetPlayers()
	table.sort(list, function(a, b)
		if a == player then
			return true
		elseif b == player then
			return false
		end
		return a.DisplayName < b.DisplayName
	end)
	if ui.target == "all" or (ui.target ~= "me" and Players:GetPlayerByUserId(tonumber(string.sub(ui.target, 2)) or 0) == nil) then
		ui.target = "me" -- one player only here ("Everyone" lives on the Items / Progress tabs)
	end
	for i, p in list do
		local value = if p == player then "me" else "#" .. p.UserId
		local picked = ui.target == value
		local card = make("TextButton", {
			Text = "", AutoButtonColor = true, Size = UDim2.fromOffset(112, 112), LayoutOrder = i, BorderSizePixel = 0,
			BackgroundColor3 = if picked then shade(C.gold, 0.45) else Color3.new(0, 0, 0), BackgroundTransparency = if picked then 0.1 else 0.55,
		}, row) :: TextButton
		corner(card, 12)
		make("UIStroke", { Color = if picked then C.gold else BLUE, Thickness = if picked then 3 else 1.5, Transparency = if picked then 0 else 0.4, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, card)
		local face = make("ImageLabel", {
			AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 8), Size = UDim2.fromOffset(60, 60), BackgroundColor3 = C.walnut,
			Image = `rbxthumb://type=AvatarHeadShot&id={p.UserId}&w=150&h=150`,
		}, card)
		corner(face)
		HudKit.Label(card, {
			Position = UDim2.fromOffset(4, 72), Size = UDim2.new(1, -8, 0, 20), FontFace = Skin.FONT_TITLE, TextSize = 14, TextColor3 = WHITE,
			TextTruncate = Enum.TextTruncate.AtEnd, Text = if p == player then "You" else p.DisplayName,
		})
		local worn = p:GetAttribute("DF_LevelTitle")
		HudKit.Label(card, {
			Position = UDim2.fromOffset(4, 90), Size = UDim2.new(1, -8, 0, 16), FontFace = Skin.FONT_BODY, TextSize = 11, TextColor3 = C.textDim,
			TextTruncate = Enum.TextTruncate.AtEnd, Text = if type(worn) == "string" then worn else "@" .. p.Name,
		})
		card.Activated:Connect(function()
			playClick()
			ui.target = value
			render()
		end)
	end
end

local function targetName(): string
	if ui.target == "me" then
		return "you"
	end
	local p = Players:GetPlayerByUserId(tonumber(string.sub(ui.target, 2)) or 0)
	return if p then p.DisplayName else "?"
end

local function pageGive(root: Frame)
	playerPicker(root, 1)
	local who = ui.target
	local name = targetName()

	-- 🏷️ titles: pick one, then give / take
	local titleBox = section(root, 2, "🏷️ TITLES (saved: they keep it after rejoining)")
	local titleRow = flow(titleBox, 1, 6)
	local picked = Titles.Find(ui.giveTitle)
	for i, def in Titles.GiveableList() do
		local color = if def.style == "ContentCreator" then Color3.fromRGB(236, 72, 92) elseif def.style == "OG" then Color3.fromRGB(226, 128, 62) elseif def.level then C.cream elseif def.achievement then GOOD else C.gold
		local text = if def.display then def.display else Titles.Display(def)
		chip(titleRow, text, ui.giveTitle == def.id, color, function()
			ui.giveTitle = def.id
			render()
		end, i)
	end
	local titleActs = flow(titleBox, 2, 10)
	if picked then
		button(titleActs, `🏷️ Give "{picked.text}" to {name}`, C.gold, nil, function() cmd("title", who, picked.id) end, { order = 1 })
		button(titleActs, "↩ Take it back", DANGER, nil, function() cmd("untitle", who, picked.id) end, { order = 2, confirm = true })
	end
	local locked = {}
	for _, def in TitleConfig.Special do
		if def.locked then
			table.insert(locked, def.text)
		end
	end
	label(titleBox, `🔒 Never given: {table.concat(locked, ", ")} (one account each).`, { LayoutOrder = 3, TextSize = 13, TextColor3 = C.textDim })

	-- 🎟️ gamepasses, grouped by kind
	local passBox = section(root, 3, "🎟️ GAMEPASSES")
	local kinds, order = {}, {}
	for _, pass in Monetization.PASSES do
		local kind = pass.kind or "Other"
		if kinds[kind] == nil then
			kinds[kind] = {}
			table.insert(order, kind)
		end
		table.insert(kinds[kind], pass)
	end
	for k, kind in order do
		local row = flow(passBox, k, 6)
		label(row, kind, { Size = UDim2.fromOffset(92, 32), AutomaticSize = Enum.AutomaticSize.None, TextSize = 13, TextColor3 = C.textDim, LayoutOrder = 0 })
		for i, pass in kinds[kind] do
			chip(row, pass.name, ui.givePass == pass.id, BLUE, function()
				ui.givePass = pass.id
				render()
			end, i)
		end
	end
	local passActs = flow(passBox, 100, 10)
	local passDef
	for _, pass in Monetization.PASSES do
		if pass.id == ui.givePass then
			passDef = pass
		end
	end
	if passDef then
		button(passActs, `🎟️ Give "{passDef.name}" to {name}`, C.gold, nil, function() cmd("pass", who, passDef.id) end, { order = 1 })
		button(passActs, "↩ Take it back", DANGER, nil, function() cmd("unpass", who, passDef.id) end, { order = 2, confirm = true })
	end
	button(passActs, "🎁 Every pass", BLUE, nil, function() cmd("pass", who, "all") end, { order = 3, confirm = true })

	-- 📦 one item, restored, with the stars and golden picked here
	local itemBox = section(root, 4, "📦 ITEMS (restored, ready to sell)")
	local opts = flow(itemBox, 1, 6)
	label(opts, "Stars:", { Size = UDim2.fromOffset(52, 32), AutomaticSize = Enum.AutomaticSize.None, TextSize = 14, LayoutOrder = 0 })
	for i, s in { "1", "2", "3" } do
		chip(opts, string.rep("★", tonumber(s) :: number), ui.giveStars == s, C.gold, function()
			ui.giveStars = s
			render()
		end, i)
	end
	chip(opts, "✨ Golden", ui.giveGolden, Color3.fromRGB(242, 193, 78), function()
		ui.giveGolden = not ui.giveGolden
		render()
	end, 10)
	local search = input(itemBox, "Search an item (name or id)...", ui.giveSearch)
	search.LayoutOrder = 2
	local list = make("Frame", { Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, LayoutOrder = 3 }, itemBox)
	make("UIListLayout", { FillDirection = Enum.FillDirection.Vertical, SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 6) }, list)
	local rank = {}
	for i, r in RARITIES do
		rank[r] = i
	end
	local function fill()
		ui.giveSearch = search.Text
		for _, child in list:GetChildren() do
			if child:IsA("GuiObject") then
				child:Destroy()
			end
		end
		local q = string.lower(search.Text)
		local found = {}
		for id, def in Items do
			if type(def) == "table" and (q == "" or string.find(string.lower(id), q, 1, true) or (def.name and string.find(string.lower(def.name), q, 1, true))) then
				table.insert(found, { id = id, def = def })
			end
		end
		table.sort(found, function(a, b)
			local ra, rb = rank[a.def.rarity] or 0, rank[b.def.rarity] or 0
			if ra ~= rb then
				return ra > rb
			end
			return (a.def.name or a.id) < (b.def.name or b.id)
		end)
		for i = 1, math.min(#found, 10) do
			local entry = found[i]
			local row = make("Frame", {
				Size = UDim2.new(1, 0, 0, 44), BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 0.6, BorderSizePixel = 0, LayoutOrder = i,
			}, list)
			corner(row, 9)
			local bar = make("Frame", { Size = UDim2.new(0, 5, 1, -12), Position = UDim2.fromOffset(6, 6), BackgroundColor3 = UiTheme.rarityColor(entry.def.rarity), BorderSizePixel = 0 }, row)
			corner(bar, 3)
			HudKit.Label(row, {
				RichText = true, TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(20, 0), Size = UDim2.new(1, -150, 1, 0),
				FontFace = Skin.FONT_TEXT, TextSize = 16, TextColor3 = WHITE, TextTruncate = Enum.TextTruncate.AtEnd,
				Text = `{entry.def.name or entry.id}  <font size="12" color="#D6BEA0">{entry.def.rarity or "?"} · {entry.id}</font>`,
			})
			local give = make("Frame", { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -6, 0.5, 0), Size = UDim2.fromOffset(120, 36), BackgroundTransparency = 1 }, row)
			button(give, "🎁 Give", C.gold, 120, function()
				if ui.giveGolden then
					cmd("give", who, entry.id, ui.giveStars, "golden")
				else
					cmd("give", who, entry.id, ui.giveStars)
				end
			end, { height = 36, textSize = 14 })
		end
		if #found > 10 then
			label(list, `+ {#found - 10} more: type to narrow it down`, { LayoutOrder = 99, TextSize = 13, TextColor3 = C.textDim })
		elseif #found == 0 then
			label(list, "No item matches.", { LayoutOrder = 99, TextSize = 13, TextColor3 = C.textDim })
		end
	end
	search:GetPropertyChangedSignal("Text"):Connect(fill)
	fill()
end

-- 🧑 NPCs: the server builds the preview models into PlayerGui.AdminNpcData and bumps its Revision; this only draws them.
local npcWatch: RBXScriptConnection? = nil

local function outfitView(parent: Instance, model: Instance)
	local view = make("ViewportFrame", {
		Size = UDim2.new(1, -12, 0, 150), Position = UDim2.fromOffset(6, 24), BackgroundColor3 = Color3.fromRGB(28, 18, 12),
		BorderSizePixel = 0, Ambient = Color3.fromRGB(180, 180, 180), LightColor = WHITE,
	}, parent) :: ViewportFrame
	corner(view, 9)
	local world = make("WorldModel", {}, view) -- layered clothing only draws inside a WorldModel
	model:Clone().Parent = world
	local camera = make("Camera", { FieldOfView = 40, CFrame = CFrame.lookAt(Vector3.new(0, 0.4, -9), Vector3.new(0, -0.1, 0)) }, view) :: Camera
	view.CurrentCamera = camera
end

local function outfitCard(parent: Instance, order: number, title: string, model: Instance?): Frame
	local card = make("Frame", { BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 0.55, BorderSizePixel = 0, LayoutOrder = order }, parent) :: Frame
	corner(card, 12)
	local kind = model and model:GetAttribute("Kind") -- "R6", "R15" (whole avatar) or "clothes" (a look saved without its body)
	if kind then
		title ..= if kind == "clothes" then " · clothes" else " · " .. kind
	end
	HudKit.Label(card, { Text = title, FontFace = Skin.FONT_TITLE, TextSize = 14, TextColor3 = C.gold, Position = UDim2.fromOffset(6, 4), Size = UDim2.new(1, -12, 0, 18), TextTruncate = Enum.TextTruncate.AtEnd })
	if model then
		outfitView(card, model)
	end
	return card
end

local function cardButton(card: Frame, y: number, text: string, color: Color3, onClick: () -> (), confirm: boolean?)
	local holder = make("Frame", { Position = UDim2.fromOffset(6, y), Size = UDim2.new(1, -12, 0, 36), BackgroundTransparency = 1 }, card)
	button(holder, text, color, 172, onClick, { height = 36, textSize = 14, confirm = confirm })
end

local function pageNpcs(root: Frame)
	local playerGui = player:WaitForChild("PlayerGui")
	local data = playerGui:FindFirstChild("AdminNpcData")
	if npcWatch then
		npcWatch:Disconnect()
		npcWatch = nil
	end
	local function onData(box: Instance)
		npcWatch = box:GetAttributeChangedSignal("Revision"):Connect(function()
			if panel and ui.tab == "NPCs" then
				render()
			end
		end)
	end
	if data then
		onData(data)
	else
		npcWatch = playerGui.ChildAdded:Connect(function(child)
			if child.Name == "AdminNpcData" then
				task.defer(function()
					if panel and ui.tab == "NPCs" then
						render()
					end
				end)
			end
		end)
	end

	local town = ui.npcGroup == "Town"
	local groupBox = section(root, 0, "👥 WHO TO DRESS")
	local groupRow = flow(groupBox, 1)
	for i, group in { { "Customers", "🛒 Shop customers" }, { "Town", "🚶 Townsfolk (street + park)" } } do
		chip(groupRow, group[2], ui.npcGroup == group[1], BLUE, function()
			ui.npcGroup = group[1]
			ui.npcType = if group[1] == "Town" then "Town" .. Outfits.TownLooks[1] else Outfits.Types[1]
			render()
		end, i)
	end

	local typeBox = section(root, 1, if town then "🚶 TOWNSFOLK LOOK" else "🧑 CUSTOMER TYPE")
	local typeRow = flow(typeBox, 1)
	for i, name in if town then Outfits.TownLooks else Outfits.Types do
		local id = if town then "Town" .. name else name
		chip(typeRow, name, ui.npcType == id, C.gold, function()
			ui.npcType = id
			render()
		end, i)
	end
	local status = data and data:GetAttribute("Status")
	label(typeBox, if status and status ~= "" then status else if town then "Every walker and park extra with this look changes at once, on every server. Named characters keep theirs." else "Changes reach every server. Customers already in a shop keep their clothes.", {
		LayoutOrder = 2, TextSize = 13, TextColor3 = if status and status ~= "" then GOOD else C.textDim,
	})

	local ready = data ~= nil and data:GetAttribute("Type") == ui.npcType

	local addBox = section(root, 2, "➕ ADD A LOOK")
	label(addBox, if town then "Any avatar works, R6 or R15: street walkers wear the whole body. Park extras, drivers and vendors wear only the clothes." else "Any avatar works, R6 or R15: body, head, face and clothes. Very big ones are made smaller, Kids stay small.", { LayoutOrder = 4, TextSize = 13, TextColor3 = C.textDim })
	local addRow = flow(addBox, 1, 10)
	button(addRow, "🙋 Add my look", C.gold, nil, function() cmd("npcoutfit", "add", ui.npcType) end, { order = 1 })
	local nameBox = input(addRow, "Roblox username", ui.npcName, 200)
	nameBox.LayoutOrder = 2
	nameBox:GetPropertyChangedSignal("Text"):Connect(function()
		ui.npcName = nameBox.Text
	end)
	button(addRow, "🔎 Fetch", BLUE, nil, function()
		if ui.npcName ~= "" then
			cmd("npcoutfit", "preview", ui.npcType, ui.npcName)
		end
	end, { order = 3 })

	if not ready then
		label(addBox, "Loading outfits...", { LayoutOrder = 2, TextSize = 13, TextColor3 = C.textDim })
		cmd("npcoutfit", "show", ui.npcType)
		return
	end
	local box = data :: Instance
	local fetchedName = box:GetAttribute("FetchedName")
	local fetchedModel = box:FindFirstChild("Fetched")
	if fetchedName and fetchedModel then
		local holder = make("Frame", { Size = UDim2.new(1, 0, 0, 262), BackgroundTransparency = 1, LayoutOrder = 3 }, addBox)
		local card = outfitCard(holder, 1, "@" .. fetchedName, fetchedModel)
		card.Size = UDim2.fromOffset(184, 262)
		cardButton(card, 180, "➕ Add this look", C.gold, function() cmd("npcoutfit", "add", ui.npcType, fetchedName) end)
		cardButton(card, 220, "✖ Discard", C.cream, function() cmd("npcoutfit", "clear", ui.npcType) end)
	end

	local count = box:GetAttribute("Count") or 0
	if town then
		local nowBox = section(root, 3, `👕 LOOKS AND HOW MANY WALK ({count} / {Outfits.MaxTownLooks})`)
		local grid = make("Frame", { Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, LayoutOrder = 1 }, nowBox)
		make("UIGridLayout", { CellSize = UDim2.fromOffset(184, 302), CellPadding = UDim2.fromOffset(10, 10), SortOrder = Enum.SortOrder.LayoutOrder }, grid)
		local function stepper(card: Frame, text: string, less: () -> (), more: () -> ())
			local row = make("Frame", { Position = UDim2.fromOffset(6, 180), Size = UDim2.new(1, -12, 0, 36), BackgroundTransparency = 1 }, card)
			local left = make("Frame", { Size = UDim2.fromOffset(40, 36), BackgroundTransparency = 1 }, row)
			button(left, "➖", C.cream, 40, less, { height = 36, textSize = 14 })
			local right = make("Frame", { Position = UDim2.new(1, -40, 0, 0), Size = UDim2.fromOffset(40, 36), BackgroundTransparency = 1 }, row)
			button(right, "➕", GOOD, 40, more, { height = 36, textSize = 14 })
			HudKit.Label(row, { Text = text, FontFace = Skin.FONT_TITLE, TextSize = 13, TextColor3 = C.gold, Position = UDim2.fromOffset(44, 0), Size = UDim2.new(1, -88, 1, 0) })
		end
		if count == 0 then
			local card = outfitCard(grid, 1, "Original", box:FindFirstChild("Original"))
			stepper(card, `+{box:GetAttribute("Extra") or 0} extra`, function() cmd("npcoutfit", "fewer", ui.npcType) end, function() cmd("npcoutfit", "more", ui.npcType) end)
		end
		for i = 1, count do
			local n = tostring(i)
			local card = outfitCard(grid, i, "#" .. i, box:FindFirstChild("Saved" .. i))
			stepper(card, `{box:GetAttribute("Walkers" .. i) or 1} walking`, function() cmd("npcoutfit", "fewer", ui.npcType, n) end, function() cmd("npcoutfit", "more", ui.npcType, n) end)
			cardButton(card, 220, if fetchedName then "🔁 Use fetched look" else "🔁 Use my look", BLUE, function()
				if fetchedName then
					cmd("npcoutfit", "replace", ui.npcType, n, fetchedName)
				else
					cmd("npcoutfit", "replace", ui.npcType, n)
				end
			end, true)
			cardButton(card, 260, "🗑 Remove", DANGER, function() cmd("npcoutfit", "remove", ui.npcType, n) end, true)
		end
		label(nowBox, if count == 0 then "Normal crowd. Add a look to choose exactly how many walk." else "Only these walk as this type. Remove them all to get the normal crowd back.", { LayoutOrder = 2, TextSize = 13, TextColor3 = C.textDim })
		local newBox = section(root, 4, "🆕 BRAND NEW NPC")
		local newRow = flow(newBox, 1)
		local soon = button(newRow, "➕ Add NPC (coming soon)", Color3.fromRGB(120, 110, 100), nil, function() end, { order = 1 })
		soon.Active = false
		label(newBox, "Later: a new person you place yourself, for example waiting at a jeepney stop.", { LayoutOrder = 2, TextSize = 13, TextColor3 = C.textDim })
		return
	end
	local listBox = section(root, 3, `👕 {string.upper(ui.npcType)} OUTFITS ({count} / {Outfits.MaxPerType})`)
	local grid = make("Frame", { Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, LayoutOrder = 1 }, listBox)
	make("UIGridLayout", { CellSize = UDim2.fromOffset(184, 262), CellPadding = UDim2.fromOffset(10, 10), SortOrder = Enum.SortOrder.LayoutOrder }, grid)
	for i = 1, count do
		local card = outfitCard(grid, i, "#" .. i, box:FindFirstChild("Saved" .. i))
		cardButton(card, 180, if fetchedName then "🔁 Use fetched look" else "🔁 Use my look", BLUE, function()
			if fetchedName then
				cmd("npcoutfit", "replace", ui.npcType, tostring(i), fetchedName)
			else
				cmd("npcoutfit", "replace", ui.npcType, tostring(i))
			end
		end, true)
		cardButton(card, 220, "🗑 Remove", DANGER, function() cmd("npcoutfit", "remove", ui.npcType, tostring(i)) end, true)
	end
	if count == 0 then
		label(listBox, "No outfits: this type wears its normal look.", { LayoutOrder = 2, TextSize = 13, TextColor3 = C.textDim })
	end
end

local PAGES = {
	NPCs = pageNpcs,
	Announce = pageAnnounce,
	Events = pageEvents,
	Items = pageItems,
	Players = pagePlayers,
	Give = pageGive,
	Progress = pageProgress,
	Commands = pageCommands,
}

render = function()
	renderToken += 1
	for id, b in tabButtons do
		local on = id == ui.tab
		b.BackgroundColor3 = if on then C.gold else Color3.new(0, 0, 0)
		b.BackgroundTransparency = if on then 0 else 0.6
		b.TextColor3 = if on then C.ink else C.cream
	end
	local scroll = page
	if scroll == nil then
		return
	end
	local keep = scroll.CanvasPosition
	local sameTab = scroll:GetAttribute("Tab") == ui.tab
	for _, child in scroll:GetChildren() do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
	scroll:SetAttribute("Tab", ui.tab)
	local root = make("Frame", { Name = "Page", Size = UDim2.new(1, -10, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1 }, scroll) :: Frame
	make("UIListLayout", { FillDirection = Enum.FillDirection.Vertical, SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 10) }, root)
	local ok, err = pcall(PAGES[ui.tab], root)
	if not ok then
		warn("[AdminPanelController] page failed:", err)
	end
	-- a re-render on the same tab (a chip was picked) keeps the scroll position
	task.defer(function()
		if scroll.Parent then
			scroll.CanvasPosition = if sameTab then keep else Vector2.zero
		end
	end)
end

local function show(list: { { name: string, usage: string, cat: string? } })
	if panel then
		close() -- /admin while the card is open just closes it
		return
	end
	commandList = list
	local gui = make("ScreenGui", {
		Name = "AdminPanel", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 50, ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	}, player:WaitForChild("PlayerGui")) :: ScreenGui
	panel = gui
	make("Frame", { Name = "Dim", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 0.45, BorderSizePixel = 0 }, gui)
	local holder = make("Frame", { Name = "Holder", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 }, gui)

	local card = make("Frame", {
		Name = "Card", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(CARD_W, CARD_H),
		BackgroundTransparency = 1,
	}, holder)
	-- the scale sits on the centred card itself, so it shrinks around the screen centre (a full-screen holder would pull it to the top-left)
	local scale = make("UIScale", {}, card) :: UIScale
	local function fitScale(): number
		local view = gui.AbsoluteSize
		return if view.X > 0 then math.clamp(math.min((view.Y - 24) / CARD_H, (view.X - 24) / CARD_W), 0.4, 1.15) else 1
	end
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		scale.Scale = fitScale()
	end)
	local shadow = make("Frame", { Position = UDim2.fromOffset(0, 10), Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 0.45, BorderSizePixel = 0 }, card)
	corner(shadow, 20)
	local body = make("Frame", { Name = "Body", Size = UDim2.fromScale(1, 1), BackgroundColor3 = WHITE, BorderSizePixel = 0, Active = true, ClipsDescendants = true }, card)
	corner(body, 20)
	make("UIGradient", { Rotation = 90, Color = ColorSequence.new(C.panelTop, C.panelBottom) }, body)
	make("UIStroke", { Color = C.gold, Thickness = 3, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, body)

	-- header: badge, title, who you are, close
	local header = make("Frame", { Name = "Header", Size = UDim2.new(1, 0, 0, HEADER_H), BackgroundColor3 = WHITE, BorderSizePixel = 0 }, body)
	make("UIGradient", { Rotation = 0, Color = ColorSequence.new(Color3.fromRGB(120, 78, 30), Color3.fromRGB(52, 32, 20)) }, header)
	make("Frame", { AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.new(1, 0, 0, 3), BackgroundColor3 = C.gold, BorderSizePixel = 0 }, header)
	local badge = make("Frame", { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 16, 0.5, -1), Size = UDim2.fromOffset(46, 46), BackgroundColor3 = C.gold, BorderSizePixel = 0 }, header)
	corner(badge)
	make("UIStroke", { Color = C.ink, Thickness = 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, badge)
	HudKit.Label(badge, { Text = "🛠️", TextSize = 24, Size = UDim2.fromScale(1, 1) })
	local title = HudKit.Label(header, {
		Text = "ADMIN PANEL", FontFace = Skin.FONT_TITLE, TextSize = 28, TextColor3 = C.gold, TextXAlignment = Enum.TextXAlignment.Left,
		Position = UDim2.fromOffset(74, 8), Size = UDim2.new(0, 300, 0, 32),
	})
	make("UIStroke", { Color = C.ink, Thickness = 2 }, title)
	HudKit.Label(header, {
		Text = "Admins only · every button is checked by the server", FontFace = Skin.FONT_TEXT, TextSize = 13, TextColor3 = C.textDim,
		TextXAlignment = Enum.TextXAlignment.Left, Position = UDim2.fromOffset(75, 40), Size = UDim2.new(0, 360, 0, 18),
	})
	local me = make("Frame", { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -66, 0.5, -1), Size = UDim2.fromOffset(250, 46), BackgroundTransparency = 1 }, header)
	HudKit.Label(me, {
		RichText = true, TextXAlignment = Enum.TextXAlignment.Right, Size = UDim2.new(1, -56, 1, 0), FontFace = Skin.FONT_TITLE, TextSize = 17, TextColor3 = WHITE,
		Text = `{player.DisplayName}\n<font size="12" color="#FFC83A">★ {Announce.Titles[player.UserId] or Announce.DefaultTitle}</font>`,
	})
	local myFace = make("ImageLabel", {
		AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0), Size = UDim2.fromOffset(46, 46), BackgroundColor3 = C.walnut,
		Image = `rbxthumb://type=AvatarHeadShot&id={player.UserId}&w=150&h=150`,
	}, me)
	corner(myFace)
	make("UIStroke", { Color = C.gold, Thickness = 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, myFace)
	local closeButton = make("TextButton", {
		AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -14, 0.5, -1), Size = UDim2.fromOffset(40, 40), BackgroundColor3 = DANGER,
		Text = "X", FontFace = Skin.FONT_TITLE, TextSize = 20, TextColor3 = WHITE, AutoButtonColor = true, BorderSizePixel = 0,
	}, header) :: TextButton
	corner(closeButton)
	make("UIStroke", { Color = C.ink, Thickness = 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, closeButton)
	closeButton.Activated:Connect(function()
		playClick()
		close()
	end)

	-- sidebar tabs
	local side = make("Frame", {
		Name = "Tabs", Position = UDim2.fromOffset(0, HEADER_H), Size = UDim2.new(0, SIDE_W, 1, -HEADER_H), BackgroundColor3 = Color3.new(0, 0, 0),
		BackgroundTransparency = 0.7, BorderSizePixel = 0,
	}, body)
	make("UIPadding", { PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 10), PaddingTop = UDim.new(0, 12) }, side)
	make("UIListLayout", { FillDirection = Enum.FillDirection.Vertical, SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 8) }, side)
	tabButtons = {}
	for i, tab in TABS do
		local b = make("TextButton", {
			Name = tab.id, Text = `{tab.icon}  {tab.label}`, FontFace = Skin.FONT_TITLE, TextSize = 18, TextXAlignment = Enum.TextXAlignment.Left,
			Size = UDim2.new(1, 0, 0, 46), BorderSizePixel = 0, AutoButtonColor = true, LayoutOrder = i,
		}, side) :: TextButton
		corner(b, 11)
		make("UIPadding", { PaddingLeft = UDim.new(0, 14) }, b)
		tabButtons[tab.id] = b
		b.Activated:Connect(function()
			playClick()
			ui.tab = tab.id
			render()
		end)
	end

	page = make("ScrollingFrame", {
		Name = "Page", Position = UDim2.fromOffset(SIDE_W + 14, HEADER_H + 12), Size = UDim2.new(1, -(SIDE_W + 24), 1, -(HEADER_H + 22)),
		BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 6, ScrollBarImageColor3 = C.gold, CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollingDirection = Enum.ScrollingDirection.Y,
	}, body) :: ScrollingFrame
	render()

	-- pop in (on the same UIScale: only one counts per object)
	local target = fitScale()
	if HudKit.Reduced() then
		scale.Scale = target
	else
		scale.Scale = target * 0.9
		TweenService:Create(scale, TweenInfo.new(0.25, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = target }):Play()
	end
end

function AdminPanelController.Init(controllers)
	others = controllers
end

function AdminPanelController.Start()
	-- Only the server decides who gets this: it checks the Admins config before firing, so non-admins never see the card.
	Remotes.AdminPanel.OnClientEvent:Connect(function(list)
		if type(list) == "table" then
			local ok, err = pcall(show, list)
			if not ok then
				warn("[AdminPanelController] failed to show the panel:", err)
				close()
			end
		end
	end)
	if DEBUG then
		print("[AdminPanelController] ready: /admin opens the admin panel")
	end
end

return AdminPanelController

-- AdminPanelController.luau (StarterPlayerScripts.Client.Controllers)
-- Purpose: the /admin command card. The server's AdminService fires the AdminPanel remote (only at admins listed in
-- Shared.Config.Admins) with the live command list; this controller shows it as a centered card: one row per command
-- with its syntax and what it does, plus a close button. Running /admin again toggles the card closed.
-- Owner: Dev 1 (Ace). Depends on: Shared.Remotes (AdminPanel), UiTheme. No saved data, no other remotes.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Remotes = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Remotes"))
local UiTheme = require(script.Parent.Parent:WaitForChild("UiTheme"))

local AdminPanelController = {}
local DEBUG = game:GetService("RunService"):IsStudio() -- logs only in Studio, silent in the live game

local player = Players.LocalPlayer
local panel: ScreenGui? = nil

-- "/cash <who> <amount>  (negative takes money)" -> syntax + description (some commands have no description part)
local function parseUsage(usage: string): (string, string)
	local at = string.find(usage, "  (", 1, true)
	if at == nil then
		return usage, ""
	end
	local syntax = string.sub(usage, 1, at - 1)
	local desc = string.sub(usage, at + 3)
	return syntax, string.gsub(desc, "%)$", "")
end

local function close()
	if panel then
		panel:Destroy()
		panel = nil
	end
end

-- Dark, low-contrast "tool" look: charcoal surfaces, one teal accent, soft grey text (no pure white anywhere).
local BG, SURFACE, SURFACE2 = Color3.fromRGB(24, 27, 33), Color3.fromRGB(34, 38, 46), Color3.fromRGB(44, 49, 58)
local ACCENT, TEXT, MUTED = Color3.fromRGB(78, 205, 196), Color3.fromRGB(214, 220, 228), Color3.fromRGB(128, 138, 152)
local DANGER = Color3.fromRGB(224, 82, 77)

local TABS = { "Quick Start", "Progress", "Looks", "Items", "Player", "Events", "Other" }
-- the handful a tester needs first: label, the command to copy
local QUICK = {
	{ "Jump to a game stage", "/preset me early", "start | early | mid | late | end" },
	{ "Get a raw (dirty) item of a rarity", "/rawrarity me Epic 3", "Common Uncommon Rare Epic Legendary Mythic Relic Secret" },
	{ "Get restored items of a rarity", "/giverarity me Legendary 2", "random, 3 stars" },
	{ "A specific raw item", "/giveraw me TinRobot", "/items lists every id" },
	{ "A crate to open", "/box me Starter", "/crates lists ids and prices" },
	{ "Money", "/setcash me 50000", "/cash me 500 adds, negative takes" },
	{ "Level", "/level me 20", "" },
	{ "Everything maxed", "/preset me end", "level, cash, all upgrades" },
	{ "God mode: own everything", "/unlockall me", "+ every skin, paint, pass; /lockall undoes looks" },
	{ "One skin piece", "/skin me pedestal sakura use", "shelf | pedestal | cashier + set" },
	{ "Test a set theme", "/setpieces me sakura 2", "0-3 pieces, then Paint Bar > Themes" },
	{ "Start over", "/reset me", "wipes progress" },
}

local function show(list: { { name: string, usage: string, cat: string? } })
	if panel then
		close() -- /admin while the card is open just closes it
		return
	end
	local gui = Instance.new("ScreenGui")
	gui.Name = "AdminPanel"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 50
	gui.Parent = player:WaitForChild("PlayerGui")
	panel = gui

	local function make(class, props, parent)
		local o = Instance.new(class)
		for k, v in props do o[k] = v end
		o.Parent = parent
		return o
	end
	local function round(o, r) make("UICorner", { CornerRadius = UDim.new(0, r) }, o) end

	local card = make("Frame", { Name = "Card", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.new(0, 600, 0, 460), BackgroundColor3 = BG, BorderSizePixel = 0 }, gui)
	round(card, 12)
	make("UIStroke", { Thickness = 1, Color = SURFACE2 }, card)
	make("UISizeConstraint", { MaxSize = Vector2.new(600, 460) }, card)

	local head = make("Frame", { Name = "Header", Size = UDim2.new(1, 0, 0, 56), BackgroundColor3 = SURFACE, BorderSizePixel = 0 }, card)
	round(head, 12)
	make("TextLabel", { Size = UDim2.new(1, -60, 0, 28), Position = UDim2.fromOffset(16, 6), BackgroundTransparency = 1,
		Font = Enum.Font.GothamBold, TextSize = 20, TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = TEXT,
		Text = "Admin Panel" }, head)
	make("TextLabel", { Size = UDim2.new(1, -60, 0, 16), Position = UDim2.fromOffset(16, 34), BackgroundTransparency = 1,
		Font = Enum.Font.Gotham, TextSize = 12, TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = MUTED,
		Text = "Type these in chat.  <who> = me | all | others | a name" }, head)
	local closeBtn = make("TextButton", { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -12, 0.5, 0), Size = UDim2.fromOffset(34, 34),
		BackgroundColor3 = SURFACE2, BorderSizePixel = 0, Font = Enum.Font.GothamBold, TextSize = 14, TextColor3 = TEXT, Text = "X" }, head)
	round(closeBtn, 17)
	closeBtn.Activated:Connect(close)

	-- search + tab row
	local search = make("TextBox", { Name = "Search", Position = UDim2.fromOffset(12, 64), Size = UDim2.new(1, -24, 0, 30),
		BackgroundColor3 = SURFACE, BorderSizePixel = 0, Font = Enum.Font.Gotham, TextSize = 14, TextColor3 = TEXT, PlaceholderColor3 = MUTED,
		PlaceholderText = "Search commands (rarity, cash, fly...)", Text = "", ClearTextOnFocus = false,
		TextXAlignment = Enum.TextXAlignment.Left }, card)
	round(search, 8)
	make("UIPadding", { PaddingLeft = UDim.new(0, 10) }, search)
	local tabRow = make("Frame", { Position = UDim2.fromOffset(12, 100), Size = UDim2.new(1, -24, 0, 28), BackgroundTransparency = 1 }, card)
	make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 6) }, tabRow)

	local scroll = make("ScrollingFrame", { Name = "Commands", Position = UDim2.fromOffset(12, 136), Size = UDim2.new(1, -24, 1, -146),
		BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 6, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y }, card)
	make("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }, scroll)

	local current = "Quick Start"
	local tabButtons = {}
	local render

	local function entryRow(order: number, cmdText: string, desc: string, note: string?)
		local row = make("TextButton", { LayoutOrder = order, Size = UDim2.new(1, -10, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
			BackgroundColor3 = SURFACE, BorderSizePixel = 0, Text = "", AutoButtonColor = false, Active = false }, scroll)
		round(row, 8)
		make("UIPadding", { PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 10), PaddingTop = UDim.new(0, 6), PaddingBottom = UDim.new(0, 6) }, row)
		make("UIListLayout", { Padding = UDim.new(0, 2) }, row)
		make("TextLabel", { LayoutOrder = 1, Size = UDim2.new(1, 0, 0, 18), BackgroundTransparency = 1, Font = Enum.Font.Code,
			TextSize = 15, TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = ACCENT, Text = cmdText }, row)
		if desc ~= "" then
			make("TextLabel", { LayoutOrder = 2, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1,
				Font = Enum.Font.Gotham, TextSize = 13, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left,
				TextColor3 = MUTED, Text = desc }, row)
		end
	end

	render = function()
		for _, c in scroll:GetChildren() do
			if c:IsA("GuiObject") then c:Destroy() end
		end
		for name, b in tabButtons do
			b.BackgroundColor3 = if name == current then ACCENT else SURFACE
			b.TextColor3 = if name == current then BG else MUTED
		end
		local q = string.lower(search.Text)
		if q == "" and current == "Quick Start" then
			for i, q1 in QUICK do entryRow(i, q1[2], q1[1] .. (if q1[3] ~= "" then "  (" .. q1[3] .. ")" else ""), nil) end
			return
		end
		for i, entry in list do
			local cat = entry.cat or "Other"
			local syntax, desc = parseUsage(entry.usage)
			if (q ~= "" and (string.find(string.lower(entry.name), q, 1, true) or string.find(string.lower(desc), q, 1, true)))
				or (q == "" and cat == current) then
				entryRow(i, syntax, desc, nil)
			end
		end
	end

	for i, name in TABS do
		local b = make("TextButton", { LayoutOrder = i, Size = UDim2.new(0, 0, 1, 0), AutomaticSize = Enum.AutomaticSize.X, BackgroundColor3 = SURFACE,
			BorderSizePixel = 0, Font = Enum.Font.GothamMedium, TextSize = 13, TextColor3 = MUTED, Text = "  " .. name .. "  " }, tabRow)
		round(b, 14)
		tabButtons[name] = b
		b.Activated:Connect(function() current = name search.Text = "" render() end)
	end
	search:GetPropertyChangedSignal("Text"):Connect(render)
	render()
end

function AdminPanelController.Init(_controllers) end

function AdminPanelController.Start()
	-- Only the server decides who gets this: it checks the Admins config before firing, so non-admins never see the card.
	Remotes.AdminPanel.OnClientEvent:Connect(function(list)
		if type(list) == "table" then
			local ok, err = pcall(show, list)
			if not ok then
				warn("[AdminPanelController] failed to show the panel:", err)
			end
		end
	end)
	if DEBUG then
		print("[AdminPanelController] ready: /admin opens the command card")
	end
end

return AdminPanelController
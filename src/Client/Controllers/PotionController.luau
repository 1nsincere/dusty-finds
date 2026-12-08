-- PotionController.luau (StarterPlayerScripts.Client.Controllers.PotionController)
-- Purpose: the HUD's MY BUFFS chip (top row, next to Day and Invite a Friend) and its panel (Sean 2026-12-09; it replaced the
-- one-chip-per-potion boost chips of 2026-12-08). The chip shows the icons of everything boosting you and the soonest potion
-- timer ("💰🌟 · 7:42"); tapping it opens a list of every buff with what it does and how long it lasts: running potions
-- (counting down), owned boost passes and VIP ("Forever"), the Vault Insider +10% ("In the group") and the friend boost.
-- Hidden when nothing is active. Only shows: the server decides every bonus.
-- Owner: Dev 3 (Sean). Depends on: Config.Potions, Config.Monetization (PASS_ICONS, `buff` labels), Config.GroupReward,
-- ClientState (entitlements), HudKit (Chip, Label, make), HudTop.TopChips (HudLayoutController), PlaytimeController.OpenPotions,
-- the Player attributes DF_Boost<Money|Xp|Super>Ends (PotionService), DF_Insider (GroupRewardService), DF_FriendBoost /
-- DF_FriendsHere (FriendBoostService).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")
local Potions = require(Config:WaitForChild("Potions"))
local Monetization = require(Config:WaitForChild("Monetization"))
local GroupReward = require(Config:WaitForChild("GroupReward"))
local Skin = require(Config:WaitForChild("UiSkin"))
local HudKit = require(script.Parent.Parent:WaitForChild("HudKit"))
local ClientState = require(script.Parent.Parent:WaitForChild("ClientState"))

local PotionController = {}
local DEBUG = game:GetService("RunService"):IsStudio() -- logs only in Studio, silent in the live game

local C = Skin.COLORS
local make = HudKit.make
local player = Players.LocalPlayer
local others: { [string]: any } = {}

local PANEL_W = 300
local ROW_H = 50
local ROW_GAP = 6
local MAX_ROWS = 5 -- more than this scrolls; fewer on a short screen (rowsThatFit), so the panel always fits on a phone
local PANEL_EXTRA = 150 -- header + hint + My Potions button + padding, reference px
-- the passes that count as buffs, in the order they're listed (each has a `buff` line in Config.Monetization)
local PASS_BUFFS = { "DoubleCash", "DoubleXp", "VIP", "BusyShop", "SwiftHands", "OfflineEarnings", "LongerPotions" }

local chip: { [string]: any }? = nil
local top: ScreenGui? = nil
local panel: Frame? = nil
local list: ScrollingFrame? = nil
local open = false
local shownKeys = "" -- the buffs the panel's rows were built for: rebuilt only when this changes (keeps the scroll spot)

type Buff = { key: string, name: string, effect: string, time: string, image: number?, emoji: string, color: Color3, left: number? }

local function log(...)
	if DEBUG then
		print("[PotionController]", ...)
	end
end

local function clock(seconds: number): string
	local s = math.max(0, math.ceil(seconds))
	if s >= 3600 then
		return string.format("%d:%02d:%02d", s // 3600, (s // 60) % 60, s % 60)
	end
	return string.format("%d:%02d", s // 60, s % 60)
end

local function secondsLeft(boostId: string): number
	local ends = player:GetAttribute("DF_Boost" .. boostId .. "Ends")
	if type(ends) ~= "number" then
		return 0
	end
	return ends - workspace:GetServerTimeNow()
end

local function owns(passId: string): boolean
	local e = ClientState.Get("entitlements")
	return type(e) == "table" and e[passId] == true
end

-- Everything boosting the player right now, potions first (soonest to end first), then the forever ones.
local function collect(): { Buff }
	local out: { Buff } = {}
	for _, boostId in Potions.BOOST_ORDER do
		local left = secondsLeft(boostId)
		if left > 0 then
			local boost = Potions.Boosts[boostId]
			local kind = Potions.Kinds[boostId]
			table.insert(out, {
				key = "Potion" .. boostId, name = if kind then kind.name else boostId, effect = boost.label, time = clock(left) .. " left",
				image = Monetization.PASS_ICONS["Potion" .. boostId], emoji = boost.icon, color = boost.color, left = left,
			})
		end
	end
	table.sort(out, function(a, b)
		return (a.left or 0) < (b.left or 0)
	end)
	for _, id in PASS_BUFFS do
		local pass = Monetization.BY_PASS[id]
		if pass and owns(id) then
			table.insert(out, {
				key = id, name = pass.name, effect = pass.buff or "", time = "Forever", image = Monetization.PASS_ICONS[id], emoji = "⭐",
				color = C.gold,
			})
		end
	end
	if player:GetAttribute("DF_Insider") == true then
		table.insert(out, {
			key = "Insider", name = GroupReward.Title, effect = `+{math.floor((GroupReward.SaleBonus or 0) * 100 + 0.5)}% sales`, time = "In the group",
			emoji = GroupReward.TitleIcon or "🏛️", color = GroupReward.TitleColor,
		})
	end
	local friendBoost = tonumber(player:GetAttribute("DF_FriendBoost")) or 0
	if friendBoost > 0 then
		local friends = tonumber(player:GetAttribute("DF_FriendsHere")) or 0
		table.insert(out, {
			key = "Friends", name = "Friend Boost", effect = `+{friendBoost}% sales`, time = `{friends} friend{if friends == 1 then "" else "s"} here`,
			emoji = "🤝", color = Color3.fromRGB(150, 120, 255),
		})
	end
	return out
end

-- One row in the panel: picture (or emoji), name, what it does, time on the right.
local function row(parent: Instance, buff: Buff, order: number)
	local r = make("Frame", { Name = buff.key, LayoutOrder = order, BackgroundColor3 = C.walnutLight or Color3.fromRGB(74, 52, 38), Size = UDim2.new(1, -8, 0, ROW_H), ZIndex = 22 }, parent)
	make("UICorner", { CornerRadius = UDim.new(0, 10) }, r)
	make("UIStroke", { Color = buff.color, Thickness = 1.5, Transparency = 0.25, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, r)
	if buff.image then
		local img = make("ImageLabel", {
			Name = "Icon", BackgroundTransparency = 1, Image = `rbxassetid://{buff.image}`, Position = UDim2.fromOffset(6, 5), Size = UDim2.fromOffset(40, 40),
			ScaleType = Enum.ScaleType.Crop, ZIndex = 23,
		}, r)
		make("UICorner", { CornerRadius = UDim.new(0, 8) }, img)
	else
		HudKit.Label(r, { Name = "Icon", Text = buff.emoji, TextSize = 26, Position = UDim2.fromOffset(6, 5), Size = UDim2.fromOffset(40, 40), ZIndex = 23 })
	end
	HudKit.Label(r, {
		Name = "BuffName", Text = buff.name, FontFace = Skin.FONT_TITLE, TextSize = 14, TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd, Position = UDim2.fromOffset(54, 6), Size = UDim2.new(1, -150, 0, 18), ZIndex = 23,
	})
	HudKit.Label(r, {
		Name = "Effect", Text = buff.effect, TextSize = 12, TextColor3 = buff.color, TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd, Position = UDim2.fromOffset(54, 26), Size = UDim2.new(1, -150, 0, 16), ZIndex = 23,
	})
	HudKit.Label(r, {
		Name = "Time", Text = buff.time, FontFace = if buff.left then Skin.FONT_NUMBER else Skin.FONT_TEXT, TextSize = if buff.left then 15 else 12,
		TextColor3 = if buff.left then C.gold else C.textDim, TextXAlignment = Enum.TextXAlignment.Right,
		Position = UDim2.new(1, -96, 0, 0), Size = UDim2.new(0, 88, 1, 0), ZIndex = 23,
	})
end

local function buildPanel(gui: ScreenGui)
	local p = make("Frame", {
		Name = "MyBuffsPanel", BackgroundColor3 = C.walnut, BorderSizePixel = 0, AutomaticSize = Enum.AutomaticSize.Y,
		Size = UDim2.fromOffset(PANEL_W, 0), Visible = false, ZIndex = 20,
	}, gui) :: Frame
	make("UICorner", { CornerRadius = UDim.new(0, 14) }, p)
	make("UIStroke", { Color = C.ink, Thickness = 2.5, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, p)
	make("UIPadding", { PaddingTop = UDim.new(0, 10), PaddingBottom = UDim.new(0, 10), PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 10) }, p)
	make("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }, p)
	local header = make("Frame", { Name = "Header", BackgroundTransparency = 1, LayoutOrder = 1, Size = UDim2.new(1, 0, 0, 26), ZIndex = 21 }, p)
	HudKit.Label(header, {
		Name = "Title", Text = "✨ MY BUFFS", FontFace = Skin.FONT_TITLE, TextSize = 18, TextColor3 = C.gold, TextXAlignment = Enum.TextXAlignment.Left,
		Size = UDim2.new(1, -34, 1, 0), ZIndex = 21,
	})
	local close = make("TextButton", {
		Name = "Close", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 0, 0, 0), Size = UDim2.fromOffset(26, 26),
		BackgroundColor3 = Color3.fromRGB(214, 84, 70), Text = "X", TextColor3 = Color3.new(1, 1, 1), FontFace = Skin.FONT_TITLE, TextSize = 14,
		AutoButtonColor = true, ZIndex = 22,
	}, header)
	make("UICorner", { CornerRadius = UDim.new(1, 0) }, close)
	close.Activated:Connect(function()
		PotionController.SetOpen(false)
	end)
	local rows = make("ScrollingFrame", {
		Name = "Rows", BackgroundTransparency = 1, BorderSizePixel = 0, LayoutOrder = 2, Size = UDim2.new(1, 0, 0, ROW_H), ZIndex = 21,
		CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollingDirection = Enum.ScrollingDirection.Y,
		ScrollBarThickness = 5, ScrollBarImageColor3 = C.gold,
	}, p) :: ScrollingFrame
	make("UIListLayout", { Padding = UDim.new(0, ROW_GAP), SortOrder = Enum.SortOrder.LayoutOrder }, rows)
	HudKit.Label(p, {
		Name = "Hint", LayoutOrder = 3, Text = "Potions: one of each at a time. Different potions (and Super) work together.",
		TextSize = 11, TextColor3 = C.textDim, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left, Size = UDim2.new(1, 0, 0, 28), ZIndex = 21,
	})
	local drink = make("TextButton", {
		Name = "DrinkPotions", LayoutOrder = 4, Size = UDim2.new(1, 0, 0, 32), BackgroundColor3 = C.gold, Text = "🧪 MY POTIONS",
		TextColor3 = C.ink, FontFace = Skin.FONT_TITLE, TextSize = 14, AutoButtonColor = true, ZIndex = 21,
	}, p)
	make("UICorner", { CornerRadius = UDim.new(0, 10) }, drink)
	drink.Activated:Connect(function()
		PotionController.SetOpen(false)
		local playtime = others.PlaytimeController
		if playtime and playtime.OpenPotions then
			playtime.OpenPotions()
		end
	end)
	panel, list = p, rows
end

-- How many rows fit between the chip and the bottom of the screen (2 to MAX_ROWS).
local function rowsThatFit(): number
	if chip == nil or top == nil then
		return MAX_ROWS
	end
	local frame: any = chip.Frame
	local scale = top:FindFirstChildOfClass("UIScale")
	local s = if scale then math.max(scale.Scale, 0.01) else 1
	local below = (top.AbsoluteSize.Y - (frame.AbsolutePosition.Y - top.AbsolutePosition.Y + frame.AbsoluteSize.Y)) / s
	return math.clamp(math.floor((below - PANEL_EXTRA - 16 - ROW_H / 2) / (ROW_H + ROW_GAP)), 2, MAX_ROWS) -- room for the half-row peek too
end

-- Puts the panel just under the chip (both live in HudTop, so they share its UIScale).
local function placePanel()
	if panel == nil or chip == nil or top == nil then
		return
	end
	local frame: any = chip.Frame
	local scale = top:FindFirstChildOfClass("UIScale")
	local s = if scale then math.max(scale.Scale, 0.01) else 1
	local rel = frame.AbsolutePosition - top.AbsolutePosition
	local screenW = top.AbsoluteSize.X / s
	local x = math.clamp(rel.X / s, 8, math.max(8, screenW - PANEL_W - 8))
	panel.Position = UDim2.fromOffset(x, (rel.Y + frame.AbsoluteSize.Y) / s + 8)
end

local function update()
	if chip == nil then
		return
	end
	local buffs = collect()
	local frame: any = chip.Frame
	frame.Visible = #buffs > 0
	if #buffs == 0 then
		if open then
			PotionController.SetOpen(false)
		end
		return
	end
	-- the chip: running potions' icons, "+N" for the other buffs, then the soonest potion timer
	local icons, rest = {}, 0
	for _, b in buffs do
		if b.left then
			table.insert(icons, b.emoji)
		else
			rest += 1
		end
	end
	local timer = buffs[1].left
	local text = table.concat(icons, "")
	if rest > 0 then
		text ..= if #icons > 0 then ` +{rest}` else `{rest} active`
	end
	chip.SetTexts(nil, text .. (if timer then ` · {clock(timer)}` else ""))
	if open and list then
		local keys = {}
		for _, b in buffs do
			table.insert(keys, b.key)
		end
		local keyText = table.concat(keys, ",")
		if keyText ~= shownKeys then
			shownKeys = keyText
			for _, child in list:GetChildren() do
				if child:IsA("Frame") then
					child:Destroy()
				end
			end
			for i, b in buffs do
				row(list, b, i)
			end
		else
			for _, b in buffs do -- same buffs: only the times move
				local r = list:FindFirstChild(b.key)
				local t = r and r:FindFirstChild("Time")
				if t and t:IsA("TextLabel") then
					t.Text = b.time
				end
			end
		end
		local fit = rowsThatFit()
		local shown = math.min(#buffs, fit)
		list.Size = UDim2.new(1, 0, 0, shown * ROW_H + (shown - 1) * ROW_GAP + (if #buffs > fit then ROW_H // 2 else 0)) -- a half row peeks out: "there's more"
		placePanel()
	end
end

function PotionController.SetOpen(on: boolean)
	open = on
	shownKeys = "" -- build the rows fresh each time it opens
	if panel then
		panel.Visible = on
	end
	if on then
		update()
	end
end

function PotionController.Init(controllers)
	others = controllers
end

function PotionController.Start()
	task.spawn(function()
		top = player:WaitForChild("PlayerGui"):WaitForChild("HudTop", 30) :: ScreenGui?
		local chipsRow = top and top:WaitForChild("TopChips", 15)
		if top == nil or chipsRow == nil then
			warn("[PotionController] HudTop.TopChips not found: no My Buffs chip")
			return
		end
		chip = HudKit.Chip(chipsRow, {
			name = "MyBuffs", art = "Sparkles", sub = "✨ MY BUFFS", title = "", clickable = true,
			color = Color3.fromRGB(196, 120, 255):Lerp(Color3.fromRGB(40, 28, 20), 0.6),
		})
		local frame: any = (chip :: any).Frame
		frame.LayoutOrder = 11 -- after Day (1) and Invite (2)
		frame.Visible = false
		frame.Activated:Connect(function()
			PotionController.SetOpen(not open)
		end)
		buildPanel(top :: ScreenGui)
		while true do
			update()
			task.wait(1)
		end
	end)
	log("ready")
end

return PotionController

-- EventBannerController.luau (StarterPlayerScripts.Client.Controllers.EventBannerController)
-- Purpose: what players SEE of a mini event (docs/11_Mini_Events_Plan.md): a chip in the HUD's top row (the countdown and
-- what to do: Rush Hour = hot category + MY empty shelf slots; Restoration Contest = my items to restore + my points; Lost
-- Boxes = boxes left) and the Top 3 results card when the event ends (EventEnded). Shows only; the server runs the event.
-- Event info cards (2026-12-06, EventInfoCard): when an event is COMING (Workspace EventNextId / EventNextAt, from the
-- heads-up) and when it STARTS, a card says what it is, how to prepare, what to do and the reward (Config Events.About).
-- Once per event; it waits while the main menu is up; Settings "Announcements" off = no pop-up (tapping the chip still
-- shows it). Robber nights get one too.
-- Owner: Dev 3 (Sean). Depends on: Workspace attributes EventId / EventPhase / EventPhaseEndsAt / EventHotCategory /
-- EventBoxesLeft and the Player attributes EventScore / DeliveriesLocked (EventService, ShipmentService), Remotes.EventEnded,
-- Shared.Config (Events, UiSkin), ClientState (inventory), HudKit, UiTheme, SoundController (optional).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = Shared:WaitForChild("Config")
local Remotes = require(Shared:WaitForChild("Remotes"))
local Events = require(Config:WaitForChild("Events"))
local Skin = require(Config:WaitForChild("UiSkin"))
local HudKit = require(script.Parent.Parent:WaitForChild("HudKit"))
local UiTheme = require(script.Parent.Parent:WaitForChild("UiTheme"))
local ClientState = require(script.Parent.Parent:WaitForChild("ClientState"))
local Items = require(Config:WaitForChild("Items"))
local ItemIcons = require(Config:WaitForChild("ItemIcons"))
local Economy = require(Config:WaitForChild("Economy"))
local EventInfoCard = require(script.Parent.Parent:WaitForChild("EventInfoCard"))
local NotificationDock = require(script.Parent.Parent:WaitForChild("NotificationDock"))

local EventBannerController = {}
local DEBUG = game:GetService("RunService"):IsStudio() -- logs only in Studio, silent in the live game

local C = Skin.COLORS
local make = HudKit.make
local player = Players.LocalPlayer

local DESIGN_HEIGHT = 720 -- the results card is drawn for a 720 px tall screen and scaled to the real one
local HOT_ICON = { Toys = "🧸", Kitchen = "🍵", Decor = "🖼️", Music = "🎵", Electronics = "📻" }
local MEDALS = { "🥇", "🥈", "🥉" }

local others: { [string]: any } = {}
local gui: ScreenGui? = nil
local chip: { [string]: any }? = nil -- HudKit.Chip in the top row: { Frame, SetTexts }
local robberChip: { [string]: any }? = nil -- the "ROBBER NIGHT" chip (same row)
local card: Frame? = nil
local shownPhase: string? = nil
local showInfo: (mode: string, eventId: string, pop: boolean) -> () -- defined with the info card below (the chips use them)
local openInfoFromChip: () -> ()

local function log(...)
	if DEBUG then
		print("[EventBannerController]", ...)
	end
end

local function playSound(name: string)
	local sounds = others.SoundController
	if sounds and sounds.Play then
		pcall(sounds.Play, name)
	end
end

local function corner(parent: Instance, radius: number)
	make("UICorner", { CornerRadius = UDim.new(0, radius) }, parent)
end

-- A walnut panel with a gold edge (the HUD look).
local function panel(parent: Instance, props: { [string]: any }): Frame
	local frame = make("Frame", props, parent) :: Frame
	frame.BackgroundColor3 = Color3.new(1, 1, 1)
	frame.BorderSizePixel = 0
	corner(frame, Skin.CORNER)
	make("UIGradient", {
		Rotation = 90,
		Color = ColorSequence.new(C.panelTop, C.panelBottom),
	}, frame)
	make("UIStroke", { Color = C.gold, Thickness = 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, frame)
	return frame
end

local function formatTime(seconds: number): string
	local s = math.max(0, math.ceil(seconds))
	return string.format("%d:%02d", s // 60, s % 60)
end

-- My shop's shelf slots that are unlocked (Enabled) and empty (no ItemId): what the warning asks me to fill.
local function myEmptySlots(): number
	local plots = workspace:FindFirstChild("Plots")
	for _, plot in (if plots then plots:GetChildren() else {}) do
		if plot:GetAttribute("OwnerUserId") == player.UserId then
			local slots = plot:FindFirstChild("DisplaySlots")
			local empty = 0
			for _, slot in (if slots then slots:GetChildren() else {}) do
				if slot:GetAttribute("Enabled") == true and slot:GetAttribute("ItemId") == nil then
					empty += 1
				end
			end
			return empty
		end
	end
	return 0
end

-- Don Kritiko's warning: how many of my pedestals have an item on them.
local function myFilledPedestals(): number
	local plots = workspace:FindFirstChild("Plots")
	for _, plot in (if plots then plots:GetChildren() else {}) do
		if plot:GetAttribute("OwnerUserId") == player.UserId then
			local slots = plot:FindFirstChild("ExhibitSlots")
			local filled = 0
			for _, slot in (if slots then slots:GetChildren() else {}) do
				if slot:GetAttribute("Enabled") == true and slot:GetAttribute("ItemId") ~= nil then
					filled += 1
				end
			end
			return filled
		end
	end
	return 0
end

-- ===== The event chip (top row, next to the Day / Invite chips) =====
-- Sean, 2026-11-29: the first big banner covered the middle of the screen, so the countdown now lives in the HUD's top chip
-- row (HudLayoutController's HudTop.TopChips, like the Inventory full chip). Coral so it stands out; tapping it during the
-- warning opens the Inventory to fill the shelves.

local function buildChip()
	local playerGui = player:WaitForChild("PlayerGui")
	local top = playerGui:WaitForChild("HudTop", 20)
	local row = top and top:WaitForChild("TopChips", 10)
	if row == nil then
		warn("[EventBannerController] HudTop.TopChips not found: no event chip")
		return
	end
	-- robber night heads-up (EventService.RobberHeadsUp sets Workspace RobberNightUntil): a dark chip, no events share that night
	robberChip = HudKit.Chip(row, {
		name = "RobberChip", art = "Bell", sub = "⚠️ ROBBER NIGHT", title = "Stay near your shop!", color = Color3.fromRGB(58, 40, 92),
		clickable = true,
	})
	robberChip.Frame.Activated:Connect(function()
		playSound("click")
		showInfo("robber", "RobberNight", true)
	end)
	robberChip.Frame.LayoutOrder = 0
	robberChip.Frame.Visible = false
	chip = HudKit.Chip(row, {
		name = "EventChip", art = "Bell", sub = "", title = "", color = Skin.TILE.Sprint.face, clickable = true,
	})
	local frame: any = chip.Frame
	frame.LayoutOrder = 0 -- first in the row: before the clock
	frame.Visible = false
	-- on coral: the bell art is coral too (put it on a cream disc) and the gold small line is hard to read (make it dark)
	local icon = frame:FindFirstChild("Icon")
	if icon then
		icon.BackgroundTransparency = 0
		icon.BackgroundColor3 = C.cream
		make("UICorner", { CornerRadius = UDim.new(1, 0) }, icon)
	end
	local sub = frame:FindFirstChild("Sub", true)
	if sub then
		sub.TextColor3 = C.ink
	end
	frame.Activated:Connect(function()
		-- 2026-12-06: tapping the chip shows the event info card (its "📦 Open Inventory" button keeps the old shortcut for
		-- Rush Hour, the contest and the Cashier Challenge). Guess the Price while it runs: the chip brings its window back
		-- instead (handled in Start).
		local eventId = workspace:GetAttribute("EventId")
		local def = type(eventId) == "string" and Events.List[eventId] or nil
		if def and def.kind == "Guess" and workspace:GetAttribute("EventPhase") == "Active" then
			return
		end
		playSound("click")
		openInfoFromChip()
	end)
end

local function plural(n: number, word: string, many: string?): string
	return `{n} {if n == 1 then word else (many or word .. "s")}`
end

-- My items that still need restoring (Dirty or half done): what the Restoration Contest warning asks me to get ready.
local function myItemsToRestore(): number
	local n = 0
	for _, item in ClientState.Get("inventory") or {} do
		if type(item) == "table" and (item.state == "Dirty" or item.state == "InProgress") then
			n += 1
		end
	end
	return n
end

-- The chip's big line: what to do now, for each kind of event (Config/Events kind).
local function chipLine(def, phase: string, hot: any): string
	local myScore = tonumber(player:GetAttribute("EventScore")) or 0
	if def.kind == "Rush" then
		local vip = workspace:GetAttribute("EventVip") == true
		local hotText = if type(hot) == "string" then `{HOT_ICON[hot] or "🔥"} {hot}` else nil
		if phase == "Warning" then
			local empty = myEmptySlots()
			local slotsText = if empty > 0 then `{plural(empty, "empty slot")}` else "shelves full"
			if vip then
				return `⭐ Collectors only: put Rare+ out · {slotsText}`
			end
			return if hotText then `{hotText} wanted · {slotsText}` else slotsText
		elseif phase == "Active" then
			local hotLine = if vip then `⭐ Collectors pay +{math.floor((def.vipBonus or 0) * 100 + 0.5)}%`
				elseif hotText then `{hotText} sell +{math.floor((def.hotBonus or 0) * 100 + 0.5)}%`
				else "Serve them fast!"
			return if myScore > 0 then `{hotLine} · {UiTheme.formatCash(myScore)}` else hotLine
		end
		return "Serve the ones inside!"
	elseif def.kind == "Contest" then
		if phase == "Warning" then
			local waiting = myItemsToRestore()
			-- it runs at night (Config when = "night"): the shops are closed, nothing else to do but restore
			return if waiting > 0 then `{plural(waiting, "item")} to restore · no customers tonight!` else "Open a box: you need dirty items!"
		end
		return `Your points: {myScore} · restore in peace!`
	elseif def.kind == "Guess" then
		if phase == "Warning" then
			return "Guess what items sell for · from anywhere!"
		end
		local round = tonumber(workspace:GetAttribute("EventRound")) or 1
		return `Round {round}/{def.rounds} · your points: {myScore}`
	elseif def.kind == "Stars" then
		if phase == "Warning" then
			return "Stars will fall around town · run through them!"
		end
		local charmCount = tonumber(player:GetAttribute("GoldenCharms")) or 0
		return `Stars: {myScore} · golden charms: {charmCount}`
	elseif def.kind == "Cashier" then
		if phase == "Warning" then
			local empty = myEmptySlots()
			return if empty > 0 then `{plural(empty, "empty slot")} · fill up, then man the till!` else "Shelves full · get ready at the till!"
		elseif phase == "Active" then
			return `Your points: {myScore} · fast right change = 3!`
		end
		return "Serve the ones in line!"
	elseif def.kind == "Lucky" then
		if phase == "Warning" then
			return if player:GetAttribute("DeliveriesLocked") == true then "Delivery spot full: open your boxes first!" else "Rare+ x2 soon · head to the Warehouse!"
		end
		return `Rare+ x{def.rareMult or 2} at the Warehouse · your finds: {myScore}`
	elseif def.kind == "Critic" then -- Don Kritiko (CriticService publishes CriticShopName: the shop he is in now)
		if phase == "Warning" then
			local pedestals = myFilledPedestals()
			return if pedestals > 0 then `Polish your pedestals! {plural(pedestals, "item")} on show` else "Put your best items on your pedestals!"
		end
		local at = workspace:GetAttribute("CriticShopName")
		if type(at) == "string" and at ~= "" then
			return if at == player.DisplayName then "🎩 He is in YOUR shop now! Go greet him!" else `🎩 Visiting {at}'s shop`
		end
		return if myScore > 0 then `Your verdict: {string.rep("★", math.clamp(tonumber(player:GetAttribute("CriticStars")) or 0, 0, 5))}` else "On his way…"
	elseif def.kind == "LostBoxes" then
		if phase == "Warning" then
			return if player:GetAttribute("DeliveriesLocked") == true then "Delivery spot full: open your boxes!" else "Boxes soon around town · make room!"
		end
		local left = tonumber(workspace:GetAttribute("EventBoxesLeft")) or 0
		local coming = tonumber(workspace:GetAttribute("EventBoxesComing")) or 0
		if left > 0 and coming > 0 then
			return `{plural(left, "box", "boxes")} out · {coming} more coming!`
		elseif left > 0 then
			return `{plural(left, "box", "boxes")} left · follow the light beams!`
		elseif coming > 0 then
			return `Next box falling soon · {coming} to go!`
		end
		return "All boxes found!"
	elseif def.kind == "CrateRain" then -- admin event (docs/39)
		if player:GetAttribute("DeliveriesLocked") == true then
			return "Delivery spot full: open ALL your boxes!"
		elseif phase == "Warning" then
			return "Free crates soon, all over town!"
		elseif myScore >= def.maxPerPlayer then
			return `You got all {def.maxPerPlayer} of your crates!`
		end
		return `Yours: {myScore}/{def.maxPerPlayer} · {tonumber(workspace:GetAttribute("EventBoxesLeft")) or 0} out · follow the beams!`
	elseif def.kind == "Disco" then -- admin event (docs/39)
		if phase == "Warning" then
			return "Fill your shelves: items may turn Disco!"
		elseif myScore >= def.maxPerPlayer then
			return `{myScore} Disco items! Now come dance at the plaza`
		end
		return `Disco items: {myScore}/{def.maxPerPlayer} · keep items on show!`
	end
	return ""
end

local function updateRobberChip()
	if robberChip == nil then
		return
	end
	local untilAt = workspace:GetAttribute("RobberNightUntil")
	local show = type(untilAt) == "number" and workspace:GetServerTimeNow() < untilAt
	if show ~= robberChip.Frame.Visible then
		robberChip.Frame.Visible = show
		if show then
			playSound("robberAlert")
			log("robber night heads-up shown")
		end
	end
end

local function updateBanner()
	updateRobberChip()
	if chip == nil then
		return
	end
	local frame: any = chip.Frame
	local phase = workspace:GetAttribute("EventPhase")
	local eventId = workspace:GetAttribute("EventId")
	local def = type(eventId) == "string" and Events.List[eventId] or nil
	if phase == nil then
		-- an event is COMING (from the heads-up): the chip counts down to it and offers the info card
		local nextId = workspace:GetAttribute("EventNextId")
		local nextAt = workspace:GetAttribute("EventNextAt")
		local nextDef = type(nextId) == "string" and Events.List[nextId] or nil
		local leftNext = if type(nextAt) == "number" then nextAt - workspace:GetServerTimeNow() else 0
		if nextDef and leftNext > 0 then
			chip.SetTexts(`{nextDef.icon} {string.upper(nextDef.name)} IN {formatTime(leftNext)}`, "Tap to see how to prepare")
			if shownPhase ~= "Coming" then
				shownPhase = "Coming"
				frame.Visible = true
			end
			return
		end
	end
	if phase == nil or def == nil then
		frame.Visible = false
		shownPhase = nil
		return
	end
	local endsAt = workspace:GetAttribute("EventPhaseEndsAt")
	local left = if type(endsAt) == "number" then endsAt - workspace:GetServerTimeNow() else 0
	local hot = workspace:GetAttribute("EventHotCategory")
	local vip = workspace:GetAttribute("EventVip") == true and def.vipName ~= nil
	local name = string.upper(if vip then def.vipName else def.name)
	local top = if phase == "Warning" then `{if vip then "⭐" else def.icon} {name} IN {formatTime(left)}`
		elseif phase == "Active" then `{def.icon} {name}! {formatTime(left)} LEFT`
		else `LAST ORDERS {formatTime(left)}`
	chip.SetTexts(top, chipLine(def, phase, hot))
	if shownPhase ~= phase then
		shownPhase = phase
		frame.Visible = true
		-- a little pop so the change is noticed (UIScale, so the row's layout isn't disturbed)
		local pop = frame:FindFirstChild("Pop") or make("UIScale", { Name = "Pop" }, frame)
		pop.Scale = 1.25
		TweenService:Create(pop, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
		if phase == "Warning" or phase == "Active" then
			playSound("reveal")
		end
		log("phase", phase, eventId, hot)
	end
end

-- ===== Event info card (what it is, how to prepare, what to do, the reward) =====

local infoMode: string? = nil -- the card on show: "coming" | "on" | "robber"
local infoEventId: string? = nil
local infoSignature = "" -- VIP / hot category it was drawn with (redrawn quietly when they arrive)
local lastComingKey: string? = nil
local lastOnKey: string? = nil
local lastRobberKey: number? = nil
local comingShownFor: string? = nil
local comingShownAt = 0

local function xpLine(): string?
	local xp = Economy.EventXp
	if type(xp) ~= "table" or #xp == 0 then
		return nil
	end
	return `Top 3: {table.concat(xp, " / ")} XP · taking part: {Economy.EventXpTakingPart or 0} XP`
end

-- When `eventId` becomes Active (server time), while it is coming.
local function comingTarget(eventId: string): number?
	if workspace:GetAttribute("EventPhase") == "Warning" and workspace:GetAttribute("EventId") == eventId then
		return workspace:GetAttribute("EventPhaseEndsAt")
	end
	if workspace:GetAttribute("EventNextId") == eventId then
		return workspace:GetAttribute("EventNextAt")
	end
	return nil
end

-- The countdown pill: its text, and whether it is the last seconds (coral + pulsing).
local URGENT_SECONDS = 10
local function infoStatus(mode: string, eventId: string): (string, boolean)
	local now = workspace:GetServerTimeNow()
	if mode == "robber" then
		return "TONIGHT, AFTER CLOSING", false
	elseif mode == "coming" then
		local at = comingTarget(eventId)
		if type(at) == "number" and at > now then
			return `STARTS IN {formatTime(at - now)}`, at - now <= URGENT_SECONDS
		end
		return "STARTING NOW!", true
	end
	local endsAt = workspace:GetAttribute("EventPhaseEndsAt")
	local left = if type(endsAt) == "number" then endsAt - now else 0
	local phase = workspace:GetAttribute("EventPhase")
	if phase == "LastOrders" then
		return `LAST ORDERS · {formatTime(left)}`, true
	elseif phase == "Active" then
		return `IT'S ON! · {formatTime(left)} LEFT`, left <= URGENT_SECONDS
	end
	return "IT'S ON!", false
end

local ROBBER_ACCENT = Color3.fromRGB(112, 82, 190)

local function signatureFor(eventId: string?): string
	if eventId == nil or workspace:GetAttribute("EventId") ~= eventId then
		return ""
	end
	return `{tostring(workspace:GetAttribute("EventVip"))}|{tostring(workspace:GetAttribute("EventHotCategory"))}`
end

-- Shows the card. mode "coming" = prepare + what to do; "on" = what to do now; "robber" = the robber-night card.
function showInfo(mode: string, eventId: string, pop: boolean)
	if gui == nil then
		return
	end
	local def = Events.List[eventId]
	local isEvent = workspace:GetAttribute("EventId") == eventId
	local vip = def ~= nil and def.kind == "Rush" and isEvent and workspace:GetAttribute("EventVip") == true and def.vipName ~= nil
	local aboutKey = if mode == "robber" then "RobberNight" elseif vip then "RushHourVip" else eventId
	local about = Events.About and Events.About[aboutKey]
	if about == nil or (def == nil and mode ~= "robber") then
		return
	end
	local extra = nil
	local hot = workspace:GetAttribute("EventHotCategory")
	if def and def.kind == "Rush" and not vip and isEvent and type(hot) == "string" then
		extra = `{HOT_ICON[hot] or "🔥"} {hot} is the hot category: +{math.floor((def.hotBonus or 0) * 100 + 0.5)}%!`
	end
	local sections = if mode == "on"
		then { { title = "WHAT TO DO NOW", lines = about.todo or {} } }
		else { { title = "HOW TO PREPARE", lines = about.prepare or {} }, { title = "WHAT TO DO", lines = about.todo or {} } }
	local reward = about.reward
	local xp = if about.noXp then nil else xpLine()
	if xp then
		reward = if reward then `{reward}\n⭐ {xp}` else xp
	end
	local opensInventory = def ~= nil and (def.kind == "Rush" or def.kind == "Contest" or def.kind == "Cashier")
	local inventory = others.InventoryController
	infoMode, infoEventId, infoSignature = mode, eventId, signatureFor(eventId)
	local statusText, urgent = infoStatus(mode, eventId)
	local mood = def and Events.Moods[def.mood]
	EventInfoCard.Show(gui, {
		icon = if mode == "robber" then "🌙" elseif vip then "⭐" else def.icon,
		name = if mode == "robber" then "ROBBER NIGHT" elseif vip then string.upper(def.vipName) else string.upper(def.name),
		status = statusText,
		urgent = urgent,
		accent = if mode == "robber" then ROBBER_ACCENT elseif mood then mood.color else nil,
		tagline = about.tagline,
		extra = extra,
		sections = sections,
		reward = reward,
		actionText = if opensInventory and inventory and inventory.Open then "📦 Open Inventory" else nil,
		onAction = if opensInventory and inventory and inventory.Open then function()
			playSound("click")
			inventory.Open()
		end else nil,
		onClose = function()
			playSound("click")
		end,
		closeSeconds = Events.InfoCardSeconds,
		pop = pop,
	})
	-- the card sits where the toasts are: they step aside until it closes (and the heads-up toast is not repeated)
	local card = gui:FindFirstChild("EventInfo")
	if card then
		NotificationDock.YieldTo(card, "event", Events.InfoCardSeconds) -- a last-orders plate waits at most this long
	end
	log("info card", mode, eventId, if pop then "(pop)" else "(update)")
end

-- The chip was tapped: the card for what is on show now.
function openInfoFromChip()
	local phase = workspace:GetAttribute("EventPhase")
	local eventId = workspace:GetAttribute("EventId")
	if phase == nil then
		local nextId = workspace:GetAttribute("EventNextId")
		if type(nextId) == "string" then
			showInfo("coming", nextId, true)
		end
	elseif type(eventId) == "string" then
		showInfo(if phase == "Warning" then "coming" else "on", eventId, true)
	end
end

-- Not over the main menu (it would close before anyone saw it): wait until PLAY.
-- Not during the new-player intro either (docs/24): the card would cover the cutscene.
local function canAutoPop(): boolean
	local menu = others.MainMenuController
	local intro = ClientState.Get("intro")
	if type(intro) == "table" and intro.done == false then
		return false
	end
	return not (menu and menu.IsOpen and menu.IsOpen())
end

local function announcementsOn(): boolean
	return ClientState.Get("settings.announcements") ~= false
end

-- Decides when the card pops up by itself: once when an event is coming, once when it starts, once per robber night.
local function updateInfo()
	local now = workspace:GetServerTimeNow()
	local phase = workspace:GetAttribute("EventPhase")
	local eventId = workspace:GetAttribute("EventId")
	if EventInfoCard.IsOpen() and infoMode and infoEventId then
		if infoMode ~= "robber" and signatureFor(infoEventId) ~= infoSignature then
			showInfo(infoMode, infoEventId, false) -- the VIP / hot category arrived: redraw quietly
		else
			EventInfoCard.SetStatus(infoStatus(infoMode, infoEventId))
		end
	end
	if not canAutoPop() then
		return
	end
	local robberUntil = workspace:GetAttribute("RobberNightUntil")
	if type(robberUntil) == "number" and now < robberUntil and lastRobberKey ~= robberUntil then
		lastRobberKey = robberUntil
		if announcementsOn() then
			showInfo("robber", "RobberNight", true)
		end
	end
	if phase == nil then
		local nextId = workspace:GetAttribute("EventNextId")
		local nextAt = workspace:GetAttribute("EventNextAt")
		if type(nextId) == "string" and type(nextAt) == "number" and nextAt > now and Events.List[nextId] then
			local key = `coming:{nextId}:{math.floor(nextAt)}`
			if key ~= lastComingKey then
				lastComingKey = key
				comingShownFor, comingShownAt = nextId, now
				if announcementsOn() then
					showInfo("coming", nextId, true)
				end
			end
		elseif EventInfoCard.IsOpen() and infoMode ~= "robber" then
			EventInfoCard.Close() -- the event is over
		end
	elseif phase == "Warning" and type(eventId) == "string" then
		local key = `warn:{eventId}:{math.floor(tonumber(workspace:GetAttribute("EventPhaseEndsAt")) or 0)}`
		if key ~= lastComingKey then
			lastComingKey = key
			local sawComing = comingShownFor == eventId and now - comingShownAt < 600
			comingShownFor, comingShownAt = eventId, now
			if EventInfoCard.IsOpen() and infoMode == "coming" and infoEventId == eventId then
				showInfo("coming", eventId, false) -- same card, now with the hot category / VIP
			elseif not sawComing and announcementsOn() then
				showInfo("coming", eventId, true) -- no heads-up seen (joined late, or a short day): show it now
			end
		end
	elseif phase == "Active" and type(eventId) == "string" then
		local key = `on:{eventId}:{math.floor(tonumber(workspace:GetAttribute("EventPhaseEndsAt")) or 0)}`
		if key ~= lastOnKey then
			lastOnKey = key
			local def = Events.List[eventId]
			-- Guess the Price has its own window under the top row: no card over it (the coming card explained it)
			if def and def.kind ~= "Guess" and announcementsOn() then
				showInfo("on", eventId, true)
			elseif EventInfoCard.IsOpen() and infoMode == "coming" then
				EventInfoCard.Close()
			end
		end
	end
end

-- ===== The Top 3 card =====

local function closeCard()
	if card then
		card:Destroy()
		card = nil
	end
end

-- "$1,240 · 9 served" / "1,240 pts · 3 items" / "2 boxes": how this event's card shows a score and a count (Config results).
local function formatResult(def, score: number, count: number): string
	local results = (def and def.results) or { score = "cash", count = "served" }
	local scoreText = if results.score == "cash" then UiTheme.formatCash(score)
		elseif results.score == "points" then `{string.sub(UiTheme.formatCash(score), 2)} pts`
		elseif results.score == "boxes" then plural(score, "box", "boxes")
		elseif results.score == "rares" then plural(score, "Rare+ find")
		elseif results.score == "stars" then plural(score, "star")
		elseif results.score == "discos" then plural(score, "Disco item")
		else tostring(score)
	if results.count == "served" then
		return `{scoreText} · {count} served`
	elseif results.count == "items" then
		return `{scoreText} · {plural(count, "item")}`
	elseif results.count == "crates" then
		return `{scoreText} · {plural(count, "crate")}`
	elseif results.count == "rounds" then
		return `{scoreText} · {plural(count, "round")} won`
	elseif results.count == "★" then -- Don Kritiko: his stars for the shop
		return `{string.rep("★", math.clamp(count, 0, 5))} · {scoreText}`
	end
	return scoreText
end

local function resultRow(parent: Instance, y: number, medal: string, name: string, resultText: string, userId: number?, highlight: boolean)
	local row = make("Frame", {
		Name = "Row", Position = UDim2.fromOffset(16, y), Size = UDim2.new(1, -32, 0, 46),
		BackgroundColor3 = if highlight then C.walnutLight else C.walnut, BackgroundTransparency = 0.1, BorderSizePixel = 0,
	}, parent)
	corner(row, 8)
	HudKit.Label(row, { Text = medal, TextSize = 24, Position = UDim2.fromOffset(4, 0), Size = UDim2.fromOffset(36, 46) })
	local avatar = make("ImageLabel", {
		Position = UDim2.fromOffset(42, 5), Size = UDim2.fromOffset(36, 36), BackgroundColor3 = C.ink, BorderSizePixel = 0,
	}, row) :: ImageLabel
	corner(avatar, 18)
	if userId and userId > 0 then
		task.spawn(function()
			local ok, image = pcall(function()
				return Players:GetUserThumbnailAsync(userId, Enum.ThumbnailType.HeadShot, Enum.ThumbnailSize.Size48x48)
			end)
			if ok and avatar.Parent then
				avatar.Image = image
			end
		end)
	end
	HudKit.Label(row, {
		Text = name, FontFace = Skin.FONT_TEXT, TextSize = 17, TextXAlignment = Enum.TextXAlignment.Left,
		Position = UDim2.fromOffset(86, 0), Size = UDim2.new(1, -230, 1, 0), TextTruncate = Enum.TextTruncate.AtEnd,
	})
	HudKit.Label(row, {
		Text = resultText, FontFace = Skin.FONT_NUMBER, TextSize = 17, TextColor3 = C.money,
		TextXAlignment = Enum.TextXAlignment.Right, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -10, 0, 0), Size = UDim2.fromOffset(150, 46),
	})
end

local function showCard(results)
	if gui == nil or type(results) ~= "table" then
		return
	end
	closeCard()
	local top = if type(results.top) == "table" then results.top else {}
	local you = if type(results.you) == "table" then results.you else nil
	local frame = panel(gui, {
		Name = "Results", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(400, 330),
	})
	card = frame
	HudKit.Label(frame, {
		Text = `🏆 {string.upper(tostring(results.name or "Event"))} RESULTS`, FontFace = Skin.FONT_TITLE, TextSize = 26, TextColor3 = C.gold,
		Position = UDim2.fromOffset(0, 10), Size = UDim2.new(1, 0, 0, 32),
	})
	local hot = results.hotCategory
	HudKit.Label(frame, {
		Text = if type(hot) == "string" then `🔥 Hot today: {HOT_ICON[hot] or ""} {hot}` else "",
		TextSize = 14, TextColor3 = C.textDim, Position = UDim2.fromOffset(0, 42), Size = UDim2.new(1, 0, 0, 18),
	})
	local def = type(results.eventId) == "string" and Events.List[results.eventId] or nil
	local kind = def and def.kind
	local y = 68
	if #top == 0 then
		HudKit.Label(frame, {
			Text = if kind == "Contest" then "Nobody restored anything this time.\nNext contest, have dirty items ready!"
				elseif kind == "LostBoxes" then "Nobody found a lost box this time.\nNext time, follow the light beams!"
				elseif kind == "CrateRain" then "Nobody grabbed a crate this time.\nNext time, follow the light beams!"
				elseif kind == "Disco" then "No item turned Disco this time.\nNext time, fill your shelves!"
				elseif kind == "Cashier" then "Nobody served at the till this time.\nNext time, be ready at the counter!"
				elseif kind == "Lucky" then "Nobody bought a lucky crate this time.\nNext time, head to the Warehouse!"
				elseif kind == "Guess" then "Nobody made a guess this time.\nNext time, type a price!"
				elseif kind == "Stars" then "Nobody caught a star this time.\nNext time, run through them!"
				else "Nobody served a customer this time.\nNext rush, fill your shelves!",
			TextSize = 17, TextWrapped = true, Position = UDim2.fromOffset(20, y), Size = UDim2.new(1, -40, 0, 150),
		})
	end
	for i, row in top do
		if i > Events.TopCount then
			break
		end
		local isMe = row.userId == player.UserId
		local text = formatResult(def, tonumber(row.score) or 0, tonumber(row.count) or 0)
		resultRow(frame, y, MEDALS[i] or `#{i}`, tostring(row.name), text, tonumber(row.userId), isMe)
		y += 52
	end
	-- my own row: always, so everyone sees how they did
	make("Frame", { Position = UDim2.fromOffset(16, 230), Size = UDim2.new(1, -32, 0, 2), BackgroundColor3 = C.edge, BackgroundTransparency = 0.6, BorderSizePixel = 0 }, frame)
	local nothing = if kind == "Contest" then "You didn't restore anything this time."
		elseif kind == "LostBoxes" then "You didn't find a box this time."
		elseif kind == "CrateRain" then "You didn't grab a crate this time."
		elseif kind == "Disco" then "None of your items turned Disco this time."
		elseif kind == "Lucky" then "You didn't buy a lucky crate this time."
		elseif kind == "Guess" then "You didn't guess this time."
		elseif kind == "Stars" then "You didn't catch a star this time."
		else "You didn't serve anyone this time."
	HudKit.Label(frame, {
		Text = if you then `You: #{you.rank} · {formatResult(def, tonumber(you.score) or 0, tonumber(you.count) or 0)}` .. (if (tonumber(you.xp) or 0) > 0 then " · +" .. tostring(you.xp) .. " XP" else "") else nothing,
		FontFace = Skin.FONT_TEXT, TextSize = 17, TextColor3 = if you then C.good else C.textDim,
		Position = UDim2.fromOffset(0, 238), Size = UDim2.new(1, 0, 0, 24),
	})
	local ok = make("TextButton", {
		Name = "Ok", Text = "Nice!", FontFace = Skin.FONT_TITLE, TextSize = 20, TextColor3 = C.ink, AutoButtonColor = true,
		AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 272), Size = UDim2.fromOffset(150, 42),
		BackgroundColor3 = C.gold, BorderSizePixel = 0,
	}, frame) :: TextButton
	corner(ok, 10)
	ok.Activated:Connect(function()
		playSound("click")
		closeCard()
	end)
	playSound("levelUp")
	task.delay(Events.CardSeconds, function()
		if card == frame then
			closeCard()
		end
	end)
	log("results card:", #top, "ranked")
end

-- ===== Guess the Price window =====
-- Shows the round's item (icon, name, stars, Golden), a price box and a Guess button (RequestGuessPrice). One guess per
-- round (the server checks); after the round it shows the answer and the closest guess. "–" hides it; the chip brings it back.

local guessUi: { [string]: any } = {}
local guessHidden = false
local guessedRound: number? = nil

local function starText(n: number): string
	return string.rep("★", n) .. string.rep("☆", 3 - n)
end

local function sendGuess()
	local box = guessUi.Box :: TextBox
	local amount = tonumber(box.Text)
	local round = tonumber(workspace:GetAttribute("EventRound"))
	if amount == nil or round == nil or guessedRound == round or workspace:GetAttribute("EventRoundAnswer") ~= nil then
		return
	end
	guessedRound = round
	playSound("click")
	Remotes.RequestGuessPrice:FireServer(math.floor(amount))
	guessUi.Status.Text = `Locked in: {UiTheme.formatCash(math.floor(amount))} · wait for the answer!`
end

local function buildGuess(parent: ScreenGui)
	local frame = panel(parent, {
		Name = "GuessThePrice", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 150), -- under the top row and the toasts (they show the round answer)
		Size = UDim2.fromOffset(360, 176), Visible = false,
	})
	guessUi.Frame = frame
	guessUi.Icon = make("ImageLabel", {
		Position = UDim2.fromOffset(12, 12), Size = UDim2.fromOffset(84, 84), BackgroundColor3 = C.walnut, BorderSizePixel = 0,
		ScaleType = Enum.ScaleType.Fit,
	}, frame)
	corner(guessUi.Icon, 10)
	guessUi.Round = HudKit.Label(frame, {
		FontFace = Skin.FONT_TEXT, TextSize = 13, TextColor3 = C.gold, TextXAlignment = Enum.TextXAlignment.Left,
		Position = UDim2.fromOffset(108, 10), Size = UDim2.new(1, -150, 0, 18),
	})
	guessUi.Name = HudKit.Label(frame, {
		FontFace = Skin.FONT_TITLE, TextSize = 21, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd,
		Position = UDim2.fromOffset(108, 28), Size = UDim2.new(1, -120, 0, 26),
	})
	guessUi.Stars = HudKit.Label(frame, {
		FontFace = Skin.FONT_TEXT, TextSize = 17, TextColor3 = C.gold, TextXAlignment = Enum.TextXAlignment.Left,
		Position = UDim2.fromOffset(108, 56), Size = UDim2.new(1, -120, 0, 22),
	})
	local hide = make("TextButton", {
		Text = "–", FontFace = Skin.FONT_TITLE, TextSize = 22, TextColor3 = C.cream, BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -6, 0, 4), Size = UDim2.fromOffset(32, 28),
	}, frame) :: TextButton
	hide.Activated:Connect(function()
		guessHidden = true
		frame.Visible = false
	end)
	local box = make("TextBox", {
		Name = "Price", Text = "", PlaceholderText = "Your price, e.g. 250", ClearTextOnFocus = false,
		FontFace = Skin.FONT_NUMBER, TextSize = 20, TextColor3 = C.ink, PlaceholderColor3 = Color3.fromRGB(140, 120, 100),
		BackgroundColor3 = C.cream, BorderSizePixel = 0, Position = UDim2.fromOffset(12, 104), Size = UDim2.new(1, -134, 0, 38),
	}, frame) :: TextBox
	corner(box, 8)
	box:GetPropertyChangedSignal("Text"):Connect(function()
		local digits = string.sub(string.gsub(box.Text, "%D", ""), 1, 7) -- whole dollars only
		if digits ~= box.Text then
			box.Text = digits
		end
	end)
	box.FocusLost:Connect(function(enter: boolean)
		if enter then
			sendGuess()
		end
	end)
	guessUi.Box = box
	local go = make("TextButton", {
		Name = "Guess", Text = "Guess!", FontFace = Skin.FONT_TITLE, TextSize = 19, TextColor3 = C.ink, AutoButtonColor = true,
		BackgroundColor3 = C.gold, BorderSizePixel = 0, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -12, 0, 104),
		Size = UDim2.fromOffset(110, 38),
	}, frame) :: TextButton
	corner(go, 8)
	go.Activated:Connect(sendGuess)
	guessUi.Go = go
	guessUi.Status = HudKit.Label(frame, {
		FontFace = Skin.FONT_TEXT, TextSize = 15, TextWrapped = true,
		Position = UDim2.fromOffset(12, 146), Size = UDim2.new(1, -24, 0, 24),
	})
end

local function updateGuess(def)
	local frame = guessUi.Frame
	if frame == nil then
		return
	end
	local itemId = workspace:GetAttribute("EventRoundItem")
	local active = def ~= nil and def.kind == "Guess" and workspace:GetAttribute("EventPhase") == "Active" and type(itemId) == "string"
	if not active then
		frame.Visible = false
		guessHidden = false
		return
	end
	frame.Visible = not guessHidden
	local round = tonumber(workspace:GetAttribute("EventRound")) or 1
	local endsAt = tonumber(workspace:GetAttribute("EventRoundEndsAt")) or 0
	local left = endsAt - workspace:GetServerTimeNow()
	local answer = workspace:GetAttribute("EventRoundAnswer")
	local item = Items[itemId]
	local golden = workspace:GetAttribute("EventRoundGolden") == true
	guessUi.Icon.Image = ItemIcons[itemId] or ItemIcons.Unknown or ""
	guessUi.Name.Text = (if golden then "✨ Golden " else "") .. (if item then item.name else itemId)
	guessUi.Stars.Text = `{starText(tonumber(workspace:GetAttribute("EventRoundStars")) or 1)}  · restored`
	if answer ~= nil then
		guessUi.Round.Text = `ROUND {round}/{def.rounds} · ANSWER`
		local winner = workspace:GetAttribute("EventRoundWinner")
		guessUi.Status.Text = `It was {UiTheme.formatCash(tonumber(answer) or 0)}!` .. (if type(winner) == "string" then ` Closest: {winner}` else " Nobody guessed.")
		guessUi.Go.Visible = false
		guessUi.Box.Visible = false
	else
		guessUi.Round.Text = `ROUND {round}/{def.rounds} · {formatTime(left)} TO GUESS`
		local guessed = guessedRound == round
		guessUi.Go.Visible = not guessed
		guessUi.Box.Visible = not guessed
		if not guessed then
			guessUi.Status.Text = "How much does it sell for?"
			if guessUi.lastRound ~= round then
				guessUi.Box.Text = "" -- a fresh box for every round
			end
		end
	end
	guessUi.lastRound = round
end

-- ===== Lifecycle =====

-- ===== The event glow (Sean 2026-11-29): a soft light round the screen edges while an event is on =====
-- Four gradient strips (top, bottom, left, right) in the event mood's colour (Config/Events.Moods), fading towards the middle so the
-- screen stays clear. It pulses when the event starts (with the "eventStart" jingle) and again at last orders, then rests faint.
-- Reduce effects: faint and still. Never takes input (its own ScreenGui, nothing Active).
local glowGui: ScreenGui? = nil
local glowStrips: { Frame } = {}
local glowMood: string? = nil
local glowPhase: string? = nil
local warnedKey: string? = nil -- the warning we already chimed for (event id + its end time)
local glowTween: Tween? = nil
local glowLevel = Instance.new("NumberValue") -- 1 = invisible; tweened, then copied to every strip
glowLevel.Value = 1

local function buildGlow(playerGui: Instance)
	local screen = make("ScreenGui", {
		Name = "EventGlow", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = -1, Enabled = false, -- behind the HUD (it tinted the buttons)
	}, playerGui) :: ScreenGui
	glowGui = screen
	local THICK = 0.22 -- of the screen (was 0.16: too thin to notice)
	local strips = {
		{ pos = UDim2.fromScale(0, 0), size = UDim2.fromScale(1, THICK), rotation = 90 }, -- top: bright at the top edge
		{ pos = UDim2.fromScale(0, 1 - THICK), size = UDim2.fromScale(1, THICK), rotation = -90 }, -- bottom
		{ pos = UDim2.fromScale(0, 0), size = UDim2.fromScale(THICK * 0.6, 1), rotation = 0 }, -- left
		{ pos = UDim2.fromScale(1 - THICK * 0.6, 0), size = UDim2.fromScale(THICK * 0.6, 1), rotation = 180 }, -- right
	}
	for i, s in strips do
		local frame = make("Frame", { Name = "Edge" .. i, Position = s.pos, Size = s.size, BorderSizePixel = 0, BackgroundTransparency = 0, Active = false }, screen) :: Frame
		make("UIGradient", {
			Rotation = s.rotation,
			Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.6, 0.75), NumberSequenceKeypoint.new(1, 1) }),
		}, frame)
		table.insert(glowStrips, frame)
	end
	glowLevel.Changed:Connect(function(value)
		for _, strip in glowStrips do
			strip.BackgroundTransparency = value
		end
		screen.Enabled = value < 0.99
	end)
end

local function glowTo(target: number, seconds: number, repeats: number?)
	if glowTween then
		glowTween:Cancel()
	end
	local info = if repeats
		then TweenInfo.new(seconds, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, repeats, true)
		else TweenInfo.new(seconds, Enum.EasingStyle.Sine, Enum.EasingDirection.Out)
	glowTween = TweenService:Create(glowLevel, info, { Value = target })
	glowTween:Play()
end

-- Called on every event change: start / last orders pulse, rest, or fade out.
local function updateGlow()
	if glowGui == nil then
		return
	end
	local phase = workspace:GetAttribute("EventPhase")
	local eventId = workspace:GetAttribute("EventId")
	-- the warning chip appears (about a minute before the start): a chime too, for players who miss the chip (Sean 2026-11-29)
	if phase == "Warning" then
		local key = tostring(eventId) .. ":" .. tostring(workspace:GetAttribute("EventPhaseEndsAt"))
		if key ~= warnedKey then
			warnedKey = key
			playSound("eventWarning")
		end
	end
	local def = type(eventId) == "string" and Events.List[eventId] or nil
	local mood = def and def.mood and Events.Moods[def.mood] and def.mood or nil
	local on = mood ~= nil and (phase == "Active" or phase == "LastOrders")
	if not on then
		if glowMood ~= nil then
			glowTo(1, 1.5) -- the event is over: fade away
		end
		glowMood, glowPhase = nil, nil
		return
	end
	local color = Events.Moods[mood].color
	for _, strip in glowStrips do
		strip.BackgroundColor3 = color
	end
	if phase == glowPhase and mood == glowMood then
		return
	end
	local calm = ClientState.Get("settings.reduceEffects") == true
	local idle, pulse = Events.GlowTransparency.idle, Events.GlowTransparency.pulse
	local starting = glowMood == nil
	glowMood, glowPhase = mood, phase
	if starting then
		playSound("eventStart")
	end
	if calm then
		glowTo(math.min(idle + 0.2, 0.95), 1)
		return
	end
	-- fade in, pulse a few times (start, last orders) between resting and bright, never fully gone, then settle on the resting glow
	if glowLevel.Value > idle then
		glowLevel.Value = idle
	end
	glowTo(pulse, 0.6, 4)
	task.delay(0.6 * 5 + 0.1, function()
		if glowMood == mood and glowPhase == phase then
			glowTo(idle, 1.2)
		end
	end)
end

function EventBannerController.Init(controllers)
	others = controllers
end

function EventBannerController.Start()
	local screen = make("ScreenGui", {
		Name = "EventBanner", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 8, -- over the HUD, under windows (10-20)
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	}, player:WaitForChild("PlayerGui")) :: ScreenGui
	gui = screen
	local scale = make("UIScale", {}, screen) :: UIScale
	local function fit()
		local camera = workspace.CurrentCamera
		local size = if camera then camera.ViewportSize else Vector2.new(1280, DESIGN_HEIGHT)
		-- phones are short: scale by height, but never so big that the card is wider than the screen
		scale.Scale = math.clamp(math.min(size.Y / DESIGN_HEIGHT, size.X / 480), 0.85, 1.2) -- never below 0.85: phones held sideways are only ~400 px tall
	end
	fit()
	if workspace.CurrentCamera then
		workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(fit)
	end
	buildGuess(screen)
	buildGlow(player:WaitForChild("PlayerGui"))
	-- the chip, then the Guess the Price window (it needs the current event's config)
	local function refresh()
		updateBanner()
		updateGlow()
		local eventId = workspace:GetAttribute("EventId")
		updateGuess(if type(eventId) == "string" then Events.List[eventId] else nil)
		-- deferred: the server sets several attributes in one go; let them all land before deciding on a card
		task.defer(updateInfo)
	end
	for _, name in {
		"EventPhase", "EventId", "EventPhaseEndsAt", "EventHotCategory", "RobberNightUntil", "EventVip",
		"EventRound", "EventRoundItem", "EventRoundAnswer", "EventNextId", "EventNextAt",
	} do
		workspace:GetAttributeChangedSignal(name):Connect(refresh)
	end
	task.spawn(function()
		buildChip() -- waits for the HUD's top row (HudLayoutController builds it)
		refresh()
		-- Guess the Price: tapping the chip brings the hidden window back
		if chip then
			chip.Frame.Activated:Connect(function()
				local eventId = workspace:GetAttribute("EventId")
				local def = type(eventId) == "string" and Events.List[eventId] or nil
				if def and def.kind == "Guess" and workspace:GetAttribute("EventPhase") == "Active" then
					guessHidden = false
					refresh()
				end
			end)
		end
	end)
	-- the countdown: twice a second is enough (and nothing runs when there is no event)
	task.spawn(function()
		while true do
			if workspace:GetAttribute("EventPhase") ~= nil or workspace:GetAttribute("EventNextId") ~= nil then
				refresh() -- an event is on, or coming (its countdown chip / card)
			else
				updateRobberChip() -- it hides itself when its time is up
				updateInfo() -- robber-night card, a card waiting for the main menu to close
			end
			task.wait(0.5)
		end
	end)
	refresh()
	Remotes.EventEnded.OnClientEvent:Connect(showCard)
	log("ready")
end

return EventBannerController

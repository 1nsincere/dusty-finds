-- PerksPanel.luau (StarterPlayerScripts.Client.PerksPanel)
-- Purpose: the things you OWN from passes and how you use them: rides (ride / put away), the pet (VIP: kind + colour),
-- the VIP aura style and title, the Music Box playlist, the Doorbell chime, and the always-on passes (Glow Pack, Big Storage).
-- The Inventory's "Items" tab draws the cards from Owned() and the options from Fill() (Sean, 2026-12-05; this replaced the
-- Collector's Corner "My Perks" tab, so there is one copy of these pickers).
-- Choices go through the same remotes as before (RequestSetVip, RequestSetShopSound, RideController -> RequestSetRide); the
-- server checks ownership and values. Nothing here decides what you own: it only reads ClientState.entitlements.
-- Boost potions (Sean 2026-12-08): every potion you hold is a card too ("Potion_Money", ...), with a DRINK button
-- (RequestDrinkPotion; the server checks you own one). Potions come from playtime rewards, never Robux.
-- Owner: Dev 3 (Sean). Depends on: ClientState, WindowKit, HudKit, Shared.Config (Monetization, Sounds, UiSkin, Potions), Shared.Remotes,
-- RideController + SoundController + CollectorsCornerController (passed in as `others`).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared:WaitForChild("Remotes"))
local Monetization = require(Shared:WaitForChild("Config"):WaitForChild("Monetization"))
local Sounds = require(Shared:WaitForChild("Config"):WaitForChild("Sounds"))
local Potions = require(Shared:WaitForChild("Config"):WaitForChild("Potions"))
local Skin = require(Shared:WaitForChild("Config"):WaitForChild("UiSkin"))
local ClientState = require(script.Parent:WaitForChild("ClientState"))
local WindowKit = require(script.Parent:WaitForChild("WindowKit"))
local HudKit = require(script.Parent:WaitForChild("HudKit"))

local PerksPanel = {}

local C = Skin.COLORS
local make = HudKit.make
local GOLD = C.gold
local RIDE_ORDER = { "RollerSkates", "Skateboard", "Hoverboard" } -- slowest first, like the Ride button
local POTION_PREFIX = "Potion_" -- Thing ids of potions: "Potion_Money", "Potion_Xp", "Potion_Super"

export type Thing = { id: string, name: string, icon: number?, emoji: string, tag: string? }

local function owns(passId: string): boolean
	local e = ClientState.Get("entitlements")
	return type(e) == "table" and e[passId] == true
end

local function vipChoice(field: string): string
	local vip = ClientState.Get("vip")
	return if type(vip) == "table" and type(vip[field]) == "string" then vip[field] else ""
end

local function shopSoundChoice(kind: string): string
	local picks = ClientState.Get("shopSounds")
	return if type(picks) == "table" and type(picks[kind]) == "string" then picks[kind] else ""
end

local function nameOf(list: { any }, id: string): string?
	for _, entry in list do
		if entry.id == id then
			return entry.name
		end
	end
	return nil
end

-- Everything I own that the Items tab shows, in a fixed order. `id` is the pass id, or Pet / Aura / Title for the VIP choices.
local function potionCount(kind: string): number
	local bag = ClientState.Get("potions")
	return if type(bag) == "table" then tonumber(bag[kind]) or 0 else 0
end

-- Seconds left on a boost: the server publishes when it ends (DF_Boost<Money|Xp>Ends, os.time()).
local function boostLeft(boostId: string): number
	local ends = game:GetService("Players").LocalPlayer:GetAttribute("DF_Boost" .. boostId .. "Ends")
	return if type(ends) == "number" then math.max(0, ends - workspace:GetServerTimeNow()) else 0
end

function PerksPanel.Owned(): { Thing }
	local out: { Thing } = {}
	-- potions first: the things you use up
	for _, kind in Potions.ORDER do
		local count = potionCount(kind)
		if count > 0 then
			local potion = Potions.Kinds[kind]
			-- the potion's own picture (the same art as its Robux product, Monetization.PASS_ICONS "Potion<Kind>"); emoji if none
			table.insert(out, { id = POTION_PREFIX .. kind, name = potion.name, icon = Monetization.PASS_ICONS["Potion" .. kind], emoji = potion.icon, tag = `POTION x{count}` })
		end
	end
	local function pass(id: string, emoji: string, tag: string?)
		local p = Monetization.BY_PASS[id]
		if p and owns(id) then
			table.insert(out, { id = id, name = p.name, icon = Monetization.PASS_ICONS[id], emoji = emoji, tag = tag })
		end
	end
	for _, id in RIDE_ORDER do
		pass(id, "🛹", "RIDE")
	end
	local vip = owns("VIP")
	if vip or owns("Companion") then
		local pet = if vip and vipChoice("pet") ~= "" then vipChoice("pet") else "Cat"
		table.insert(out, { id = "Pet", name = `My {nameOf(Monetization.VIP.Pets, pet) or "Pet"}`, icon = Monetization.PASS_ICONS.Companion, emoji = "🐾", tag = "PET" })
	end
	if vip then
		table.insert(out, { id = "Aura", name = "Aura Style", icon = Monetization.PASS_ICONS.VIP, emoji = "✨", tag = "VIP" })
		table.insert(out, { id = "Title", name = "VIP Title", icon = Monetization.PASS_ICONS.VIP, emoji = "🏷", tag = "VIP" })
	end
	pass("MusicBox", "🎵")
	pass("Doorbell", "🔔")
	pass("GlowPack", "✨", "ON")
	pass("BigStorage", "📦", "ON")
	return out
end

-- ===== Drawing =====

local function label(parent: Instance, props: { [string]: any }): TextLabel
	local maxText = props.MaxText or 14
	props.MaxText = nil
	props.BackgroundTransparency = 1
	props.TextScaled = true
	props.TextWrapped = true
	props.FontFace = props.FontFace or Skin.FONT_BODY
	props.TextColor3 = props.TextColor3 or C.cream
	props.ZIndex = props.ZIndex or 6
	local l = make("TextLabel", props, parent)
	make("UITextSizeConstraint", { MaxTextSize = maxText, MinTextSize = 8 }, l)
	return l
end

local lastClick = 0
local function button(parent: Instance, name: string, text: string, style: any, size: UDim2, onClick: (() -> ())?, textSize: number?): TextButton
	local b = make("TextButton", { Name = name, Text = text, Size = size, ZIndex = 6, AutoButtonColor = false }, parent) :: TextButton
	WindowKit.Chunky(b, style, textSize or 12, 9)
	if onClick then
		b.Activated:Connect(function()
			if os.clock() - lastClick < 0.35 then
				return -- no double taps
			end
			lastClick = os.clock()
			onClick()
		end)
	end
	return b
end

local function text(scroll: Instance, order: number, body: string, height: number, color: Color3?, font: Font?, size: number?)
	label(scroll, {
		Name = "Text", LayoutOrder = order, Text = body, FontFace = font or Skin.FONT_BODY, MaxText = size or 12, TextColor3 = color or C.cream,
		TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top, Size = UDim2.new(1, -6, 0, height),
	})
end

-- A titled block of option buttons, two per row. `current` gets a check and a white ring; options with a colour show it.
local function options(scroll: Instance, order: number, title: string, list: { any }, current: string, pick: (string, boolean) -> ())
	text(scroll, order, title, 16, GOLD, Skin.FONT_TITLE, 12)
	local grid = make("Frame", { Name = "Options", LayoutOrder = order + 1, BackgroundTransparency = 1, Size = UDim2.new(1, -6, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, ZIndex = 5 }, scroll)
	make("UIGridLayout", { CellSize = UDim2.new(0.5, -3, 0, 26), CellPadding = UDim2.fromOffset(6, 6), SortOrder = Enum.SortOrder.LayoutOrder }, grid)
	for i, option in list do
		local on = option.id == current
		local style = if option.color then { face = option.color, lip = option.color:Lerp(Color3.new(0, 0, 0), 0.38), text = C.ink }
			elseif on then WindowKit.BUTTON.Gold
			else WindowKit.BUTTON.Walnut
		local b = button(grid, "Opt_" .. (if option.id == "" then "None" else option.id), if on then "✓ " .. option.name else option.name, style, UDim2.new(), function()
			pick(option.id, on)
		end, 12)
		b.LayoutOrder = i
		if on then
			local face = b:FindFirstChild("DfFace")
			local stroke = face and face:FindFirstChildOfClass("UIStroke")
			if stroke then
				stroke.Color = Color3.new(1, 1, 1)
				stroke.Thickness = 3
			end
		end
	end
end

local function setVip(field: string)
	return function(id: string, on: boolean)
		Remotes.RequestSetVip:FireServer(field, if on then "" else id) -- tap the chosen one again to clear it
	end
end

local function withNormal(choices: { any }, normalName: string): { any }
	local out = { { id = "", name = normalName } }
	for _, entry in choices do
		table.insert(out, { id = entry.id, name = entry.name })
	end
	return out
end

-- Fills `scroll` (it needs a UIListLayout sorted by LayoutOrder) with how to use `thingId`. `redraw` is called a moment after
-- a ride changes (the ride attribute is not in ClientState). Returns false if the thing is not owned (any more).
function PerksPanel.Fill(scroll: Instance, thingId: string, others: any, redraw: () -> ()): boolean
	for _, child in scroll:GetChildren() do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
	local thing: Thing? = nil
	for _, t in PerksPanel.Owned() do
		if t.id == thingId then
			thing = t
		end
	end
	if thing == nil then
		return false
	end
	text(scroll, 1, thing.name, 22, C.cream, Skin.FONT_TITLE, 17)
	local pass = Monetization.BY_PASS[thingId]
	local rides = others and others.RideController
	local potionKind = if string.sub(thingId, 1, #POTION_PREFIX) == POTION_PREFIX then string.sub(thingId, #POTION_PREFIX + 1) else nil
	local potion = potionKind and Potions.Kinds[potionKind]

	if potion then
		text(scroll, 2, potion.text .. ".", 30, C.cream)
		-- one of each at a time (Sean 2026-12-09): the same potion waits until its boost ends; different potions add up
		text(scroll, 3, `You have {potionCount(potionKind :: string)}. One at a time: drink the next when this one ends. Different potions work together. It only runs while you play.`, 44, C.textDim)
		local running = {}
		for _, boostId in potion.boosts do
			local left = boostLeft(boostId)
			if left > 0 then
				local boost = Potions.Boosts[boostId]
				table.insert(running, `{boost.icon} {boost.label}: {math.ceil(left / 60)} min left`)
			end
		end
		if #running > 0 then
			text(scroll, 4, "Running now: " .. table.concat(running, " · "), 30, C.good, Skin.FONT_TITLE, 12)
		end
		local ownLeft = 0
		for _, boostId in potion.boosts do
			ownLeft = math.max(ownLeft, boostLeft(boostId))
		end
		local b = button(scroll, "DrinkButton", if ownLeft > 0 then `⏳ RUNNING · {math.ceil(ownLeft / 60)} MIN LEFT` else `{potion.icon} DRINK`,
			if ownLeft > 0 then WindowKit.BUTTON.Disabled else WindowKit.BUTTON.Gold, UDim2.new(1, -6, 0, 34), function()
				if ownLeft > 0 then
					return -- the server refuses it too ("running")
				end
				Remotes.RequestDrinkPotion:FireServer(potionKind)
				task.delay(0.4, redraw)
			end, 16)
		b.LayoutOrder = 5
	elseif pass and pass.ride then
		text(scroll, 2, `Speed {pass.ride.speed} (Sprint is 26). Also on the Ride button or Q.`, 30, C.textDim)
		local riding = rides ~= nil and rides.Current() == thingId
		local b = button(scroll, "RideButton", if riding then "PUT AWAY" else "🛹 RIDE", if riding then WindowKit.BUTTON.Walnut else WindowKit.BUTTON.Primary,
			UDim2.new(1, -6, 0, 34), function()
				if rides then
					rides.Choose(thingId)
					task.delay(0.4, redraw)
				end
			end, 16)
		b.LayoutOrder = 3
	elseif thingId == "Pet" then
		if owns("VIP") then
			options(scroll, 2, "PET  (tap it again to put it away)", Monetization.VIP.Pets, vipChoice("pet"), setVip("pet"))
			options(scroll, 4, "COLOUR", Monetization.VIP.PetColors, vipChoice("petColor"), setVip("petColor"))
		else
			text(scroll, 2, "Your Cat follows you around the market and your shop. Everyone can see it.", 44)
			text(scroll, 3, "VIP lets you pick a Bunny or a Pup and give it a colour.", 32, C.textDim)
		end
	elseif thingId == "Aura" then
		options(scroll, 2, "AURA STYLE  (its strength is still earned)", Monetization.VIP.AuraStyles, vipChoice("auraStyle"), setVip("auraStyle"))
	elseif thingId == "Title" then
		local titles = {}
		for _, t in Monetization.VIP.Titles do
			table.insert(titles, { id = t, name = t })
		end
		options(scroll, 2, "TITLE ABOVE YOUR HEAD", titles, vipChoice("title"), setVip("title"))
	elseif thingId == "MusicBox" then
		options(scroll, 2, "SHOP MUSIC  (everyone inside hears it)", withNormal(Sounds.MUSIC_BOX, "Normal"), shopSoundChoice("music"), function(id, on)
			if not on then
				Remotes.RequestSetShopSound:FireServer("music", id)
			end
		end)
	elseif thingId == "Doorbell" then
		options(scroll, 2, "DOORBELL  (tap one to hear it)", withNormal(Sounds.DOORBELLS, "Classic"), shopSoundChoice("doorbell"), function(id, on)
			local sound = others and others.SoundController
			if sound then
				sound.Play(if id == "" then "doorbell" else "bell_" .. id)
			end
			if not on then
				Remotes.RequestSetShopSound:FireServer("doorbell", id)
			end
		end)
	elseif pass then
		text(scroll, 2, "✓ Always on", 18, C.good, Skin.FONT_TITLE, 14)
		text(scroll, 3, pass.blurb, 60, C.textDim)
	end
	return true
end

return PerksPanel

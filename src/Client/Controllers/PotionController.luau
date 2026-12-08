-- PotionController.luau (StarterPlayerScripts.Client.Controllers.PotionController)
-- Purpose: shows running potion boosts as chips in the HUD's top row (next to Day and Invite a Friend): "💰 MONEY BOOST
-- +50% sales · 7:42" and "⚡ XP BOOST 2x XP · 3:10", counting down, gone when the boost ends. Tapping a chip opens
-- Inventory -> Items (where potions are drunk, PlaytimeController.OpenPotions). Sean 2026-12-08 (Ace OK).
-- Owner: Dev 3 (Sean). Depends on: Config.Potions, HudKit.Chip, HudTop.TopChips (HudLayoutController), the Player
-- attributes DF_BoostMoneyEnds / DF_BoostXpEnds (PotionService: the os.time() each boost ends), PlaytimeController.OpenPotions.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Potions = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Potions"))
local HudKit = require(script.Parent.Parent:WaitForChild("HudKit"))

local PotionController = {}
local DEBUG = game:GetService("RunService"):IsStudio() -- logs only in Studio, silent in the live game

local player = Players.LocalPlayer
local others: { [string]: any } = {}
local chips: { [string]: { [string]: any } } = {} -- [boostId] = HudKit.Chip result

local function log(...)
	if DEBUG then
		print("[PotionController]", ...)
	end
end

local function clock(seconds: number): string
	local s = math.max(0, math.ceil(seconds))
	return string.format("%d:%02d", s // 60, s % 60)
end

local function secondsLeft(boostId: string): number
	local ends = player:GetAttribute("DF_Boost" .. boostId .. "Ends")
	if type(ends) ~= "number" then
		return 0
	end
	return ends - workspace:GetServerTimeNow()
end

local function buildChips(row: Instance)
	for i, boostId in Potions.BOOST_ORDER do
		local boost = Potions.Boosts[boostId]
		local chip = HudKit.Chip(row, {
			name = "Boost" .. boostId, art = boost.art, sub = `{boost.icon} {string.upper(boostId)} BOOST`, title = boost.label,
			color = boost.color:Lerp(Color3.fromRGB(40, 28, 20), 0.55), clickable = true,
		})
		local frame: any = chip.Frame
		frame.LayoutOrder = 10 + i -- after Day (1) and Invite (2)
		frame.Visible = false
		frame.Activated:Connect(function()
			local playtime = others.PlaytimeController
			if playtime and playtime.OpenPotions then
				playtime.OpenPotions()
			end
		end)
		chips[boostId] = chip
	end
end

local function update()
	for boostId, chip in chips do
		local left = secondsLeft(boostId)
		local frame: any = chip.Frame
		frame.Visible = left > 0
		if left > 0 then
			chip.SetTexts(nil, `{Potions.Boosts[boostId].label} · {clock(left)}`)
		end
	end
end

function PotionController.Init(controllers)
	others = controllers
end

function PotionController.Start()
	task.spawn(function()
		local top = player:WaitForChild("PlayerGui"):WaitForChild("HudTop", 30)
		local row = top and top:WaitForChild("TopChips", 15)
		if row == nil then
			warn("[PotionController] HudTop.TopChips not found: no boost chips")
			return
		end
		buildChips(row)
		while true do
			update()
			task.wait(1)
		end
	end)
	log("ready")
end

return PotionController

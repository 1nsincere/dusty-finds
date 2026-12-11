-- NpcKit.luau (StarterPlayerScripts.Client.NpcKit)
-- Purpose: shared bodies for the Bayan Life NPCs (docs/21): who someone is (a Config.Cast person or a made-up extra), building
-- a light client-only rig from the Townsfolk looks (tinted skin / clothes, hair swap, scale), animations from the rig's own
-- Animate folder, speech bubbles and name tags. Used by ParkLifeController (park scenes) and DoorVisitorController (carolers).
-- Bodies are anchored, never collide, are never clicked, and only animate when the caller asks (performance: docs/21 section 8).
-- Owner: Dev 2 (Dwayne), built by Claude 2026-12-08. Depends on: Config.Cast, ReplicatedStorage.Assets.Townsfolk.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Cast = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Cast"))

local NpcKit = {}

NpcKit.BubbleRange = 45 -- studs: bubbles and name tags fade past this (+10)

local FALLBACK = {
	walk = "rbxassetid://913402848", run = "rbxassetid://913376220", idle = "rbxassetid://507766388", sit = "rbxassetid://2506281703",
	wave = "rbxassetid://507770239", cheer = "rbxassetid://507770677", point = "rbxassetid://507770453", laugh = "rbxassetid://507770818",
}
local LOOPED = { walk = true, run = true, idle = true, sit = true }
local SKINS = { Color3.fromRGB(241, 205, 170), Color3.fromRGB(214, 162, 118), Color3.fromRGB(176, 120, 82), Color3.fromRGB(128, 84, 58) }
local TINTS = {
	Color3.fromRGB(255, 255, 255), Color3.fromRGB(255, 205, 190), Color3.fromRGB(190, 220, 255), Color3.fromRGB(205, 240, 200),
	Color3.fromRGB(255, 235, 170), Color3.fromRGB(225, 205, 255),
}

export type Person = { key: string, name: string?, look: string, skin: Color3, shirt: Color3?, pants: Color3?, hairFrom: string?,
	scale: number, walk: number, lines: { [string]: { string } } }

export type Body = { model: Model, person: Person, rootOffset: number, tracks: { [string]: AnimationTrack }, playing: string?,
	bubble: BillboardGui?, tag: BillboardGui?, shown: boolean, lastUpdate: number, animator: Animator, loaded: boolean }

local looks: { [string]: Model } = {}
-- the looks before any admin outfit (NpcOutfitService): named characters are always built from these
local function original(name: string): Model?
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local folder = assets and assets:FindFirstChild("TownsfolkOriginal")
	local model = folder and folder:FindFirstChild(name)
	return if model then model :: Model else looks[name]
end

-- Loads the looks once (waits up to 10 s for the Assets folder). Returns false if there are none.
function NpcKit.LoadLooks(): boolean
	if next(looks) ~= nil then
		return true
	end
	local assets = ReplicatedStorage:WaitForChild("Assets", 10)
	local folder = assets and assets:WaitForChild("Townsfolk", 10)
	for _, m in (folder and folder:GetChildren() or {}) do
		if m:IsA("Model") and m:FindFirstChildOfClass("Humanoid") then
			looks[m.Name] = m
		end
	end
	return next(looks) ~= nil
end

-- ===== people =====

function NpcKit.CastPerson(id: string): Person?
	local p = Cast.People[id]
	if p == nil then
		return nil
	end
	return { key = id, name = p.name, look = p.look, skin = p.skin, shirt = p.shirt, pants = p.pants, hairFrom = p.hairFrom,
		scale = p.scale or 1, walk = p.walk, lines = p.lines }
end

-- An extra: a random-but-repeatable look from `lookList` (same rng = same person on every client).
function NpcKit.ExtraPerson(rng: Random, lookList: { string }, name: string?): Person
	local look = lookList[rng:NextInteger(1, #lookList)]
	local skin = rng:NextInteger(1, #SKINS)
	local tint = rng:NextInteger(1, #TINTS)
	return { key = `extra:{look}:{skin}:{tint}:{name or ""}`, name = name, look = look, skin = SKINS[skin], shirt = TINTS[tint],
		pants = nil, hairFrom = nil, scale = 1, walk = rng:NextNumber(7, 10), lines = {} }
end

-- One line of `kind` for this person (their own lines first, else `fallback[kind]`); {friend} / {name} filled in.
function NpcKit.LineFor(person: Person?, kind: string, k: number, friend: string?, fallback: { [string]: { string } }?): string?
	local pool = person and person.lines[kind]
	if pool == nil or #pool == 0 then
		pool = fallback and fallback[kind]
	end
	if pool == nil or #pool == 0 then
		return nil
	end
	local text = pool[k % #pool + 1]
	text = text:gsub("{friend}", friend or "friend")
	text = text:gsub("{name}", person and person.name or "")
	return text
end

-- ===== bodies =====

local function animationFrom(model: Model, name: string): Animation
	local animate = model:FindFirstChild("Animate")
	local holder = animate and animate:FindFirstChild(name)
	local found = holder and holder:FindFirstChildWhichIsA("Animation")
	if found then
		return found
	end
	local a = Instance.new("Animation")
	a.AnimationId = FALLBACK[name] or FALLBACK.idle
	return a
end

local function dress(model: Model, person: Person)
	local humanoid = model:FindFirstChildOfClass("Humanoid") :: Humanoid
	local colors = model:FindFirstChildOfClass("BodyColors") or Instance.new("BodyColors")
	colors.HeadColor3, colors.TorsoColor3 = person.skin, person.skin
	colors.LeftArmColor3, colors.RightArmColor3 = person.skin, person.skin
	colors.LeftLegColor3, colors.RightLegColor3 = person.skin, person.skin
	colors.Parent = model
	local shirt = model:FindFirstChildOfClass("Shirt")
	if shirt and person.shirt then
		shirt.Color3 = person.shirt
	end
	local pants = model:FindFirstChildOfClass("Pants")
	if pants and person.pants then
		pants.Color3 = person.pants
	end
	local from = person.hairFrom
	if from and from ~= "" and original(from) then
		for _, acc in model:GetChildren() do
			if acc:IsA("Accessory") and acc.AccessoryType == Enum.AccessoryType.Hair then
				acc:Destroy()
			end
		end
		for _, acc in (original(from) :: Model):GetChildren() do
			if acc:IsA("Accessory") and acc.AccessoryType == Enum.AccessoryType.Hair then
				humanoid:AddAccessory(acc:Clone())
			end
		end
	end
end

-- A new body (not parented). nil if the look is missing.
function NpcKit.MakeBody(person: Person): Body?
	local extra = string.sub(person.key or "", 1, 6) == "extra:"
	local template = if extra then looks[person.look] else original(person.look)
	if template == nil then
		return nil
	end
	local model = template:Clone()
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	local root = model:FindFirstChild("HumanoidRootPart")
	if not (humanoid and root and root:IsA("BasePart")) then
		model:Destroy()
		return nil
	end
	if not (extra and model:GetAttribute("Custom")) then
		dress(model, person) -- an admin's outfit keeps its own colours, so no random tint over it
	end
	if person.scale ~= 1 then
		model:ScaleTo(person.scale)
	end
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d.CanCollide, d.CanQuery, d.CanTouch = false, false, false
			d.Anchored = d == root
			d.CastShadow = d ~= root
		elseif d:IsA("Script") or d:IsA("LocalScript") then
			d.Enabled = false
		end
	end
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	humanoid.EvaluateStateMachine = false
	humanoid.BreakJointsOnDeath = false
	model.PrimaryPart = root
	model.WorldPivot = root.CFrame
	model.Name = person.name or "Extra"
	local animator = humanoid:FindFirstChildOfClass("Animator") or Instance.new("Animator")
	animator.Parent = humanoid
	-- tracks are loaded on the first Play, once the body is in the world: an Animator outside the DataModel hands back
	-- tracks that never load (Length 0, weight 0), which left every park NPC stiff (found 2026-12-08)
	return { model = model, person = person, rootOffset = humanoid.HipHeight + root.Size.Y / 2, tracks = {}, playing = nil,
		bubble = nil, tag = nil, shown = false, lastUpdate = 0, animator = animator, loaded = false }
end

local function loadTracks(body: Body): boolean
	if body.loaded then
		return true
	end
	if not body.model:IsDescendantOf(workspace) then
		return false
	end
	body.loaded = true
	pcall(function()
		for name in FALLBACK do
			local track = body.animator:LoadAnimation(animationFrom(body.model, name))
			track.Looped = LOOPED[name] == true
			body.tracks[name] = track
		end
	end)
	return true
end

-- Plays one looping state (walk / run / idle / sit) or stops it (nil).
function NpcKit.Play(body: Body, name: string?)
	if body.playing == name then
		return
	end
	if name ~= nil and not loadTracks(body) then
		return -- not in the world yet: the next call (after it is parented) plays it
	end
	local old = body.playing and body.tracks[body.playing]
	if old then
		old:Stop(0.25)
	end
	body.playing = name
	local track = name and body.tracks[name]
	if track then
		track:Play(0.25)
		if name == "walk" then
			track:AdjustSpeed(body.person.walk / 16 * 1.6)
		end
	end
end

-- A one-shot gesture on top (wave / cheer / point / laugh).
function NpcKit.Emote(body: Body, name: string)
	local track = loadTracks(body) and body.tracks[name]
	if track and not track.IsPlaying then
		track:Play(0.2)
	end
end

local function billboard(head: BasePart, name: string, offset: number, size: UDim2): (BillboardGui, TextLabel)
	local gui = Instance.new("BillboardGui")
	gui.Name = name
	gui.Adornee = head
	gui.Size = size
	gui.StudsOffset = Vector3.new(0, offset, 0)
	gui.MaxDistance = NpcKit.BubbleRange + 10
	gui.LightInfluence = 0
	local label = Instance.new("TextLabel")
	label.Name = "Text"
	label.Size = UDim2.fromScale(1, 1)
	label.TextScaled = true
	label.Parent = gui
	gui.Parent = head
	return gui, label
end

-- Shows `text` in a bubble over the head, or hides it (nil).
function NpcKit.SetBubble(body: Body, text: string?)
	if text == nil then
		if body.bubble then
			body.bubble.Enabled = false
		end
		return
	end
	local head = body.model:FindFirstChild("Head")
	if not (head and head:IsA("BasePart")) then
		return
	end
	if body.bubble == nil then
		local gui, label = billboard(head, "NpcBubble", 3.1, UDim2.fromOffset(170, 30))
		label.BackgroundColor3 = Color3.fromRGB(255, 250, 238)
		label.BackgroundTransparency = 0.08
		label.TextColor3 = Color3.fromRGB(70, 50, 40)
		label.Font = Enum.Font.GothamMedium
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0, 8)
		corner.Parent = label
		local pad = Instance.new("UIPadding")
		pad.PaddingLeft, pad.PaddingRight = UDim.new(0, 6), UDim.new(0, 6)
		pad.PaddingTop, pad.PaddingBottom = UDim.new(0, 3), UDim.new(0, 3)
		pad.Parent = label
		body.bubble = gui
	end
	local bubble = body.bubble :: BillboardGui
	(bubble:FindFirstChild("Text") :: TextLabel).Text = text
	bubble.Enabled = true
end

-- The gold name tag over a cast member (extras have none).
function NpcKit.SetTag(body: Body, on: boolean)
	if body.person.name == nil then
		return
	end
	if body.tag == nil and on then
		local head = body.model:FindFirstChild("Head")
		if not (head and head:IsA("BasePart")) then
			return
		end
		local gui, label = billboard(head, "NpcName", 1.9, UDim2.fromOffset(110, 18))
		label.BackgroundTransparency = 1
		label.TextColor3 = Color3.fromRGB(255, 226, 150)
		label.TextStrokeTransparency = 0.4
		label.Font = Enum.Font.GothamBold
		label.Text = body.person.name :: string
		body.tag = gui
	end
	if body.tag then
		body.tag.Enabled = on
	end
end

return NpcKit

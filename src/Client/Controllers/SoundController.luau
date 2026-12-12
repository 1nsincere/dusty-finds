-- SoundController.luau
-- Purpose: all client audio: a day/night music playlist (shuffled, crossfaded), town ambience (birds by day, crickets at
-- night, 3D waves at the lagoon), UI clicks, and game-event sounds (sale, level up, box, restoration work + snaps,
-- customer doorbell). Respects the Settings switches "music" and "sfx". Client only; the server never plays these.
-- Owner: Dev 1 (Ace). Depends on: Shared.Config.Sounds (ids/volumes), Shared.Remotes (SaleMade, ItemRestored, BoxOpened,
-- Notify, Announcement), ClientState (settings), Lighting attribute DayNightClock (set by LightingController),
-- Shared.Config.Zones (a zone's own playlist, e.g. ShinShin's House).
-- Other controllers call SoundController.Play(name) / SoundController.Work(stepType) through the shared controller table.

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"):WaitForChild("Sounds"))
local ChristmasUi = require(Shared:WaitForChild("ChristmasUi"))
local Events = require(Shared:WaitForChild("Config"):WaitForChild("Events")) -- event moods: their music while one is on
local Zones = require(Shared:WaitForChild("Config"):WaitForChild("Zones")) -- special places with their own playlist
local Remotes = require(Shared:WaitForChild("Remotes"))
local ClientState = require(script.Parent.Parent:WaitForChild("ClientState"))

local SoundController = {}
local DEBUG = game:GetService("RunService"):IsStudio() -- logs only in Studio, silent in the live game

local function log(...)
	if DEBUG then
		print("[SoundController]", ...)
	end
end

local rng = Random.new()
local musicOn, sfxOn = true, true
local groups: { [string]: SoundGroup } = {}
local sfxTemplates: { [string]: Sound } = {}
local workSounds: { [string]: Sound } = {}
local lastWork: { [string]: number } = {}

local function asset(id: number): string
	return "rbxassetid://" .. tostring(id)
end

local function group(name: string, volume: number): SoundGroup
	local g = Instance.new("SoundGroup")
	g.Name = "DF_" .. name
	g.Volume = volume
	g.Parent = SoundService
	groups[name] = g
	return g
end

local function isNight(): boolean
	local clock = Lighting:GetAttribute("DayNightClock")
	if type(clock) ~= "number" then
		clock = Lighting.ClockTime
	end
	return clock >= Config.MUSIC.nightFrom or clock < Config.MUSIC.nightTo
end

-- Inside a shop = standing over any plot's Floor, under its roof height. (Shop music plays in every shop, mine or a
-- friend's; ambience is lowered indoors.) The expansion rooms count too (Sean, 2026-11-24): the Back Room behind the
-- shop (floor-local z up to 62 on a 56-stud shop) and the second floor upstairs (up to the roof).
local INDOOR_HEIGHT = 16
local UPSTAIRS_HEIGHT = 34 -- with the Showroom (second floor): its floor is at ~18.5, the roof starts above 30
local BACK_ROOM_DEPTH = 62 / 56 -- the Back Room ends this far back, as a fraction of the shop's floor size
local currentPlot: Instance? = nil -- the shop I'm standing in (set by isIndoors): its owner's Music Box pick plays here
local function isIndoors(): boolean
	currentPlot = nil
	local root = Players.LocalPlayer.Character and Players.LocalPlayer.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local plots = workspace:FindFirstChild("Plots")
	if not root or not plots then
		return false
	end
	for _, plot in plots:GetChildren() do
		local floor = plot:FindFirstChild("Floor")
		if floor and floor:IsA("BasePart") then
			local rel = floor.CFrame:PointToObjectSpace(root.Position)
			local half = floor.Size / 2
			local maxZ = if plot:FindFirstChild("Expansion_BackRoom") then floor.Size.Z * BACK_ROOM_DEPTH else half.Z
			local maxY = if plot:FindFirstChild("Expansion_Showroom") then UPSTAIRS_HEIGHT else INDOOR_HEIGHT
			if math.abs(rel.X) <= half.X and rel.Z >= -half.Z and rel.Z <= maxZ and rel.Y > -2 and rel.Y < maxY then
				currentPlot = plot
				return true
			end
		end
	end
	return false
end

local function fade(sound: Sound, to: number, seconds: number, thenStop: boolean?)
	local tween = TweenService:Create(sound, TweenInfo.new(seconds, Enum.EasingStyle.Sine), { Volume = to })
	tween:Play()
	if thenStop then
		tween.Completed:Once(function()
			if sound.Volume <= 0.001 then
				sound:Stop()
			end
		end)
	end
end

-- ===== Music: two players crossfade; each mood keeps a shuffled queue =====
local musicA: Sound, musicB: Sound
local activeMusic: Sound? = nil
local mood: string? = nil
local queues: { [string]: { any } } = {}

local function nextTrack(m: string): any
	local q = queues[m]
	if not q or #q == 0 then
		q = {}
		for _, t in Config.MUSIC[m] do
			table.insert(q, t)
		end
		for i = #q, 2, -1 do -- shuffle
			local j = rng:NextInteger(1, i)
			q[i], q[j] = q[j], q[i]
		end
		queues[m] = q
	end
	return table.remove(q, 1) :: any
end

local function playMusic(m: string)
	local incoming = if activeMusic == musicA then musicB else musicA
	local outgoing = activeMusic
	local track = nextTrack(m)
	incoming.SoundId = asset(track.id)
	incoming.Volume = 0
	incoming.TimePosition = 0
	incoming:Play()
	-- a track's own vol (Config.MUSIC, 2026-12) tames loud vocal covers: it fades to vol, not to 1
	fade(incoming, track.vol or 1, Config.MUSIC.crossfade)
	if outgoing then
		fade(outgoing, 0, Config.MUSIC.crossfade, true)
	end
	activeMusic = incoming
	mood = m
end

-- ===== Ambience =====
local ambDay: Sound, ambNight: Sound
local INDOOR_AMBIENCE = 0.3 -- outdoor sounds are muffled to 30% inside a shop
local function setAmbience(night: boolean, indoors: boolean?)
	local k = if indoors then INDOOR_AMBIENCE else 1
	fade(ambDay, if night then 0 else Config.AMBIENCE.day.volume * k, 3)
	fade(ambNight, if night then Config.AMBIENCE.night.volume * k else 0, 3)
end

-- ===== Effects =====
-- Play a named effect. `at` (optional) = a BasePart or Attachment to make it 3D at that spot.
function SoundController.Play(name: string, at: Instance?)
	if not sfxOn then
		return
	end
	local template = sfxTemplates[name]
	if not template then
		return
	end
	local cfg = Config.SFX[name]
	local s = template:Clone()
	if cfg.pitch then
		s.PlaybackSpeed = rng:NextNumber(cfg.pitch[1], cfg.pitch[2])
	end
	if at then
		s.RollOffMaxDistance = cfg.rolloff or 80
		s.RollOffMode = Enum.RollOffMode.InverseTapered
		s.Parent = at
	else
		s.Parent = SoundService
	end
	if cfg.stopAfter then -- a long library clip used as a short alert: ring only this long
		task.delay(cfg.stopAfter, function()
			s:Stop()
			s:Destroy()
		end)
	else
		s.Ended:Once(function()
			s:Destroy()
		end)
		-- safety net: a clip that never ends on its own (failed load, or its host model was pooled
		-- away instead of destroyed) must not linger; if it is still playing, Ended will handle it
		task.delay(30, function()
			if s.Parent ~= nil and not s.IsPlaying then
				s:Destroy()
			end
		end)
	end
	s:Play()
end

-- Restoration work loop for a step type (Wipe / Scrape / Polish): call on every progress tick; it fades out by itself.
function SoundController.Work(stepType: string)
	local s = workSounds[stepType]
	if not s or not sfxOn then
		return
	end
	lastWork[stepType] = os.clock()
	if not s.IsPlaying then
		s.Volume = Config.WORK[stepType].volume
		s.PlaybackSpeed = rng:NextNumber(0.95, 1.08)
		s.TimePosition = rng:NextNumber(0, math.max(0, s.TimeLength - 0.4))
		s:Play()
	end
end

local function hookButton(inst: Instance)
	if inst:IsA("GuiButton") and not inst:GetAttribute("NoClickSound") then
		inst.Activated:Connect(function()
			SoundController.Play("click")
		end)
	end
end

-- No music behind the loading screen and the title menu (Ace, 2026-11-25): the playlist keeps running silently and
-- fades in when the menu closes.
local introQuiet = false -- false on purpose: the first Heartbeat then flips it and applies the volume (Init starts the group loud)

local function applySettings()
	local settings = ClientState.Get("settings")
	musicOn = not (type(settings) == "table" and settings.music == false)
	sfxOn = not (type(settings) == "table" and settings.sfx == false)
	groups.music.Volume = if musicOn and not introQuiet then Config.MIX.music else 0
	groups.ambience.Volume = if musicOn then Config.MIX.ambience else 0 -- ambience follows the music switch
	groups.sfx.Volume = if sfxOn then Config.MIX.sfx else 0
end

function SoundController.Init(_controllers)
	group("music", Config.MIX.music)
	group("ambience", Config.MIX.ambience)
	group("sfx", Config.MIX.sfx)
end

function SoundController.Start()
	-- music players
	local function musicPlayer(name: string): Sound
		local s = Instance.new("Sound")
		s.Name = name
		s.SoundGroup = groups.music
		s.Parent = SoundService
		s.Ended:Connect(function()
			if activeMusic == s and mood then
				playMusic(mood)
			end
		end)
		return s
	end
	musicA, musicB = musicPlayer("MusicA"), musicPlayer("MusicB")
	-- no music during the intro and tutorial (DF_Newcomer). A child group, so the Settings music switch still works.
	local hush = Instance.new("SoundGroup")
	hush.Name = "DF_music_hush"
	hush.Parent = groups.music
	musicA.SoundGroup, musicB.SoundGroup = hush, hush
	local player = game:GetService("Players").LocalPlayer
	local function applyHush(seconds: number)
		local volume = if player:GetAttribute("DF_Newcomer") then 0 else 1
		game:GetService("TweenService"):Create(hush, TweenInfo.new(seconds), { Volume = volume }):Play()
	end
	player:GetAttributeChangedSignal("DF_Newcomer"):Connect(function()
		applyHush(4) -- fades back in gently when the tutorial ends
	end)
	applyHush(0)
	-- ambience loops
	local function loop(name: string, id: number, volume: number): Sound
		local s = Instance.new("Sound")
		s.Name = name
		s.SoundId = asset(id)
		s.Looped = true
		s.Volume = volume
		s.SoundGroup = groups.ambience
		s.Parent = SoundService
		s:Play()
		return s
	end
	ambDay = loop("AmbDay", Config.AMBIENCE.day.id, 0)
	ambNight = loop("AmbNight", Config.AMBIENCE.night.id, 0)
	-- waves: a 3D emitter at the lagoon (heard only nearby)
	local w = Config.AMBIENCE.waves
	local emitter = Instance.new("Part")
	emitter.Name = "LagoonWavesEmitter"
	emitter.Anchored, emitter.CanCollide, emitter.CanQuery, emitter.CanTouch = true, false, false, false
	emitter.Transparency = 1
	emitter.Size = Vector3.one
	emitter.Position = w.position
	emitter.Parent = workspace
	local waves = Instance.new("Sound")
	waves.Name = "Waves"
	waves.SoundId = asset(w.id)
	waves.Looped = true
	waves.Volume = w.volume
	waves.RollOffMode = Enum.RollOffMode.Linear
	waves.RollOffMinDistance = 20
	waves.RollOffMaxDistance = w.range
	waves.SoundGroup = groups.ambience
	waves.Parent = emitter
	waves:Play()
	-- Town life (Config.TOWN, 2026-12): rare distant one-shots so the town feels alive without anyone consciously
	-- noticing. The illusion, so it stays under the radar: every sound comes from a random spot out in the streets
	-- (3D, so it has a direction), is low-passed (distance eats the highs), never plays the same twice (pitch and
	-- volume jitter), eases in and out instead of cutting, never repeats back to back, and the town sometimes just
	-- goes quiet for a few minutes so it never becomes a rhythm. Through the ambience group (the Settings music
	-- switch mutes them), muffled indoors, silent behind the intro and in the special lots (Zones).
	task.spawn(function()
		local templates: { [string]: Sound } = {}
		for _, cfg in Config.TOWN do
			local s = Instance.new("Sound")
			s.Name = "Town_" .. cfg.name
			s.SoundId = asset(cfg.id)
			s.Volume = cfg.volume
			s.SoundGroup = groups.ambience
			s.RollOffMode = Enum.RollOffMode.Linear
			s.RollOffMinDistance = 30
			s.RollOffMaxDistance = 150
			local eq = Instance.new("EqualizerSoundEffect") -- distance: far-off sounds lose their highs
			eq.HighGain = -14
			eq.MidGain = -3
			eq.Parent = s
			templates[cfg.name] = s
		end
		local function clockHour(): number
			local c = Lighting:GetAttribute("DayNightClock")
			return if type(c) == "number" then c else Lighting.ClockTime
		end
		local lastName: string? = nil
		local lastPlayedAt: { [string]: number } = {}
		while true do
			local gap = rng:NextNumber(Config.TOWN_GAP[1], Config.TOWN_GAP[2])
			if rng:NextNumber() < 0.25 then
				gap = rng:NextNumber(150, 240) -- a quiet spell: the town goes still, then life returns
			end
			task.wait(gap)
			if not introQuiet and musicOn then
				local character = Players.LocalPlayer.Character
				local root = character and character:FindFirstChild("HumanoidRootPart")
				local zone = root and Zones.at(root.Position)
				if not (zone and zone.music) then -- the special lots keep their own quiet mood
					local night = isNight()
					local hour = clockHour()
					local eligible = {}
					for _, cfg in Config.TOWN do
						local ok = if cfg.when == "night" then night
							elseif cfg.when == "morning" then hour >= 5.5 and hour < 10
							else not night -- "day" (and anything else)
						-- no back-to-back repeats and a per-sound cooldown, so no sample becomes a "thing"
						if ok and cfg.name ~= lastName and os.clock() - (lastPlayedAt[cfg.name] or 0) > 180 then
							table.insert(eligible, cfg)
						end
					end
					if #eligible > 0 then
						local cfg = eligible[rng:NextInteger(1, #eligible)]
						lastName = cfg.name
						lastPlayedAt[cfg.name] = os.clock()
						local s = templates[cfg.name]:Clone()
						if cfg.start then
							s.TimePosition = cfg.start
						end
						s.PlaybackSpeed = rng:NextNumber(0.94, 1.06) -- never the same listen twice
						local vol = cfg.volume * rng:NextNumber(0.8, 1.15)
						if isIndoors() then
							vol *= 0.3 -- behind shop walls, like the ambience
						end
						local host: Instance = SoundService
						if root then
							-- somewhere out in the streets, a random direction: the sound feels like it comes from the town
							local angle = rng:NextNumber(0, math.pi * 2)
							local dist = rng:NextNumber(60, 130)
							local p = Instance.new("Part")
							p.Name = "TownLifeEmitter"
							p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch = true, false, false, false
							p.Transparency = 1
							p.Size = Vector3.one
							p.Position = root.Position + Vector3.new(math.cos(angle) * dist, 4, math.sin(angle) * dist)
							p.Parent = workspace
							host = p
						end
						s.Volume = 0
						s.Parent = host
						local function cleanup()
							if s.Parent ~= nil then
								s:Destroy()
							end
							if host ~= SoundService and host.Parent ~= nil then
								host:Destroy()
							end
						end
						s.Ended:Once(cleanup)
						task.delay(90, cleanup) -- safety net: nothing lingers, ever
						s:Play()
						fade(s, vol, 1) -- arrives like something far off, not like a trigger
						if cfg.stopAfter then
							task.delay(math.max(cfg.stopAfter - 2, 1), function() -- eases out, no hard cut
								if s.Parent ~= nil then
									fade(s, 0, 2)
									task.delay(2.2, cleanup)
								end
							end)
						end
						log("town life:", cfg.name)
					end
				end
			end
		end
	end)
	-- effect templates and work loops
	for name, cfg in Config.SFX do
		local s = Instance.new("Sound")
		s.Name = name
		s.SoundId = asset(cfg.id)
		s.Volume = cfg.volume
		s.SoundGroup = groups.sfx
		sfxTemplates[name] = s
	end
	for stepType, cfg in Config.WORK do
		local s = Instance.new("Sound")
		s.Name = "Work_" .. stepType
		s.SoundId = asset(cfg.id)
		s.Looped = true
		s.Volume = cfg.volume
		s.SoundGroup = groups.sfx
		s.Parent = SoundService
		workSounds[stepType] = s
	end

	applySettings()
	ClientState.OnChanged("settings", applySettings)

	-- game events from the server
	Remotes.SaleMade.OnClientEvent:Connect(function()
		SoundController.Play("coins")
	end)
	Remotes.ItemRestored.OnClientEvent:Connect(function()
		SoundController.Play("restored")
	end)
	Remotes.BoxOpened.OnClientEvent:Connect(function()
		SoundController.Play("boxOpen")
		task.delay(0.35, SoundController.Play, "reveal")
	end)
	-- Notify / Announcement sounds (2026-12-07, docs/19): HudController plays them when the notification actually shows
	-- (Config/Notifications says which), so a muted or hidden notification stays silent too.

	-- every UI button clicks
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
	for _, inst in playerGui:GetDescendants() do
		hookButton(inst)
	end
	playerGui.DescendantAdded:Connect(hookButton)

	-- a customer walking in rings the shop door bell (3D, so only people nearby hear it); the shop owner's Custom Doorbell
	-- pick (DF_ShopBell, MonetizationService) if they have one, else the classic bell
	task.spawn(function()
		-- Streaming-safe (Phase 2.1): the Customers folder is server-created and only replicates when
		-- customers are near; keep retrying instead of giving up after one timed wait.
		local customers = workspace:WaitForChild("Customers", 30)
		while not customers do
			task.wait(5)
			customers = workspace:WaitForChild("Customers", 30)
		end
		do
			customers.ChildAdded:Connect(function(model)
				task.wait(0.2)
				local root = model:FindFirstChild("HumanoidRootPart") or model:FindFirstChildWhichIsA("BasePart")
				if root then
					local ownerId = model:GetAttribute("OwnerUserId")
					local owner = type(ownerId) == "number" and Players:GetPlayerByUserId(ownerId) or nil
					local pick = owner and owner:GetAttribute("DF_ShopBell")
					local name = if type(pick) == "string" and sfxTemplates["bell_" .. pick] then "bell_" .. pick else "doorbell"
					SoundController.Play(name, root)
				end
			end)
		end
	end)

	-- music / ambience follow the day-night clock and whether I'm inside a shop; work loops fade out when progress stops
	local night, indoors = isNight(), isIndoors()
	-- a mini event on now (Workspace EventId / EventPhase, EventService): its mood music for everyone (Config/Events.Moods)
	local function eventMood(): string?
		local phase = workspace:GetAttribute("EventPhase")
		local def = Events.List[workspace:GetAttribute("EventId") or ""]
		if def and def.mood and (phase == "Active" or phase == "LastOrders") and Config.MUSIC["event_" .. def.mood] then
			return "event_" .. def.mood
		end
		return nil
	end
	-- a special place (Config/Zones, e.g. ShinShin's House) plays its own playlist and wins over everything else
	local function zoneMood(): string?
		local character = game:GetService("Players").LocalPlayer.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		local zone = root and Zones.at(root.Position)
		if zone and zone.music and Config.MUSIC[zone.music] then
			return zone.music
		end
		return nil
	end
	local function wanted(n: boolean, inside: boolean): string
		local z = zoneMood()
		if z then
			return z
		end
		-- inside a shop whose owner has the Music Box pass and picked a playlist (DF_ShopMusic): that playlist, for everyone in there
		if inside and currentPlot then
			local owner = Players:GetPlayerByUserId(currentPlot:GetAttribute("OwnerUserId") or 0)
			local pick = owner and owner:GetAttribute("DF_ShopMusic")
			if type(pick) == "string" and Config.MUSIC["box_" .. pick] then
				return eventMood() or ("box_" .. pick)
			end
		end
		local base = if inside then "shop" elseif n then "night" else "day"
		if ChristmasUi.IsActive() and Config.MUSIC["pasko_" .. base] then
			base = "pasko_" .. base
		end
		return eventMood() or base
	end
	setAmbience(night, indoors)
	playMusic(wanted(night, indoors))
	local sinceMood = 0
	local lastAmbience = { night, indoors }
	-- Mood hysteresis (2026-12): walking through a shop door flipped the mood every check, and every flip
	-- restarts the track and crossfades (both players at once = twice the volume), so the music never settled
	-- and every shift sounded louder than the MIX cap. Now a new mood must hold steady for STABLE_SECS
	-- first, and we never switch more often than once every MIN_DWELL_SECS.
	local STABLE_SECS, MIN_DWELL_SECS = 3, 8
	local pendingMood: string? = nil
	local pendingSince = 0
	local lastSwitchAt = 0
	local playerGui = game:GetService("Players").LocalPlayer:WaitForChild("PlayerGui")
	RunService.Heartbeat:Connect(function(dt)
		local quiet = playerGui:FindFirstChild("LoadingScreen") ~= nil or playerGui:FindFirstChild("MainMenu") ~= nil
			or game:GetService("Players").LocalPlayer:GetAttribute("DF_ClientReady") ~= true -- before the game is ready too
		if quiet ~= introQuiet then
			introQuiet = quiet
			applySettings()
		end
		local now = os.clock()
		for stepType, s in workSounds do
			if s.IsPlaying and now - (lastWork[stepType] or 0) > 0.25 then
				s:Stop()
			end
		end
		sinceMood += dt
		if sinceMood > 0.5 then -- twice a second: walking through a shop door switches quickly
			sinceMood = 0
			local n, inside = isNight(), isIndoors()
			if n ~= lastAmbience[1] or inside ~= lastAmbience[2] then
				lastAmbience = { n, inside }
				setAmbience(n, inside)
			end
			local want = wanted(n, inside)
			if want ~= mood then
				if want == pendingMood then
					pendingSince += 0.5
				else
					pendingMood = want
					pendingSince = 0
				end
				-- switch only when the new mood has stuck around, and not too soon after the last switch
				if pendingSince >= STABLE_SECS and os.clock() - lastSwitchAt >= MIN_DWELL_SECS then
					playMusic(want)
					lastSwitchAt = os.clock()
					pendingMood, pendingSince = nil, 0
					log("music mood ->", want)
				end
			else
				pendingMood, pendingSince = nil, 0
			end
		end
	end)
	log("ready: music", mood, "| music on:", musicOn, "| sfx on:", sfxOn)
end

return SoundController

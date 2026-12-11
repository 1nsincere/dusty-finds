-- ChismisBoardController.luau (StarterPlayerScripts.Client.Controllers.ChismisBoardController)
-- Purpose: draws the Chismis Board in Bayan Park (docs/21 section 3.3): the town gift pile bar (Bayanihan) and pinned paper notes
-- with the latest town news (Server Lib TownNews -> Workspace "ChismisNews"), topped up with cast gossip from Config.ParkLife.Board.
-- Display only: it reads Workspace attributes, sends nothing. The SurfaceGui lives in PlayerGui (Adornee = the board face) and
-- only exists while the camera is within Board.ShowWithin, so far-away players pay nothing.
-- Owner: Dev 3 (Sean) look / Dev 1 (Ace) data, built by Claude 2026-12-08. Lazy-loaded with ParkLifeController (Client Main).
-- Depends on: Config.ParkLife (Board), Config.Cast, Workspace.CanalTownWow.BayanPark.ChismisBoard.Face.

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")
local ParkLife = require(Config:WaitForChild("ParkLife"))
local Cast = require(Config:WaitForChild("Cast"))

local ChismisBoardController = {}
local DEBUG = RunService:IsStudio()
local Board = ParkLife.Board
local PPS = 50 -- pixels per stud on the board face (5.8 x 3.5 studs -> about 290 x 175 px)

local CORK = Color3.fromRGB(196, 150, 98)
local CORK_DARK = Color3.fromRGB(150, 106, 64)
local PAPER = Color3.fromRGB(252, 246, 228)
local INK = Color3.fromRGB(58, 42, 30)
local HEADER = Color3.fromRGB(120, 36, 36)
local GOLD = Color3.fromRGB(240, 196, 84)
local PINS = {
	find = Color3.fromRGB(236, 178, 46),
	critic = Color3.fromRGB(150, 90, 210),
	robber = Color3.fromRGB(214, 64, 58),
	bayanihan = Color3.fromRGB(70, 170, 90),
	news = Color3.fromRGB(62, 128, 214),
	gossip = Color3.fromRGB(230, 110, 160),
}
local TILTS = { -3, 2, 2.5, -2 }

local function log(...)
	if DEBUG then
		print("[ChismisBoardController]", ...)
	end
end

local castNames: { string } = {}
for _, person in Cast.People do
	table.insert(castNames, person.name)
end
table.sort(castNames) -- same order on every client, so everyone reads the same gossip

local gui: SurfaceGui? = nil
local face: BasePart? = nil

local function findFace(): BasePart?
	local town = workspace:FindFirstChild("CanalTownWow")
	local park = town and town:FindFirstChild("BayanPark")
	local board = park and park:FindFirstChild("ChismisBoard")
	local part = board and board:FindFirstChild("Face")
	return if part and part:IsA("BasePart") then part else nil
end

local function readNews(): { { t: string, k: string, at: number } }
	local raw = workspace:GetAttribute("ChismisNews")
	if type(raw) ~= "string" or raw == "" then
		return {}
	end
	local ok, list = pcall(HttpService.JSONDecode, HttpService, raw)
	if not ok or type(list) ~= "table" then
		return {}
	end
	local out = {}
	for _, row in list do
		if type(row) == "table" and type(row.t) == "string" then
			table.insert(out, { t = row.t, k = if type(row.k) == "string" then row.k else "news", at = tonumber(row.at) or 0 })
		end
	end
	return out
end

local function ago(at: number): string
	if at <= 0 then
		return ""
	end
	local minutes = math.floor((workspace:GetServerTimeNow() - at) / 60)
	if minutes < 1 then
		return "just now"
	elseif minutes < 60 then
		return `{minutes}m ago`
	end
	return `{math.floor(minutes / 60)}h ago`
end

-- Gossip changes every 10 minutes and is the same for everyone (seeded by the server clock).
local function fillers(count: number): { { t: string, k: string, at: number } }
	local out = {}
	if count <= 0 or #Board.Filler == 0 then
		return out
	end
	local rng = Random.new(math.floor(workspace:GetServerTimeNow() / 600))
	local start = rng:NextInteger(1, #Board.Filler)
	for i = 0, math.min(count, #Board.Filler) - 1 do
		local line = Board.Filler[(start + i - 1) % #Board.Filler + 1]
		local name = if #castNames > 0 then castNames[rng:NextInteger(1, #castNames)] else "someone"
		table.insert(out, { t = (string.gsub(line, "{name}", name)), k = "gossip", at = 0 })
	end
	return out
end

local function label(parent: Instance, props: { [string]: any }): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.TextColor3 = INK
	l.Font = Enum.Font.GothamMedium
	l.TextWrapped = true
	for k, v in props do
		(l :: any)[k] = v
	end
	l.Parent = parent
	return l
end

local function corner(parent: Instance, px: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, px)
	c.Parent = parent
end

local function drawPile(root: Frame)
	local bar = root:FindFirstChild("Pile") :: Frame?
	if bar == nil then
		return
	end
	local points = tonumber(workspace:GetAttribute("BayanihanPoints")) or 0
	local goal = tonumber(workspace:GetAttribute("BayanihanGoal")) or 0
	bar.Visible = goal > 0
	if goal <= 0 then
		return
	end
	local track = bar:FindFirstChild("Track")
	local fill = track and track:FindFirstChild("Fill") :: Frame?
	if fill then
		fill.Size = UDim2.fromScale(math.clamp(points / goal, 0, 1), 1)
	end
	local text = bar:FindFirstChild("Text") :: TextLabel?
	if text then
		text.Text = `🎁 Town gift pile  {math.min(points, goal)} / {goal}`
	end
end

local function drawNotes(root: Frame)
	local area = root:FindFirstChild("Notes") :: Frame?
	if area == nil then
		return
	end
	area:ClearAllChildren()
	local notes = readNews()
	while #notes > Board.MaxNotes do
		table.remove(notes)
	end
	for _, extra in fillers(Board.MaxNotes - #notes) do
		table.insert(notes, extra)
	end
	for i, note in notes do
		local col, row = (i - 1) % 2, (i - 1) // 2
		local card = Instance.new("Frame")
		card.Name = `Note{i}`
		card.AnchorPoint = Vector2.new(0.5, 0.5)
		card.Position = UDim2.fromScale(0.25 + col * 0.5, 0.25 + row * 0.5)
		card.Size = UDim2.fromScale(0.46, 0.44)
		card.Rotation = TILTS[(i - 1) % #TILTS + 1]
		card.BackgroundColor3 = if note.k == "gossip" then Color3.fromRGB(255, 236, 200) else PAPER
		card.BorderSizePixel = 0
		corner(card, 3)
		local pin = Instance.new("Frame")
		pin.Name = "Pin"
		pin.AnchorPoint = Vector2.new(0.5, 0.5)
		pin.Position = UDim2.new(0.5, 0, 0, 2)
		pin.Size = UDim2.fromOffset(8, 8)
		pin.BackgroundColor3 = PINS[note.k] or PINS.news
		pin.BorderSizePixel = 0
		corner(pin, 4)
		pin.Parent = card
		local body = label(card, {
			Name = "Text",
			Position = UDim2.fromOffset(5, 6),
			Size = UDim2.new(1, -10, 1, -16),
			Text = note.t,
			TextScaled = true,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextYAlignment = Enum.TextYAlignment.Top,
		})
		local size = Instance.new("UITextSizeConstraint")
		size.MaxTextSize = 11
		size.MinTextSize = 6
		size.Parent = body
		label(card, {
			Name = "When",
			AnchorPoint = Vector2.new(1, 1),
			Position = UDim2.new(1, -4, 1, -1),
			Size = UDim2.new(1, -8, 0, 9),
			Text = if note.k == "gossip" then "chismis lang" else ago(note.at),
			TextSize = 7,
			TextColor3 = Color3.fromRGB(140, 110, 80),
			TextXAlignment = Enum.TextXAlignment.Right,
		})
		card.Parent = area
	end
end

local function build(part: BasePart)
	local sg = Instance.new("SurfaceGui")
	sg.Name = "ChismisBoard"
	sg.Adornee = part
	sg.Face = Enum.NormalId.Front
	sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	sg.PixelsPerStud = PPS
	sg.LightInfluence = 0.35 -- readable at night without glowing like a screen
	sg.MaxDistance = Board.ShowWithin
	sg.ResetOnSpawn = false

	local root = Instance.new("Frame")
	root.Name = "Root"
	root.Size = UDim2.fromScale(1, 1)
	root.BackgroundColor3 = CORK
	root.BorderSizePixel = 0
	root.Parent = sg
	local grain = Instance.new("UIGradient")
	grain.Color = ColorSequence.new(CORK, CORK_DARK)
	grain.Rotation = 70
	grain.Parent = root

	local header = Instance.new("Frame")
	header.Name = "Header"
	header.Size = UDim2.new(1, 0, 0, 24)
	header.BackgroundColor3 = HEADER
	header.BorderSizePixel = 0
	header.Parent = root
	label(header, {
		Name = "Title",
		Size = UDim2.fromScale(1, 1),
		Text = "CHISMIS BOARD",
		Font = Enum.Font.FredokaOne,
		TextSize = 17,
		TextColor3 = GOLD,
		TextWrapped = false,
	})

	local pile = Instance.new("Frame")
	pile.Name = "Pile"
	pile.Position = UDim2.new(0, 8, 0, 28)
	pile.Size = UDim2.new(1, -16, 0, 16)
	pile.BackgroundTransparency = 1
	pile.Parent = root
	local track = Instance.new("Frame")
	track.Name = "Track"
	track.Size = UDim2.fromScale(1, 1)
	track.BackgroundColor3 = Color3.fromRGB(90, 60, 36)
	track.BorderSizePixel = 0
	corner(track, 8)
	track.Parent = pile
	local fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.Size = UDim2.fromScale(0, 1)
	fill.BackgroundColor3 = Color3.fromRGB(76, 176, 96)
	fill.BorderSizePixel = 0
	corner(fill, 8)
	fill.Parent = track
	label(pile, {
		Name = "Text",
		Size = UDim2.fromScale(1, 1),
		Text = "",
		Font = Enum.Font.GothamBold,
		TextSize = 10,
		TextColor3 = Color3.new(1, 1, 1),
		TextWrapped = false,
		ZIndex = 2,
	})

	local notes = Instance.new("Frame")
	notes.Name = "Notes"
	notes.Position = UDim2.new(0, 6, 0, 48)
	notes.Size = UDim2.new(1, -12, 1, -52)
	notes.BackgroundTransparency = 1
	notes.Parent = root

	drawPile(root)
	drawNotes(root)
	sg.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	return sg
end

local function refresh(what: string)
	local root = gui and gui:FindFirstChild("Root") :: Frame?
	if root == nil then
		return
	end
	if what == "pile" then
		drawPile(root)
	else
		drawNotes(root)
	end
end

function ChismisBoardController.Init(_controllers) end

function ChismisBoardController.Start()
	workspace:GetAttributeChangedSignal("ChismisNews"):Connect(function()
		refresh("notes")
	end)
	workspace:GetAttributeChangedSignal("BayanihanPoints"):Connect(function()
		refresh("pile")
	end)
	workspace:GetAttributeChangedSignal("BayanihanGoal"):Connect(function()
		refresh("pile")
	end)
	task.spawn(function()
		local lastNotes = os.clock()
		while true do
			if face == nil or face.Parent == nil then
				face = findFace() -- the board may stream in late or out again
			end
			local camera = workspace.CurrentCamera
			local near = face ~= nil and camera ~= nil and (camera.CFrame.Position - (face :: BasePart).Position).Magnitude <= Board.ShowWithin
			if near and gui == nil then
				gui = build(face :: BasePart)
				lastNotes = os.clock()
				log("board shown")
			elseif not near and gui ~= nil then
				(gui :: SurfaceGui):Destroy()
				gui = nil
			elseif gui ~= nil and os.clock() - lastNotes > 30 then
				lastNotes = os.clock()
				refresh("notes") -- "5m ago" ticks on, gossip rotates every 10 minutes
			end
			task.wait(1)
		end
	end)
end

return ChismisBoardController

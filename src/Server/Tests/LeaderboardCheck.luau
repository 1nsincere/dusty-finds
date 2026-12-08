-- LeaderboardCheck.luau (ServerScriptService.Server.Tests.LeaderboardCheck)
-- Purpose: tests the pure parts of LeaderboardService used by the museum boards: counting Collection Book finds,
-- the row number text, reading old saved records (no found / restored fields), and that the boards in the place
-- follow the board contract (Board > Display > Row1-5, 3 podiums).
-- Pure: no players, never touches the records DataStore.
-- Owner: Dev 3 (Sean). Depends on: Services.LeaderboardService, Shared.Config.Items.
-- Run in the Studio command bar while Playing (Server): require(game.ServerScriptService.Server.Tests.LeaderboardCheck).run()

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local LeaderboardCheck = {}

function LeaderboardCheck.run()
	local lines: { string } = {}
	local passCount, failCount = 0, 0
	local function check(name: string, cond: boolean, detail: any?)
		if cond then
			passCount += 1
			table.insert(lines, "PASS " .. name)
		else
			failCount += 1
			table.insert(lines, `FAIL {name}{if detail ~= nil then " -> " .. tostring(detail) else ""}`)
		end
	end

	local Items = require(ReplicatedStorage.Shared.Config.Items)
	local LB = require(script.Parent.Parent.Services.LeaderboardService)

	-- the book total uses the Collection Book's rule (items with a crate tier)
	local bookIds = {}
	for id, def in Items do
		if type(def) == "table" and type(def.tier) == "number" then
			table.insert(bookIds, id)
		end
	end
	table.sort(bookIds)
	check("book total matches the items with a tier", LB.BOOK_TOTAL == #bookIds and #bookIds > 0, `{LB.BOOK_TOTAL} vs {#bookIds}`)

	-- counting finds
	local col = {
		[bookIds[1]] = { found = true, bestStars = 0 },
		[bookIds[2]] = { found = true, bestStars = 3, golden = true },
		NotAnItem = { found = true },
		[bookIds[3]] = "broken",
	}
	check("counts found book items, ignores unknown ids and broken entries", LB.CountFound(col) == 2, LB.CountFound(col))
	check("nil / empty collection counts 0", LB.CountFound(nil) == 0 and LB.CountFound({}) == 0)
	local all = {}
	for _, id in bookIds do
		all[id] = { found = true }
	end
	check("a full book counts every item", LB.CountFound(all) == LB.BOOK_TOTAL)

	-- the number on the right of a row
	check("collectors text: found / total", LB.FormatValue("found", 38) == `38 / {LB.BOOK_TOTAL}`, LB.FormatValue("found", 38))
	check("restorers text: commas + 'restored'", LB.FormatValue("restored", 1204) == "1,204 restored", LB.FormatValue("restored", 1204))
	check("cash text unchanged", LB.FormatValue("cash", 9751183) == "$9,751,183", LB.FormatValue("cash", 9751183))

	-- leaderboard titles (Sean 2026-12-09)
	local TitleConfig = require(ReplicatedStorage.Shared.Config.Titles)
	local entries = {}
	for i = 1, 7 do
		table.insert(entries, { userId = i, cash = i * 100, found = if i == 7 then 0 else i })
	end
	local cashTop = LB.TopIds(LB.Ranked(entries, "cash"), 5)
	check("titles: the top 5 by cash are the 5 richest, with their place", cashTop[7] == 1 and cashTop[3] == 5 and cashTop[2] == nil and cashTop[1] == nil, nil)
	local foundRanked = LB.Ranked(entries, "found")
	check("titles: a 0 value is never ranked", #foundRanked == 6 and foundRanked[1].userId == 6, #foundRanked)
	check("titles: fewer players than places is fine", next(LB.TopIds({}, 5)) == nil)
	local boardsWithTitle = {}
	for _, def in TitleConfig.Special do
		if def.board then
			boardsWithTitle[def.board] = def.attribute ~= nil and def.locked == true
		end
	end
	check("titles: each of the 4 boards has a locked title with an attribute", boardsWithTitle.Cash and boardsWithTitle.BestItem
		and boardsWithTitle.Collectors and boardsWithTitle.Restorers and TitleConfig.LeaderTop == 5)

	-- records saved before the museum boards have no found / restored
	local old = LB.ReadRecord({ name = "Old", cash = 50, totalValue = 900, itemName = "Boombox" })
	check("old record loads with found = 0 and restored = 0", old ~= nil and old.found == 0 and old.restored == 0 and old.cash == 50)
	local bad = LB.ReadRecord({ name = 5, cash = "x", found = "7" })
	check("bad field types fall back safely", bad ~= nil and bad.name == "?" and bad.cash == 0 and bad.found == 0)
	check("a non-table record is skipped", LB.ReadRecord("nope") == nil)

	-- boards in the place follow the contract
	local problems, types = {}, {}
	for _, d in workspace:GetDescendants() do
		local t = d:GetAttribute("LeaderboardType")
		if d:IsA("Model") and t then
			types[t] = true
			local display = d:FindFirstChild("Board") and d.Board:FindFirstChild("Display")
			if display == nil then
				table.insert(problems, `{t}: no Board.Display`)
			else
				for i = 1, 5 do
					local row = display:FindFirstChild("Row" .. i)
					if not (row and row:FindFirstChild("Avatar") and row:FindFirstChild("Name") and row:FindFirstChild("Sub") and row:FindFirstChild("Value")) then
						table.insert(problems, `{t}: Row{i} incomplete`)
					end
				end
			end
			local podiums = 0
			for _, c in d:GetChildren() do
				if c:IsA("BasePart") and c:GetAttribute("PodiumIndex") then
					podiums += 1
				end
			end
			if podiums ~= 3 then
				table.insert(problems, `{t}: {podiums} podiums`)
			end
		end
	end
	check("museum boards are in the place", types.Collectors == true and types.Restorers == true)
	check("every board follows the contract", #problems == 0, table.concat(problems, "; "))

	for _, line in lines do
		if string.sub(line, 1, 4) == "FAIL" then
			warn("[LeaderboardCheck]", line)
		end
	end
	print(`[LeaderboardCheck] {passCount} passed, {failCount} failed`)
	return lines, passCount, failCount
end

return LeaderboardCheck

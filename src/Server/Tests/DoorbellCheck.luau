-- DoorbellCheck.luau (ServerScriptService.Server.Tests.DoorbellCheck)
-- Purpose: tests the doorbell's rule that a guest's visit ends when the shop's owner changes (docs/34 B2-1). Uses a loose
-- Model that is never parented to Workspace, so no real plot or player is touched.
-- Owner: Dev 1 (Ace). Depends on: Services.DoorbellService.
-- Run while Playing (Server): require(game.ServerScriptService.Server.Tests.DoorbellCheck).run()   Also part of DevTools testAll.

local ServerScriptService = game:GetService("ServerScriptService")

local DoorbellCheck = {}

function DoorbellCheck.run()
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

	local DoorbellService = require(ServerScriptService.Server.Services.DoorbellService)
	local plot = Instance.new("Model")
	plot.Name = "DoorbellCheckPlot"
	plot:SetAttribute("OwnerUserId", 111)
	local grant = { plot = plot, ownerUserId = 111 }

	check("the visit goes on while the same owner has the shop", DoorbellService.OwnerChanged(grant) == false)
	plot:SetAttribute("OwnerUserId", nil)
	check("the owner left (plot released): the guest is walked out", DoorbellService.OwnerChanged(grant) == true)
	plot:SetAttribute("OwnerUserId", 222)
	check("someone else claimed the plot: the guest is walked out", DoorbellService.OwnerChanged(grant) == true)
	local unowned = Instance.new("Model")
	check("a test admit into an empty shop (DevTools guest) is not ended by this rule", DoorbellService.OwnerChanged({ plot = unowned, ownerUserId = nil }) == false)
	plot:Destroy()
	unowned:Destroy()

	for _, line in lines do
		if string.sub(line, 1, 4) == "FAIL" then
			warn("[DoorbellCheck]", line)
		end
	end
	print(`[DoorbellCheck] {passCount} passed, {failCount} failed`)
	return lines, passCount, failCount
end

return DoorbellCheck

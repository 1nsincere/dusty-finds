-- ReviewCheck.luau
-- Purpose: verify terminal review and owner presentation in a detached fixture.
-- Owner: Dev 3 (Sean). Requires freshly loaded service and controller fixtures.

local ReviewCheck = {}
function ReviewCheck.run(service, controller)
	local root = Instance.new("Folder")
	local lines = {}
	local passed, failed = 0, 0
	local function check(name, condition)
		table.insert(lines, (if condition then "PASS " else "FAIL ") .. name)
		if condition then passed += 1 else failed += 1 end
	end
	local ok, err = xpcall(function()
		local a, b = { UserId = 151 }, { UserId = 152 }
		local random = Random.new(7)
		local function record(owner, id, reason, mood)
			service._recordReview(owner, id, reason, nil, {typeId="Teen", finalCashierMood=mood}, 100, random)
		end
		local function recent(owner) return service.GetRecentReviews(owner.UserId) end
		for _, reason in { "spawnFailed", "nothing", "failed", "playerLeft", "shutdown", "timeout", "sweep", "cap", "rating", "rigMissing", "unknown", "passed" } do
			record(a, reason, reason, "Happy")
		end
		check("filters excluded terminal reasons", #recent(a) == 0)
		record(a,"paid-no-hook","paid",nil)
		service._recordReview(a,"paid-missing-context","paid",{typeId="Teen"},nil,100,random)
		record(a,"paid-unknown-mood","paid","Untrusted")
		check("paid reviews fail closed without a trusted final mood", #recent(a) == 0)
		for mood, tone in { Delighted="praise", Happy="praise", Upset="neutral", Angry="complaint" } do
			record(a,mood,"paid",mood)
			local row=recent(a)[#recent(a)]
			check("fake terminal hook maps "..mood.." to "..tone,row and row.mood==mood and row.tone==tone)
		end
		record(a,"Happy","paid","Happy")
		check("same terminal visit records once", #recent(a)==4)
		record(a,"block","pathBlocked",nil)
		check("pathBlocked uses global outcome fallback", recent(a)[5].text=="Dadaan na lang ako ulit.")
		record(b,"refusal","haggled",nil)
		check("shops are independent and refusal is a complaint",#recent(a)==5 and #recent(b)==1 and recent(b)[1].tone=="complaint")
		for i=1,11 do record(a,"wait"..i,"impatient",nil) end
		local rows=recent(a)
		check("history caps at ten and evicts oldest",#rows==10 and rows[1].visitId=="wait2" and rows[10].visitId=="wait11")
		rows[1].text="external mutation"
		check("trusted getter returns detached entries",recent(a)[1].text~="external mutation")
		service._clearReviews(a)
		check("owner departure clears only their history",#recent(a)==0 and #recent(b)==1)
		local model=Instance.new("Model")
		model.Parent=root
		model:SetAttribute("OwnerUserId",a.UserId)
		local npc={model=model,customerFolder=root,typeId="Teen",patienceStage="Fidgeting"}
		service._recordReview(a,"visible","impatient",npc,nil,100,random)
		check("terminal review publishes text and 2.5-second expiry",model:GetAttribute("ReviewText")=="Medyo mahaba ang wait. Balik ako!"
			and model:GetAttribute("ReviewExpiresAt")==102.5 and recent(a)[1].mood=="Fidgeting")
		check("owner sees review and visitor does not",controller._ownerReview(model,a.UserId,101)==model:GetAttribute("ReviewText")
			and controller._ownerReview(model,b.UserId,101)==nil)
		check("review expires exactly at deadline",controller._ownerReview(model,a.UserId,102.499)~=nil and controller._ownerReview(model,a.UserId,102.5)==nil)
		model:Destroy()
		service._recordReview(a,"gone","pathBlocked",npc,nil,104,random)
		check("already-destroyed rig records history only",#recent(a)==2 and recent(a)[2].visitId=="gone")
	end,debug.traceback)
	root:Destroy()
	if not ok then failed += 1;table.insert(lines,"FAIL "..tostring(err)) end
	return lines,passed,failed
end
return ReviewCheck

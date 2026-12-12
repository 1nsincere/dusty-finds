-- DiscoFever.luau (ServerScriptService.Server.Events.DiscoFever)
-- Purpose: the rules of the Disco Fever admin event (docs/39_Admin_Events_Plan.md): which item of a shop turns Disco.
-- Pure rules only (no saving, no messages): EventService rolls, writes the mutation and counts the limit.
-- Owner: Dev 3 (Sean). Depends on: Shared.Config.Mutations. Used by EventService; tested by AdminEventCheck.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Mutations = require(ReplicatedStorage.Shared.Config.Mutations)

local DiscoFever = {}

-- May this inventory item get `mutationId`? Only items on show, and only when it is better than what the item already has.
function DiscoFever.CanTurn(item: any, mutationId: string): boolean
	local new = Mutations.BY_ID[mutationId]
	if new == nil or type(item) ~= "table" or type(item.slot) ~= "number" then
		return false
	end
	if item.state ~= "Displayed" and item.state ~= "Exhibited" then
		return false
	end
	local old = Mutations.BY_ID[item.mutation or ""]
	return old == nil or old.tier < new.tier
end

-- One random item (uid) that can turn, or nil. isReserved(item) = a customer is buying it right now: left alone.
function DiscoFever.Pick(inventory: { [string]: any }, mutationId: string, rng: Random, isReserved: ((any) -> boolean)?): string?
	local uids = {}
	for uid, item in inventory do
		if DiscoFever.CanTurn(item, mutationId) and not (item.state == "Displayed" and isReserved and isReserved(item)) then
			table.insert(uids, uid)
		end
	end
	if #uids == 0 then
		return nil
	end
	table.sort(uids) -- fixed order: the same seed gives the same pick
	return uids[rng:NextInteger(1, #uids)]
end

return DiscoFever

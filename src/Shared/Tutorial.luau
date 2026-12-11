-- Tutorial.luau (ReplicatedStorage.Shared.Tutorial)
-- Purpose: the new-player tutorial steps (docs/01 §J5, Tutorial 3.0 in docs/24 section 9) and ONE rule for "is this step
-- done?", read from saved data, so the client (TutorialController: what to show) and the server (TutorialService: what to
-- accept) agree. Sub-steps are text only: the client works out which one you're on from what's open and where you stand.
-- Owner: Dev 3 (Sean). Depends on: the data shape in docs/03 §10.5 (inventory states, collection, stats), Config.Items (story).
-- Steps advance from real progress, never from a "Next" button: a returning player resumes where they left off.

local Items = require(script.Parent:WaitForChild("Config"):WaitForChild("Items"))

local Tutorial = {}

-- Order matters. `title` = the checklist row, `lola` = what Lola says when the step starts, `subSteps` = the line on the card
-- (and beside the spotlit button) for each small action. Sub-step ids are what TutorialController detects; keep them in sync.
-- `hint` + `target` are kept for Replay and older code paths.
Tutorial.Steps = {
	{
		id = "opened", icon = "📦", title = "Open your first box", hint = "Open your free box at the door", target = "DeliveryPoint",
		lola = "Uy, may delivery ka sa pinto! Tara, buksan natin. Baka may treasure 👀",
		subSteps = {
			{ id = "walk", hint = "Follow the footprints to your box" },
			{ id = "open", hint = "Open the box" },
		},
	},
	{
		id = "restored", icon = "🧽", title = "Restore your find", hint = "Restore it at your workbench (in the storage room)", target = "Bench",
		lola = "Medyo madumi, pero kaya 'yan! Sa workbench tayo, nasa storage room.",
		subSteps = {
			{ id = "walk", hint = "Follow the footprints to your workbench" },
			{ id = "use", hint = "Use the workbench" },
			{ id = "pick", hint = "Tap the item you just found" },
			{ id = "press", hint = "Press Restore" },
			{ id = "play", hint = "Clean it up, step by step" },
		},
	},
	{
		id = "displayed", icon = "🏷️", title = "Put it on a shelf", hint = "Put it on a shelf for customers", target = "EmptyShelf",
		lola = "Ang ganda na! I-display natin para makita ng customers.",
		subSteps = {
			{ id = "walk", hint = "Walk to the glowing shelf spot" },
			{ id = "use", hint = "Use the shelf spot" },
			{ id = "pick", hint = "Tap your restored item" },
			{ id = "press", hint = "Press Place" },
		},
	},
	{
		id = "sold", icon = "💰", title = "Make your first sale", hint = "Serve your customer at the till", target = "Counter",
		lola = "Customers are on the way! Pag may pumila sa till, ikaw na bahala.",
		subSteps = {
			{ id = "wait", hint = "Wait for a customer to bring it to the till" },
			{ id = "go", hint = "A customer is waiting! Go to the till" },
			{ id = "checkout", hint = "Press Checkout" },
		},
	},
	{
		id = "bought", icon = "📦", title = "Buy a new crate", hint = "Buy a new crate at the Warehouse (tap 📍 Travel)", target = "SupplyButton",
		lola = "Ubos na stock natin, hehe. Punta tayo sa Warehouse. Tap mo lang ang Travel!",
		subSteps = {
			{ id = "travel", hint = "Tap Travel" },
			{ id = "warehouse", hint = "Choose Warehouse" },
			{ id = "walk", hint = "Walk to the supply counter" },
			{ id = "open", hint = "Use the supply counter" },
			{ id = "buy", hint = "Buy a crate" },
		},
	},
	{
		id = "upgraded", icon = "🔨", title = "Buy your first upgrade", hint = "Buy your first upgrade", target = "UpgradesButton",
		lola = "Last na 'to! Upgrade tayo para mas bilis ka mag-restore. Tap mo Upgrades.",
		subSteps = {
			{ id = "open", hint = "Tap Upgrades" },
			{ id = "buy", hint = "Buy a glowing upgrade" },
			{ id = "earn", hint = "Sell a little more, then come back" },
		},
	},
}
Tutorial.FinishHint = "🎉 Your shop is open! Here is a gift to get you going."
Tutorial.FinishLola = "Ayos! Keeper ka na talaga. May regalo ako sa'yo, para sa shop 🎁"
Tutorial.RewardLine = "🎁 Finish all 6: $250 + a Yard Sale crate"

-- The welcome card on a brand new player's first join (TutorialController). Players who saw the intro get Lola instead.
Tutorial.Welcome = {
	title = "Welcome to Dusty Finds!",
	text = "Find dusty treasures, restore them, and sell them in your very own shop.",
}

-- Paid ONCE by TutorialService when every step is really done (not for a skip). If the delivery spot is full the crate's
-- price is paid in cash instead, so the reward never gets lost.
Tutorial.Reward = { cash = 250, crate = "YardSale" }

-- Story items (the intro's Last Lantern, docs/24) never count as tutorial proof: the intro restores one for you, and it
-- must not tick "open a box" and "restore" before the player has done either (found 2026-12-08).
local function isStory(itemId: any): boolean
	local def = type(itemId) == "string" and Items[itemId]
	return type(def) == "table" and def.story == true
end

local function anyItemIn(data: any, states: { [string]: boolean }): boolean
	if type(data) ~= "table" or type(data.inventory) ~= "table" then
		return false
	end
	for _, item in data.inventory do
		if type(item) == "table" and states[item.state] and not isStory(item.itemId) then
			return true
		end
	end
	return false
end

local function stat(data: any, key: string): number
	local stats = type(data) == "table" and data.stats
	return type(stats) == "table" and tonumber(stats[key]) or 0
end

-- Story items already restored: their restore is inside stats.restored, so it is taken off again.
local function storyRestored(data: any): number
	local count = 0
	if type(data) == "table" and type(data.inventory) == "table" then
		for _, item in data.inventory do
			if type(item) == "table" and isStory(item.itemId)
				and (item.state == "Restored" or item.state == "Displayed" or item.state == "Exhibited") then
				count += 1
			end
		end
	end
	return count
end

-- Later steps also count as proof of earlier ones (a sold item was displayed, a displayed item was restored...),
-- because the item that proved a step may be gone by now.
local DONE: { [string]: (any) -> boolean } = {}
DONE.sold = function(data)
	return stat(data, "sold") > 0
end
DONE.displayed = function(data)
	return DONE.sold(data) or anyItemIn(data, { Displayed = true, Exhibited = true })
end
DONE.restored = function(data)
	return DONE.displayed(data) or stat(data, "restored") - storyRestored(data) > 0 or anyItemIn(data, { Restored = true })
end
DONE.bought = function(data)
	return stat(data, "cratesBought") > 0
end
DONE.upgraded = function(data)
	local upgrades = type(data) == "table" and data.upgrades
	if type(upgrades) == "table" then
		for _, level in upgrades do
			if type(level) == "number" and level > 0 then
				return true
			end
		end
	end
	return false
end
DONE.opened = function(data)
	if DONE.restored(data) or anyItemIn(data, { Dirty = true, InProgress = true }) then
		return true
	end
	local collection = type(data) == "table" and data.collection
	if type(collection) == "table" then
		for itemId in collection do
			if not isStory(itemId) then
				return true
			end
		end
	end
	return false
end

function Tutorial.IsStepDone(stepId: string, data: any): boolean
	local check = DONE[stepId]
	return check ~= nil and check(data)
end

-- Index of the first step not done yet, or #Steps + 1 when every step is done.
function Tutorial.CurrentStep(data: any): number
	for index, step in Tutorial.Steps do
		if not DONE[step.id](data) then
			return index
		end
	end
	return #Tutorial.Steps + 1
end

function Tutorial.IndexOf(stepId: string): number?
	for index, step in Tutorial.Steps do
		if step.id == stepId then
			return index
		end
	end
	return nil
end

-- Index of a sub-step inside a step (1 if unknown).
function Tutorial.SubIndex(step: any, subId: string?): number
	for index, sub in (type(step) == "table" and step.subSteps or {}) do
		if sub.id == subId then
			return index
		end
	end
	return 1
end

function Tutorial.SubHint(step: any, subId: string?): string
	for _, sub in (type(step) == "table" and step.subSteps or {}) do
		if sub.id == subId then
			return sub.hint
		end
	end
	return step.hint or ""
end

return Tutorial

-- AccessGroups.luau (ServerScriptService.Server.Lib.AccessGroups)
-- Purpose: the physics collision groups that decide who can walk through which gate, in ONE place (a part can only be in one group, so
-- "VIP", "owner of shop 3" and "VIP who owns shop 3" each get their own character group). Gates: the VIP Lounge gate (VipGate: only VIPs
-- pass) and each shop's shutter (ShopShutterN: only the owner of shop N passes). Everybody else collides with them as normal.
-- Owner: Dev 1 (Ace). Used by: VipLoungeService (puts characters in groups), HoursService (puts shutters in groups).

local PhysicsService = game:GetService("PhysicsService")

local AccessGroups = {}

AccessGroups.PLOT_COUNT = 6
AccessGroups.VIP_GATE = "VipGate"
AccessGroups.VIP_MEMBER = "VipMember"
-- Roblox allows only 32 collision groups and this game uses 31 (Default, the gate + VIP, 6 shutters, 6 guests, 12 owner groups,
-- Customers, the GF door + member, Players): add a new group only after checking the count.
-- Every character is in a group of its own kind (2026-12-04): a plain player is in "Players", not "Default", so NPCs can be told to
-- walk through players without also falling through the world (the world is "Default").
AccessGroups.PLAYERS = "Players"
AccessGroups.GF_MEMBER = "GFMember" -- GFHouseService's members (passes the GF house door)

function AccessGroups.shutterGroup(plotIndex: number): string
	return "ShopShutter" .. plotIndex
end

-- The group for a doorbell guest of shop N (DoorbellService): passes only that shop's shutter while they are
-- near it; collides with every other shutter and the VIP gate as normal. The visitor's real group (owner / VIP /
-- Default) is restored the moment they walk away, so this never overlaps with characterGroup.
function AccessGroups.guestGroup(plotIndex: number): string
	return "ShopGuest" .. plotIndex
end

-- The group for a character: isVip passes the VIP gate; plotIndex (1-6, or nil) passes that shop's shutter.
function AccessGroups.characterGroup(isVip: boolean, plotIndex: number?): string
	if plotIndex == nil then
		return if isVip then AccessGroups.VIP_MEMBER else AccessGroups.PLAYERS
	end
	return (if isVip then "VipOwner" else "ShopOwner") .. plotIndex
end

local function ensure(name: string)
	if not PhysicsService:IsCollisionGroupRegistered(name) then
		PhysicsService:RegisterCollisionGroup(name)
	end
end

-- Every group a player's character can be in.
function AccessGroups.characterGroups(): { string }
	local list = { AccessGroups.PLAYERS, AccessGroups.VIP_MEMBER, AccessGroups.GF_MEMBER }
	for k = 1, AccessGroups.PLOT_COUNT do
		table.insert(list, AccessGroups.characterGroup(false, k))
		table.insert(list, AccessGroups.characterGroup(true, k))
		table.insert(list, AccessGroups.guestGroup(k))
	end
	return list
end

-- NPCs in `group` walk through every player (2026-12-04: customers and robbers kept bumping players). They still collide
-- with the world. Safe to call many times.
function AccessGroups.passThroughPlayers(group: string)
	ensure(group)
	for _, character in AccessGroups.characterGroups() do
		ensure(character)
		PhysicsService:CollisionGroupSetCollidable(group, character, false)
	end
end

-- Safe to call many times.
function AccessGroups.register()
	ensure(AccessGroups.PLAYERS)
	ensure(AccessGroups.VIP_GATE)
	ensure(AccessGroups.VIP_MEMBER)
	PhysicsService:CollisionGroupSetCollidable(AccessGroups.VIP_GATE, AccessGroups.VIP_MEMBER, false)
	for j = 1, AccessGroups.PLOT_COUNT do
		ensure(AccessGroups.shutterGroup(j))
	end
	for j = 1, AccessGroups.PLOT_COUNT do -- doorbell guests: pass only the shop they were let into
		local guest = AccessGroups.guestGroup(j)
		ensure(guest)
		PhysicsService:CollisionGroupSetCollidable(AccessGroups.shutterGroup(j), guest, false)
	end
	for k = 1, AccessGroups.PLOT_COUNT do
		local shopOwner = AccessGroups.characterGroup(false, k)
		local vipOwner = AccessGroups.characterGroup(true, k)
		ensure(shopOwner)
		ensure(vipOwner)
		PhysicsService:CollisionGroupSetCollidable(AccessGroups.VIP_GATE, vipOwner, false)
		for j = 1, AccessGroups.PLOT_COUNT do
			local passes = j == k
			PhysicsService:CollisionGroupSetCollidable(AccessGroups.shutterGroup(j), shopOwner, not passes)
			PhysicsService:CollisionGroupSetCollidable(AccessGroups.shutterGroup(j), vipOwner, not passes)
		end
	end
end

return AccessGroups

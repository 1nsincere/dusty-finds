-- Grime.luau
-- Purpose: the special dirt / rust pictures for top-rarity items on the restore screen (docs/25 section 2).
-- Rarities not listed keep the textures on their model. Source PNGs: assets/textures/Grime*.png.
-- Owner: Dev 1 (Ace). Read by: Client/Minigames/RestorationView.

local function asset(id: number): string
	return "rbxassetid://" .. id
end

return {
	Legendary = { DirtSpots = asset(136403729251323), RustSpots = asset(138083102297532) },
	Relic = { DirtSpots = asset(137701767835125), RustSpots = asset(88059464040496) },
	Mythic = { DirtSpots = asset(100180086811836), RustSpots = asset(132249011361836) },
	Secret = { DirtSpots = asset(114843015014032), RustSpots = asset(133754128207402) },
}

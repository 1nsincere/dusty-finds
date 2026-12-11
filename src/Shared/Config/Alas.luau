-- Alas.luau (ReplicatedStorage.Shared.Config.Alas)
-- Purpose: who gets the "Alas, the Architect" join logo and how it plays. Used by GroupRewardService (who) and AlasArrivalController (look).
-- Owner: Dev 1 (Ace). Depends on: nothing.
-- Images: upload the PNGs in assets/textures/alas and paste each image id below. While an id is 0 that piece is drawn
-- with a Roblox font instead, so the logo always works.

return {
	UserId = 2515374038, -- a public Roblox user id; checked on the server only
	Signature = "Alas",
	Title = "the Architect",
	Line = "HAS JOINED THE GAME",
	Images = {
		Signature = 80416317162716, -- alas_signature.png (1042 x 441)
		Underline = 112167891144145, -- alas_underline.png (846 x 45)
		Title = 120694070329804, -- alas_title.png (352 x 60)
		Grain = 94911001401348, -- alas_grain.png (256 x 256, tiles)
	},
	DelaySeconds = 4, -- after the profile loads, so the owner's own screen is ready
	ShowSeconds = 7.5, -- the logo on screen
	AuraSeconds = 25, -- the ink aura stays on the character this long
}

---
tags: [music, bug]
updated: 2026-12-11
---

# Music asset not approved

Hub: [[Dusty Finds hub]] | Related: [[Pasko playlist and GameAudio]]

rbxassetid://114345950506411 "Velvet Nights and Mistletoe" fails with "Asset is not approved for the requester". It is first in `pasko_night` (line 40) and `pasko_shop` (line 46). Seen in 750 and 1280 runs, not in 640 (my reading: the tracks shuffle, so it did not come up in that run). Owner: Ace (Config.Sounds). Fix: grant the place permission on the asset or swap the ID. Also ask where the Pasko tracks came from. No edit made.

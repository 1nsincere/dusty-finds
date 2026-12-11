---
tags: [music]
updated: 2026-12-11
---

# Pasko playlist and GameAudio

Hub: [[Dusty Finds hub]] | Related: [[Music and copyright]], [[Music asset not approved]]

- The game already has a seasonal Christmas (Pasko) playlist in `ReplicatedStorage.Shared.Config.Sounds`, active **Dec 1 to Jan 6**, played by SoundController (MusicA and MusicB crossfade, 4 s, group volume 0.18). Lists: pasko_day, pasko_night, pasko_shop. Night is 18:30 to 05:30.
- Entry format:
```lua
{ id = 121736147160985, name = "Lofi Bakery R&B" }
```
- `ReplicatedStorage.GameAudio` is a separate module with play, music, stop and setEnabled; its Sounds folder is empty and unused for music.
- Settings Music switch drives `SoundService.DF_music`.
- Licensing of the Pasko IDs is unverified and some tracks may have vocals. A read-only audit is still to do: [[Next time]].

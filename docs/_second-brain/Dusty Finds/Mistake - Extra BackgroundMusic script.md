---
tags: [mistake]
updated: 2026-12-11
---

# Mistake: extra BackgroundMusic script

What happened: I asked Roblox Assistant for a new background music script. The game already had SoundController and a Christmas playlist, and Assistant could not create the SoundService objects.
Fix: use the existing playlist; delete my BackgroundMusic LocalScript and ReplicatedStorage.MusicToggle. Lesson: inspect the existing system first. Hub: [[Dusty Finds hub]] | [[Pasko playlist and GameAudio]] | [[Next time]]

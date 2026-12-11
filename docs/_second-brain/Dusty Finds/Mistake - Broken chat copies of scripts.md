---
tags: [mistake]
updated: 2026-12-11
---

# Mistake: scripts copied from chat arrived damaged

What happened: long Luau scripts pasted from a chat message lost lines (cut-off statements, missing `end`).
Fix: copy from the saved file, check line counts (client 147, server 77) and that the last line is `end)`.
Lesson: save scripts as files in dusty-finds-backups and quote their SHA-256. Hub: [[Dusty Finds hub]] | [[Notification overlap test results]]

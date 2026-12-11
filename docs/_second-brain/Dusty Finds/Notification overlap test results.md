---
tags: [notifications, testing]
updated: 2026-12-11
---

# Notification overlap test results

Hub: [[Dusty Finds hub]] | Related: [[Notification overlap fix]]

Tested (solo Play, profile slot fresh1, probe files MeasureOverlap_CLIENT/SERVER-20261210.luau in dusty-finds-backups, main menu PLAY clicked once):
- Critic, Robber, EventComing, LastOrders at 640x381, 750x381, 1280x720: 0 overlaps, card seen. Before the fix overlaps ran 213x50 up to 540x125 px.
- With the timer patch, 640x381 re-run 2026-12-11 (no real event due): EventComing and LastOrders 0 overlaps, card seen, hidden "Sold Tin Robot" and "Inventory full" toasts came back after the card. See [[Hidden toast timer proposal]].

Not tested: real running event, real Don Kritiko visit or robber night, touch and phone, 2 players, toasts while restoring, Announcements off. Script Analysis type check not done.

Pass line to look for: `[Probe] 0 overlapping pair(s) in total: PASS`. Event scenarios only count if the "seen" list includes the card.

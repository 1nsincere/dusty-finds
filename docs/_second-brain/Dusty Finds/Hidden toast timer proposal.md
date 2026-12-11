---
tags: [notifications, patch]
updated: 2026-12-11
---

# Hidden toast timer patch

Hub: [[Dusty Finds hub]] | Related: [[Notification overlap fix]], [[Decision - Ace approved the timer patch]], [[Mistake - Real events during probe runs]]

Problem: toasts hidden behind a card or plate kept their timers running, so "Sold" and "Inventory full" could expire unseen (still in the bell history).
Change: a hidden toast keeps the time it had left (min 1 s) and gets it back when the dock shows again (`setDockShown`, NotificationDock only, +36/-9). File: `dusty-finds-backups\notification-hidden-toast-timer.proposal-20261211.patch` (SHA-256 b48966041272bfb56e3c8ac13ee30009bc1cc7d3bd1585fd02a09b986a6ea584).

Status (2026-12-11): Ace approved (reported by me). Applied on Des (uncommitted) and installed in Studio with hash checks. NotificationDock LF SHA-256 before ec868e81c416999195a984ca399a5e47f9c73edb5f69981c60ffc3a97b4fbe1c, after 9ed9fd91f23b8d66c72ef6f88e4401862edca9fd27259af7bbe6358ef478f458. Rollback copy: `dusty-finds-backups\NotificationDock.pre-timerfix-20261211.luau`.

Tested (probe, solo, slot fresh1):
- 750x381 and 1280x720: Critic, EventComing, LastOrders, Robber: 0 overlaps, cards seen, "Sold Tin Robot" and "Inventory full" now seen after the card closes.
- 640x381: Critic and Robber clean, 0 overlaps. EventComing and LastOrders not clean (a real event card opened during the run).

New behaviour: the "Rush Hour is coming" Event toast that arrives just before the card now shows after the card closes (before, it expired hidden).

Not tested: Script Analysis (not readable over MCP), real running event, real critic or robber timing, touch and phone, 2 players, toasts while restoring, Announcements off.

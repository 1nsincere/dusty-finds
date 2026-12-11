---
tags: [notifications]
updated: 2026-12-11
---

# Notification overlap fix

Hub: [[Dusty Finds hub]] | Related: [[Notification overlap test results]], [[Hidden toast timer proposal]], [[Decision - Notification fix approved by Ace and Sean]], [[19_Notifications_Proposal]]

**Cause:** three screens draw separately and ignore each other: toast dock (HudTop, y=56), event info card (EventBanner, y=92), Don Kritiko / robber card (Alerts, y=96).

**Fix (client only):** toasts and plates step aside while a card is up and return after. They still go into the bell ledger. The duplicate Event "coming" toast is dropped once the card is open.

```lua
NotificationDock.YieldTo(card, reason, maxSeconds)
-- caps: takeover 8 s, event card Events.InfoCardSeconds (15 s)
```

Files: NotificationDock (Ace) +78/-13, AlertController (Ace) +2, EventBannerController (Sean) +6. On branch Des; installed in Studio with hash checks.

After (LF) SHA-256: NotificationDock ec868e81c416999195a984ca399a5e47f9c73edb5f69981c60ffc3a97b4fbe1c, AlertController 142634392aef26e3e2cd33ca8ee258022140e6d20a58c6aacd1f8adc47a12091, EventBannerController a04d095c7394fc6d79d67fedd2f4e74eb46e394dbc751107ef09605568e12d55.

Rollback copies and patches: `C:\Users\dwens\dusty-finds-backups` (`*.pre-overlapfix-20261210.luau`, `notification-overlap.final-20261210.patch`).

**Update 2026-12-11:** the timer patch is applied on Des (uncommitted) and installed in Studio, so NotificationDock is now LF SHA-256 9ed9fd91f23b8d66c72ef6f88e4401862edca9fd27259af7bbe6358ef478f458 (AlertController and EventBannerController unchanged). Rollback to the hash above: `NotificationDock.pre-timerfix-20261211.luau`. Details and test results: [[Hidden toast timer proposal]].

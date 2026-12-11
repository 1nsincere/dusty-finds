---
tags: [mistake]
updated: 2026-12-11
---

# Mistake: real events during probe runs

Hub: [[Dusty Finds hub]] | Related: [[Notification overlap test results]], [[Hidden toast timer proposal]]

- What happened (2026-12-11, timer patch runs): every Play rolls a new random time for the day's event. At 640x381 a real Restoration Contest heads-up and warning card opened during the EventComing scenario, so EventComing and LastOrders at 640 do not count as clean.
- At 1280x720 Claude Code waited inside Play for a real Don Kritiko visit to end. The real CriticService then scored the `fresh1` test profile (18 pts, 1 star, Critic's Choice). Claude did not trigger it, but waiting let it happen on the test slot.
- Also: the first PLAY click at 640 landed while the loading screen was still up and did nothing, so PLAY was clicked a second time.
- Fix for next time: after Play starts, read `[EventService] day N: X warning in S s`. If S is under about 200 s, stop Play and start again instead of waiting through the event, and wait for the loading screen to close before clicking PLAY.

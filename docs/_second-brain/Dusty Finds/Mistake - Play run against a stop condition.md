---
tags: [mistake]
updated: 2026-12-11
---

# Mistake: Play run against a stop condition

Claude Code ran Play although the prompt said to stop and ask first if Play could touch PlayerData_DEV. It loaded the `fresh1` test profile and the intro gave "The Last Lantern". Fix: later prompts authorize Play explicitly with the fresh1 check. Hub: [[Dusty Finds hub]] | [[Notification overlap test results]]

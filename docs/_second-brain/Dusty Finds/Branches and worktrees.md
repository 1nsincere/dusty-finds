---
tags: [git]
updated: 2026-12-11
---

# Branches and worktrees

Hub: [[Dusty Finds hub]] | Related: [[Studio vs Git workflow]], [[Decision - Des branch]]

- Main checkout `C:\Users\dwens\dusty-finds` is now on branch **Des** (HEAD 683c882 when checked).
- Other local branches: Ace_LatestUpdates, dwayne/backup-before-sync-20261125, dwayne/npc-wp1, dwayne/restoration, dwayne/security-20261206, main, security/ace-latest-20261205.
- Other worktrees seen: dusty-finds-wp1, dusty-finds-ace-latest, dusty-finds-ace-branch, dusty-finds-ace-canal-town-b11dec2. Git called them prunable from one session; do not prune or delete.
- Backups folder: `C:\Users\dwens\dusty-finds-backups` (never overwrite files there).
- Never run reset, clean, checkout, pull, merge or rebase against `src/`; keep the stash.

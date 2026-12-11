---
tags: [workflow]
updated: 2026-12-11
---

# Studio vs Git workflow

Hub: [[Dusty Finds hub]] | Related: [[Branches and worktrees]], [[Security install method]]

- Team Create: Studio edits are shared with teammates immediately but are not live to players until published.
- Studio is often ahead of Git. Never pull or sync older source over newer Studio work.
- Script Sync: the handoff (2026-11-22) approved only `RestorationUIController`. In practice the notification scripts were not synced either, so they were installed by hand with a hash check. Never reconnect or sync a whole folder.
- Ace syncs Studio and Git himself and makes the commits.
- Handy hash rule: compare LF-normalized SHA-256 before and after every install.

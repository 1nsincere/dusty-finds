---
tags: [vault]
updated: 2026-12-11
---

# Obsidian vault setup

Hub: [[Dusty Finds hub]] | Second brain: [[Second Brain hub]] | Rule: [[Rule - Second brain workflow]]

- Obsidian lists three vaults: `C:\Users\dwens\dusty-finds\docs` (this one), `C:\Users\dwens\Hapag` (open at the time), `C:\Users\dwens\Creek`.
- The vault is inside the Git repo, so notes are untracked files in `docs/_second-brain` and will show in `git status` on branch Des.
- `docs\.obsidian` did not exist when checked; Obsidian recreates it when the vault is opened. Never edit `.obsidian` by hand. Add `.obsidian/` and `_second-brain/` to a local ignore (for example `.git/info/exclude`) so personal notes are not committed, or ask Ace before editing `.gitignore`.
- Existing team docs worth linking: [[STATUS]], [[03_Architecture]], [[06_Decisions]].

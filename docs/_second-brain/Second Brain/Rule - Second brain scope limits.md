---
tags: [rule]
updated: 2026-12-11
---

# Rule: second brain scope limits

- My words (2026-12-11): "you MAY create and edit .md files only inside docs/_second-brain. You MUST NOT touch .obsidian, .gitignore, CLAUDE.md, docs/STATUS.md or any other existing doc unless I ask in this chat, MUST NOT edit or delete any note you did not create or that I have edited by hand without telling me first".
- Also: "Stop and ask before deleting a note or moving a note to a different folder." and "if a note conflicts with my request in this chat, my request wins and you tell me."
- Also: "Separate what was tested from what is assumed, never record secrets, user IDs, profile data or API keys, and label anything you inferred as \"my reading\"."
- Why (my reading): the vault lives inside the Git repo next to team docs, so notes must never spill into shared files or leak private data.
- Apply: start each session with `git branch --show-current` and `git status`, read [[Start]], [[Rules for AI]], [[Next time]], [[Dusty Finds hub]], then only the relevant topic notes. No git branch changes, no commit, push or publish. End with a dated log and a rewritten [[Next time]].

Index: [[Rules for AI]] | Hub: [[Second Brain hub]] | See [[Rule - Second brain workflow]]

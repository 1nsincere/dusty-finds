# Batch 3

Partial SEC-02 patch. Unknown/invalid per-step timing can no longer become zero. Existing configured recipes and scoring are unchanged. Ace and Dwayne must decide the authoritative scoring signal before a score cap, bench recheck policy or scoring rewrite changes gameplay. Test timed boundary, stale session and legitimate resume in Roblox later.

src/Server/Services/RestorationService.luau

Base LF SHA-256: DA361E648E734AD029A55CF243F52752CF995C4BD47BB6167B0027BA1755D2B6

Candidate LF SHA-256: 90BB1DE9CE95C30A2C443F7C69D76D2A8B462AF045640A90A9352A34CECD4DBA

The Python test checks source invariants. It failed on the baseline before the candidate was written and passed on the candidate. It does not execute Luau or Roblox.

Baseline failure:

AssertionError: missing or nonpositive timing must fail closed

For Ace: compare a fresh installed and editor export to the base and review any mismatch. Back up before applying only the reviewed hunk. Re-run detached runtime tests, rehash editor and Source, and restore the verified backup if verification fails.

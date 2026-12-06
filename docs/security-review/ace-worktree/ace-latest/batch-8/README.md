# Batch 8

Partial SEC-08. Redact raw persistence errors and keys in two diagnostics. Keep event handling. Snapshot and delta field allowlists need an Ace-approved client inventory; no projection change included.

src/Server/Services/DataService.luau

Base LF SHA-256: 4E4C344E0347D2ACC2D5C9408EE39E90AE93F9F479DE43351601DC73F5FF5678

Candidate LF SHA-256: 26F09483706544FAC760C0A54766280063BC926521B8676CD014CC29ACD91C59

The Python test checks source invariants. It failed on the baseline before the candidate was written and passed on the candidate. It does not execute Luau or Roblox.

Baseline failure:

AssertionError: persistence diagnostics must not log profile keys or raw error messages

For Ace: compare a fresh installed and editor export to the base and review any mismatch. Back up before applying only the reviewed hunk. Re-run detached runtime tests, rehash editor and Source, and restore the verified backup if verification fails.

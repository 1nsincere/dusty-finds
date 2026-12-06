# Batch 4

SEC-04. Single in-flight request per player across load and snapshot extras. Keep the existing timeout and normal response. A duplicate returns nil and the original continues. Check retry behavior and disconnect cleanup with real scheduler before deployment.

src/Server/Services/DataService.luau

Base LF SHA-256: 4E4C344E0347D2ACC2D5C9408EE39E90AE93F9F479DE43351601DC73F5FF5678

Candidate LF SHA-256: E784BEED9C40A8C1F25C9357BE41F7C9D82D62CFCE47984961CE519E7E313F25

The Python test checks source invariants. It failed on the baseline before the candidate was written and passed on the candidate. It does not execute Luau or Roblox.

Baseline failure:

AssertionError: initial state must hold one slot per player across waiting and release it after return or error

For Ace: compare a fresh installed and editor export to the base and review any mismatch. Back up before applying only the reviewed hunk. Re-run detached runtime tests, rehash editor and Source, and restore the verified backup if verification fails.

# Batch 5

SEC-05. Reuses the accepted review candidate byte-for-byte. Previous identical baseline and candidate had 4 expected baseline failures and 11/11 patched passes in a detached Studio fixture. This checkout reran only the source contract. No Studio used in this task.

src/Server/Services/DoorbellService.luau

Base LF SHA-256: 97397AB0DC92FD54BB4DBFB7DFFF0829F0DDC79F31E16BEFD35A8B2FCA127C9B

Candidate LF SHA-256: 093F0BC08475EE6D28D8187968602747777C3C27660ABF0C2C3B692E4C4B2C8B

The Python test checks source invariants. It failed on the baseline before the candidate was written and passed on the candidate. It does not execute Luau or Roblox.

Baseline failure:

AssertionError: expired answers must be rejected before admission

For Ace: compare a fresh installed and editor export to the base and review any mismatch. Back up before applying only the reviewed hunk. Re-run detached runtime tests, rehash editor and Source, and restore the verified backup if verification fails.

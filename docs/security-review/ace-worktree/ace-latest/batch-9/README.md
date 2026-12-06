# Batch 9

SEC-09 documentation correction only. Preserve the compatibility declarations until Ace confirms no supported client relies on them.

docs/03_Architecture.md

Base LF SHA-256: DD71E6319EBBF2DCFAA3B385773067189BB2DCC1DD262D8862A7E97250A05E0C

Candidate LF SHA-256: CAA49BDFE466B589909BA480D35E05B9FCEBCCF3E459AD0F52A28164E1F9ED0D

The Python test checks source invariants. It failed on the baseline before the candidate was written and passed on the candidate. It does not execute Luau or Roblox.

Baseline failure:

AssertionError: checkout documentation must mark the legacy request unused

For Ace: compare a fresh installed and editor export to the base and review any mismatch. Back up before applying only the reviewed hunk. Re-run detached runtime tests, rehash editor and Source, and restore the verified backup if verification fails.

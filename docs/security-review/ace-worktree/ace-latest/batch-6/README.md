# Batch 6

Partial SEC-06. Reject malformed mixed lists as a whole before calling Dispose. Keeps valid ordered lists and existing duplicate handling. General UID/ID/string envelope rules need a separately reviewed client compatibility pass.

src/Server/Services/InventoryService.luau

Base LF SHA-256: BE87F214EA0C34DBAA2CA90D8D1CCC5492D862E75A41DC4E92F2627E6F3B248A

Candidate LF SHA-256: BB0F3A9AB08619E935CBD9B8883272FC3861977ECC8BCA938F8B89FACD17282E

The Python test checks source invariants. It failed on the baseline before the candidate was written and passed on the candidate. It does not execute Luau or Roblox.

Baseline failure:

AssertionError: dispose must reject non-dense or malformed lists before processing

For Ace: compare a fresh installed and editor export to the base and review any mismatch. Back up before applying only the reviewed hunk. Re-run detached runtime tests, rehash editor and Source, and restore the verified backup if verification fails.

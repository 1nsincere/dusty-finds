# Remote guard batch preflight

Halted at the required source gate. Dusty Finds: Restore & Sell (113871213495650) was in Edit mode. The 47 checked server and remote source hashes matched their latest recorded baselines after applying the recorded changes from prior batches.

ReviewCheck's CustomerUIController dependency has drifted from the last recorded Studio export:

- Recorded Studio LF SHA-256: 2F149EF8C823DDEA2E30DA3F84E3395A6BED77A22431542B649AFAAD8C780530
- Current Studio Source and editor LF SHA-256: F42D795B573FDF1299511D0AC3F3DABAE44A0E8CD8438A889E846066C4904D2D

The already available Ace checkout file has the same LF-normalized digest as the current Studio script, so it was used to produce the [full source diff](CustomerUIController.preflight.diff). The checkout digest was previously recorded as a checkout value expressly distinguished from the Studio checkpoint. No baseline was updated.

[The design and static audit](DESIGN.md) cover the 46 declarations and 44 registered server handlers found in the recorded scope. Both inactive compatibility declarations are identified. The proposed helper, production patches and detached tests were not produced or run after the mismatch. No change was made to Studio, Git history, profiles or sync mappings.

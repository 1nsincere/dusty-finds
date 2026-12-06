# Restoration session identity | blocked on preflight

RestorationController changed. RestorationUIController also has a fallback Exit sender at line 505. Include both client exit paths in review.

- **A:** UID-only/current-server-state can refuse exits without a matching active item. A delayed previous Exit and a legitimate new Exit for the same item UID are otherwise indistinguishable. A server-only revision or grace timer does not solve that.
- **B (recommend):** agree on a server-issued session token the client echoes on Exit. To carry telemetry/identity on initial Start, use an agreed request nonce or a token issued through an earlier handshake. Agree on the new wire fields and staged client/server rollover with Sean.

No patch or test beyond preflight. After approval test a late Exit, a current Exit, UID resume and repeated Exit. Install or restore all affected client/server scripts together after matching hashes.

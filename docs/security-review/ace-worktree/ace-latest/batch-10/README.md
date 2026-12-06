# Batch 10 ? Studio v14 compatibility (decision required)

Ace and Sean must reconcile the shop-sound feature before a broad sync. The captured Studio DataService schema is v14 with shopSounds, while this checkout is v13. The Studio request declaration and MonetizationService handler for shop sounds are absent here. A broad replacement would remove the server behavior clients in the newer Studio place may expect. Do not lower a version or edit saved data blindly.

Options: adopt Sean's shop-sound changes into the integration base, or intentionally defer the feature with a reviewed compatibility plan that preserves existing settings and avoids unresolved client waits. Confirm the desired integration commit and migration story first. Proposed fake tests: old and current profile fixtures retain fields on rejoin, both client/server feature states agree, and pass-gated selections persist. No patch or runtime test for this decision.

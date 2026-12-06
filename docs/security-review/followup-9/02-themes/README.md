# Atomic theme purchase

- **A (recommend):** validate every requested paint and balance before changing cash or ownership. Commit both without yielding, then publish the same deltas and analytics.
- **B:** build and validate a complete replacement ownership map before updating cash and ownership together. It adds validation/copy cost and can reject unrelated malformed paint ownership.

The test uses actual BuyTheme and the real Set/commit code with fake config and an active in-memory profile. The second paint is deliberately a malformed nested path. The baseline refunded cash but left the first paint owned and sent partial deltas. Both options pass 5/5, including ordinary buy and repeat. Final candidate regression: 18/18 suites on each option. The Follow-up 5 fake now binds the actual candidate CommitThemePurchase function to its in-memory profiles and injects a no-op analytics sink. MonetizationCheck loads candidate PaintService in the detached dependency tree. RestorationCheck uses its existing detached sources. The focused fixture uses the complete candidate DataService with fake profile and wire dependencies. No suite assertion or expected count changed. TEST-EVIDENCE.json contains the initial fixture wiring errors; FINAL-REGRESSION.json records the corrected runs.

After fixture integration passes, check Paint Bar, partly owned, VIP and free skin-set themes, insufficient funds, owned paint display and rejoin in an isolated place. Hash-preflight DataService and PaintService and install or restore them together.

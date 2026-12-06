# Follow-up 4 — staged review for Ace

Source of truth is Dusty Finds: Restore & Sell (113871213495650) in Edit mode. The audit checked live client sources, including approved versions that fire existing remotes or position the showroom model. See FIELD-INVENTORY.md for exact source lines, the consumer baseline manifest, and the unified diffs. The files here are review candidates. The shared place was untouched.

1. **DataService projection.** Bootstrap and deltas use the same explicit allowlist, including entitlements, stats and collection. Unknown roots and children stay server-only. Layout slots retain occupancy, and voucher counts survive without receipt history. Studio warns once per missing expected root when building a snapshot and uses the template default where available. Server getters, persistence and the template remain unchanged. Risk: an omitted or later added consumer field can show a placeholder until this projection is updated.
2. **NPC delivery.** Apply CustomerNpcService and CustomerUIController together. The owner receives quote and review attributes on PlayerGui. The rig retains public dialogue and mood cues. Generic Accept text replaces public price text in the prompt, while the owner bubble still gives the actual prices and warning. Review history and priority remain intact. Risk: ordering when PlayerGui is created or a rig streams in and around quote expiry requires two-client verification. Hold installation of this pair pending review: the existing ReviewCheck has two failures from its old public-attribute fixture. The focused fixture exercises the owner inbox explicitly.
3. **ProfileStore log redaction.** Two warnings omit keys and raw error text. Error signal arguments and package behavior remain unchanged. The fixture runs the real two warning function bodies in isolation; datastore failure was simulated.

## Verification

Snapshot fixture 3/8 → 8/8. NPC fixture 4/6 → 6/6. Log fixture 1/2 → 2/2. CashierCheck 25/25, HaggleCheck 13/13, PatienceCheck 23/23, CustomerQueueCheck 22/22, Cashier integration 41/41, RestorationCheck 53/53, MonetizationCheck 89/89. ReviewCheck 14/16 on the candidate (16/16 original), with the terminal public text and expiry expectations failing. RemoteGuard fixtures: Inventory 13/13, Cashier 18/18, Shipment 26/26, Travel 13/13. See TEST-RESULTS.md for check output and fixture limits. The standing Restoration and Monetization suites use their own fake DataService; the standalone snapshot suite exercises the projection directly.

## Install and rollback review

Immediately before an approved install, compare both editor text and Source against the baseline SHA-256. Stop on mismatch and review the diff. Export a new uniquely named backup outside the repo. Apply approved changes with ScriptEditorService:UpdateSourceAsync. Recheck editor text, Source and the candidate hash; repeat the detached fixtures. Keep the NPC pair atomic and restore both original sources together if verification fails. Keep the existing ReviewCheck assertions visible while adapting its fixture to the owner inbox.

## Screens to verify after installation is separately approved

- Initial HUD cash, XP, level and rating; inventory, item details and restoration resume; collection, exhibit and museum.
- Upgrade and dynamic pricing screens; entitlements, passes, vouchers, skins, paints, VIP, titles and achievements.
- Layout slots, settings and Reduce Effects, timers/shipments, progress, tutorial, Daily and group rewards, likes, ride, showroom and shop sounds.
- Owner and visitor at the same NPC: generic public prompt plus private owner prices/warning and review. Observe hover, reparent/stream-in, timeout, receipt and delta privacy with two clients.
- Use an isolated environment with authorized profiles or fakes. Persistence, physical touch, and real replication are not established by detached tests.

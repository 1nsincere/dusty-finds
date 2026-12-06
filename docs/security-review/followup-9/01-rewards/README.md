# Reward durability

DailyRewardService.Claim, GroupRewardService.Claim and ShipmentService.ClaimFreeDelivery grant before writing their marker and ignore the marker return. Detached baseline test: all three report success and grant when the marker write is refused. Immediate repeat and simulated rejoin pass with an intact marker. Rejoin reuses an in-memory saved-state stand-in.

- **A (recommend):** prepare all grant fields and the marker, recheck marker/capacity on the active profile, validate and commit with no yield. Group membership stays before preparation. Split crate item preparation from delivery notifications and golden charm consumption; split XP math from level attributes, analytics and notifications. Emit effects after successful commit.
- **B:** a constrained draft transaction shared by the three flows, with staged writes and explicit post-commit actions. Refuse a yielding writer. Broader and riskier than A.

No passing candidate yet. A profile-only rollback cannot reverse consumed session charms or immediate effects. Compensating through the same fallible Set does not provide the guarantee. Before installing, Ace and Sean should approve the shared preparation boundary. Check Daily, group membership refresh, free delivery lock, level-up and the charm with a refused claim in an isolated place. Preflight and install or restore the cooperating sources together.

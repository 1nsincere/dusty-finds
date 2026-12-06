# Remove two unused remote declarations

Live Studio source scan found only Shared.Remotes declarations, SecurityCoverageCheck exemptions and a ShopSocialService comment for these names. The Ace checkout scan agrees. No active caller or listener was found. Native checkout and Like prompts remain. Compare the attached architecture, coverage and fixture diffs.

Baseline fails the two removal assertions; candidate passes 3/3 and coverage moves from 46 inbound names to 44, plus three existing ride checks. The candidate integration runner passes 18/18. It loads fresh candidate coverage from an unparented ModuleScript and explicitly supplies candidate declarations, so it never modifies either installed source. Before applying, repeat the caller scan and hash-preflight both modules. Install or restore together. In isolated Play check native Like and Checkout prompts under their existing conditions without carrying out a real sale.

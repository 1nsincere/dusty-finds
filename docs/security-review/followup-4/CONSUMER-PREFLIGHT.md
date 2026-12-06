# Exposure follow-up 4 ? consumer side-effect gate

Recorded Dwayne's approval of UiTheme at LF SHA-256 BB7A3072D4E78CC376E0333CF6106CE4B28706BE80812C239F98A21C8CE77CE8. Its current read of entitlements at line 48 is required in any client projection.

Confirmed Dusty Finds: Restore & Sell (113871213495650) in Edit mode. All 102 recorded hashes matched their Studio editor and Source, including the proposed patch targets, Lib.RemoteGuard and all installed guarded services. The newly discovered dependencies also matched their last observed digests and editor text. The remaining gate is consumer behavior, not a new patch-target source mismatch.

Three additional Studio consumers send existing remotes. A fourth moves a showroom preview model. Those are legitimate feature behaviors, but the new scripts exceed the standing approval for read-only consumers. No production code was changed. Each unified diff below compares the live hash-verified source with its absence from the pinned checkout at 314edae3aa666e256e6da669df9b8bebc8d1cee5.

| Additional source | Studio LF SHA-256 | Observed literal/dynamic ClientState reads | Side-effect evidence | Unified diff |
| --- | --- | --- | --- | --- |
| SkinShowroomController | 968E7ACC0A6F71354C64CEBB077BFEBE26A4463D667C190CD507F9DC4764ADC0 | 71 Get settings.reduceEffects | No direct outbound remote or profile setter matched | [SkinShowroomController.consumer-preflight.diff](SkinShowroomController.consumer-preflight.diff) |
| SupplyShowroomController | 2E7315C5B5AB01B2636A73DBED8F860DCDC58D8BCE837A1947043B5B64345674 | 62 Get level; 66 Get settings.reduceEffects; 258 OnChanged level | 245 spot.model:PivotTo(target * spot.boxToPivot) | [SupplyShowroomController.consumer-preflight.diff](SupplyShowroomController.consumer-preflight.diff) |
| RideController | 65715951353975200606C402E22DF303DAE00895C4402CE16D8975F39CFC3226 | 61 Get entitlements; 72 Get settings.reduceEffects; 896 OnChanged entitlements | 787 Remotes.RequestSetRide:FireServer(rideId) | [RideController.consumer-preflight.diff](RideController.consumer-preflight.diff) |
| AchievementsController | EED61A0760E266F03EBC6133FB083458C76A230B5FB1408A4293206BFCC773FA | 55 Get stats; 189 Get titleChoice; 289 Get stats; 347 OnChanged (dynamic selector); 349 OnChanged titleChoice | 176 Remotes.RequestSetTitle:FireServer(def.id) | [AchievementsController.consumer-preflight.diff](AchievementsController.consumer-preflight.diff) |
| PerksPanel | 316B56C1D9D6DFCFDBFBAF3B088D67DDC4A391CCF0C2BFF13D153C10314C1C10 | 32 Get entitlements; 37 Get vip; 42 Get shopSounds | 149 Remotes.RequestSetVip:FireServer(field, if on then "" else id); 212 Remotes.RequestSetShopSound:FireServer("music", id); 222 Remotes.RequestSetShopSound:FireServer("doorbell", id) | [PerksPanel.consumer-preflight.diff](PerksPanel.consumer-preflight.diff) |
| Achievements | 0F73D2E324E170D4805311D487EC3BDE5D6FE709E1627CB7EC5B5D54C26DB353 | (shared dependency only) | No direct outbound remote or profile setter matched | [Achievements.consumer-preflight.diff](Achievements.consumer-preflight.diff) |

The prior 15 approvals and ProfileStore approval remain recorded. Requested code patches, complete transitive client field inventory and detached test runs remain pending at this gate. No Studio edit, backup or install, Play, transactions, sync changes, or Git changes.

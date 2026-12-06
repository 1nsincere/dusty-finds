# Exposure follow-up 4 resumed preflight

Dwayne approved the 15 prior current Studio hashes and the recorded ProfileStore hash. All agreed with Studio Source and editor in place 113871213495650 in Edit mode. The approved list is in APPROVED-BASELINES.csv.

The expanded read-only discovery examined 156 client-visible source containers for ClientState, GetInitialState or StateChanged references. It found six additional direct consumers, including UiTheme, and one shared achievement module referenced in the dependency sweep. UiTheme only entered this consumer set in Studio. Its current read at line 48 requires entitlements. Its LF-normalized SHA-256 differs from the pinned checkout reference, so the continued source gate was triggered before crafting or testing any patch.

| Instance | Observed LF SHA-256 | Source dependency evidence |
| --- | --- | --- |
| StarterPlayer.StarterPlayerScripts.Client.UiTheme | BB7A3072D4E78CC376E0333CF6106CE4B28706BE80812C239F98A21C8CE77CE8 | 48 Get entitlements |
| StarterPlayer.StarterPlayerScripts.Client.Controllers.SkinShowroomController | 968E7ACC0A6F71354C64CEBB077BFEBE26A4463D667C190CD507F9DC4764ADC0 | 71 Get settings.reduceEffects |
| StarterPlayer.StarterPlayerScripts.Client.Controllers.SupplyShowroomController | 2E7315C5B5AB01B2636A73DBED8F860DCDC58D8BCE837A1947043B5B64345674 | 62 Get level; 66 Get settings.reduceEffects; 258 OnChanged level |
| StarterPlayer.StarterPlayerScripts.Client.Controllers.RideController | 65715951353975200606C402E22DF303DAE00895C4402CE16D8975F39CFC3226 | 61 Get entitlements; 72 Get settings.reduceEffects; 896 OnChanged entitlements |
| StarterPlayer.StarterPlayerScripts.Client.Controllers.AchievementsController | EED61A0760E266F03EBC6133FB083458C76A230B5FB1408A4293206BFCC773FA | 55 Get stats; 189 Get titleChoice; 289 Get stats; 347 OnChanged (dynamic selector); 349 OnChanged titleChoice |
| StarterPlayer.StarterPlayerScripts.Client.PerksPanel | 316B56C1D9D6DFCFDBFBAF3B088D67DDC4A391CCF0C2BFF13D153C10314C1C10 | 32 Get entitlements; 37 Get vip; 42 Get shopSounds |
| ReplicatedStorage.Shared.Achievements | 0F73D2E324E170D4805311D487EC3BDE5D6FE709E1627CB7EC5B5D54C26DB353 | reference only |

UiTheme pinned checkout LF SHA-256: C7DC1BF7DE974A04E3BEAADE8DC34805F270F0691F2C0CEC9361F67F546306BC. Current Source and editor LF SHA-256: BB7A3072D4E78CC376E0333CF6106CE4B28706BE80812C239F98A21C8CE77CE8.

Stopped before a complete live field inventory, snapshot/delta projection, recipient-only NPC delivery, ProfileStore redaction, or detached tests. No Studio edits, backup, install, Play or Git state changes.

[Full unified diff](UiTheme.resumed-preflight.diff)

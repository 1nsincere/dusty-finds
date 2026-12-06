# Restoration Exit Option B, 2026-12-06

Installed in the shared Studio Edit place as one three-script set. The existing server-issued session ID is required for the Exit event. Both the primary controller and HUD fallback use it once confirmed. Missing and stale IDs leave the current session intact. The bench prompt streaming retry and restoration step timing are preserved.

| Studio script | LF SHA-256 before | LF SHA-256 after |
| --- | --- | --- |
| RestorationService | B5917A67E07B5175C20B2BB5A94AE01652E34677CD7F9E0234052468DA2B22BF | 57A87C9D8BDE2A0FE8D362495A1A8D588D7BD6014210B2098950E1F2C5AAF632 |
| RestorationController | F3B3397DB9BAF76E276EBC33AE7FE3AD0471B484986D095B1521630D03E02272 | 26EF8C919C32F70E1A049967F2DBDC7C0D34C1B4A5D3B355AEECA44AB4B9DD8B |
| RestorationUIController | BA66F6DB1A6B2807F4A46F625293398979EC77F70A28D166C6A232BD5BF5F5DA | C3CB13424A0468327A7D74147E716C6B7466FDAE6DF6B86B0F88148B0E1B4084 |

Detached fixture: baseline 9/18, installed 18/18. Broad detached runner: 18/18. Play, the native HUD fallback and the coordinated release remain unverified.

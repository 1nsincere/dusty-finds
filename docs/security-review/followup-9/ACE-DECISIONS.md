# Follow-up 9 | Ace decision sheet

Confirmed place 113871213495650 in Edit mode. No production changes.

| Package | Options and recommendation | Risk and reply needed |
| --- | --- | --- |
| 1. Reward durability | **A** claim-scoped preparation/commit, staged. Generic mutation framework deferred. | High. Review charm/XP effects and the six-file rollout. Real durability across servers is unverified. |
| 2. Theme purchases | **A** validate then update both fields. **B** validate and replace the ownership map. Recommend A. | Medium. Pick a variant and combine only its independent DataService hunk with Package 1. |
| 3. Restoration Exit | **A** client mitigation with unchanged UID wire. **B** server-issued Exit token. Recommend B. | High. Approve three-file rollout and eventual removal of legacy compatibility only after the client test. |
| 4. Dead remotes | **A** remove unused declarations and coverage/docs references, previously staged. **B** retain for downstream compatibility. Recommend A after a fresh caller scan. | Low. Confirm no downstream consumers. |
| 5. Movement | **A** advisory counts with server destination annotations, staged. **B** broader classification after calibration. Recommend A. | Medium. Approve retention and known admin/preview ambiguity. Keep the feature log-only. |

Additional admin review: /sbox uses the existing live allowlist and target matching. Ask Ace to review strict arity and all-or-nothing grant behavior together with Package 1.

Baseline 18/18 detached suites on this continuation. Focused candidate tests and limitations are in CONTINUATION-TEST-EVIDENCE.json. Original theme and dead-remote candidate 18/18 evidence remains in the earlier review artifacts. Native UI, ProfileStore cross-server persistence and movement under real replication remain unverified.

Expanded verification: Package 1 baseline 8/15 and candidate 15/15 with real EconomyService and a fake charm adapter. Package 3 Option B returned 18/18 in a separate detached regression pass with the candidate server module and updated fixture input for the token. All 21 new candidate source variants compiled. These results are also in CONTINUATION-EXPANDED-EVIDENCE.json.

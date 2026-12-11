---
tags: [security]
updated: 2026-12-11
---

# Security hardening program

Hub: [[Dusty Finds hub]] | Related: [[Security install method]], [[Security open items]], [[Decision - Security work authorized]]

Installed in Studio (uncommitted, unpublished): DoorbellService, InventoryService, RestorationService, RestorationController, RestorationUIController, DataService, ProfileStore, EconomyService, CashierService, ShipmentService, TravelService, MonetizationService, AdminService (Studio-only /sbox fix), Lib.RemoteGuard, Server.Tests.SecurityCoverageCheck.

Ideas used: server authoritative design; RemoteGuard (validate payload, then rate limit, then refuse); client snapshot allowlist in DataService; SecurityCoverageCheck 49/49; one-command runner with 18 suites.

Review folders: `C:\Users\dwens\dusty-finds-wp1\security-review` (followup-3 to followup-9, FINDINGS.md, PLAN.md).

Tested vs not: fixtures and suites passed. A live Play pass by me (allowlist, purchase and reward guards, restoration) was not reported.

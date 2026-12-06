# Ace latest ? security comparison and review candidates

- Branch: security/ace-latest-20261205 (no upstream).
- Base: origin/Ace_LatestUpdates, 314edae3aa666e256e6da669df9b8bebc8d1cee5, 2026-12-05 09:44:57 SGT. Temporary Staff planning commit.
- origin/main: b516f69dac199b7c49110b63220e9b516636e908. Ace tip versus main differs in docs, Blender guidance, decor-building tools, and Seasons config. No inbound remote or commerce handler differs between those two tips. Sean's newer corner-ui branch is a separate line of work.
- New checkout had a clean tracked baseline. Candidate sources are review artifacts only. No application, Studio connection, mapping operation, or real play/data action. No mapping was created and no project sync manifest was found. External Studio mapping state cannot be independently confirmed without inspecting Studio.

## Finding status at selected HEAD, before review patches

| ID | Status | Evidence at Ace tip |
|---|---|---|
| SEC-01 | Still present | MonetizationService:222?236,325?358 and DataService:316?356 separate in-memory mutation from durable persistence; recent voucher ID retention is bounded. Batch 1 needs Ace's durable contract. |
| SEC-02 | Still present | RestorationService:175?207,224?234 checks session, ownership, step and time but uses the submitted score. Batch 3 fixes only the unknown timing fallback. |
| SEC-03 | Still present | InventoryService:227?246,301?313; DailyRewardService:57?74 and GroupRewardService:80?82. A failed credit or claim write is not an atomic transition. Batch 2 needs Ace's transaction policy. |
| SEC-04 | Still present | DataService:414?435, rate-limited initial state waits up to 60 s with no in-flight cap. Batch 4 candidate. |
| SEC-05 | Still present | DoorbellService:368?386,434. Deadline is checked by the sweep only. Batch 5 candidate. |
| SEC-06 | Still present | InventoryService:349?361 checks array length but iterates mixed keys; Lib.Validate supplies optional bounds but caller policy varies. Batch 6 fixes disposal shape only. |
| SEC-07 | Not judgeable at runtime | Validate:89?110, TravelService:80?111, HoursService:236?250. Static code uses server-selected destinations and replicated position; shutter and actual network physics behavior not exercised. Batch 7 is a decision. |
| SEC-08 | Still present | DataService:400?404 and 426?435 send raw failure text to diagnostics and return a full owner snapshot. Config.Admins is visible metadata, with authorization on the server. Batch 8 redacts the two ProfileStore callbacks; client data projection is open. |
| SEC-09 | Still present | Shared.Remotes declares legacy requests; InventoryService:340?346 refuses Quick Sell; docs/03_Architecture.md:258 still describes remote checkout. Batch 9 fixes the checkout documentation. |

## New checkout integration risk

Compared with the Dec 5 Studio snapshot, this checkout is missing version-14 shop-sound support in DataService, MonetizationService and Shared.Remotes. Synchronizing these files could remove the live pass-gated handler and leave a client depending on a missing remote. Batch 10 records the compatibility decision. This is a source integration risk, not evidence of a data-loss incident. The latest Ace-only commits did not add a runtime entry point to the reviewed security systems.

Static checks still found Platform ownership verification in MonetizationService:142, TextService filtering and fail-closed handling at 423?427, server-ID admin authorization at AdminService:872,898 and Studio-only DevTools at DevTools:576. TravelService:122 bounds destination strings and the server resolves the destination, enforces cooldown and checks current state. No new reachable admin endpoint was established. No numeric credit overflow or cross-server duplicate was reproduced. No client/direct receipt claims were executed.

## Incoming source versus recorded Studio sources

The Studio column uses the Dec 5 security snapshot for server/shared code. For CustomerUIController and the two added test modules with exports, it uses the older verified WP3/WP4 checkpoints. They are not fresh Studio observations. A different hash means that linking could replace installed script content. Absence from disk is likewise a sync risk and the exact reconcile behavior depends on Script Sync direction and the dialog. Keep the separately staged doorbell candidate; HEAD is identical to the earlier unabbreviated Studio baseline for that service. The table calls unrecorded client/test paths unverified.

| Path | Recorded Studio LF SHA-256 | origin/main LF SHA-256 | Ace tip LF SHA-256 | Ace compared to recorded Studio |
|---|---|---|---|---|
| src/Client/Controllers/CustomerUIController.luau | 2F149EF8C823DDEA2E30DA3F84E3395A6BED77A22431542B649AFAAD8C780530 | F42D795B573FDF1299511D0AC3F3DABAE44A0E8CD8438A889E846066C4904D2D | F42D795B573FDF1299511D0AC3F3DABAE44A0E8CD8438A889E846066C4904D2D | Different |
| src/Client/Controllers/TownsfolkController.luau | Unverified | 231CBE48BA6FFF73D689CBF93C9227E1E726810F076FC6029092DFA90561ED44 | 231CBE48BA6FFF73D689CBF93C9227E1E726810F076FC6029092DFA90561ED44 | No comparable Studio export |
| src/Client/TownTalk.local.luau | Unverified | 1D627185D304F0C7C2A606A3C3BA0477195FBAE5B7E7D6A0EE46180E994AA177 | 1D627185D304F0C7C2A606A3C3BA0477195FBAE5B7E7D6A0EE46180E994AA177 | No comparable Studio export |
| src/Server/Lib/Validate.luau | 0F770DDAFB8B47CAB275731B89CD3337799582BD24020D196DC08963F7143669 | 0F770DDAFB8B47CAB275731B89CD3337799582BD24020D196DC08963F7143669 | 0F770DDAFB8B47CAB275731B89CD3337799582BD24020D196DC08963F7143669 | Identical |
| src/Server/Services/AdminService.luau | C0E4F95B3D360F1E60C53A9395DF2ED1402FC429F29429C3F22D3539E0161D37 | C0E4F95B3D360F1E60C53A9395DF2ED1402FC429F29429C3F22D3539E0161D37 | C0E4F95B3D360F1E60C53A9395DF2ED1402FC429F29429C3F22D3539E0161D37 | Identical |
| src/Server/Services/CashierService.luau | 14FFC7A1E39B381572C4B411582F224F10B3640C6FCFE3CC05B962860122020C | 14FFC7A1E39B381572C4B411582F224F10B3640C6FCFE3CC05B962860122020C | 14FFC7A1E39B381572C4B411582F224F10B3640C6FCFE3CC05B962860122020C | Identical |
| src/Server/Services/CustomerNpcService.luau | A9E6E14A5DB2286EA319300BE237FC856C0A334D2140858200DD20E7AF45E9F2 | A9E6E14A5DB2286EA319300BE237FC856C0A334D2140858200DD20E7AF45E9F2 | A9E6E14A5DB2286EA319300BE237FC856C0A334D2140858200DD20E7AF45E9F2 | Identical |
| src/Server/Services/CustomerService.luau | A0FB12B237CCA4ED0CD7B208FB172F8847A11D662B2087AF2B39B32C22291EDB | A0FB12B237CCA4ED0CD7B208FB172F8847A11D662B2087AF2B39B32C22291EDB | A0FB12B237CCA4ED0CD7B208FB172F8847A11D662B2087AF2B39B32C22291EDB | Identical |
| src/Server/Services/DataService.luau | 6058B047368EE4A696ED3AB16C6CD5771A745F8ECDFD93DDF89496CFF10E55DC | 4E4C344E0347D2ACC2D5C9408EE39E90AE93F9F479DE43351601DC73F5FF5678 | 4E4C344E0347D2ACC2D5C9408EE39E90AE93F9F479DE43351601DC73F5FF5678 | Different |
| src/Server/Services/DevTools.luau | 7D358C6A9348DD16988913AC997D2AF276D58CDB84CABF73128E9A2A64E378A5 | 7D358C6A9348DD16988913AC997D2AF276D58CDB84CABF73128E9A2A64E378A5 | 7D358C6A9348DD16988913AC997D2AF276D58CDB84CABF73128E9A2A64E378A5 | Identical |
| src/Server/Services/DoorbellService.luau | 97397AB0DC92FD54BB4DBFB7DFFF0829F0DDC79F31E16BEFD35A8B2FCA127C9B | 97397AB0DC92FD54BB4DBFB7DFFF0829F0DDC79F31E16BEFD35A8B2FCA127C9B | 97397AB0DC92FD54BB4DBFB7DFFF0829F0DDC79F31E16BEFD35A8B2FCA127C9B | Identical |
| src/Server/Services/InventoryService.luau | BE87F214EA0C34DBAA2CA90D8D1CCC5492D862E75A41DC4E92F2627E6F3B248A | BE87F214EA0C34DBAA2CA90D8D1CCC5492D862E75A41DC4E92F2627E6F3B248A | BE87F214EA0C34DBAA2CA90D8D1CCC5492D862E75A41DC4E92F2627E6F3B248A | Identical |
| src/Server/Services/MonetizationService.luau | D35C08AD3FA610B38BBD2705EB40B23177AE9806DE6C0060B39E088D6C0C7CEA | 29EB68F13A96B5194507F05730B806ECFEB02D983C181F35E91C8F6EF9F3E799 | 29EB68F13A96B5194507F05730B806ECFEB02D983C181F35E91C8F6EF9F3E799 | Different |
| src/Server/Services/RestorationService.luau | DA361E648E734AD029A55CF243F52752CF995C4BD47BB6167B0027BA1755D2B6 | DA361E648E734AD029A55CF243F52752CF995C4BD47BB6167B0027BA1755D2B6 | DA361E648E734AD029A55CF243F52752CF995C4BD47BB6167B0027BA1755D2B6 | Identical |
| src/Server/Services/TravelService.luau | 9E30B18A3B6E64C4A7F8EF04A97BEDB7387569DCEF6B66192B59BCC8B98EC43B | 9E30B18A3B6E64C4A7F8EF04A97BEDB7387569DCEF6B66192B59BCC8B98EC43B | 9E30B18A3B6E64C4A7F8EF04A97BEDB7387569DCEF6B66192B59BCC8B98EC43B | Identical |
| src/Server/Tests/CashierCheck.luau | Unverified | BCF06505D1866156B72318541B39C998DCBE599F95508E31F850F57426EB4747 | BCF06505D1866156B72318541B39C998DCBE599F95508E31F850F57426EB4747 | No comparable Studio export |
| src/Server/Tests/CustomerQueueCheck.luau | Unverified | 8FDE7307C1054D898C0B287823BA9D6031AF6CF53C79A35B1640DF9A5EBBE2E0 | 8FDE7307C1054D898C0B287823BA9D6031AF6CF53C79A35B1640DF9A5EBBE2E0 | No comparable Studio export |
| src/Server/Tests/HaggleCheck.luau | 63BB2A6DAA50AD309EEB4883E761D716E592C8698C26871942C80196754DC637 | 63BB2A6DAA50AD309EEB4883E761D716E592C8698C26871942C80196754DC637 | 63BB2A6DAA50AD309EEB4883E761D716E592C8698C26871942C80196754DC637 | Identical |
| src/Server/Tests/PatienceCheck.luau | Unverified | Absent | Absent | Unverified / absent |
| src/Server/Tests/ReviewCheck.luau | 54B5330A2EA9B97BD6AE0BCE404FB2FF2FED4DF1267150F86E57CB535C0E3FD9 | 54B5330A2EA9B97BD6AE0BCE404FB2FF2FED4DF1267150F86E57CB535C0E3FD9 | 54B5330A2EA9B97BD6AE0BCE404FB2FF2FED4DF1267150F86E57CB535C0E3FD9 | Identical |
| src/Shared/Config/CustomerHaggling.luau | 81A757EA6D42BE14D7B89FC8590F17D0FDB694051A5772508DE3E18F3576D58A | 81A757EA6D42BE14D7B89FC8590F17D0FDB694051A5772508DE3E18F3576D58A | 81A757EA6D42BE14D7B89FC8590F17D0FDB694051A5772508DE3E18F3576D58A | Identical |
| src/Shared/Config/CustomerPatience.luau | CBBA34854554D3D2DA5D8B4DF5D0C5A6276698FA82BB48ECC2B1DC26EC744D6C | CBBA34854554D3D2DA5D8B4DF5D0C5A6276698FA82BB48ECC2B1DC26EC744D6C | CBBA34854554D3D2DA5D8B4DF5D0C5A6276698FA82BB48ECC2B1DC26EC744D6C | Identical |
| src/Shared/Config/CustomerReviews.luau | 4B8ECFAE50934B6B78E1F5E4DB24832458DF9523FD4B3FAC50C5647B36B1309E | 4B8ECFAE50934B6B78E1F5E4DB24832458DF9523FD4B3FAC50C5647B36B1309E | 4B8ECFAE50934B6B78E1F5E4DB24832458DF9523FD4B3FAC50C5647B36B1309E | Identical |
| src/Shared/Config/Townsfolk.luau | 46FF1493258C8838DF7C438B9EAB6FD2DA4194DD4CF65B726D28CA9B24D9974C | 46FF1493258C8838DF7C438B9EAB6FD2DA4194DD4CF65B726D28CA9B24D9974C | 46FF1493258C8838DF7C438B9EAB6FD2DA4194DD4CF65B726D28CA9B24D9974C | Identical |
| src/Shared/Remotes.luau | AAB2E4625564D4268DBE49A30A587B08F85C1DF7A66EAB0B4691DB628CFD9B75 | 07675286463BEBE67558C773A7459D0F00EF09B2DB11870A76806C728BA20E33 | 07675286463BEBE67558C773A7459D0F00EF09B2DB11870A76806C728BA20E33 | Different |

## Patch inventory

| Batch | Base LF SHA-256 | Candidate LF SHA-256 |
|---|---|---|
| batch-1 | ? | ? |
| batch-2 | ? | ? |
| batch-3 | DA361E648E734AD029A55CF243F52752CF995C4BD47BB6167B0027BA1755D2B6 | 90BB1DE9CE95C30A2C443F7C69D76D2A8B462AF045640A90A9352A34CECD4DBA |
| batch-4 | 4E4C344E0347D2ACC2D5C9408EE39E90AE93F9F479DE43351601DC73F5FF5678 | E784BEED9C40A8C1F25C9357BE41F7C9D82D62CFCE47984961CE519E7E313F25 |
| batch-5 | 97397AB0DC92FD54BB4DBFB7DFFF0829F0DDC79F31E16BEFD35A8B2FCA127C9B | 093F0BC08475EE6D28D8187968602747777C3C27660ABF0C2C3B692E4C4B2C8B |
| batch-6 | BE87F214EA0C34DBAA2CA90D8D1CCC5492D862E75A41DC4E92F2627E6F3B248A | BB0F3A9AB08619E935CBD9B8883272FC3861977ECC8BCA938F8B89FACD17282E |
| batch-7 | ? | ? |
| batch-8 | 4E4C344E0347D2ACC2D5C9408EE39E90AE93F9F479DE43351601DC73F5FF5678 | 26F09483706544FAC760C0A54766280063BC926521B8676CD014CC29ACD91C59 |
| batch-9 | DD71E6319EBBF2DCFAA3B385773067189BB2DCC1DD262D8862A7E97250A05E0C | CAA49BDFE466B589909BA480D35E05B9FCEBCCF3E459AD0F52A28164E1F9ED0D |
| batch-10 | ? | ? |

Each of batches 3, 4, 5, 6, 8 and 9 has a source-contract test that failed on the baseline before the candidate was written and passed on candidate bytes. Git apply --check passed on the combined review diffs. These are static assertions and patch applicability checks. Batches 1, 2, 7 and 10 contain decisions and proposed fake-data tests only. Batch 5 includes its earlier actual detached fixture; its identical production and candidate hashes let Ace relate the prior 11/11 result, but it was not rerun here.

Studio is expressly out of scope and neither Luau nor Lune was found on PATH. Engine-dependent CashierCheck, HaggleCheck, PatienceCheck, CustomerQueueCheck, ReviewCheck, cashier integration, DoorbellExpiryCheck and DevTools suites therefore were not run. No claims about Luau compilation, real receipts, cross-server recovery, concurrent requests, native prompts, synchronization behavior, or multi-client results. Before installing any named patch, compare fresh Studio/editor hashes, preserve a backup, run independent fresh detached modules and review results before deciding on rollback.

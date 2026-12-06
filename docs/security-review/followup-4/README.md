# Exposure follow-up 4 preflight

Halted before staging at Dwayne's hash gate. Dusty Finds: Restore & Sell (113871213495650) was confirmed in Edit mode. The 55 available recorded Studio hashes matched, including DataService, CustomerNpcService, CustomerUIController and the installed remote-guard sources. No Studio source or instance was changed and no tests or Play session ran.

ClientState matches the pinned Ace checkout (commit \`314edae3aa666e256e6da669df9b8bebc8d1cee5\`) at LF SHA-256 \`C4F04DFA20564165006B24B61F9EB69AF5B00315D5023DC622AC9AFDBEF28C46\`. The wider comparison covered 46 potential client state consumers selected by snapshot/delta references in that checkout. Fifteen have different current Studio source. The checkout hashes are versioned comparison references; they are not a claim that these client files had previously approved Studio hashes. No later recorded Studio baseline was found for them. Both checkout and Studio LF-normalized hashes were independently verified before writing these diffs.

ProfileStore is a Studio package with no recorded matching historical source hash found in the audit and staging records. Its current editor and Source agree at \`AD43737203688B8E88CAB34EBE8C483000C157E53BFB41E35F1B49EE89D0C95F\`. Treat this as an observation only until approved as the baseline.

All three proposed code changes remain pending. The complete live consumer/field inventory has not been established, so an allowlist from the checkout could drop fields used by the Studio-only client updates.

| Client source | Checkout LF SHA-256 | Current Studio LF SHA-256 | Unified diff |
| --- | --- | --- | --- |
| src/Client/Controllers/AdminController.luau | \`AE12E00DAEA89019C5BFDBA987F52A73246E5FA6C052F34BDEE8CFD4492FE1FD\` | \`88E48EB1E95D5DCA8D726FEF96187A0D2B14E13E0B4DDE05B30913644BFC16EE\` | [1 hunks](AdminController.preflight.diff) |
| src/Client/Controllers/AuraController.luau | \`391D8F3EA0323DEDBF1A5AF099665735D09E7547DCCEA6E6ECA963F8EA92E0F8\` | \`84D0378F48C636BF113DBE06FDBB8A732C861EE0A314AFA0D839594050C5C9D5\` | [1 hunks](AuraController.preflight.diff) |
| src/Client/Controllers/ChristmasController.luau | \`FCD400D6CD3170ED8A3074A11283B38C7F8A83F8F1E87700FA67145D5CADA937\` | \`865092C163BBB4EF9A14A1BF7F54B4A7D70E9E75B1514C7EEACB19861486711C\` | [2 hunks](ChristmasController.preflight.diff) |
| src/Client/Controllers/CollectorsCornerController.luau | \`AB9D48A8D94D95ADAB2C3883F0CF8697571C803FC27C3676E36EEA8AB91A69EA\` | \`FB15D22552D1D430FF383FAD11612A44344D5B827337B03C4C8C250F0B2D0583\` | [6 hunks](CollectorsCornerController.preflight.diff) |
| src/Client/Controllers/FlairController.luau | \`743B9797F602549E1B2EA78C4830B4CF3D9E547C0ECA1CDCC56111E1FF805CC1\` | \`BC912DE362308FC5674A797851E8EC1EF7C6069161D5CDB87658D9FD05E28FA1\` | [6 hunks](FlairController.preflight.diff) |
| src/Client/Controllers/HudLayoutController.luau | \`41B733EC5989474B384ECCA28B75BBCDFD11F459459AECC9434D0F395B7C4434\` | \`9C8D6F5238C42072D9BCE225963473538F82258CA435A6667806B881BEDBDD27\` | [2 hunks](HudLayoutController.preflight.diff) |
| src/Client/Controllers/InventoryController.luau | \`DA7C4D2572713FFE397D2DCFB3DF4A4FF16A3BB1957D1E7AE226C59D3680C0B7\` | \`3FB9286C7A0DD77540F3945EB9DB78E0F69C0EF87E74B417D044F246B76C085D\` | [11 hunks](InventoryController.preflight.diff) |
| src/Client/Controllers/PaintShopController.luau | \`2FD1450B73D449345A589E6CD568A581CECCFFFC92001EDEA279F41B74B5111D\` | \`BF4DF32205EC36F3200C7BA7FFCED00012096173EBD27AEB5C4D5B71DB3AD77E\` | [2 hunks](PaintShopController.preflight.diff) |
| src/Client/Controllers/PreviewController.luau | \`5248D4C00F8F6326404F79B4D5269FC7F742F053A9207200C52BDC4973BE9D0E\` | \`066C900857A4874934A227A677CA6324F8F10E79CEED6BFDAFCEC27644F0F2BC\` | [8 hunks](PreviewController.preflight.diff) |
| src/Client/Controllers/ShopController.luau | \`F2212874876835CD31D8D785CC22A4DFEAEA96C0E3D30FC22D12671E6D6FDB08\` | \`090D100396E753DA93D21445914A7034DA0D423958D5EFFB209A761EF4C83F66\` | [2 hunks](ShopController.preflight.diff) |
| src/Client/Controllers/SkinModelController.luau | \`E361012B95434D7A4997BBB938ECD37B7135BDD7383B2CF8C37A801A9B426017\` | \`3F55DAB605CEF29D8D65751A5E96588B14F4AE9468589226667D7C571BABF122\` | [1 hunks](SkinModelController.preflight.diff) |
| src/Client/Controllers/SkinShopController.luau | \`953BB7B763292826820860925C6CDDD2067C24105662BEEB036934FC2C06469F\` | \`FB8386F921CC41A74D49CD4CD2AA638F6F2B4486A60C33B7D78D833DB0E86D1F\` | [1 hunks](SkinShopController.preflight.diff) |
| src/Client/Controllers/SoundController.luau | \`6D829AB287DECAF62C9630461B9FBD93EADDDD205440A0ACE2A4097FDF1259B0\` | \`4D6E3CD32BC545DE387C26C42F9BE8B06762329DCE887BF97154BC68380A5031\` | [6 hunks](SoundController.preflight.diff) |
| src/Client/Controllers/TitlesController.luau | \`CD3FC75F0B231E380AEC39733ADD4642051CA424E2BFAF44EA54B362CC1408A6\` | \`FF1CF44AB9C47431CD7327187BCF12BBFC2B2F4AFD043431B628039C867EF6E7\` | [5 hunks](TitlesController.preflight.diff) |
| src/Client/Main.local.luau | \`63CACC95CAC0492A79DD1EB112903EC2D61B4B8EB84406AE91070B5EA2B7A672\` | \`3C65A38E8CF199F2448D26895CC36D3A976AA398C4458688C6DC4142F6925489\` | [3 hunks](Main.local.preflight.diff) |

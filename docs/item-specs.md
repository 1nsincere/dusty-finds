## alarm-clock

- **Size (W × H × D):** `2.4 × 2.2 × 1.3` studs (upright on Y=0, facing +Z, wider than tall)
- **Tier & Gameplay Fit:** Standard workbench item; sized so the drum, face, bells, and feet are easy to wash, wipe, scrape, and inspect on a workbench or shelf without clipping.
- **Sub-Parts:** `BodyDrum`, `ClockFace`, `HourHand`, `MinuteHand`, `SecondHand`, `LeftBell`, `RightBell`, `SnoozePost`, `CarryHandle`, `FootL`, `FootR`
- **Colors & Materials:**
  - Coral-red casing (`#D94B38`, `SmoothPlastic`)
  - Cream clock face (`#F6F1DF`, `SmoothPlastic`)
  - Warm brass twin bells & accents (`#C8A45D`, `Metal`)
  - Dark brown clock hands, numbers, and trim/outlines (`#3A261D`)
- **Visual Look:** Chunky, approachable stylized 3D retro prop matching `alarm-clock.png`—round drum body, cream dial with hands set around ~10:10, two dome bells on top with a curved carry handle and center snooze post, and two angled front support feet[cite: 3].


---

# Phase 2 (Tier 3) modeling specs: 30 chest items

Source of truth for ids/recipes: `src/Shared/Config/Items.luau` (synced from Studio 2026-12-02). Pipeline rules: `docs/Blender_Pipeline.md`. Status: 0 of 30 models exist in `ReplicatedStorage.Assets.Items`.

## Shared rules (from Blender_Pipeline.md)
- 1 Blender unit = 1 stud, Z up. One Blender object per material group, named for its part (`Body`, `Lid`). No textures.
- Triangles: target 3,000-5,000 per item; hard limit 20,000 per mesh; max 60 parts in the wrapped model.
- Rig: `Base` (PrimaryPart plate, never rotated), `DirtSpots` (Wipe), `RustSpots` (Scrape), `PolishSurfaces`, `Sockets` + `LooseParts` with matching names (Reassemble/Replace; add decoys for Replace), `TestPoint` (Test). Spots 0.6 studs ON the outer surface. Anchored, CanCollide false. Never rename config ids.
- Colours: no bright yellow-gold (`FFD43B`) as the main colour (Golden variants use it); never recolour an item to a rarity colour (UiTheme). Use brass `B08D57`, chrome `C9CED6`, walnut `9C6B43`, royal blue `2E4A7D`, teal `1F7A7A` etc. Mythic+ gold accents should be deeper / polished, not `FFD43B`.

## Size and poly budget by rarity (PROPOSED: needs team OK for the centerpiece caps)
| Rarity | Width (studs) | Tris target | Visual tier | Look |
|---|---|---|---|---|
| Epic | 1.6-2.2 | 3,000-4,000 | 6/10 | Clean collector piece, 2-3 materials |
| Legendary | 2.0-2.6 | 4,000-5,000 | 7-8/10 | Ornate, inlays, multi-part |
| Mythic | up to 3.2 | 5,000-8,000 | 9/10 | Centerpiece, tiered base, gems |
| Secret | up to 3.2 | 5,000-8,000 | 9.5/10 | Arcane, translucent/Neon core |
| Relic | up to 3.2 | 6,000-10,000 | 10/10 | Showpiece; still under 20,000 per mesh |
Open question: the shelf/bench camera fits the 1.6-2.2 stud items; the 3.2 cap needs a bench camera + shelf footprint check before we commit. Phones show many items per shelf, so keep Mythic+ near the low end of the tris range.

## The 30 items
Rig part = the Reassemble/Replace part name (a Socket and a LooseParts piece with that name). Test = minigame style.

### Clockwork (crate `Clockwork`)
| ID | Rarity | Steps beyond Wipe/Scrape/Polish | Test |
|---|---|---|---|
| BrassPocketSeismograph | Epic | Reassemble `Needle` | Shake |
| ClockworkNightingale | Epic | Reassemble `Wing` | Wind |
| GrandfatherOfTime | Legendary | Replace `Pendulum` | Tick |
| PerpetualChronosphere | Mythic | Reassemble `Ring` | Wind |
| ToymakersBrassHeart | Secret | Reassemble `Key` | Wind |
| GrandAutomatonScribe | Relic | Replace `Quill` | Wind |

### Royal Auction (crate `RoyalAuction`)
| ID | Rarity | Steps | Test |
|---|---|---|---|
| CrownTopSwaggerCane | Epic | Replace `Ferrule` | none |
| RoyalHeraldsBugle | Epic | Reassemble `Mouthpiece` | Play |
| CoronationChalice | Legendary | Replace `Gem` | none |
| CrownOfTheFirstKing | Mythic | Reassemble `Arch` | none |
| LostSignetOfTheUsurper | Secret | Replace `Stone` | none |
| ImperialFabergeCarriageEgg | Relic | Reassemble `Door` | Wind |

### Porcelain & Silk Vault (crate `PorcelainVault`)
| ID | Rarity | Steps | Test |
|---|---|---|---|
| CeladonIncenseCenser | Epic | Replace `Lid` | Shake |
| LacqueredKotoZither | Epic | Reassemble `String` | Play |
| KintsugiMoonJar | Legendary | Reassemble `Shard` | none |
| VaseOfAThousandKoi | Mythic | Reassemble `Koi` | none |
| ImperialJadeCicada | Secret | Replace `Wing` | none |
| CelestialDragonClepsydra | Relic | Reassemble `Valve` | Tick |

### Grand Museum (crate `GrandMuseum`)
| ID | Rarity | Steps | Test |
|---|---|---|---|
| ScarabSunDial | Epic | Reassemble `Gnomon` | none |
| AthenianOwlAmphora | Epic | Reassemble `Handle` | none |
| AntikytheraFragment | Legendary | Replace `Gear` | Wind |
| PharaohsSingingScarabMask | Mythic | Reassemble `Inlay` | Wind |
| WhisperingObsidianSkull | Secret | Replace `Jaw` | none |
| ArkOfTheStarKeepers | Relic | Reassemble `Lid` | Switch |

### Sovereign Chest (crate `SovereignChest`)
| ID | Rarity | Steps | Test |
|---|---|---|---|
| PlatinumRubberDuck | Epic | (Wipe, Scrape, Polish only; reskin of RubberDuck) | Shake |
| SirClankGildedEdition | Epic | Reassemble `Arm` (reskin of TinRobot) | Wind |
| DiamondNeedleGramophone | Legendary | Replace `Needle` (reskin of Gramophone) | Play |
| RestorersMiniatureShop | Mythic | Reassemble `Sign` | Switch |
| HourglassOfInfiniteDust | Secret | Replace `Sand` | Shake |
| SovereignsCrownOrrery | Relic | Reassemble `Ring` (reskin of StarlightOrrery) | Wind |

Notes
- All 30 include Wipe, Scrape and Polish. Only Reassemble/Replace/Test differ.
- The Phase 1 doc says the 15 part names are FINAL. Many Phase 2 part names (`Quill`, `Koi`, `Shard`, `Gnomon`, `Inlay`, `Sand`, `Jaw`, `Valve`...) are new: check `RestorationController`/minigame code accepts arbitrary part names before rigging.
- Phase 2 is not yet in `docs/02_Economy.md`; STATUS.md and 02 still say 26 items.

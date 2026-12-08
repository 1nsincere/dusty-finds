# Gamepass + Robux product icon prompts (Sean + Claude, 2026-12-08)

New icons for every gamepass and the cash / potion products, in the same **cartoon sticker** style as the tier 3 item
icons (`tier3_icon_prompts.md`), so the whole store looks like one artist drew it.

## Why the old pass art looks "AI"
The old tiles (`assets/gamepass-icons`) have the usual AI tells: sunburst light rays, floating coins and sparkles everywhere,
bokeh dots, a glassy glowing rounded-square frame, everything shiny, and baked-in text that comes out wrong ("PARLER").
The new rules ban all of that. The **game** draws the name, price and the round coloured badge (CollectorsCornerController),
so the picture is only **one object on white**.

## How to make one
1. Paste the template into Gemini (or Figma's image generator, model `gemini-3.1-flash-image`, 1024 x 1024) with
   `{SUBJECT}` filled from the tables below.
2. Throw it away and try again if it breaks a rule in **Reject if** below. Usually 1 to 3 tries.
3. Save it as `assets/gamepass-icons-v2/<Id>.png`, where Id is the config id in the table (e.g. `DoubleCash.png`).
4. Clean all of them (white background removed, trimmed to the same framing, 512 px):
   ```
   set DF_ICONS_IN=C:\Users\Seanl\dusty-finds\assets\gamepass-icons-v2
   set DF_ICONS_OUT=C:\Users\Seanl\dusty-finds\assets\gamepass-icons-v2\clean
   set DF_ICONS_KEEP_NAMES=1
   "C:/Program Files/Blender Foundation/Blender 5.3/blender.exe" --background --python tools/blender/clean_icons.py
   ```
5. Upload the clean PNGs (ask Claude: it uploads them and adds the ids to `Monetization.STICKERS` in
   `src/Shared/Config/Monetization.luau`). Each new sticker replaces the old tile in the store on its own. The same PNG can
   also become the pass icon on Roblox.

## Template
```
A game shop icon in a flat cartoon sticker style: {SUBJECT} Style: hand-inked cartoon illustration like a cozy indie game, soft cel shading with only two tones per colour and one or two small white highlights, a thick slightly uneven dark-brown (#3b2418) outline around the whole object and its main shapes, chunky simplified friendly shapes, a limited warm palette of 3 or 4 main colours. Slight three-quarter view from a little above, whole object visible and centered, filling about 70% of the square. Plain flat pure white background. No glow, no light rays, no sparkles, no bokeh, no floating particles, no frame, no badge, no rounded-square tile, no shadow, no text, no letters, no numbers. Mobile game icon, readable at small size.
```

## Reject if
- any text, letters or numbers (even "2x" or "VIP": the game writes those)
- light rays, glow, sparkles, floating coins, bokeh, or a frame / tile / badge behind the object
- the outline is thin, grey or missing, or the shading is smooth airbrush / 3D-render shiny
- more than one main object, or a busy scene (a theme icon is ONE small display corner, not a whole street)
- the object is cut off at the edge, or tiny in the middle
- extra fingers, melted shapes, or a face that looks creepy (faces: simple dot eyes, small smile)

## Boosts (Boosts tab)
| Id | Pass | {SUBJECT} |
|---|---|---|
| DoubleCash | 2x Cash | two chubby burlap money sacks tied with twine, sitting side by side and leaning on each other, a few chunky gold coins spilling out at their feet. |
| DoubleXp | 2x XP | two fat round blue gems shaped like chunky stars, one overlapping the other, with simple faceted shading. |
| LongerPotions | Longer Potions | a small glass potion bottle with pink liquid tied to an old brass hourglass with a red ribbon, both standing together. |
| BusyShop | Busy Shop | a little brass shop bell on a curly wall bracket, ringing, with three short curved motion lines on each side. |
| SwiftHands | Swift Hands | a pair of yellow rubber work gloves, one holding a small scraper and one holding a polishing cloth, with three short speed lines behind them. |
| OfflineEarnings | Offline Earnings | a cozy crescent moon wearing a little nightcap, sleeping on top of a small open wooden cash box full of gold coins. |
| FastUnbox | Fast Unbox | a cardboard box with its flaps bursting open and a small rocket shooting out of the top with a puff of smoke. |

## Cash and potions (developer products)
| Id | Product | {SUBJECT} |
|---|---|---|
| CashPouch | Cash Pouch | a small brown leather drawstring pouch with three gold coins peeking out of the top. |
| CashBag | Cash Bag | a fat burlap money sack tied with twine, with a stack of gold coins leaning against it. |
| CashChest | Cash Chest | a small wooden treasure chest with iron bands, lid open, full to the top with gold coins. |
| CashVault | Cash Vault | a round green steel bank vault door slightly open, with gold bars and coin stacks visible inside. |
| PotionMoney | Money Potion | a round-bottomed glass potion flask with golden liquid, a gold coin floating inside it, a chunky cork. |
| PotionXp | XP Potion | a tall thin glass potion bottle with bright blue liquid and a small star-shaped stopper. |
| PotionSuper | Super Potion | a round-bottomed glass potion flask filled with swirly violet-and-gold liquid, a chunky cork with a little cloth tag tied around the neck with string, three small bubbles rising inside. |
| PotionCrate | Potion Crate | a small wooden crate holding three violet-and-gold potion flasks side by side, with straw packing between them. |

## Rides
| Id | Pass | {SUBJECT} |
|---|---|---|
| RollerSkates | Roller Skates | one retro pink roller skate with gold wheels and white laces, tilted as if rolling. |
| Skateboard | Skateboard | a wooden skateboard with teal wheels and a simple blue wave painted on the deck, tilted so the deck shows. |
| Hoverboard | Hoverboard | a chunky violet hoverboard with two small round glowing pads underneath, floating a little above the ground. |

## Shop and fun passes
| Id | Pass | {SUBJECT} |
|---|---|---|
| VIP | VIP | a golden crown sitting on a plump purple velvet cushion with gold tassels. |
| Companion | Shopkeeper's Companion | a small round cartoon tabby cat sitting up, wearing a tiny green shop apron, with simple dot eyes and a small smile. |
| GlowPack | Restoration Glow Pack | a party popper bursting out a short spray of colourful paper confetti strips. |
| SavedLayouts | Saved Layouts | three small paper floor-plan cards fanned out like playing cards, each with a different simple coloured room plan. |
| BigStorage | Big Storage Room | a tall wooden storage shelf with three cardboard boxes and a small wooden crate stacked on it. |
| MusicBox | Shop Music Box | an open wooden music box with a little brass winding key on the side and two music notes made of brass rising from it. |
| Doorbell | Custom Doorbell | a round brass doorbell button on a small wooden plate, with a curly brass chime bell hanging beside it. |

## Shop themes
Every theme icon is the **same composition**, so the row of themes looks like a set: `a tiny shop display corner seen from
a little above: two short wall panels meeting at a corner, a small floor square, and one display pedestal with an ornament
on it, all in {THEME STYLE}.` Fill `{SUBJECT}` with that sentence and the style below.

| Id | Theme | {THEME STYLE} |
|---|---|---|
| ThemeArcade | Retro Arcade | neon pink and midnight blue, a checkered floor, and a small arcade cabinet as the ornament |
| ThemeCabin | Cozy Cabin | warm honey logs and a plank floor, with a small lantern as the ornament |
| ThemePasko | Pasko Pack | cream walls with deep red and gold trim, a glowing star-shaped parol lantern as the ornament |
| ThemeBeach | Beach House | whitewashed planks and driftwood floor with rope trim, a small striped surfboard as the ornament |
| ThemeBanig | Banig Weave | walls of woven banig mats in a colourful diamond pattern and bamboo trim, a woven basket as the ornament |
| ThemeSpooky | Spooky Parlor | plum wood walls and a small gothic window, a friendly smiling jack-o'-lantern as the ornament |
| ThemeWinter | Winter Lodge | pine log walls with snow on top and small icicles, a little snowman as the ornament |
| ThemeBundle | Theme Bundle | four of the small display corners above (beach, banig, spooky, winter) tied together with a red ribbon bow. (Use this full sentence as {SUBJECT}, not the corner template.) |
| ThemeSetGilded | Gilded Showcase | ivory walls with gold-leaf trim and a gold pedestal, a small gilded vase as the ornament |
| ThemeSetCelestial | Celestial Ascension | deep navy walls with small gold stars and moons, a little brass telescope as the ornament |
| ThemeSetMachuca | Machuca Tiles | a floor of colourful patterned Filipino machuca tiles and cream walls, a small clay pot as the ornament |
| ThemeSetRunic | Runic Antique | grey stone walls with simple carved rune marks, a small stone tablet as the ornament |
| ThemeSetGalleon | Galleon Trade | dark ship-wood walls with brass portholes and rope, a small ship in a bottle as the ornament |
| ThemeSetCosmic | Cosmic Harmony | violet and teal walls with small swirly planets, a tiny ringed planet on a stand as the ornament |
| ThemeSetSakura | Sakura Starlight | soft pink walls with cherry blossom branches, a little paper lantern as the ornament |
| ThemeSetPerlas | Perlas ng Silangan | pearly white and sea-blue walls with shell trim, an open oyster shell with a big pearl as the ornament |
| ThemeSetBakunawa | Bakunawa Eclipse | dark blue walls with a big crescent moon, a small friendly coiled sea serpent dragon as the ornament |

---
name: dusty-blender
description: How Dusty Finds makes 3D art with Blender from code (items, shelf/pedestal/cashier skins, cutscene sets, wall textures, shop-front decor) and gets it into Roblox Studio. Use before modelling, texturing or importing anything for the game.
---

# Dusty Finds: Blender art pipeline (master prompt)

You are making 3D art for **Dusty Finds: Restore & Sell** (Roblox). Everything is built **from Python scripts run headless in
Blender**, never by hand-modelling, so every model can be rebuilt, tweaked and reviewed in Git. The scripts are the source of
truth; the outputs (`assets/models/*.glb`, `assets/previews/*.png`) are git-ignored.

Read first: `docs/Blender_Pipeline.md` (items), `tools/blender/common.py` (helpers), and the example closest to your job (table below).

## 1. Run a script

```
"C:/Program Files/Blender Foundation/Blender 5.3/blender.exe" --background --python tools/blender/<script>.py
```
No window opens. Scripts print `TRIANGLES n` and write a `.glb` plus preview PNGs. Many take env vars (read the file's
docstring), e.g. `skins.py`: `DF_SKINS=ShelfSakura,PedestalSakura`, `DF_EXPORT=1`, `DF_EXPORT_PATH=...`, `DF_NO_TEX=1`,
`DF_KEEP=file.blend`; `reveal_set.py`: `DF_NO_RENDER=1`. In PowerShell set them with `$env:DF_SKINS="..."` first.

## 2. Pick the right example

| Job | Start from | Notes |
|---|---|---|
| Restorable item (26 in `Config/Items.luau`) | `teacup.py` (lathed), `kettle_hq.py` (high quality), `items_mythic.py` | Then wrap with `tools/studio/WrapImportedItem.luau` |
| Shelf / pedestal / cashier skin | `skins.py` (one builder per skin, `BUILDERS` table), `skin_templates.py` (exact blocks to model over) | Built from Sean's design sheets in `assets/skin-designs` |
| Cutscene room / props | `reveal_set.py` | Every surface textured, animated parts named for the client script |
| Wall / floor textures | `textures.py` (procedural numpy PBR), `finishes.py` (writes the PNGs/glb) | Neutral greyscale, tinted in game by paint colour |
| VFX art (wisps, dust, glints) | `ink_aura_vfx.py`, `unbox_vfx.py` | Flipbook / particle textures |
| Buildings, town, vehicles | `shop_universal.py`, `town_kit.py`, `jeepney.py` | Box-UV 1 unit = 8 studs |

## 3. Hard rules (break these and the game breaks)

- **1 Blender unit = 1 stud. Z is up.** The glTF exporter (`export_yup=True`) converts to Roblox Y-up.
- **Front faces -Y**, origin at the **bottom centre**.
- **One object per material**, named `<Id>_<Part>` (`ShelfSakura_Marble`, `ShelfSakura_Glow`). Roblox makes one MeshPart per
  object and the game finds parts by that name. `Glow` / `Bulb` / `Seam` parts become **Neon** in Studio. `Glass` becomes Glass.
- **Skin footprints are fixed** (also in `skin_templates.py`):
  - Shelf 11.2 x 4.2, flat top at exactly Z 4.2, item slots at X -3.5 / 0 / 3.5
  - Pedestal 2.8 x 2.8, flat top at Z 4.2
  - Cashier 8.04 x 2.51, counter top Z 3.13, register up to 4.2 (left of centre)
  - Nothing sticks out more than **0.15** past the footprint. Heads/spires may go above, but the item-standing top stays flat.
- **Triangles:** items 3,000-5,000 (shelves show many on phones), hard limit 20,000 per mesh. Skins and sets can be more but
  keep each mesh under 20,000.
- **Items** must keep the Item Model Contract (`docs/Item_Model_Contract_DRAFT.md`): `Base` PrimaryPart (never rotate it),
  `DirtSpots` / `RustSpots` on the outside, `PolishSurfaces`, `Sockets` + `LooseParts`, `TestPoint`, max 60 parts.
- **Never rename config ids** (item ids, skin ids, finish keys). Other code depends on them.
- **Rarity colours are for UI only.** Never colour an item in a rarity colour. Palette: `common.py` `PALETTE` and
  `docs/Blender_Pipeline.md` §6.

## 4. How we get a "not boxy Roblox" look

What made the Secret shelves and the reveal cutscene look good:

1. **Silhouette first.** Block the big shapes, render, check it reads at small size, only then add detail.
2. **Smooth shapes, not cubes.** `lathe` (round things from a profile), `tube` (tapered Bezier pipes: handles, vines, serpents),
   `torus`, `sphere`, and `finish(obj, bevel=0.02-0.05, subsurf=1)`. A small bevel on every box catches light and kills the
   "Roblox brick" look.
3. **Layer materials like real furniture:** body -> inlay/panel -> trim -> metal fittings -> glow. Each is its own object.
   Gold/brass trim lines and a thin Neon accent sell "luxury" more than extra geometry.
4. **Real textures, made in code.** `textures.py` builds seamless PBR maps (colour + normal) with numpy: woodgrain, marble,
   velvet, slate, pearl, starfield, etc. `tx.apply_tinted(obj, kind, hex)` bakes a colour into the texture; `uv_box(obj)` box-
   projects UVs in world units so the pattern keeps its scale (skins: 1 tile = 4 studs; buildings: 8). Studio's Import 3D
   turns each textured material into a SurfaceAppearance automatically.
   - Keep **metal** (gold, brass) and **Neon/Glass** parts untextured: a colour map alone doesn't look metallic in Roblox; the
     Metal material reads better.
   - Parts the game recolours at runtime stay plain too.
5. **Fix z-fighting before export.** Two faces of different objects in the same plane flicker in Roblox. `skins.py`
   `fix_zfight()` lifts the top face by 0.01 studs using `ZF_RANK` (trim over inlay over body). `find_zfight.py` checks a .glb.
6. **Theme motifs, not just colours:** runes on Runic, constellations on Cosmic, blossoms on Sakura, capiz on Perlas, scales and a
   serpent on Bakunawa. Every set has 2-3 recognisable motifs repeated across shelf, pedestal and cashier.
7. **Cutscene sets:** build the whole room as textured objects (`Reveal_<Name>`). Name the animated parts exactly what the
   client script expects (`RevealCase_Lid`, `LatchL`, `Seam`...) and put the hinge/pivot where the motion happens
   (e.g. the lid hinge at the back top edge). Lights go in Neon `Bulb` parts in Studio, not in Blender.

## 5. Always look at your work

Every script renders previews (`common.preview` Workbench = fast, `preview_cycles` / EEVEE = real lighting). **Open the PNG and
look at it before importing.** Fix, re-run, look again. For many variants make a contact sheet (several previews in one image)
and compare side by side. Never say a model is done without having looked at it.

## 6. Into Studio

1. **Import:** Studio > Home > Import 3D > pick the `.glb` (needs a person logged in; Team Create shares it). It appears as
   `Scene` in Workspace, one MeshPart per object. Claude cannot click this: ask the human.
2. **Place it where the game expects it:**
   - Items: run `tools/studio/WrapImportedItem.luau` (edit its CONFIG) in the Command Bar -> `ReplicatedStorage.Assets.Items.<Id>`.
   - Skins: into the skins folder the `SkinModelController` reads (see `docs/10_Stock_Shop_And_Skins.md`).
   - Cutscene: room props + `Assets.RevealCase` template (see `reveal_set.py` docstring).
3. **Wall textures** (paint finishes): upload the colour + normal PNGs (Studio MCP `upload_image`, or Asset Manager), put the
   ids in `src/Shared/Config/Finishes.luau`, and add a holder MeshPart with a SurfaceAppearance at
   `ReplicatedStorage.ShellTextures.<key>`. New images take a few seconds to show the first time.
4. **Shop-front decor** is NOT Blender: it's Roblox Parts built by a Studio script and merged with `UnionAsync` (see
   `tools/studio/BuildSetDecor.luau`), saved in `Plots.PlotN.Facade.Decor_<Id>`.
5. **File > Save.** Anything that only exists in Studio (imports, holders, decor) is lost if the place isn't saved.

## 7. Gotchas we learned the hard way

- **Orientation:** the bench camera looks from -Z toward +Z, and Import 3D flips Blender X. Something built on Blender +X shows
  on the screen's RIGHT. Always confirm in a Play test.
- **Don't rotate the item `Base`**; rotate the other parts (`ROTATE_Y_DEGREES` in the wrapper).
- **`box()` / `sphere()` apply scale** so later rotations pivot on the object; rotate after creating, then apply rotation (see
  `Skin.box`).
- If an image texture shows plain cream in Studio, it is still loading. Wait, don't rebuild.
- Gold/brass: use the Metal material in Studio, not a texture.

## 8. Workflow with the team

- Plan first: say what you'll build, which script, and what it will look like. Wait for "go" on anything big.
- Every new script starts with a docstring: what it builds, how to run it, its env vars, scale/orientation, object names.
- Test in Studio (Play) and take a screenshot before calling it done. Update `docs/STATUS.md`.
- Only commit when asked (Ace makes the commits). Never commit `assets/models` or `assets/previews`.

# 03: Technical Architecture

Beginner-friendly, modular Luau. No frameworks. One approved library: **ProfileStore** (saving).

---

## 1. Tooling workflow

```mermaid
flowchart LR
    subgraph Cloud["Roblox (shared)"]
        TC[Team Create place<br/>map · models · UI · scripts]
    end
    subgraph PC["Each developer's PC"]
        ST[Roblox Studio] <-->|Script Sync beta| FS[Local folder<br/>.luau files + docs]
        FS <--> CC[Claude Code]
        CC <-.->|Studio MCP:<br/>inspect, console, playtest| ST
        FS --> GIT[Git]
    end
    TC <--> ST
    GIT -->|Dev 1 commits snapshots| GH[(GitHub repo)]
```

- **Team Create** = the live shared place. Everyone builds the world and UI there in real time (no merge conflicts on 3D or UI).
- **Script Sync (Studio beta)** syncs our three code folders to `.luau` files on disk so Claude Code can read and edit them. Enable: *File → Beta Features → Script Sync*, then right-click the folder → *Script Sync → Sync with Directory* and pick the **parent** `src` folder (not `src\Server` itself). Script Sync creates `src\<FolderName>` inside the folder you pick; picking the folder itself makes a nested `src\Server\Server`. To re-link, first stop the old sync on that folder.
- **Roblox Studio MCP server (built into Studio)** lets Claude Code inspect the data model, read Output, and start or stop playtests. Enable in *Assistant → Manage MCP Servers*. Claude Code has a quick-connect option.
- **Git + GitHub** = history and backup of code and docs. **Dev 1 commits a snapshot at the end of each work session** (others don't commit code; this avoids Git conflicts because Team Create already shares live code). Docs changes can be committed by anyone.
- **Ownership rule:** you only edit files you own (see `04_Team_Roadmap_MVP.md`). Two people editing the same script at once in Team Create + Script Sync can overwrite each other. Shared contract files are edited only by their owner after a quick message in the team chat.
- **Fallback if Script Sync misbehaves:** Rojo + Git with each dev's own local place (see `06_Decisions.md` D1).

Disk layout (one folder per synced Studio folder):
```
restore/                         ← Git repo root
├── CLAUDE.md
├── docs/  (01…06, STATUS.md, CHANGELOG.md)
├── tools/econ_sim.py
└── src/
    ├── Server/   ↔ ServerScriptService.Server
    ├── Shared/   ↔ ReplicatedStorage.Shared
    └── Client/   ↔ StarterPlayer.StarterPlayerScripts.Client
```

---

## 2. Studio folder structure

```
Workspace
├── Plots/                       -- Folder: 6 plot Models (Plot1..Plot6), built in Studio
│   └── Plot1/                   -- Model, PrimaryPart = Floor (40x40 studs). Plot1 is the master; Plot2-6 are copies
│       ├── Floor (Part), Walls/, Shelves/  -- greybox geometry, not used by code
│       ├── Spawn (Part)         -- invisible, NOT a SpawnLocation; owner is teleported here / visit point
│       ├── Sign (Part) → SurfaceGui → OwnerName (TextLabel, default "For Sale"). PlotService.applySign restyles it by Shop Sign level
│       │     and builds Sign.SignExtras (lamp "Bulb"s, NeonStrip, SignTag billboard) + SurfaceGui.SignFrame; don't name your own children that
│       ├── DeliveryPoint (Part) → DeliveryArea (Model, built by PlotService.applyDeliveryArea at start: pallet, tape, DELIVERIES sign,
│       │     KeepOut slab with PathfindingModifier "DeliveryArea"). At start the point is MOVED to plot-local (-11, -23.7) by the front
│       │     wall, made invisible and raised to the pallet top so boxes sit on it; customers' paths avoid it (CustomerNpcService Costs)
│       ├── SignStand (Model, PlotService.applySignStand: A-frame outside the door) / WaitingBench (Model, applyWaitingBench, when owned)
│       ├── Counter (Part) → CheckoutPrompt, QuickSellPrompt, LikePrompt (ProximityPrompts)
│       ├── Benches/Bench1 (Part) → ItemAnchor (Part), CameraPoint (Part, faces the anchor), Prompt
│       ├── DisplaySlots/Slot1..Slot24 (Part + attributes SlotIndex, Enabled, Piece = its shelf; 1-3 Enabled at start. While holding an item the server also sets ItemId (string), Golden (bool), Stars (number), so visitors can draw it).
│       │     Slot13-24 stand on the upstairs shelves (2026-11-28): HideWhenLocked + VisibleTransparency 0.5 (the look when on)
│       ├── Shelves/Shelf1..Shelf8 (Part, attributes PieceKind = "Shelf", PieceId, DefaultCFrame (plot-local); child Attachment StandSpot = where
│       │     customers stand). Shelf5-8 are upstairs in the Showroom gallery (2 facing pairs) with HideWhenLocked + UnlockSlot = their first
│       │     slot (13/16/19/22): hidden until that slot is on (Display Shelves 4-5, Showroom owned). Customers reach them via
│       │     CustomerNpcService.followPathViaStairs (the pathfinder can't do the long stairs in one go)
│       ├── ExhibitSlots/Exhibit1..Exhibit4 (Part + attributes SlotIndex, Enabled; 1 Enabled at start; same ItemId / Golden / Stars attributes while holding an item)
│       ├── DecorSlots/<DecorId> (Model + attribute DecorId; parts Transparency 1 + CanCollide false until bought)
│       │                        -- PottedPlant1, PottedPlant2, Rug, WallPosters, PendantLamps, NeonSign
│       ├── DeliveryPoint (Part)  -- where boxes appear
│       ├── SupplyBoard (Part) → Prompt
│       ├── StorageRoom (Model: walls with a doorway, STORAGE sign, 2 shelf units, MoreSign with SurfaceGui label More; Dev 3, built in the back corner around Benches/Bench1)
│       ├── StorageShelves/ (Slot1..16: invisible Parts, attribute SlotIndex; StorageShelfService sets ItemId + Golden, the folder gets More = items that did not fit)
│       └── CustomerPath/ (StreetEntry, Approach, Door, Browse1..3, CounterSpot, Exit: invisible marker Parts; customers fade in at StreetEntry and walk Approach -> Door, and leave the same way)
├── Street (Part)                -- in front of the plots; default SpawnLocation sits on it
└── scenery…

ServerStorage
├── Expansions/BackRoom, Showroom      -- cloned into a plot when bought. Authored in PLOT-LOCAL coordinates (plot Floor centre = origin, WorldPivot (0,0.5,0)); children Benches/<Bench2> and DecorSlots/<model> are moved into the plot's own folders; everything carries attribute ExpansionOf. PlotService opens the BackWall (restyle only) while a room whose template has attribute OpensBackWall = true exists (only the Back Room, full width since 2026-11-24). The Showroom is the second floor inside the building (Shell.Stairs along plot-local x 20..26.6, Shell.UpperFloor with its top at local y 18.5, invisible walls, lamps, Shell.Gallery with arches, velvet ropes and a jar cabinet). Art that must make room for a room carries the attribute HideWithExpansion = <expansion name> and PlotService hides it (Transparency only, original in ShownTransparency) while that room is owned: Facade.Shell.Shop_Jars / Shop_NookWood / Shop_NookTrim / Shop_NookGold, the jar shelf and clock on the right wall, split out of Ace's Shop_Wood / Trim / Gold meshes in tools/blender/shop.py (uploaded as asset 109093635333336; the old meshes are in ServerStorage.ExpansionsOld.FacadeMeshBackup) and does not open the wall. ExhibitSlots with attribute HideWhenLocked are invisible and not solid while locked (Exhibit2..10 stand upstairs). A part with MoveWithExpansion = <room> stands at its plot-local HomeCFrame, or at ExpansionCFrame while that room is owned (Exhibit1 goes upstairs with the Showroom). The downstairs collector's vault (Shop_Vault* + Shop_Velvet) is also HideWithExpansion = "Showroom" (asset 95777163380035). Ace's old templates are kept in ServerStorage.ExpansionsOld (unused)
└── NPCs/Kid, Grandpa, Collector, Teen   -- built (greybox R15 rigs, PrimaryPart = HumanoidRootPart, unanchored,
                                          --   name hidden, attribute CustomerType, "Hat" part welded to Head);
                                          --   names = Config/Customers `model`; code sets WalkSpeed from Config

ReplicatedStorage
├── Shared/                       -- synced code (see §3)
├── Assets/
│   ├── Items/<ItemId>            -- item models (Item Model Contract)
│   ├── Boxes/Box, CrateStarter, CrateFlea   -- greybox Models, PrimaryPart = Body (built); names = Crates.boxModel
│   ├── VFX/ (RarityBurst, Bubbles, Sparkle, RustFlakes)
│   └── Sounds/
└── Remotes/                      -- created at runtime by Shared/Remotes.luau

ServerScriptService
├── Server/                       -- synced code (see §3)
└── Packages/ProfileStore         -- library ModuleScript (not synced, never edited)

StarterPlayer/StarterPlayerScripts
└── Client/                       -- synced code (see §3)

StarterGui                        -- built by hand in Studio by Dev 3 (UI contract §8)
├── HUD, Inventory, Discovery, Restoration, Upgrades, Supply, Collection, Settings, Toasts
```

---

## 3. Code folders

```
src/Shared/                                  (ReplicatedStorage.Shared)
├── Config/
│   ├── Items.luau          -- item definitions (§10.1)
│   ├── ItemIcons.luau      -- [Dev 3] item id -> flat cartoon icon image for the Inventory cards (2026-11-25; tools/blender/clean_icons.py)
│   ├── Rarities.luau       -- colors, XP, bonuses
│   ├── Crates.luau         -- price, unlock, odds, pool
│   ├── Upgrades.luau       -- tools, shop, decor, expansions (§10.3)
│   ├── Customers.luau      -- customer types (§10.2)
│   ├── Gears.luau          -- [Dev 3 / Dev 1] gears that are not ride passes (the Payong, the Selfie Camera): who gets them (giveTo "Pass" + pass id), glide and camera numbers (2026-12-12)
│   └── Economy.luau        -- global numbers (start cash, intervals, multipliers, XP curve)
├── Remotes.luau            -- declares + creates/gets every remote (§6)
├── Types.luau              -- type definitions (ItemInstance, PlayerData…)
├── Tutorial.luau           -- [Dev 3] tutorial steps + IsStepDone/CurrentStep from saved data (client shows, server checks)
├── Formulas.luau           -- pure functions: sellPrice(), qualityStars(), xpToNext(), rating() (used by server AND UI previews)
└── Util/
    ├── Signal.luau         -- tiny event helper (optional)
    └── Format.luau         -- "$1.2K", time strings

src/Server/                                  (ServerScriptService.Server)
├── Main.server.luau        -- requires services, calls Init() then Start()
├── Services/
│   ├── DataService.luau         [Dev 1] ProfileStore load/save, get/set helpers, pushes StateChanged
│   ├── PlotService.luau         [Dev 1] assign/release plots, rebuild plot from data, owner checks
│   ├── EconomyService.luau      [Dev 1] add/spend cash, XP & level-ups, rewards
│   ├── InventoryService.luau    [Dev 1] add/remove/move items, capacity, state changes
│   ├── ShipmentService.luau     [Dev 1] free delivery timer, crate purchase, rolls, opening
│   ├── RestorationService.luau  [Dev 1 rules, agreed with Dev 2] start/step/finish validation, quality calc, session ids, failed-save handling (docs/Restoration_Contract.md)
│   ├── DisplayService.luau      [Dev 1 server rules, Dev 3 visuals] display & exhibit slots, slot attributes, reservations for customers
│   ├── CustomerService.luau     [Dev 1] customer DECISIONS: arrivals, type/wish, ChooseItem (reserve), Checkout, Leave
│   ├── CustomerNpcService.luau  [Dev 3] customer BODIES: model from ServerStorage.NPCs, walk Door→Browse→shelf→
│   │                                    counter queue→Exit, Counter.CheckoutPrompt (owner only), 8 s auto checkout;
│   │                                    registers CustomerService.SetSpawnHandler/SetRemovedHandler. Model attributes:
│   │                                    CustomerId, CustomerType, Wish, OwnerUserId, ItemId (once chosen)
│   ├── UpgradeService.luau      [Dev 1] purchase validation, apply effects, expansions & decor
│   ├── CollectionBookService.luau [Dev 1] found/stars/golden tracking, page rewards
│   ├── TutorialService.luau     [Dev 3] RequestTutorialStep: saves tutorial.step / tutorial.done after checking the step against saved data (Shared.Tutorial)
│   ├── IntroService.luau        [Dev 1] RequestIntroBeat: the new-player intro (docs/24): data.intro, gives the LastLantern once, checks each beat
│   ├── StorageShelfService.luau [Dev 3] storage room shelves: each owner's Dirty / InProgress items, rarest first, as StorageShelves slot attributes (read-only on data, no remotes; the item on the bench is skipped)
│   ├── SkinService.luau [Dev 3] shelf / pedestal / cashier skins: buy at Workspace.SkinStall (RequestBuySkin, stock from Shared.Stock), use an owned skin (RequestApplySkin), draws every shop's Shelves / ExhibitSlots (colour, material, SkinTrims rims with attribute Piece, SkinLight, SkinSparkle); data field `skins` (owned, shelf, pedestal, cashier); kinds Shelf / Pedestal / Cashier (cashier skins drawn over ShopProps.CashCounter, first design pending); announces Legendary+ restocks
│   ├── PaintService.luau [Dev 1] wall / floor / trim / accent paints: buy at Workspace.PaintCounter (RequestBuyPaint, always in stock, Config.Paints), use an owned paint (RequestApplyPaint), draws every shop (Walls folder, Facade.Shell Shop_Walls / Shop_Floor; originals kept in attributes); data field `paints` (owned, wall, floor, trim, accent; data version 5, 2026-11-26)
│   ├── SeasonService.luau [Dev 1] seasonal shop decor (Config.Seasons, Facade.Decor_<Season> models; RequiresPass attribute = only owners of that pass see it; Studio override Workspace.SeasonOverride); no remotes, no saved data
│   ├── MonetizationService.luau [Dev 1] Robux: passes + tip jar (Config.Monetization; pass id 0 = not created on Roblox yet): RequestPurchasePass / RequestPurchaseProduct open Roblox's purchase window, a pass is saved in `entitlements` only after Roblox confirms ownership (UserOwnsGamePassAsync), theme passes also grant their paints / skins, ProcessReceipt for tips, RequestSetVip (VIP pet / pet colour / aura style / title, custom title goes through TextService filtering), publishes Player attributes DF_VIP / DF_Pet / DF_PetColor / DF_Title / DF_AuraStyle / DF_Glow; RequestSetShopSound (Music Box playlist / Doorbell chime, published as DF_ShopMusic / DF_ShopBell; SoundController plays them in that player's shop for everyone); RequestSetRide (ride passes: DF_Ride, cleared when the pass is no longer owned)
│   ├── GearService.luau [Dev 3 / Dev 1] every gear (Tool in the Backpack, tagged DF_Gear = its id; 2026-12-12). Ride gears: one Tool (no Handle, can't be dropped) per owned ride pass, given on each spawn and after every pass change (MonetizationService.OnPassesChanged); equipping it calls MonetizationService.SetRide, putting it away steps off. Other gears from Config.Gears (the Payong, glide in PayongController; the Selfie Camera, view in PhoneCameraController), given to owners of their gear pass (Config.Monetization kind "Gear": PayongPass 29 R$, CameraPass 49 R$), to everyone, or by DevTools `gear` / `gearPasses`. No remote: the server reacts to the Tool entering / leaving the character
│   ├── CollectorService.luau [Dev 1] collector score + tier (derived from the Collection Book + shop rating, nothing saved) as Player attributes DF_CollectorScore / DF_CollectorTier
│   └── ShopSocialService.luau     [Dev 3] visits (RequestVisit -> character to the plot's Spawn; refused while restoring); likes (Counter.LikePrompt Triggered on the server: not own shop, 1 per shop per UTC day, owner +1 like, cash capped per day; prompt ObjectText "❤️ N likes"); invites are client only (VisitController, SocialService:PromptGameInvite)
└── Lib/
    ├── Validate.luau       -- type checks, rate limiter, distance check
    └── Log.luau            -- tagged debug printing

src/Client/                                  (StarterPlayerScripts.Client)
├── Main.local.luau         -- LocalScript; requires controllers, Init() then Start()
├── ClientState.luau        -- local mirror of my data; fires Changed signals
├── Controllers/
│   ├── HudController.luau          [Dev 3]
│   ├── InventoryController.luau    [Dev 3]
│   ├── DisplayController.luau      [Dev 3] shelf/pedestal prompts (my plot) + item visuals on every plot from slot attributes
│   ├── DiscoveryController.luau    [Dev 3 UI, Dev 2 VFX]
│   ├── RestorationController.luau  [Dev 2] bench view, camera, step runner
│   ├── RestorationUIController.luau [Dev 3] Restoration screen only: chips/hint/progress/Exit/finish card from RestoreSession, item.stepIndex, ItemRestored
│   ├── ShopController.luau         [Dev 3] upgrades + supply board UI
│   ├── CollectionController.luau   [Dev 3]
│   ├── CustomerUIController.luau   [Dev 3] wish bubbles over customers (BillboardGui "WishBubble" in PlayerGui: wish, then chosen item), hides Checkout prompt from visitors
│   ├── StorageShelfController.luau [Dev 3] draws the unrestored items on every shop's storage shelves (still dirty) + the "+N more" sign; owners and visitors
│   ├── TownsfolkController.luau    [Dev 3] ambient townspeople (client-only decoration, shared clock: same people in the same place for every player); routes in Config/Townsfolk, looks in ReplicatedStorage.Assets.Townsfolk
│   ├── SettingsController.luau     [Dev 3]
│   ├── VisitController.luau        [Dev 3] 👥 Visit window: players on this server, Visit / Go home (RequestVisit) + hides Counter.LikePrompt where a like cannot work
│   ├── TutorialController.luau     [Dev 3] tutorial hint + ▼ arrow from Shared.Tutorial; Skip; finish glow on HUD Upgrades
│   ├── PayongController.luau       [Dev 3] the Payong gear (Config.Gears): while held, a fall from up high opens it into a slow forward glide steered by the move input (client-side, like Sprint; under 26 studs/s)
│   ├── PhoneCameraController.luau  [Dev 3] the Selfie Camera gear (Config.Gears.Camera): while held, the view becomes a phone camera that follows you (Selfie / Rear), Flip + Snap buttons (keys V / C), flash + photo frame. Draws on top of Roblox's camera at Camera+3 and puts its CFrame back at Input-1, so controls and the CameraModule never see it; pauses while seated or when CameraType isn't Custom. In selfie it mirrors left / right by wrapping the PlayerModule ControlModule.moveFunction. Client only, no remote
│   └── MainMenuController.luau     [Dev 3] title menu after the loading screen (PLAY / Settings / Updates / Credits, Config/MainMenu); last in ORDER: hides every other ScreenGui + controls until PLAY
└── Minigames/                      [Dev 2]
    ├── PointerInput.luau   -- unified mouse/touch → raycast hits
    ├── SpotClear.luau      -- Wipe + Scrape
    ├── Socket.luau         -- Reassemble + Replace
    ├── Rub.luau            -- Polish
    └── Timing.luau         -- Test

src/Loading/                                 (ReplicatedFirst.Loading)
└── LoadingScreen.local.luau  [Dev 3] join screen: box opens, dusty find wiped clean, real progress bar
                              (game loaded -> DF_SaveLoaded -> ground under you -> DF_ClientReady -> art preloaded, local Player
                              attributes set by Client/Main.local.luau), tips, Skip after 16 s, at least 15 s shown, closes by itself at 40 s;
                              soft SFX (game sound ids) that follow the Settings switch (DF_SfxOn) once the save loads
```

`CollectionBookService` and `ShopSocialService` are named that way so they never get confused with Roblox's built-in `CollectionService` and `SocialService`.

---

## 4. Service pattern

```lua
-- Services/ExampleService.luau
-- Purpose: <one line>.  Owner: Dev X.  Depends on: DataService, EconomyService.
local ExampleService = {}
local DEBUG = false

local DataService, EconomyService -- filled in Init

function ExampleService.Init(services)
    DataService = services.DataService
    EconomyService = services.EconomyService
end

function ExampleService.Start()
    local Remotes = require(game.ReplicatedStorage.Shared.Remotes)
    Remotes.RequestDoThing.OnServerEvent:Connect(function(player, arg)
        -- 1. validate  2. act through other services  3. state updates are pushed by DataService
    end)
end

return ExampleService
```

`Main.server.luau` loads in this order and passes a `services` table to every `Init`:
`Data → Plot → Economy → Inventory → CollectionBook → Shipment → Restoration → Display → Customer → Upgrade → ShopSocial`.

---

## 5. Server vs client responsibilities

| Must be **server-authoritative** (exploit-sensitive) | **Client** responsibilities |
|---|---|
| Cash, XP, level | Input (mouse/touch), camera, bench view |
| All random rolls (crates, golden, spots enabled per item*) | Minigame visuals, particles, sounds |
| Inventory contents and item states | UI screens, animations, tweens |
| Restoration step order, timing checks, final quality | Reveal animation for a server-decided result |
| Prices, sales, tips, wish bonus | Thought-bubble rendering |
| Upgrade/expansion purchases and effects | Local preview of prices (via `Formulas`) |
| Customer spawning, item choice, purchase | Tutorial arrows and hints |
| Plot ownership and who can use prompts | Settings (music/SFX), stored on server too |
| Saving | |

\*Which dirt spots are enabled can be chosen on the client; it is cosmetic.

**Accepted risk:** minigame performance (step scores) is reported by the client. An exploiter could always report 100.
That's acceptable because it only affects their own non-competitive progress. We still cap it: minimum step
durations, max score 100, quality bonus capped by owned tools, and rate limits stop "instant restoration" farming.

---

## 6. Remotes (single source: `Shared/Remotes.luau`)

### Client → Server (RemoteEvents)
| Remote | Args | Owner | Server validates |
|---|---|---|---|
| `RequestOpenBox` | `uid: string` | Dev 1 | item is mine, state `Unopened`, capacity |
| `RequestBuyCrate` | `crateId: string` | Dev 1 | crate exists, level, cash, max 3 unopened boxes waiting, **player within `Economy.SupplyMaxStuds` of `Environment.Districts.Warehouse.SupplyCounter`** (crates are sold only at the Warehouse) |
| `RequestClaimFreeDelivery` | — | Dev 1 | timer elapsed, near DeliveryPoint |
| `RequestStartRestore` | `uid, benchName` | Dev 2 | item mine & `Dirty`/`InProgress`, bench in my plot, free, near bench |
| `ReportStepComplete` | `uid, stepIndex, score, sessionId` | Dev 2 | active session (id matches), correct step, min duration passed, score number 0–100 |
| `RequestExitRestore` | `uid` | Dev 2 | active session (progress kept) |
| `RequestPlaceDisplay` | `uid, slotIndex?` | Dev 1 (server), Dev 3 (UI) | item mine & `Restored`, slot unlocked & empty; player near the slot OR inside their own shop (plot box + 4 studs). `slotIndex` nil = the server picks the first free unlocked slot (Inventory "Put on shelf", 2026-12-04; needs inside the shop). Rate limit 4/s |
| `RequestPlaceExhibit` | `uid, slotIndex?` | Dev 1 (server), Dev 3 (UI) | same, exhibit slot (Inventory "Pedestal") |
| `RequestRemoveFromSlot` | `kind, slotIndex` | Dev 1 (server), Dev 3 (UI) | slot mine, near it OR inside my shop (Inventory "Take back"), not reserved by a customer, capacity (kind is "Display" or "Exhibit") |
| `RequestDeclineCustomer` | `slotIndex` | Dev 1 | slot index in range, near it or inside my shop, my item there, that customer is not being served at the till; then takes the item back and applies the no-tip / slower-arrival penalty |
| `RequestSetKeep` | `slotIndex, keep` | Dev 1 | slot in range, boolean, near it or inside my shop, my item there, not reserved when keeping; rate 4/s |
| `RequestDropFavor` | (none) | Dev 1 | rate limit; only clears my own active favor (accept / deliver are server ProximityPrompts) |
| `RequestCheckout` | — | Dev 3 | a customer waiting at my counter, near counter |
| `RequestQuickSell` | `uid` | Dev 1 | **Switched off for players (Sean + Ace, 2026-11-25):** restored items sell only on display shelves; a request is refused with an Info toast. `InventoryService.QuickSell` stays for tests / DevTools |
| `RequestDisposeItems` | `{ uid, ... }` (max `Economy.DisposeMaxPerRequest`) | Dev 1 | each item mine & `Dirty` (never InProgress/Restored); pays `Formulas.disposePrice` = `Economy.DisposeFraction` (40%) of est. value at 2★, min $1; rate-limited; bad uids skipped; one `Notify "Sale"` toast |
| `RequestSaveLayout` | `{ [pieceId] = { x, z, rot, floor } }` (only moved pieces, max `Layout.MAX_PIECES`) | Dev 1 | owner in own plot; types/finite/size checked (`LayoutService.Clean`); every piece exists + unlocked, on the 2.8 grid, inside a zone of an owned floor, off keep-clear boxes, no overlap, shelf with a reserved item stays put (`LayoutService.Validate`, same `Shared/Layout` rules as the client preview); all-or-nothing; rate-limited 2/s; saves `layout`, moves parts on the server, answers with plot attrs `LayoutOk/LayoutMsg/LayoutRev` + a Notify toast |
| `RequestBuyUpgrade` | `upgradeId` | Dev 1 | exists, next level, level req, **`requires` owned**, cash |
| `RequestLikeShop` | `ownerUserId` | Dev 3 | **Unused for now (2026-11-16):** likes come from `Counter.LikePrompt` Triggered on the server (Roblox checks the distance). Same rules: not own shop, not liked today |
| `RequestVisit` | `ownerUserId` | Dev 3 | target in server; teleports character to plot Spawn |
| `RequestSaveSettings` | `settings: table` | Dev 1 (server), Dev 3 (screen) | known keys (`music`, `sfx`, `reduceEffects`, `announcements`, and `autoSell<Rarity>` for each rarity in `Economy.AutoSellRarities`: Common, Uncommon, Rare, Epic), booleans only, all-or-nothing, rate limit 2/s |
| `RequestTutorialStep` | `stepId` | Dev 3 | known id (a `Shared.Tutorial` step id, "done" or "skip"); order = the step must already be true in saved data ("done" = all steps); rate limit 2/s |
| `RequestIntroBeat` | `beat` | Dev 1 | integer 0..5 (`Config.Intro.Beat`, 0 = skip); order = only saved `intro.beat` + 1 (the Pier beat may repeat after a rejoin); beat 3 = the LastLantern is restored, beat 4 = within `PedestalRange` of the Heart of the Town; lantern given once (`intro.lanternGiven`); rate limit 2/s (IntroService, docs/24) |
| `RequestGiveChange` | `amount` | Dev 1 | integer 0..Economy.CashierMaxChange; an open till (CashierService) for this player; near own Counter (InteractMaxStuds + 4); rate limit 4/s. Right change (paid - due) completes the sale via CustomerService.Checkout with `CashierService.Judge`: fast first try +25%, first try +10%, after a mistake 0%; wrong = attempts + 1, CashierUpdate "wrong"; the `CashierMaxMistakes`-th wrong = sale at -10% (angry). Any amount may be sent (Dev 3, 2026-11-23) |
| `RequestGuessPrice` | `amount` | Dev 3 | Mini events (Sean, 2026-11-29, Ace OK): only while a Guess the Price round is open; a whole number 0..`Config/Events.GuessThePrice.maxGuess`; one guess per player per round (later ones refused); rate limit 2/s. The round item, answer and winner are Workspace attributes (`EventRound*`), not remotes |
| `RequestSetTitle` | `titleId` (or `""` = Auto) | Dev 3 | Titles (Sean, 2026-11-29, team OK; ProgressionService): a string of at most 40 characters; a known id (`Config/Titles`, or an achievement id from `Config/Achievements`, 2026-12-05: owned only when `Shared/Achievements.UnlockedSet` of the SAVED stats + collection says so) the player owns (level reached / unlock attribute such as `DF_Insider`); rate limit 3/s. Saves `titleChoice`, sets the Player attributes `DF_LevelTitle` / `DF_LevelTitleId` |
| `RequestClaimMilestone` | `level` | Dev 3 | Titles: a whole number that is a milestone in `Config/Titles.Milestones`; the player has reached it; not in `milestonesClaimed`; the crate goes through `ShipmentService.GrantCrate`, so the delivery spot must have room (refused = nothing saved); rate limit 2/s |
| `RequestAdminAction` | `action, ...` | Dev 3 (in Dev 1's `AdminService`) | Admin panel 2.0 (Sean, 2026-12-06): the sender's UserId must be in `Config/Admins` (others silently ignored); 5 actions/s. `"cmd", name, { strings }` = an existing chat command (known name, at most 12 strings of 80 chars); `"startEvent", eventId, seconds` (`EventService.StartNow`, warning clamped 5..600 s); `"endEvent"` (`EventService.EndNow`); `"announce", text, style, scope` (`AnnounceService.Send`: filtered by `TextService`, 1..200 chars, known style, scope `all`/`server`, 30 s cooldown); `"open"` = the panel, like `/admin` |
| `RequestAnnounceFind` | `uid: string` | Dev 1 (`ShipmentService`) | Reveal cutscene (docs/20, 2026-12-07): the opener's Relic / Mythic / Secret banner is held back while their cutscene plays; this releases it. Only a uid the server is holding for THIS player (from `OpenBox`), once; 5/s. If it never comes (left, crash), the server announces after 120 s or when the player leaves. The `Announcement` then carries a third arg `{ find = true, userId, itemId }`, which `FindBeamController` uses for the light beam over the finder's shop |
| `RequestDoorVisitorChoice` | `visitId: string, choice: "Small"|"Big"|"Item"|"Decline"` | Dev 1 (`DoorVisitorService`) | Carolers at my door (docs/21, 2026-12-08): only the CURRENT visit (`Workspace.CarolersVisit`), only its owner, only once; choice from the fixed list; the server works out the cash (Config.Bayanihan BaseCash + level x PerLevel, x tier) and picks the item itself (cheapest Dirty, non-golden, not-stolen Common / Uncommon); not enough cash = refused with a toast, visit stays open; 2/s via RemoteGuard |
| `RequestCloseCashier` | — | Dev 1 | closes the player's own till only; rate limit 4/s |
| `RequestTravel` | `placeId` | Dev 1 | known id in Config.Travel (string ≤ 32); 4 s cooldown; alive, not seated, no restoration session; rate limit 2/s; server picks the landing spot |
| `RequestHireStaff` | `slot` | Dev 3 + Dev 1 | integer 1..3, no extra args; the server rebuilds TODAY's board from the UTC day and the player's level (`Shared/StaffRules.board`) and takes price and rarity from it, never from the client; role slot free; `EconomyService.Spend` (cash only); refunded if the save fails; rate limit 1/s (docs/17) |
| `RequestFireStaff` | `role` | Dev 3 + Dev 1 | exactly `"Restorer"` or `"Merchandiser"`; someone hired in that role; no refund; rate limit 1/s (docs/17) |
| `RequestBuySkin` | `skinId` | Dev 3 | known id in Config.Skins; data loaded; not owned yet; in stock in the current restock (Shared.Stock, server clock); within Config.Stock.BuyMaxStuds of Workspace.SkinStall.Counter; Spend price (refund if the save fails); rate limit 2/s |
| `RequestApplySkin` | `kind, skinId` | Dev 3 | kind "Shelf" / "Pedestal"; skinId "" (classic) or a known skin of that kind that the player owns; rate limit 4/s |
| `RequestBuyPaint` | `paintId` | Dev 1 | known id in Config.Paints; data loaded; not owned yet; within Config.Paints.BuyMaxStuds of Workspace.PaintCounter; Spend price (refund if the save fails); rate limit 2/s |
| `RequestApplyPaint` | `kind, paintId` | Dev 1 | kind "Wall" / "Floor" / "Trim" / "Accent"; paintId "" (original) or a known paint of that kind that the player owns; rate limit 4/s |
| `RequestBuyTheme` | `themeId` | Dev 1 | known id in Config.Themes; not a pass theme; data loaded; not all paints owned yet; within Config.Paints.BuyMaxStuds of Workspace.PaintCounter; the SERVER works out the price (85% of the unowned paints, free themes 0) and gives all paints (refund if a save fails); rate limit 2/s |
| `RequestApplyTheme` | `themeId` | Dev 1 | known theme; the player owns every paint of it (the starter look always); sets all four paints, one redraw; rate limit 3/s |
| `RequestSetWishlist` | `skinId, on` | Dev 1 | known skin id; on is a boolean; not already owned when pinning; at most 5 pins (SkinService.SetWishlist); notify only, never changes stock or odds; rate limit 4/s |
| `RequestPurchasePass` | `passKey` | Dev 1 | key in Config.Monetization.PASSES; passId > 0 (else comingSoon); not owned; data loaded; only opens Roblox's prompt, the pass is saved after Roblox confirms ownership; rate limit 2/s |
| `RequestPurchaseProduct` | `productKey` | Dev 1 | key in Config.Monetization.PRODUCTS; productId > 0; opens Roblox's prompt (tip jar, thank-you only); rate limit 2/s |
| `RequestSetRide` | `passId` | Dev 3 | "" (step off) or a `Config.Monetization` pass of kind "Ride" the player owns; sets / clears the Player attribute DF_Ride (not saved: every session starts on foot); rate limit 3/s. Speed is client-side (RideController), like Sprint |
| `RequestSetShopSound` | `kind, choice` | Dev 3 | kind "music" (needs the MusicBox pass) or "doorbell" (needs the Doorbell pass); choice "" or an id from `Config/Sounds.MUSIC_BOX` / `DOORBELLS`; saves `shopSounds[kind]` and republishes DF_ShopMusic / DF_ShopBell; rate limit 3/s |
| `RequestSetVip` | `field, value` | Dev 1 | player owns the VIP pass; field "title" / "pet" / "petColor" / "auraStyle"; value a string from the Config.Monetization.VIP lists or ""; a custom title: letters, digits, space, - ' ! & . up to 20 chars, then Roblox text filter (refused if changed); rate limit 3/s |
| `RequestSaveLayoutSlot` | `slot` | Dev 1 | integer 1..Monetization.layoutSlots(entitlements) (Saved Layouts pass 3, VIP +1); data loaded; copies the SAVED `layout` into layoutSlots[slot]; rate limit 2/s |
| `RequestLoadLayoutSlot` | `slot` | Dev 1 | same slot rule; the slot must exist; then it is saved like a normal layout (LayoutService.Save: all the usual checks, all or nothing); rate limit 2/s |
| `RequestClaimPlaytimeReward` | `index` | Dev 3 | whole number 1..#Config.Playtime.Rewards, nothing else; data loaded; the SERVER's count of seconds played today (PlaytimeService, never sent by the client) has reached that reward's minutes; not claimed today; the crate fits on the box pile and the potion fits in the bag, else nothing is given (one CommitReward); rate limit 3/s (RemoteGuard) |
| `RequestDrinkPotion` | `kind` | Dev 3 | a Config.Potions.Kinds id ("Money" / "Xp" / "Super"), nothing else; the player owns one; at least one of its boosts is under the 60 min cap; the server starts the timers (Player attributes DF_BoostMoneyEnds / DF_BoostXpEnds); rate limit 3/s (RemoteGuard) |

### Server → Client (RemoteEvents)
| Remote | Payload | Purpose |
|---|---|---|
| `StateChanged` | `path: string, value: any` | Update ClientState (e.g. `"cash"`, `"inventory.<uid>"`, `"upgrades.CleaningBrush"`) |
| `StateChanged("rating", stars)` | `number` 1-5 | Derived, not saved. In the first `GetInitialState` snapshot as `rating`, then pushed when upgrades or exhibits change |
| `Notify` | `kind, text` | Toasts and takeovers. The kind picks tier, look, sound and Settings switch: see `Shared/Config/Notifications.luau` KINDS (2026-12-07, docs/19): `Info`, `Quiet`, `Good`, `Problem`, `Warning`, `Sale`, `Delivery`, `LevelUp`, `Upgrade`, `Event`, `Skins`, `Visitor`, `Danger`, `Epic`, `Rare`; takeover cards `Robber`, `Critic` (AlertController). Unknown kinds show as `Info` |
| `BoxOpened` | `uid, itemId, isGolden, isNew, autoSold` | Play reveal. `autoSold` = cash paid when auto sell sold it on opening (0 = kept; added 2026-11-25) |
| `RestoreSession` | `uid, recipe, stepIndex, enabledSpotsSeed, sessionId` | Begin/resume bench view |
| `ItemRestored` | `uid, stars, value` | RESTORED! card |
| `SaleMade` | `amount, wishMatched, tip` | Coins and `+$` popup |
| `Announcement` | `text, rarity, info?` | Server-wide plate (2026-12-07: the 2nd arg is a theme: a rarity, `Critic` or `Event`; Epic / Rare become toasts; see Config/Notifications PLATES; `info.find` / `info.stock` set the tag line, `info.userId` = mine). Server-wide rare find (also posted via TextChatService). `info` (2026-12-04) only for Secret skins: `{ secret = "stock" \| "bought", skinId, name? }` → SecretRevealController cinematic |
| `CashierUpdate` | `{state, due, paid, item, attempts, bills, fastSeconds, fastPercent, maxMistakes, mood?, bonusPercent?}` | The till: state "open" (3D drawer opens), "wrong", "done" (with `mood` Delighted/Happy/Upset/Angry and `bonusPercent`, negative when angry), "closed". Moods also show over the NPC (attributes `CashierPaid`, `Mood` via `CustomerNpcService.SetCashierState`) |

| `EventEnded` | `{ eventId, name, hotCategory?, top = { { userId, name, score, count } }, you = { rank, score, count }? }` | Mini events (Sean, 2026-11-29, `EventService`, Ace OK): fired to every player when an event ends; the Top 3 card. `top` has up to `Config/Events.TopCount` rows (highest score, then highest count); `you` is nil if this player scored nothing. What score / count mean per event is `Config/Events.List[id].results` (Rush Hour: $ earned / customers served; Restoration Contest: step points / items finished; Lost Boxes: boxes found). The event's phases are Workspace attributes (`EventId`, `EventPhase`, `EventPhaseEndsAt`, `EventHotCategory`, `EventBoxesLeft`) plus the Player attribute `EventScore`, not remotes |
| `FounderArrived` | `{ userId, name }` | Founder arrival (Sean, 2026-11-29, `GroupRewardService`): fired to every player once when a player whose team-group role starts with "Founder" joins (checked with Roblox on the server, `DF_Founder`). `FounderArrivalController` shows the grand welcome (overlay, fanfare, a light pillar on that player). Server to client only: nothing to validate |
| `AlasArrived` | `{ userId }` | ALAS join logo (Ace, 2026-12-08, `GroupRewardService`): fired to every player in the server when `Config/Alas.UserId` joins. `AlasArrivalController` shows it. Server to client only: nothing to validate |
| `DevAnnouncement` | `{ id, userId, name, displayName, text, style, title }` | Dev announcements (Sean, 2026-12-06, `AnnounceService`): fired to every player when an admin announces; with scope `all` it also goes to every other server through MessagingService topic `DF_DevAnnounce` (each server checks the shape and that `userId` is in `Config/Admins` before showing it). `text` is already filtered. `DevAnnouncementController` draws the banner |
| `CriticVerdict` | `{ stars, score, parts = { exhibit, full, tidy, style, present, greet }, review, mutations = { { itemId, mutation, name, mult } } }` | Don Kritiko (Sean, 2026-11-29, Ace OK, `CriticService`): fired to a shop's owner when he finishes judging it; `CriticController` shows the verdict card. Server to client only. The greeting is a server-side ProximityPrompt on him (no remote) |

### RemoteFunction
| Remote | Returns |
|---|---|
| `GetInitialState` | full PlayerData snapshot (once, after the profile loads) |

**Rate limit:** every handler goes through `Validate.rateLimit(player, remoteName, maxPerSecond)` (default 5/s; `ReportStepComplete` 2/s).

---

## 7. Server-side validation checklist (copy into every handler)
```lua
-- 1. Rate limit
if not Validate.rateLimit(player, "RequestBuyCrate", 3) then return end
-- 2. Types
if typeof(crateId) ~= "string" then return end
-- 3. Exists in config
local crate = Crates[crateId]; if not crate then return end
-- 4. Player state (profile loaded, level, ownership, item state)
local data = DataService.Get(player); if not data then return end
-- 5. Distance (character near the relevant part), when the action is physical
-- 6. Affordability / capacity
-- 7. Do it through the owning service (EconomyService.Spend, InventoryService.Add)
-- 8. Never return secrets (no upcoming roll results)
```
Restoration-specific: each step type has a **minimum duration** (Wipe 3 s, Scrape 4 s, Reassemble 3 s, Replace 3 s, Polish 4 s, Test 1 s). Reports faster than that are rejected and logged.

---

## 8. UI contract (Dev 3 owns)
Controllers find UI by fixed names. Changing a name = update this list + tell the team.
```
HUD.MoneyPill.Amount (TextLabel)        HUD.RatingPill.Stars (Frame) → Star1..Star5 (TextLabel "★", color = filled/empty)
HUD.LeftButtons.{Inventory,Upgrades,Collection,Supply} (ImageButton, emoji child "Icon" until real icons)
  -- a ROW under the XP bar (not a column): the bottom-left corner belongs to the phone thumbstick
HUD.TopRight.{Settings,Visit} (ImageButton)
HUD.XPBar.{Fill,Level}  -- Fill.Size = UDim2.fromScale(progress, 1); Level = "Lv N" on top
Toasts.Banner (Frame, hidden) → Text (TextLabel)  -- good news: Notify LevelUp/Upgrade + Announcement, 4 s, queued
  -- in Toasts (DisplayOrder 5), not HUD, so it shows above open windows (moved 2026-11-16)
HUD.UIScale  -- HudController sets Scale by screen size
-- HUD v2 (2026-11-25, Figma "Main HUD — Final Proposal"; HudLayoutController, HudKit, NotificationDock, AutoRunController):
--   HUD.LeftButtons / HUD.TopRight are now FULL-SCREEN transparent containers; every button inside is placed by
--   absolute Position (no UIListLayout). Button names + parents are unchanged, so controllers keep finding them.
--   Visible tiles: LeftButtons.{Inventory, Menu(new), Upgrades (under Inventory, since 2026-11-28), Travel, Sprint(phones only)},
--   TopRight.{Visit, GamePasses(new, placeholder)}.
--   Under the player list (PlayerGui.PlayerList, always shown top-right, 3 rows then it scrolls; no Players tile since
--   2026-11-25; PlayerListController.GetPanel) the right-hand tiles form a reverse L: GamePasses + Travel in a row, Visit under Travel
--   Menu flyout (opens to the right of the Menu tile): LeftButtons.MenuPanel (3 x 2) + five cells: LeftButtons.{AutoRun(new), Collection, Group, Daily} and
--   TopRight.Settings (stays in TopRight, drawn as a cell; 2026-11-25). Slot (2, 1) is free (Upgrades left the Menu 2026-11-28).
--   Tapping any tile closes the Menu flyout.
--   Hidden (not deleted): LeftButtons.{Supply, MyShop}: reached from the Travel window (Warehouse / My Shop)
--   HUD.StatusPlate (new: cash, level, stars, XP) replaces MoneyPill / RatingPill / XPBar, which stay but are hidden
--   Button look = Df* child layers (DfFace, DfLip, DfIcon...), built by HudKit.SkinTile; do not name your own children "Df*"
--   PlayerGui.HudTop (new ScreenGui, IgnoreGuiInset): TopChips.{DayChip, InviteChip, InventoryFullChip (InventoryController)}, AutoRunPill, NotificationDock, PriorityBanner
--   Notify / Announcement remotes now show in NotificationDock (max 3 toasts, 4 s, merge); old Toasts screen = fallback only
--   Auto Run is client only (no remote): AutoRunController.{Toggle, Set, IsOn, OnChanged}; key R; stops on manual input
StarterGui.ScreenOrientation = LandscapeSensor  -- landscape only (decision 2026-11-16): windows are ~600 px wide
Inventory.Window.Grid (ScrollingFrame) + ItemCard template in ReplicatedStorage.Assets.UI
Inventory.Window.{Title,Capacity,CloseButton,Empty}  Tabs.{All,NeedsRestoring,Restored} (+ Items, made in code by InventoryController: owned passes via PerksPanel)
Inventory.Window.Details.{Hint,ItemName,Rarity,Info,Value,QuickSellButton,RestoreButton,PlaceButton}
  -- PlaceButton: only in picker mode (opened from a shelf/pedestal), "Put on shelf" / "Put on pedestal"
Assets.UI.ItemCard (TextButton) → RarityStroke (UIStroke), StateIcon, GoldenTag, ItemName, Stars, Value
Discovery.Card.{RarityBanner,Name,Dots,Value,NewTag,RestoreButton,StoreButton}
Discovery.Card.{GoldenTag,Counter,Hint}  RarityBanner → Text   Dots → Dot1..Dot5   NewTag/GoldenTag → Text
  -- "Name" clashes with Instance.Name: code must use Card:FindFirstChild("Name")
Restoration.{Hint,StepChips,Progress,ExitButton,FinishCard}   (ScreenGui DisplayOrder 4: above windows, below Toasts)
  StepChips → ChipTemplate (hidden TextLabel)   Progress → Fill   FinishCard → Title, ItemName, Stars, Value, DoneButton (+ UIScale)
  -- Dev 2 calls RestorationUIController.SetProgress(0..1) / SetHint(text); Exit calls RestorationController.Exit() if it exists
Upgrades.Window.{Title,Cash,CloseButton,Tabs,List}  Tabs.{Tools,Shop,Decor,Expansions} (= Config `tab`)
Upgrades.UpgradeTemplate (hidden) → Glow (UIStroke), Icon, Title, Dots (→ Dot1..Dot3), Effect, BuyButton
  -- since 2026-11-28 NOT cloned: ShopController builds the cards in code (Window gets DfFigma, List children are
  -- <upgradeId> Frames → Card → Art, UpgradeName, Level1..N, EffectTitle, Effect, BuyButton). Each tab gets a DfCount badge.
Supply.Window.{Title,Cash,CloseButton,List}   -- Cash: "💰 $N" pill, live (windows cover HUD money on phones)
Supply.CrateTemplate (hidden) → Name, Info, Odds (→ RowTemplate), BuyButton   -- one card per Config crate with price > 0
Collection.Book.{Title,CloseButton,PageLabel,PrevButton,NextButton,Grid}   -- Grid: UIGridLayout 4×3, one page per item tier
Collection.EntryTemplate (hidden) → RarityStroke (UIStroke), Icon, ItemName, Info, GoldenTag
  -- entry: "?"/"???"/rarity (not found) → name + "Found" → best stars → gold stroke + 🌟 (golden found)
Settings.Window.{Title,CloseButton,Toggles}   Settings.ToggleTemplate (hidden) → Label, Switch (TextButton "ON"/"OFF")
Visit.Window.{Title,CloseButton,InviteButton,List,Empty}   Visit.RowTemplate (hidden) → Name, Info, VisitButton
  -- InviteButton: "📨 Invite" → SocialService:PromptGameInvite (client only)
  -- one row per player on the server, you first ("🏠 Your shop" + "Go home"); List = ScrollingFrame + UIListLayout
  -- one row per key, named after it: announcements, music, sfx, reduceEffects (= SettingsService keys)
Tutorial.Hint (Frame, hidden, bottom centre) → Text (TextLabel), SkipButton (TextButton)   -- ScreenGui DisplayOrder 1 (windows cover it)
  -- the ▼ arrow is a BillboardGui "TutorialArrow" made in code (PlayerGui, client only)
Toasts.Container (Frame + UIListLayout, bottom-center)   Toasts.ToastTemplate (Frame, hidden) → Text (TextLabel)
Toasts.UIScale  -- toasts = Notify kinds other than LevelUp/Upgrade (e.g. "Info"), 3 s, max 3 on screen
```

---

## 9. Saving (DataService + ProfileStore)

- Get ProfileStore from its official GitHub/Creator Store page; put it in `ServerScriptService.Packages`.
- One store: `"PlayerData_v1"` in live; **`"PlayerData_DEV"` when `RunService:IsStudio()`**, so testing never touches real players' data.
- Key: `"Player_" .. player.UserId`.
- On join: start session → `Reconcile()` (fills missing fields from the template) → run `migrate(data)` if `data.version` is old → assign plot → send initial state.
- If the session can't start (locked or failed), kick with a friendly message rather than playing with unsaved data.
- On leave and on `game:BindToClose`: end session (ProfileStore saves).
- **Never store Instances** in data; only plain tables, strings, numbers, booleans. Keep keys as strings.
- Studio testing needs the place published and *Game Settings → Security → Enable Studio Access to API Services* on.

```mermaid
sequenceDiagram
    participant P as Player
    participant D as DataService
    participant PS as ProfileStore
    participant PL as PlotService
    P->>D: PlayerAdded
    D->>PS: StartSessionAsync("Player_123")
    PS-->>D: profile (session locked)
    D->>D: Reconcile + migrate
    D->>PL: AssignPlot(player) + rebuild from data
    D-->>P: GetInitialState → snapshot
    Note over D,PS: autosave periodically
    P->>D: PlayerRemoving
    D->>PS: EndSession (saves)
```

---

## 10. Data structures (`Shared/Types.luau` + Config)

### 10.1 Item definition (Config/Items.luau)
```lua
Items.TinRobot = {
    id = "TinRobot",
    name = "Vintage Tin Robot",
    tier = 1,
    rarity = "Epic",
    category = "Toys",
    baseValue = 180,
    model = "TinRobot",            -- ReplicatedStorage.Assets.Items.TinRobot
    flavor = "Wind it up and watch it march!",
    recipe = {
        { type = "Wipe" },
        { type = "Scrape", layers = 3 },
        { type = "Reassemble", parts = { "LeftArm" } },
        { type = "Polish" },
        { type = "Test", style = "Wind", greenZone = 0.25 },
    },
}
```

### 10.2 Customer definition (Config/Customers.luau)
```lua
Customers.Collector = {
    id = "Collector",
    model = "Collector",           -- ServerStorage.NPCs.Collector
    walkSpeed = 10,
    prefersMinRarity = "Rare",     -- picks Rare+ items if any are displayed
    tipBonus = 0.05,
    weight = 15,                   -- spawn weight vs other types
}
```

### 10.3 Upgrade definition (Config/Upgrades.luau)
```lua
Upgrades.CleaningBrush = {
    id = "CleaningBrush", name = "Cleaning Brush", tab = "Tools",
    maxLevel = 3,
    costs = { 150, 1500, 8000 },
    requiredLevel = { 1, 5, 10 },
    effect = { wipeSpeedMult = { 1.25, 1.5, 1.75 } },   -- index = owned level
    description = "Scrub %d%% faster",
}
Upgrades.BackRoom = {
    id = "BackRoom", name = "Back Room", tab = "Expansions",
    maxLevel = 1, costs = { 2500 }, requiredLevel = { 4 },
    effect = { expansion = "BackRoom", ratingPoints = 3, benches = 1 },
}
```

Optional field `requires = "<upgradeId>"` (e.g. Fish Tank requires `"BackRoom"`, Fountain requires `"Showroom"`): the player must already own that upgrade (`upgrades[requires] >= 1`) **in addition to** meeting `requiredLevel`. `UpgradeService` must validate both. `requiredLevel` alone is not enough: decor unlocks at level 1, so only `requires` stops the Fountain being bought before the Showroom.

### 10.4 Item instance (owned by a player)
```lua
export type ItemInstance = {
    uid: string,
    itemId: string,
    golden: boolean,
    state: "Unopened" | "Dirty" | "InProgress" | "Restored" | "Displayed" | "Exhibited",
    stepIndex: number,       -- next step to do (1-based)
    stepScores: { number },
    stars: number?,          -- 1-3 once restored
    slot: number?,           -- display/exhibit slot index
    acquiredAt: number,      -- os.time()
    crateId: string?,        -- crate it came from (ShipmentService), e.g. "Starter", "FreeDelivery"
    boxId: string?,          -- groups the items of one crate purchase = one waiting box (max Economy.MaxWaitingBoxes)
}
```

### 10.5 Player data template
```lua
local TEMPLATE = {
    version = 1,
    cash = 100,
    xp = 0,
    level = 1,
    inventory = {},          -- [uid] = ItemInstance
    upgrades = {},           -- [upgradeId] = level owned
    collection = {},         -- [itemId] = { found = true, bestStars = 3, golden = false }
    likes = { received = 0, givenToday = {}, rewardedToday = 0, day = 0 },
    stats = { restored = 0, sold = 0, earned = 0, playSeconds = 0 },
    timers = { lastFreeDelivery = 0 },
    tutorial = { step = 0, done = false },
    intro = { done = false, beat = 0, lanternGiven = false }, -- v20 (docs/24): saves from before v20 that finished the tutorial or restored anything get done = true
    settings = { music = true, sfx = true, reduceEffects = false, announcements = true,
                 autoSellCommon = false, autoSellUncommon = false, autoSellRare = false, autoSellEpic = false }, -- auto sell: 2026-11-25
}
```
The live template (with every field added since, and its version history) is `TEMPLATE` in `src/Server/Services/DataService.luau`; this block shows the original shape. Latest: **version 24** (2026-12-09, Ace OK, fresh starts) added `resetEpoch` (Reconcile fills 0). **Version 23** (2026-12-09, Sean; Ace to OK) added `boosts.Super = 0` (the Super Potion's own timer, seconds left; sent to the client; Reconcile fills 0). **Version 22** (2026-12-09, Sean; Ace to OK) added `groupVaultGift = false` (the Emerald Vault group gift was given; sent to the client; Reconcile fills false, so a player who claimed the OLD group gift can claim the difference once: `GroupRewardService.ClaimKind` "topUp"). **Version 21** (2026-12-08, Sean; Ace to OK) added `titlesGiven = {}` (`{ [titleId] = true }`: titles an admin gave with `/title` or the admin panel's Give tab; they count as owned in `Shared/Titles.Owns`, except `locked` titles; sent to the client; Reconcile fills it for old saves). Version 20 is Ace's (`intro`). **Version 18** (2026-12-08, Sean, Ace OK) added `receipts = {}` (the last 30 purchase ids of cash packs / potion products, saved in the same commit as the cash or potions so a repeated Roblox receipt never gives twice; server only, not sent to the client) and `lastOnline = 0` (os.time() when the player last left, set as the session ends; for Offline Earnings). Reconcile fills both for old saves. **Version 17** (2026-12-08, Sean, Ace OK) added `playtime = { day = 0, seconds = 0, claimed = {} }` (seconds played on that UTC day, rewards taken: `{ ["3"] = true }`), `potions = { Money = 0, Xp = 0, Super = 0 }` (potions in the bag) and `boosts = { Money = 0, Xp = 0 }` (seconds left on each boost; they only run while online). Reconcile fills them for old saves. Versions 15-16 are Ace's (notification settings, `bayanihan`); version 14 (2026-12-05, Sean, Ace OK) added `shopSounds = { music = "", doorbell = "" }` (the Music Box / Custom Doorbell picks, `Config/Sounds` ids, "" = normal; Reconcile fills it for old saves); version 13 (2026-12-04) added `vouchers.Relic` / `vouchers.Mythic`; version 12 (2026-11-29, Sean, Ace OK, Don Kritiko) lets an item carry `mutation` (a `Config/Mutations` id; nothing to fill for old saves); version 11 (2026-11-29, Sean, Ace OK, tutorial 2.0) added `stats.cratesBought` (crates bought with cash: tutorial step 5) and `tutorial.rewarded` (the finish reward was paid, once); version 10 (2026-11-29, Sean, team OK) added `titleChoice = ""` (the Restorer title worn, a `Config/Titles` id; "" = Auto) and `milestonesClaimed = {}` (`{ ["20"] = true }`: milestone boxes already taken). Reconcile fills both for old saves.

---

## 11. Restoration data flow

```mermaid
sequenceDiagram
    participant C as Client (RestorationController)
    participant S as RestorationService
    participant I as InventoryService
    participant E as EconomyService
    C->>S: RequestStartRestore(uid, "Bench1")
    S->>S: validate (owner, state, bench free, distance)
    S->>I: set state InProgress
    S-->>C: RestoreSession(uid, recipe, stepIndex, seed)
    loop each step
        C->>C: run minigame (SpotClear/Socket/Rub/Timing)
        C->>S: ReportStepComplete(uid, i, score)
        S->>S: check order + min duration + clamp score
    end
    S->>S: quality = avg(scores) + tool bonus → stars
    S->>I: state Restored, stars
    S->>E: AddXP(rarity XP)
    S-->>C: ItemRestored(uid, stars, value)
```

---

## 12. Performance & mobile
- Keep `Workspace.StreamingEnabled` on (default for new places); make sure each plot's important parts are near the plot (persistent model streaming only if needed).
- Item models: ≤ 60 parts each, anchored, `CanCollide` off for decorative bits. Reuse textures.
- NPCs: ≤ 3 per plot, simple R15 rigs, no per-frame server loops. Use `MoveTo` + `MoveToFinished`.
- Particles: short bursts; respect `settings.reduceEffects`.
- No `while true do` loops without `task.wait()`; prefer events. One heartbeat loop per system at most.
- UI: `UIScale` by screen size; ProximityPrompts (built-in touch support) for world interactions.

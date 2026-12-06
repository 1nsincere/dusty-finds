# Current Studio client field inventory

Place 113871213495650, Edit mode. 156 client-visible source containers searched, 54 files matched snapshot, subscription or state references. Paths and line numbers below are from current Studio source. Quoted selectors are literal paths, and related reads show nested and dynamic selectors. Listeners use the same projection as bootstrap. Approved reader changes are audit inputs only.

## Projected roots

`cash`, `xp`, `level`, `rating`, `inventory`, `upgrades`, `collection`, `likes`, `stats`, `timers`, `tutorial`, `settings`, `skins`, `paints`, `entitlements`, `vouchers`, `vip`, `shopSounds`, `layoutSlots`, `decorHidden`, `daily`, `groupRewardClaimed`, `titleChoice`, `milestonesClaimed`.

UiTheme:48 consumes entitlements for displayed prices. TitlesController:54 consumes stats and collection, with achievement selectors documented below. Layout slot cells expose occupancy only; receipt IDs and restoration step scores are excluded.

## Approved audit inputs with side effects

- RideController:787 sends RequestSetRide.
- AchievementsController:176 sends RequestSetTitle.
- PerksPanel:149 sends RequestSetVip; :212 and :222 send RequestSetShopSound.
- SupplyShowroomController:245 positions a local showroom model with PivotTo.

## State reads and subscriptions

### StarterPlayer.StarterPlayerScripts.Client.Main

```text
15	local ClientState = require(script.Parent:WaitForChild("ClientState"))
16	ClientState.Load()
20	LocalPlayer:SetAttribute("DF_SfxOn", ClientState.Get("settings.sfx") ~= false) -- its sound effects follow Settings
```

### StarterPlayer.StarterPlayerScripts.Client.ClientState

```text
11	local ClientState = {}
15	local RETRY_DELAY = 3 -- seconds; the server rate-limits GetInitialState to one call per 2 s
23			print("[ClientState]", ...)
77	function ClientState.Load(): boolean
79		Remotes.StateChanged.OnClientEvent:Connect(function(path, value)
93				return Remotes.GetInitialState:InvokeServer()
105			warn(`[ClientState] GetInitialState failed (attempt {attempt}/{LOAD_ATTEMPTS}):`, ok and "no data" or result)
110		warn("[ClientState] could not load my data; UI will show placeholders")
114	function ClientState.IsLoaded(): boolean
120	function ClientState.Get(path: string): any
136	function ClientState.OnChanged(prefix: string, callback: (string, any) -> ())
149	return ClientState
```

### StarterPlayer.StarterPlayerScripts.Client.UiTheme

```text
47		local ClientState = require(script.Parent:WaitForChild("ClientState"))
48		local pay = Monetization.cashPrice(price, ClientState.Get("entitlements"))
```

### StarterPlayer.StarterPlayerScripts.Client.HudKit

```text
13	local ClientState = require(script.Parent:WaitForChild("ClientState"))
29		return ClientState.Get("settings.reduceEffects") == true
95	ClientState.OnChanged("settings", applyReducedToAll)
```

### StarterPlayer.StarterPlayerScripts.Client.ItemVfx

```text
33			return require(script.Parent.ClientState).Get("settings.reduceEffects") == true
```

### StarterPlayer.StarterPlayerScripts.Client.Minigames.RestorationView

```text
12	local ClientState = require(script.Parent.Parent.ClientState)
373				local item = ClientState.Get("inventory." .. nextCtx.uid)
400		local item = ClientState.Get("inventory." .. ctx.uid)
```

### StarterPlayer.StarterPlayerScripts.Client.Minigames.RestorationFx

```text
29			local state = require(script.Parent.Parent.ClientState)
```

### StarterPlayer.StarterPlayerScripts.Client.Controllers.CollectionController

```text
11	local ClientState = require(script.Parent.Parent:WaitForChild("ClientState"))
284		local collection = ClientState.Get("collection") or {}
396			ClientState.OnChanged("collection", function()
```

### StarterPlayer.StarterPlayerScripts.Client.Controllers.CustomerUIController

```text
15	local ClientState = require(script.Parent.Parent:WaitForChild("ClientState"))
44		local settings = ClientState.Get("settings")
```

### StarterPlayer.StarterPlayerScripts.Client.Controllers.DiscoveryController

```text
13	local ClientState = require(script.Parent.Parent:WaitForChild("ClientState"))
64		local inventory = ClientState.Get("inventory") or {}
92		for _, item in ClientState.Get("inventory") or {} do
97		return used, Formulas.inventoryCapacity(ClientState.Get("upgrades.StorageRacks") or 0, ClientState.Get("entitlements"))
108		local item = ClientState.Get("inventory." .. uid)
113		return ClientState.Get("settings.autoSell" .. def.rarity) == true
467				local settings = ClientState.Get("settings")
546		local maxBoxes = Formulas.maxWaitingBoxes(ClientState.Get("upgrades.DeliveryVan")) -- more with the Delivery Van
588		local last = ClientState.Get("timers.lastFreeDelivery")
602		local van = ClientState.Get("upgrades.DeliveryVan") -- same numbers as ShipmentService (Formulas)
674		ClientState.OnChanged("timers", updateFreeDelivery)
733			ClientState.OnChanged("inventory", function()
737			ClientState.OnChanged("upgrades", renderBoxes) -- Storage Racks bought: the prompt goes back to "Open"
738			ClientState.OnChanged("settings", renderBoxes) -- auto sell switched on: a full inventory may not block the box now
```

### StarterPlayer.StarterPlayerScripts.Client.Controllers.HudController

```text
14	local ClientState = require(script.Parent.Parent:WaitForChild("ClientState"))
57		local cash = ClientState.Get("cash")
66		local stars = ClientState.Get("rating")
83		local level = ClientState.Get("level")
84		local xp = ClientState.Get("xp")
240		if ClientState.Get("settings.announcements") == false then
330			ClientState.OnChanged("rating", updateRating)
331			ClientState.OnChanged("cash", updateMoney)
332			ClientState.OnChanged("level", updateXp)
333			ClientState.OnChanged("xp", updateXp)
```

### StarterPlayer.StarterPlayerScripts.Client.Controllers.InventoryController

```text
23	local ClientState = require(script.Parent.Parent:WaitForChild("ClientState"))
112		return Formulas.inventoryCapacity(ClientState.Get("upgrades.StorageRacks") or 0, ClientState.Get("entitlements"))
394			local item = ClientState.Get("inventory." .. uid)
430		local item = selectedUid and ClientState.Get("inventory." .. selectedUid)
535		local inventory = ClientState.Get("inventory") or {}
562		for _, item in ClientState.Get("inventory") or {} do
896			local it = ClientState.Get("inventory." .. uid)
938		local item = selectedUid and ClientState.Get("inventory." .. selectedUid)
950		local item = selectedUid and ClientState.Get("inventory." .. selectedUid)
1052			local item = selectedUid and ClientState.Get("inventory." .. selectedUid)
1134		local item = selectedUid and ClientState.Get("inventory." .. selectedUid)
1163		local item = selectedUid and ClientState.Get("inventory." .. selectedUid)
1308			ClientState.OnChanged("inventory", function()
1312					local placed = ClientState.Get("inventory." .. placingUid)
1324			ClientState.OnChanged("upgrades", updateCapacity)
1327				ClientState.OnChanged(key, function()
```

### StarterPlayer.StarterPlayerScripts.Client.Controllers.RestorationController

```text
22	local ClientState = require(script.Parent.Parent:WaitForChild("ClientState"))
312		local item = ClientState.Get("inventory." .. current.uid)
374		local item = ClientState.Get("inventory." .. uid)
460		ClientState.OnChanged("inventory", onInventoryChanged)
```

### StarterPlayer.StarterPlayerScripts.Client.Controllers.SettingsController

```text
12	local ClientState = require(script.Parent.Parent:WaitForChild("ClientState"))
73		local value = ClientState.Get("settings." .. key)
402			ClientState.OnChanged("settings", function()
404					local saved = ClientState.Get("settings." .. key)
```

### StarterPlayer.StarterPlayerScripts.Client.Controllers.ShopController

```text
22	local ClientState = require(script.Parent.Parent:WaitForChild("ClientState"))
143		local level = ClientState.Get("level") or 1
171		local level = ClientState.Get("level") or 1
521		local level = ClientState.Get("upgrades." .. upgradeId)
589			return if ClientState.Get("decorHidden." .. def.id) == true then "Equip" else "Unequip", true, true
601		local level = ClientState.Get("level") or 1
618		local affordable = (ClientState.Get("cash") or 0) >= cost
994		ClientState.OnChanged("upgrades", refreshIfOpen)
995		ClientState.OnChanged("cash", refreshIfOpen)
996		ClientState.OnChanged("level", refreshIfOpen)
997		ClientState.OnChanged("decorHidden", refreshIfOpen) -- unequip / reequip flips a card between Unequip and Equip
1066			ClientState.OnChanged("level", refreshButtons)
1119				local amount = UiTheme.formatCash(ClientState.Get("cash") or 0)
1125			ClientState.OnChanged("cash", updateCash)
```

### StarterPlayer.StarterPlayerScripts.Client.Controllers.TutorialController

```text
19	local ClientState = require(script.Parent.Parent:WaitForChild("ClientState"))
65			inventory = ClientState.Get("inventory"),
66			collection = ClientState.Get("collection"),
67			stats = ClientState.Get("stats"),
68			upgrades = ClientState.Get("upgrades"),
73		return ClientState.Get("settings.reduceEffects") == true
523		local saved = ClientState.Get("tutorial")
660					finished = (ClientState.Get("tutorial") or {}).done == true
678					finished = (ClientState.Get("tutorial") or {}).done == true
706				ClientState.OnChanged(prefix, refresh)
723			local saved = ClientState.Get("tutorial")
```

### StarterPlayer.StarterPlayerScripts.Client.Controllers.DailyRewardController

```text
22	local ClientState = require(script.Parent.Parent:WaitForChild("ClientState"))
56		local canClaim, dayIndex = Daily.status(ClientState.Get("daily"), workspace:GetServerTimeNow(), DailyRewards)
77			local level = tonumber(ClientState.Get("level")) or 1
353		ClientState.OnChanged("daily", function()
359		ClientState.OnChanged("level", function()
391			if ClientState.Get("tutorial.done") == true and status() then
```

### StarterPlayer.StarterPlayerScripts.Client.Controllers.VisitController

```text
18	local ClientState = require(script.Parent.Parent:WaitForChild("ClientState"))
234		local likes = ClientState.Get("likes")
298			ClientState.OnChanged("likes", refreshAllLikePrompts)
```

### StarterPlayer.StarterPlayerScripts.Client.Controllers.RestorationUIController

```text
18	local ClientState = require(script.Parent.Parent:WaitForChild("ClientState"))
59		local item = ClientState.Get("inventory." .. uid)
411		local item = ClientState.Get("inventory." .. session.uid)
486			if ClientState.Get("settings.reduceEffects") ~= true then
534							and ClientState.Get("settings.reduceEffects") ~= true
556			ClientState.OnChanged("inventory", onInventoryChanged)
```

### StarterPlayer.StarterPlayerScripts.Client.Controllers.AdminController

```text
316			local ok, ClientState = pcall(require, script.Parent.Parent:WaitForChild("ClientState"))
317			local reduce = ok and ClientState.Get("settings.reduceEffects") == true
```

### StarterPlayer.StarterPlayerScripts.Client.Controllers.RestorationMoreMinigamesController

```text
23	local ClientState = require(script.Parent.Parent:WaitForChild("ClientState"))
51		local item = ClientState.Get("inventory." .. uid)
83		step.greenBonus = Formulas.testGreenBonus(ClientState.Get("upgrades.TesterKit")) -- Tester Kit upgrade: a wider green zone
```

### StarterPlayer.StarterPlayerScripts.Client.Controllers.RestorationMinigamesController

```text
7	local ClientState = require(script.Parent.Parent.ClientState)
26		local level = ClientState.Get("upgrades." .. upgradeId) or 0
```

### StarterPlayer.StarterPlayerScripts.Client.Controllers.MuseumController

```text

```

### StarterPlayer.StarterPlayerScripts.Client.Controllers.CashierController

```text
22	local ClientState = require(script.Parent.Parent:WaitForChild("ClientState"))
89		return ClientState.Get("settings.reduceEffects") == true
727		local skins = ClientState.Get("skins")
```

### StarterPlayer.StarterPlayerScripts.Client.Controllers.LightingController

```text
16	local ClientState = require(script.Parent.Parent:WaitForChild("ClientState"))
411		reduceEffects = ClientState.Get("settings.reduceEffects") == true
412		ClientState.OnChanged("settings", function()
413			reduceEffects = ClientState.Get("settings.reduceEffects") == true
```

### StarterPlayer.StarterPlayerScripts.Client.Controllers.SoundController

```text
23	local ClientState = require(script.Parent.Parent:WaitForChild("ClientState"))
220		local settings = ClientState.Get("settings")
304		ClientState.OnChanged("settings", applySettings)
```

### StarterPlayer.StarterPlayerScripts.Client.Controllers.TownsfolkController

```text
21	local ClientState = require(script.Parent.Parent:WaitForChild("ClientState"))
324		return touchOnly or ClientState.Get("settings.reduceEffects") == true
```

### StarterPlayer.StarterPlayerScripts.Client.Controllers.EditModeController

```text
19	local ClientState = require(script.Parent.Parent:WaitForChild("ClientState"))
622		lb.Visible = Monetization.layoutSlots(ClientState.Get("entitlements")) > 0
```

### StarterPlayer.StarterPlayerScripts.Client.Controllers.SkinShopController

```text
23	local ClientState = require(script.Parent.Parent:WaitForChild("ClientState"))
265		local skins = ClientState.Get("skins")
270		local skins = ClientState.Get("skins")
294		local v = ClientState.Get("vouchers")
373		if ClientState.Get("settings.reduceEffects") == true then
687				local cash = ClientState.Get("cash") or 0
1083		return ClientState.Get("settings.reduceEffects") == true
1109		ClientState.OnChanged("settings", function()
1197		ClientState.OnChanged("skins", function()
1202		ClientState.OnChanged("vouchers", function()
1214		ClientState.OnChanged("cash", function()
```

### StarterPlayer.StarterPlayerScripts.Client.Controllers.SkinModelController

```text
18	local ClientState = require(script.Parent.Parent:WaitForChild("ClientState"))
72		return ClientState.Get("settings.reduceEffects") == true
1111		ClientState.OnChanged("settings", function()
```

### StarterPlayer.StarterPlayerScripts.Client.Controllers.HudLayoutController

```text
23	local ClientState = require(script.Parent.Parent:WaitForChild("ClientState"))
292		local cash = ClientState.Get("cash")
296		local level = ClientState.Get("level")
297		local xp = ClientState.Get("xp")
310		local rating = ClientState.Get("rating")
550		ClientState.OnChanged("settings", function()
601				ClientState.OnChanged(key, updatePlate)
```

### StarterPlayer.StarterPlayerScripts.Client.Controllers.MainMenuController

```text
24	local ClientState = require(script.Parent.Parent:WaitForChild("ClientState"))
544			continueLevel.Text = `Lv {ClientState.Get("level") or 1}`
545			continueCash.Text = UiTheme.formatCash(ClientState.Get("cash") or 0)
973		ClientState.OnChanged("cash", updateContinue)
974		ClientState.OnChanged("level", updateContinue)
```

### StarterPlayer.StarterPlayerScripts.Client.Controllers.PaintShopController

```text
21	local ClientState = require(script.Parent.Parent:WaitForChild("ClientState"))
114		local paints = ClientState.Get("paints")
169				local cash = ClientState.Get("cash") or 0
323			local skins = ClientState.Get("skins")
357			local cash = ClientState.Get("cash") or 0
647		ClientState.OnChanged("paints", function()
652		ClientState.OnChanged("cash", function()
```

### StarterPlayer.StarterPlayerScripts.Client.Controllers.PreviewController

```text
23	local ClientState = require(script.Parent.Parent:WaitForChild("ClientState"))
248		local saved = ClientState.Get("paints")
```

### StarterPlayer.StarterPlayerScripts.Client.Controllers.AuraController

```text
15	local ClientState = require(script.Parent.Parent:WaitForChild("ClientState"))
29		return ClientState.Get("settings.reduceEffects") == true
```

### StarterPlayer.StarterPlayerScripts.Client.Controllers.FlairController

```text
21	local ClientState = require(script.Parent.Parent:WaitForChild("ClientState"))
64		return ClientState.Get("settings.reduceEffects") == true
1358		local entitlements = ClientState.Get("entitlements")
1421		ClientState.OnChanged("settings.reduceEffects", function()
```

### StarterPlayer.StarterPlayerScripts.Client.Controllers.CollectorsCornerController

```text
23	local ClientState = require(script.Parent.Parent:WaitForChild("ClientState"))
84		local entitlements = ClientState.Get("entitlements")
512			ClientState.OnChanged(key, function()
```

### StarterPlayer.StarterPlayerScripts.Client.Controllers.LayoutSlotsController

```text
15	local ClientState = require(script.Parent.Parent:WaitForChild("ClientState"))
76		local slots = ClientState.Get("layoutSlots")
89		local count = Monetization.layoutSlots(ClientState.Get("entitlements"))
162			ClientState.OnChanged(key, function()
```

### StarterPlayer.StarterPlayerScripts.Client.Controllers.CriticController

```text
18	local ClientState = require(script.Parent.Parent:WaitForChild("ClientState"))
44		return ClientState.Get("settings.reduceEffects") == true
294		ClientState.OnChanged("settings.reduceEffects", function()
```

### StarterPlayer.StarterPlayerScripts.Client.Controllers.DisplayController

```text
18	local ClientState = require(script.Parent.Parent:WaitForChild("ClientState"))
27	local ClientState = require(script.Parent.Parent:WaitForChild("ClientState"))
713		local reduce = ClientState.Get("settings.reduceEffects") == true
751		local reduce = ClientState.Get("settings.reduceEffects") == true
982		local calm = ClientState.Get("settings.reduceEffects") == true
1296			price *= Formulas.displayLightsMult(ClientState.Get("upgrades.DisplayLights")) -- my own Display Lights (unknown for others)
```

### StarterPlayer.StarterPlayerScripts.Client.Controllers.EventBannerController

```text
20	local ClientState = require(script.Parent.Parent:WaitForChild("ClientState"))
169		for _, item in ClientState.Get("inventory") or {} do
666		local calm = ClientState.Get("settings.reduceEffects") == true
```

### StarterPlayer.StarterPlayerScripts.Client.Controllers.FounderArrivalController

```text
16	local ClientState = require(script.Parent.Parent:WaitForChild("ClientState"))
40		return ClientState.Get("settings.reduceEffects") == true
```

### StarterPlayer.StarterPlayerScripts.Client.Controllers.GroupRewardController

```text
25	local ClientState = require(script.Parent.Parent:WaitForChild("ClientState"))
57		return ClientState.Get("groupRewardClaimed") == true
108		local show = ClientState.Get("groupRewardClaimed") == false -- nil = data not loaded yet: no dot
161		local level = tonumber(ClientState.Get("level")) or 1
350		ClientState.OnChanged("groupRewardClaimed", function()
360		ClientState.OnChanged("level", render)
```

### StarterPlayer.StarterPlayerScripts.Client.Controllers.TitlesController

```text
21	local ClientState = require(script.Parent.Parent:WaitForChild("ClientState"))
54		a.achievements = Achievements.UnlockedSet({ stats = ClientState.Get("stats"), collection = ClientState.Get("collection") })
59		return tonumber(ClientState.Get("level")) or 1
63		return Titles.Claimable(level(), ClientState.Get("milestonesClaimed") or {})
108		local show = ClientState.Get("level") ~= nil and #claimable() > 0
122		local choice = ClientState.Get("titleChoice") or ""
173		local claimed = ClientState.Get("milestonesClaimed") or {}
305			ClientState.OnChanged(key, function()
```

### StarterPlayer.StarterPlayerScripts.Client.Controllers.ChristmasController

```text
17	local ClientState = require(script.Parent.Parent:WaitForChild("ClientState"))
40		return ClientState.Get("settings.reduceEffects") == true
280		ClientState.OnChanged("settings", sync) -- Reduce effects switched on / off
```

### StarterPlayer.StarterPlayerScripts.Client.Controllers.ArchitectArrivalController

```text
17	local ClientState = require(script.Parent.Parent:WaitForChild("ClientState"))
44		return ClientState.Get("settings.reduceEffects") == true
```

### StarterPlayer.StarterPlayerScripts.Client.Controllers.SecretRevealController

```text
19	local ClientState = require(script.Parent.Parent:WaitForChild("ClientState"))
48		return ClientState.Get("settings.reduceEffects") == true
296		if ClientState.Get("settings.announcements") == false then
```

### StarterPlayer.StarterPlayerScripts.Client.Controllers.SkinShowroomController

```text
27	local ClientState = require(script.Parent.Parent:WaitForChild("ClientState"))
71		return ClientState.Get("settings.reduceEffects") == true
```

### StarterPlayer.StarterPlayerScripts.Client.Controllers.SupplyShowroomController

```text
21	local ClientState = require(script.Parent.Parent:WaitForChild("ClientState"))
62		return tonumber(ClientState.Get("level")) or 1
66		return ClientState.Get("settings.reduceEffects") == true
258		ClientState.OnChanged("level", function()
```

### StarterPlayer.StarterPlayerScripts.Client.Controllers.RideController

```text
23	local ClientState = require(script.Parent.Parent:WaitForChild("ClientState"))
61		local entitlements = ClientState.Get("entitlements")
72		return ClientState.Get("settings.reduceEffects") == true
896		ClientState.OnChanged("entitlements", function()
```

### StarterPlayer.StarterPlayerScripts.Client.Controllers.AchievementsController

```text
21	local ClientState = require(script.Parent.Parent:WaitForChild("ClientState"))
55		return { stats = ClientState.Get("stats"), collection = ClientState.Get("collection") }
189		local choice = ClientState.Get("titleChoice") or ""
289		local stats = ClientState.Get("stats")
347			ClientState.OnChanged(key, queueCheck)
349		ClientState.OnChanged("titleChoice", function()
```

### StarterPlayer.StarterPlayerScripts.Client.PerksPanel

```text
18	local ClientState = require(script.Parent:WaitForChild("ClientState"))
32		local e = ClientState.Get("entitlements")
37		local vip = ClientState.Get("vip")
42		local picks = ClientState.Get("shopSounds")
```

### ReplicatedStorage.Shared.Remotes

```text
63		"StateChanged",
80		"GetInitialState",
```

### ReplicatedStorage.Shared.Achievements

```text

```

## Related field and dynamic selector evidence

### LayoutSlotsController

```text
73	end
74	
75	local function hasSlot(n: number): boolean
76		local slots = ClientState.Get("layoutSlots")
77		return type(slots) == "table" and type(slots[tostring(n)]) == "table"
78	end
79	
80	local function render()
81		if list == nil then
82			return
159	
160	function LayoutSlotsController.Start()
161		for _, key in { "layoutSlots", "entitlements" } do
162			ClientState.OnChanged(key, function()
163				if LayoutSlotsController.IsOpen() then
164					render()
165				end
166			end)
167		end
168	end
```

### RestorationUIController

```text
3	-- It draws what the server says (RestoreSession, the saved item.stepIndex, ItemRestored), so it never decides anything about steps.
60		local def = type(item) == "table" and Items[item.itemId]
392	-- An ACCEPTED step has no message of its own (the server only answers rejections): it saves item.stepIndex, which
412		local saved = type(item) == "table" and item.stepIndex
413		if type(saved) == "number" and saved > session.stepIndex and saved >= 1 and saved <= #session.recipe and item.state == "InProgress" then
```

### RestorationView

```text
374				local def = item and Items[item.itemId]
401		local def = item and Items[item.itemId]
```

### MuseumController

```text
30				if collection and type(collection.Open) == "function" then
31					collection.Open()
```

### InventoryController

```text
122		if not Items[item.itemId] then
125		if type(item.stars) == "number" then
126			return Formulas.sellPrice(item.itemId, item.stars, item.golden), false
128		return Formulas.sellPrice(item.itemId, ESTIMATE_STARS, item.golden), true
132		local def = Items[item.itemId]
395			if type(item) == "table" and item.state == "Dirty" then
397				total += Formulas.disposePrice(item.itemId, item.golden)
398				risky = risky or item.golden == true or Rarities[rarityOf(item)].index >= 3
431		if type(item) ~= "table" or not FILTERS.All[item.state] then
440		local def = Items[item.itemId]
452			itemArt(art, item.itemId)
457		details.ItemName.Text = Mutations.Name(item.mutation, def and def.name or item.itemId) .. (if item.golden then " 🌟" else "") -- + Don Kritiko's prefix
458		details.Rarity.Text = string.upper(rarity) .. (if item.golden then " · GOLDEN" else "")
463		local stateLine = if item.state == "Dirty" then `needs {steps} steps`
464			elseif item.state == "InProgress" then `restoring · step {item.stepIndex or 1} of {steps}`
465			elseif type(item.stars) == "number" then `{STATE_TEXT[item.state] or item.state} {starsText(item.stars)}`
466			else (STATE_TEXT[item.state] or item.state)
474		quickSell.Visible = item.state == "Restored" and type(item.stars) == "number"
481		restore.Visible = item.state == "Dirty" or item.state == "InProgress"
483		restore.Text = if item.state == "InProgress" then "Continue" else "Restore"
489			single.Visible = item.state == "Dirty" and pickTarget == nil
492				single.Text = if sure then "Sure?" else `Sell ${Formulas.disposePrice(item.itemId, item.golden)}`
502		local onSlot = item.state == "Displayed" or item.state == "Exhibited"
503		place.Visible = item.state == "Restored" or (onSlot and pickTarget == nil)
506			pedestal.Visible = pickTarget == nil and item.state == "Restored"
538			if type(item) == "table" and FILTERS[filter][item.state] then
539				item.uid = uid
563			if type(item) == "table" and not NOT_COUNTED[item.state] then
627		local def = Items[item.itemId]
637		local stroke = outline(surface, if item.golden then GOLD else UiTheme.rarityColor(rarity), 3)
640		cardArt(art, item.itemId)
641		if item.state == "Dirty" then
645			Name = "ItemName", Text = Mutations.Name(item.mutation, def and def.name or item.itemId), Position = UDim2.fromOffset(2, 44), Size = UDim2.fromOffset(CARD.X - 4, 15),
649		if item.state == "Dirty" or item.state == "Displayed" or item.state == "Exhibited" then
650			local tagText = if item.state == "Dirty" then "DIRTY" elseif item.state == "Displayed" then "ON SHELF" else "EXHIBIT"
651			local tagColor = if item.state == "Dirty" then TAG_BROWN elseif item.state == "Displayed" then Color3.fromRGB(11, 127, 108) else Color3.fromRGB(90, 58, 196)
658		elseif item.state == "InProgress" then
660			local done = math.clamp(((item.stepIndex or 1) - 1) / math.max(#recipe, 1), 0.08, 1)
665		elseif type(item.stars) == "number" then
668					Name = "Star" .. i, BackgroundTransparency = 1, Image = UiSkin.Art("Star"), ImageTransparency = if i <= item.stars then 0 else 0.7,
675		if item.golden then
904			local uid = item.uid
939		if type(item) ~= "table" or (item.state ~= "Dirty" and item.state ~= "InProgress") or not restorationReady() then
951		if type(item) ~= "table" or item.state ~= "Restored" then
1053			if type(item) == "table" and item.state == "Dirty" and armed() then
1060				if Rarities[rarityOf(item)].index == 1 and item.golden ~= true then
1061					table.insert(commons, item.uid)
1062					allPicked = allPicked and picked[item.uid] == true
1139			local slotKind = if item.state == "Exhibited" then "Exhibit" elseif item.state == "Displayed" then "Display" else nil
1140			if slotKind == nil or type(item.slot) ~= "number" then
1143			Remotes.RequestRemoveFromSlot:FireServer(slotKind, item.slot)
1144		elseif item.state == "Restored" then
1165			sendFromDetails(if item.state == "Restored" then "Display" else "Remove")
1168		if pickTarget == nil or placingUid or type(item) ~= "table" or item.state ~= "Restored" then
1324			ClientState.OnChanged("upgrades", updateCapacity)
1325			-- the Items tab follows what I own and what I picked
1326			for _, key in { "entitlements", "vip", "shopSounds" } do
1327				ClientState.OnChanged(key, function()
1328					if InventoryController.IsOpen() and currentFilter == ITEMS then
1329						renderItems()
1330					elseif inventoryGui then
1331						refreshTabs()
1332					end
1333				end)
```

### Achievements

```text
28		return (def.rarity == nil or item.rarity == def.rarity) and (def.category == nil or item.category == def.category)
38			if type(item) == "table" and item.id and matches(def, item) then
54			local v = if type(stats) == "table" then stats[def.stat] else nil
```

### ItemVfx

```text
185		local accent = if item then item.accent else Config.DefaultAccent
186		local accent2 = if item and item.accent2 then item.accent2 else accent:Lerp(Color3.new(1, 1, 1), 0.45)
251			for _, name in item.fx do
```

### VisitController

```text
224	-- and shops I already liked today (likes.givenToday, keyed by the owner's UserId as a string, for likes.day).
231		if type(ownerId) ~= "number" or ownerId == LOCAL_PLAYER.UserId then
232			return false
233		end
234		local likes = ClientState.Get("likes")
235		if type(likes) ~= "table" or likes.day ~= os.time() // 86400 then
236			return true -- nothing liked today (a new UTC day resets the list on the server too)
237		end
238		return not (type(likes.givenToday) == "table" and likes.givenToday[tostring(ownerId)] == true)
239	end
240	
235		if type(likes) ~= "table" or likes.day ~= os.time() // 86400 then
238		return not (type(likes.givenToday) == "table" and likes.givenToday[tostring(ownerId)] == true)
```

### TitlesController

```text
302	
303	function TitlesController.Start()
304		for _, key in { "level", "titleChoice", "milestonesClaimed", "stats", "collection" } do
305			ClientState.OnChanged(key, function()
306				updateDots()
307				render()
308			end)
309		end
310		for _, attr in { "DF_Founder", "DF_OneOfOne", "DF_Developer", "DF_VIP", "DF_Insider", "DF_LevelTitle", "DeliveriesLocked" } do
311			player:GetAttributeChangedSignal(attr):Connect(render)
```

### TutorialController

```text
703			end
704	
705			for _, prefix in { "inventory", "collection", "stats", "upgrades", "tutorial" } do
706				ClientState.OnChanged(prefix, refresh)
707			end
708			-- Shelves fill and empty without my data changing (customers buy): keep the shelf arrow on a free slot.
709			local slots = myPlot and myPlot:FindFirstChild("DisplaySlots")
710			for _, slot in (slots and slots:GetChildren() or {}) do
711				slot:GetAttributeChangedSignal("ItemId"):Connect(refresh)
712				slot:GetAttributeChangedSignal("Enabled"):Connect(refresh)
```

### EventBannerController

```text
170			if type(item) == "table" and (item.state == "Dirty" or item.state == "InProgress") then
557		guessUi.Name.Text = (if golden then "✨ Golden " else "") .. (if item then item.name else itemId)
```

### RestorationMoreMinigamesController

```text
52		local config = type(item) == "table" and Items[item.itemId] or nil
```

### AchievementsController

```text
311	-- stats.earned changes on every sale: look at most twice a second
344	function AchievementsController.Start()
345		checkUnlocks() -- remember what is already earned (no toasts for those)
346		for _, key in { "stats", "collection" } do
347			ClientState.OnChanged(key, queueCheck)
348		end
349		ClientState.OnChanged("titleChoice", function()
350			render()
351		end)
352		task.spawn(addHudButton)
353		local done, total = Achievements.Count(myData())
```

### CollectorsCornerController

```text
509			log("ready: Corner prompt hooked")
510		end)
511		for _, key in { "entitlements", "vip", "shopSounds" } do
512			ClientState.OnChanged(key, function()
513				if CollectorsCornerController.IsOpen() then
514					render()
515				end
516			end)
517		end
518		local since = 0
```

### RestorationController

```text
306	-- An accepted step has no message of its own: the server saves item.stepIndex, which arrives through ClientState.
313		local saved = type(item) == "table" and item.stepIndex
314		if type(saved) == "number" and saved > current.stepIndex and saved >= 1 and saved <= #current.recipe and item.state == "InProgress" then
375		local def = type(item) == "table" and Items[item.itemId] or nil
377		if session == nil and type(item) == "table" and type(recipe) == "table" and #recipe > 0 and (item.state == "Dirty" or item.state == "InProgress") then
378			local index = if item.state == "InProgress" and type(item.stepIndex) == "number" then math.clamp(item.stepIndex, 1, #recipe) else 1
```

### ClientState

```text
133	
134	-- Calls `callback(path, value)` whenever the server changes `prefix` or anything inside it.
135	-- Returns an object with :Disconnect() for screens that close.
136	function ClientState.OnChanged(prefix: string, callback: (string, any) -> ())
137		local listener = { prefix = prefix, callback = callback }
138		table.insert(listeners, listener)
139		return {
140			Disconnect = function()
141				local index = table.find(listeners, listener)
142				if index then
```

### CustomerUIController

```text
100			return `😊 {item.name}`
```

### HudLayoutController

```text
598			plateApi = HudKit.Plate(hud)
599			updatePlate()
600			for _, key in { "cash", "level", "xp", "rating" } do
601				ClientState.OnChanged(key, updatePlate)
602			end
603	
604			buildMenu(left)
605			for _, container in { left, topRight } do
606				for _, child in container:GetChildren() do
607					placeButton(child)
```

### DiscoveryController

```text
67			if type(item) == "table" and item.state == "Unopened" then
68				local key = item.boxId or uid
71					box = { boxId = key, crateId = item.crateId, uids = {}, first = item.acquiredAt or 0 }
75				box.first = math.min(box.first, item.acquiredAt or 0)
93			if type(item) == "table" and not NOT_COUNTED[item.state] then
109		local def = type(item) == "table" and Items[item.itemId]
110		if not def or item.golden == true or table.find(Economy.AutoSellRarities, def.rarity) == nil then
```

### ReplicatedStorage.Shared.Config.Achievements

LF SHA-256 B6085F309D35EAE090F58B51E36A2DE1D3E98438F89E814A4C33B032BB1C5535

```text
3	-- worked out from numbers the game ALREADY saves and that never go down (stats.restored / sold / earned / cratesBought, the
4	-- collection book's found + golden), so nothing new is saved: Shared/Achievements works out progress, the server checks it before
10	--   "stat"   = a number in data.stats (`stat` = restored | sold | earned | cratesBought) reaching `target`
11	--   "found"  = items found in the collection book; optional `rarity` / `category` filter; `target` nil = ALL items that match
30		{ id = "Restore10", group = "Restoration", name = "First Shine", desc = "Restore 10 items", kind = "stat", stat = "restored", target = 10, title = "Dust Buster" },
31		{ id = "Restore250", group = "Restoration", name = "Busy Bench", desc = "Restore 250 items", kind = "stat", stat = "restored", target = 250, title = "Elbow Grease" },
32		{ id = "Restore1000", group = "Restoration", name = "Thousand Shines", desc = "Restore 1,000 items", kind = "stat", stat = "restored", target = 1000, title = "Thousand Hands" },
35		{ id = "Earn10K", group = "Commerce", name = "First Profits", desc = "Earn $10,000 in total", kind = "stat", stat = "earned", target = 10000, title = "Pocket Change" },
36		{ id = "Earn1M", group = "Commerce", name = "Seven Figures", desc = "Earn $1,000,000 in total", kind = "stat", stat = "earned", target = 1000000, title = "Millionaire Merchant" },
37		{ id = "Earn100M", group = "Commerce", name = "Empire", desc = "Earn $100,000,000 in total", kind = "stat", stat = "earned", target = 100000000, title = "Antique Tycoon" },
38		{ id = "Sell100", group = "Commerce", name = "Open for Business", desc = "Sell 100 items", kind = "stat", stat = "sold", target = 100, title = "Regular Seller" },
39		{ id = "Sell1000", group = "Commerce", name = "Town Favourite", desc = "Sell 1,000 items", kind = "stat", stat = "sold", target = 1000, title = "Market Mainstay" },
44		{ id = "FindAll", group = "Collection", name = "Every Page", desc = "Find every item in the collection book", kind = "found", title = "Completionist" },
59		{ id = "Crates50", group = "Crates", name = "Unboxer", desc = "Buy 50 crates", kind = "stat", stat = "cratesBought", target = 50, title = "Box Breaker" },
60		{ id = "Crates500", group = "Crates", name = "Crate Expert", desc = "Buy 500 crates", kind = "stat", stat = "cratesBought", target = 500, title = "Crate Addict" },
```

### ReplicatedStorage.Shared.Tutorial

LF SHA-256 158715A591BFC20EE907E1071A2B1E7683527917EE0F32D1B25078035B192840

```text
4	-- Owner: Dev 3 (Sean). Depends on: the data shape in docs/03 §10.5 (inventory states, collection, stats).
32	local function anyItemIn(data: any, states: { [string]: boolean }): boolean
37			if type(item) == "table" and states[item.state] then
44	local function stat(data: any, key: string): number
45		local stats = type(data) == "table" and data.stats
46		return type(stats) == "table" and tonumber(stats[key]) or 0
53		return stat(data, "sold") > 0
59		return DONE.displayed(data) or stat(data, "restored") > 0 or anyItemIn(data, { Restored = true })
62		return stat(data, "cratesBought") > 0
65		local upgrades = type(data) == "table" and data.upgrades
66		if type(upgrades) == "table" then
67			for _, level in upgrades do
79		local collection = type(data) == "table" and data.collection
80		return type(collection) == "table" and next(collection) ~= nil
```

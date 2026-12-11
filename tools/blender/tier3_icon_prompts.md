# Tier 3 item icon prompts (Sean + Claude, 2026-12-08)

Made with Figma's image generator (model `gemini-3.1-flash-image`, 1024 x 1024) in the Figma file
"Dusty Finds - Tier 3 item icons". Plain Gemini works too. Save each image as `assets/item-icons/<file name>.png`, then
run `tools/blender/clean_icons.py` (white-background mode removes the white and keeps soft glows).

If an icon has white background showing through a closed gap (inside a ring, between a bird and its twig), add a spot
for it to `WHITE_HOLES` in `clean_icons.py`.

## Template
Replace `{SUBJECT}` and `{GLOW}`:

```
A game item icon in a flat cartoon sticker style: {SUBJECT} Style: flat cartoon illustration with soft cel shading and a few glossy white highlights, a thick even dark-brown (#3b2418) outline around the whole object and its main shapes, chunky simplified friendly shapes, warm rich colours. {GLOW} Slight three-quarter view from a little above, whole object visible and centered, filling about 70% of the square. Plain flat pure white background, no floor, no shadow, no frame, no text, no letters. Mobile game inventory icon, readable at small size.
```

## {GLOW} by rarity
- **Epic:** `No glow and no sparkles around it.`
- **Legendary:** `A soft warm golden glow close around the object, with a few small golden sparkles.`
- **Relic / Mythic:** `A soft magical <colour> glow close around the object, with a few small <colour> sparkles.`
- **Secret:** `A soft mysterious violet glow close around the object with tiny violet and gold sparkles.`

## Done (10)
clockwork-nightingale, hourglass-of-infinite-dust, brass-pocket-seismograph, grandfather-of-time, perpetual-chronosphere,
grand-automaton-scribe, toymakers-brass-heart, crown-top-swagger-cane, royal-heralds-bugle, coronation-chalice.

## Still to make (20)
| File name | Rarity (glow) | {SUBJECT} |
|---|---|---|
| crown-of-the-first-king | Mythic (rose-red) | an ancient golden king's crown, slightly worn but majestic, with tall pointed peaks, big red, green and blue gems, and a deep red velvet cap inside. |
| imperial-faberge-carriage-egg | Relic (pink) | a jewelled imperial egg on a small gold stand, pink enamel shell with gold lattice lines and tiny pearls, its front opened slightly like a little door to show a tiny golden carriage inside. |
| lost-signet-of-the-usurper | Secret | a heavy chunky gold signet ring with a large dark purple gemstone carved with a simple crest, tilted so the gem faces the viewer. |
| celadon-incense-censer | Epic | a pale jade-green celadon porcelain incense burner, round with three short legs, a domed lid with small cut-out holes, and a soft grey curl of smoke rising from the top. |
| lacquered-koto-zither | Epic | a long Japanese koto zither drawn diagonally, glossy red-and-black lacquered wood body with gold flower patterns, a row of thin strings with small cream bridges. |
| kintsugi-moon-jar | Legendary | a round Korean moon jar made of creamy ivory porcelain (soft warm off-white with light grey-blue shading, not pure white), with its old cracks repaired in shining gold kintsugi lines. |
| vase-of-a-thousand-koi | Mythic (ocean blue) | a tall blue-and-white porcelain vase painted with bright orange and white koi fish swimming around it, with a gold rim. |
| imperial-jade-cicada | Secret | a glossy carved green jade cicada with delicate wing details and gold eyes, resting on a small red silk cushion with gold tassels. |
| celestial-dragon-clepsydra | Relic (jade green) | an ornate bronze water clock: three stacked bowls with water dripping down between them and a small friendly coiled dragon on top. |
| scarab-sun-dial | Epic | a round sandstone sundial with a golden scarab beetle in the middle as the pointer and simple sun rays carved around the edge. |
| athenian-owl-amphora | Epic | an ancient Greek two-handled clay jar, terracotta orange with a black owl painted on the side and simple black patterned bands. |
| antikythera-fragment | Legendary | a corroded green-bronze ancient gear mechanism, a flat broken disc with small toothed wheels and faint engraved rings and markings. |
| pharaohs-singing-scarab-mask | Mythic (turquoise) | a friendly golden Egyptian pharaoh mask with blue stripes and a jewelled turquoise scarab on the forehead, with a few small music notes floating beside it. Friendly, not scary. |
| whispering-obsidian-skull | Secret | a cute rounded cartoon skull carved from glossy black obsidian with purple highlights and big round eye holes, with soft swirly purple whisper lines around it. Cute, not creepy. |
| ark-of-the-star-keepers | Relic (starlight blue) | a small ornate golden chest with star patterns, two small winged figures facing each other on the lid, and a soft starry light glowing from the seam of the lid. |
| platinum-rubber-duck | Epic | a classic rubber duck made of shiny silver-white platinum metal with light grey-blue shading, an orange-gold beak and a small gold crown. |
| sir-clank-gilded-edition | Epic | a wind-up tin toy knight robot covered in shiny gold plating, a small red plume on its helmet, a little shield, and a silver wind-up key in its back. |
| diamond-needle-gramophone | Legendary | a gramophone with a big golden flower-shaped horn, a dark polished wood base, a black record and a sparkling diamond needle. |
| restorers-miniature-shop | Mythic (warm amber) | a tiny dollhouse-style antique shop with an open front showing little shelves of colourful items, a striped red-and-cream awning and a small hanging sign without text. |
| sovereigns-crown-orrery | Relic (royal purple) | a golden orrery (model of the planets) whose central sun is a small jewelled crown, with gem planets on curved brass arms around it, on a round base. |

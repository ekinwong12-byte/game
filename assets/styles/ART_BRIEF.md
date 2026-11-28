# Bistro Tycoon: art brief for the restaurant styles update

Bistro Tycoon is a cozy 3D restaurant tycoon made in Godot 4. In the next update the
player builds **one restaurant** and grows it bigger and bigger, decorating it freely in
**five styles they can mix**: Bistro (already done), **Japanese**, **Old Style
(Victorian)**, **Italian** and **French**.

This pack is the art for those styles.

## What's in this folder

| File | Purpose |
| --- | --- |
| `ART_BRIEF.md` | this document: style, technical rules, the full list |
| `CHATGPT_PROMPT.txt` | a prompt you can paste into ChatGPT (or another AI tool) to start making the models |
| `asset_checklist.csv` | every asset with its size, file name and priority, plus a "done" column (opens in Excel or Google Sheets) |
| `art/catalog.json` | the matching catalog the game reads; keep the ids and file names when you add models |
| `art/<style>/` | empty folders where the finished models go |
| `reference/` | screenshots of the game and the target art style (KayKit) |

**When you're done:** zip the whole `art/` folder (models, textures and `catalog.json`)
and send it back.

## 1. Art style

- **Low-poly cartoon**, matching the **KayKit** packs the game uses now. See
  `reference/06_target_art_style_KayKit_restaurant.png` and `07_...furniture.png`.
- Chunky, slightly rounded shapes, simple flat or gently shaded colors, no photo textures,
  no tiny detail. Readable from a top-down camera about 25 m away.
- Warm, friendly palette. Each style should be recognizable at a glance:
  - **Japanese:** dark wood, red lacquer, white paper, bamboo green, stone grey
  - **Old Style:** burgundy velvet, dark mahogany, gold trim, cream and white
  - **Italian:** terracotta, warm wood, red and white checks, olive green, brick
  - **French:** pastel blue, pink and mint, black wrought iron, white marble, gold

## 2. Technical rules (important)

| Rule | Detail |
| --- | --- |
| Format | **`.glb`** (preferred) or `.gltf` with its textures next to it |
| Units | **1 unit = 1 metre** |
| Up / forward | **+Y is up, the front faces +Z** |
| Origin (pivot) | **bottom centre of the footprint, on the floor (y = 0)** |
| Sizes | match `width_x_m` / `depth_z_m` / `height_m` in the checklist (within about 10%) |
| Wall items | back flat at **z = 0**, facing +Z. Hanging height is built in (a picture's centre at about 2.2 m) |
| Ceiling items | top at **y = 4.0** (the ceiling), hanging down |
| Triangles | about **300 to 3,000** per model (it also runs on phones) |
| Materials | 1 to 3 materials; one shared color-palette texture is ideal (like KayKit) |
| Animation | none needed; the game adds fire, glow, light and steam itself |
| File names | exactly as in the checklist, lowercase with underscores |

**Reference heights:** a character is about 1.9 m tall, dining tables have their top at
about 1.0 m (Japanese low table about 0.45 m), chair seats are at about 0.5 m, and walls
are 4 m tall.

### Kinds of items

| Kind | Meaning |
| --- | --- |
| `table` | guests eat at it (chairs are separate files) |
| `seat` | a chair, cushion or stool; the game arranges it around tables |
| `floor` | stands on the floor and blocks walking |
| `rug` | flat, can go under tables |
| `wall` | hangs on a side wall |
| `ceiling` | hangs from the ceiling |
| `food` | a dish that sits on a 0.5 m plate |
| `texture` | a seamless square PNG for walls or floors |

## 3. Priorities

1. **Must have (24):** the 4 table sets and about 4 floor decorations per style.
2. **High (24):** more decorations, wall and ceiling items, and the themed dishes.
3. **Nice to have (32 + 8 textures):** extras, kitchen, terrace, exterior, and wall and
   floor textures.

Anything that isn't delivered gets a simple built-in placeholder, so partial packs are fine.

## 4. Full list

See `asset_checklist.csv` for every item with sizes. Summary:

**Table sets (must have)**
- Japanese: low table + floor cushions (guests sit on the floor)
- Old Style: long banquet table (seats 6) + velvet high-back chairs
- Italian: square trattoria table with checkered tablecloth + rustic chairs
- French: small round marble café table + bentwood bistro chairs

**Japanese:** paper lantern, bamboo, bonsai, shoji screen, lucky cat, mini torii gate,
koi pond, stone lantern, sake barrel, wall scroll, folding fan, lantern string, noren curtain

**Old Style:** grand piano, grandfather clock, fern on a pedestal, antique globe, velvet
armchair, bookshelf, gramophone, fireplace, gilded portrait, candle sconce, crystal
chandelier, Persian rug

**Italian:** pizza oven, wine barrel, wine rack, olive tree, grapevine arch, Vespa, small
fountain, pasta shelf, plate rack, garlic and peppers string, wicker bottle lamp

**French:** Paris street lamp, flower cart, Eiffel Tower model, macaron display,
chalkboard easel, lavender pot, bicycle with basket, gilded mirror, Paris poster, glass
pendant lamp, striped runner rug

**Themed dishes:** sushi platter, ramen bowl, margherita pizza, pasta, croissant & coffee,
crêpes, afternoon tea stand

**Shared:** espresso machine, dishwasher, prep station, host stand, bar counter, bar stool,
jukebox, "For Sale" sign, terrace deck, terrace fence, parasol table set, patio heater, four
style awnings, hanging wooden sign, neon sign

**Textures (optional):** walls and floors for each style (shoji / tatami, damask /
parquet, brick / terracotta, pastel panels / marble checker), as seamless 512 or 1024 px PNGs

## 5. Checklist before sending

- [ ] Each model opens in Blender or an online glTF viewer and looks right
- [ ] It sits on the ground (y = 0), is centred, and faces +Z
- [ ] Its size roughly matches the checklist
- [ ] File names match the checklist exactly
- [ ] Textures are included (embedded in the `.glb`, or next to the `.gltf`)
- [ ] `catalog.json` is updated if you added, renamed or skipped items (optional)

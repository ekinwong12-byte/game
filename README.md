# Bistro Tycoon

A cozy 3D restaurant tycoon made with **Godot 4.7** (Compatibility renderer).

Guests arrive alone or in groups of up to four, wait for a table, order, and pay
with a tip based on how quickly they were served. Chefs cook at their stoves and
put plates on the pass, and waiters carry the food out and clear the tables. You
spend what you earn to grow **one restaurant** bigger and prettier: place furniture
freely in five styles (Bistro, Japanese, Old Style, Italian, French), knock through
walls into new wings and a garden terrace, and level the restaurant up. You pay rent
and wages at the end of every day.

## Who's who: 120 characters

Every chef, server and guest comes from `assets/characters/models_catalog.json`, a
catalog of **120 characters**: 20 chefs, 24 waitstaff, 52 customers and 24 VIPs. Each
one is a **premium chibi model** (`assets/characters/chibi/<id>.glb`), sculpted from its
catalog entry following the chibi concept art:

- an oversized rounded head, layered glossy eyes with highlights (open, happy or winking),
  brows, blush, nose and mouth, and lashes for some characters
- sculpted hair in 15 styles (side part, fringe, bob, bun, ponytail, twin tails, spiky,
  curly, pompadour, glam waves, mohawk, afro and more)
- a layered outfit: chef coats with double buttons and neckerchiefs, bib and waist aprons,
  vests, tuxedos with tails, suits with lapels and ties, hoodies, overalls, long coats,
  uniforms, kimono with obi, dresses, gowns, royal robes with capes and ermine, thobes
- body shapes (slim, broad, chubby, kid, elder) and chunky shoes
- **separate accessory meshes**: the hat (23 kinds), the face accessory (glasses,
  sunglasses, star shades, monocle, beard, mustache, visor, earpiece) and the hand prop
  (34 kinds, from whisks and cloche trays to guitars and trophies)

All 120 share one humanoid rig, so every animation works on every character: idle,
walking, sitting on chairs and floor cushions, cooking (Interact) and serving (PickUp).
`scripts/chibi.gd` builds a character and `tools/build_chibi.gd` exports them all to GLB
(`godot --headless -s tools/build_chibi.gd`, then `godot --headless --import`).

- **Hire Chef** brings in one of the 20 chefs (Head Chef Classic, Sushi Master,
  BBQ Pitmaster, Dessert Stylist and others). **Hire Waiter** brings in one of the
  24 servers. The toast tells you who you hired, and your save remembers them.
- **Guests** are drawn from the 52 customers by `spawn_weight`, and parties never
  contain the same person twice.
- **VIPs** (Rich Billionaire Mogul, Hollywood Movie Star, Master Food Critic, the
  King and Queen and others) arrive with an announcement and a gold name tag. They
  pay 2.2x, but they're impatient, and keeping them waiting hurts your rating more.
- Each character's `gameplay_stats` apply in play:
  - `tip_multiplier` scales the tip they leave.
  - `walk_speed_mult` scales how fast they walk and their walk animation.
  - `patience_mult` scales how long they'll wait.
  - `spawn_weight` sets how often they show up.

`scripts/character_factory.gd` (`BistroCharacterFactory`) is adapted from the pack's
`godot_integration/character_factory.gd`. It keeps the same API (`spawn_chef()`,
`spawn_waitstaff()`, `spawn_customer()`, `spawn_vip()`, `spawn_by_id()`,
`animate_character()`) and spawns the chibi GLBs, so `animate_character()` drives their
skeletal walk and idle cycles every frame.

## Day, night, seasons and weather

- **Day and night:** the sun rises in the east, crosses the sky (shadows move with it)
  and sets in the west. Mornings are pink, evenings golden, then the night turns
  moonlit blue. Ceiling lights, street lamps, car headlights, floor lamps and fairy lights
  switch on after dark.
- **Seasons:** each season lasts 3 days, cycling Spring, Summer, Autumn, Winter.
  - **Spring:** blossoming trees, flower beds and drifting petals.
  - **Summer:** lush green, an ice-cream cart on the sidewalk, and crickets at night.
  - **Autumn:** orange and red trees, falling leaves and pumpkins.
  - **Winter:** snow-covered ground, bare trees, snow-capped pines and a snowman.
- **Weather:** each day rolls a weather from its season: sunny, cloudy, rain,
  thunderstorm (with lightning and thunder), fog or snow. Each comes with its own
  sounds: rain, wind, birdsong and crickets.

| Weather | Effect |
| --- | --- |
| Sunny | +15% guests |
| Cloudy | normal day |
| Rain | -25% guests, outdoor tables closed; guests are more patient and tip a little more |
| Thunderstorm | -40% guests, outdoor tables closed, patient guests, +10% tips |
| Fog | -10% guests |
| Snow | -30% guests, outdoor tables closed, patient guests, +15% tips |

- **Outdoor tables close in rain, storms and snow:** guests are only seated indoors, and a
  "Closed" sign hangs over each open-air table (Sidewalk Cafe, Hawker Court, Rooftop and the
  garden terrace). A message says so at the start of the day. Fewer guests come to match the
  smaller dining room (closed tables don't draw in customers).
- **Beach weather (Seaside Cafe only):** a **Heatwave** (summer: +25% guests, everyone wants
  cold drinks and desserts, a warm glare) and **Windy** days (-15% guests, umbrellas flap, boats
  rock, leaves blow about, and the surfers love it). It rarely snows at the beach.
- The end-of-day summary shows **tomorrow's forecast**. In winter and autumn the Dish of
  the Day leans toward hot dishes, and in spring and summer toward lighter ones.
- **Neighborhood:** a street with traffic, a sidewalk with lamps and benches, houses,
  a garden patio with parasols, and a service alley behind the kitchen. Guests walk in
  along the sidewalk. Zoom out with the mouse wheel to see it all.

## Controls

| Input | Action |
| --- | --- |
| Space / 1 / 2 / 3 | pause, or play at 1x, 2x or 3x speed (also the buttons in the top-right corner) |
| Mouse wheel | zoom |
| Right-drag, middle-drag, or WASD / arrow keys | pan the camera |
| R | reset the camera |
| Left-click a character | show their card (name, stats, staff level, Train button) |
| Left-click a table with dirty plates | clear it yourself |
| M | music on or off |
| Esc | close panels |

**On phones and tablets**, play the web build in the browser (best in landscape):
drag with one finger to pan, pinch to zoom, and tap buttons, characters or dirty tables.
The **-  +  Center** buttons above the shop bar also control the camera. On phones the
HUD is laid out larger, wide bars shrink to fit narrow screens, a "turn your phone
sideways" hint appears in portrait, and the **Balanced** graphics setting (30 fps, lighter shadows and
rain) is chosen automatically. Switch to Battery saver in Settings if your phone gets warm. Trackpad pinch and
two-finger scroll work on laptops too.

**Settings** has music and effects volume, fullscreen, a button to replay the tutorial
hints, and New Game.

## Progression

- **Staff levels:** chefs gain experience for every dish and servers for every
  delivery or table they clear. Each level (up to 5) makes chefs cook 8% faster and
  servers walk 6% faster. Click a staff member to **Train** them for cash.
- **Guestbook:** every catalog guest and VIP you serve is recorded. Every 10 new guests
  pays $100, completing all 52 guests pays $1,000, and all 24 VIPs pays $1,500.
  Each entry shows the character's portrait (a silhouette until you meet them).
  Characters you haven't met yet show up more often. The book also tracks every chef
  and server you've ever hired.
- **Restaurant level:** guests, goals, achievements, upgrades and placing new kinds of
  items earn XP. Each level pays a cash bonus and unlocks more furniture, finishes,
  upgrades and expansions.
- **Expansions** (Upgrades panel): the **West Wing** (level 4) and **Grand Hall** (level 8)
  push the west wall out by 8 m each, adding dining space, stoves and server spots; the
  **Garden Terrace** (level 12) opens an outdoor deck through a side door.
- **Menu & Upgrades panels:** both are tabbed grids of small cards, so there is little to
  scroll. The Upgrades panel has a tab per group (Beach at the Seaside Cafe, Expand, Dining,
  Service, Kitchen, Prestige); the Menu has **On the menu** and **New dishes**. In each tab what
  you can buy now comes first (outlined in green, cheapest first), then what unlocks later
  (with the level or room it needs), and things you already own fold into a compact strip at
  the bottom. Tap a card to read its full description in the strip under the grid. A green
  count on each tab, and on the Upgrades button in the dock, shows how many things you can
  afford right now.
- **Achievements & reviews:** 24 achievements with cash rewards, and review scores for
  Food, Service, Ambience and Style.
- **Debt:** ending a day below $0 starts a warning. **Three days in a row** and the bank
  takes over: you start again in a small dining room, keeping your level, Guestbook and
  achievements.

## Random events (from day 2)

- **Food critic:** a gold "Food critic" tag floats over their head. When they finish, a
  newspaper review drops in, scoring the **food** (their dish's stars), **speed of service**,
  the **dining room** and **cleanliness** (tables and kitchen). 4.5+ stars: +$400 and a big
  rating boost; 4: +$200; 3: +$50; lower is a bad review that hurts the rating. If they walk out,
  your rating takes a big hit.
- **Health inspection:** 30 seconds' warning, then every dirty table costs a fine.
  A spotless restaurant earns $120.
- **Celebrity visit:** a celebrity VIP arrives and fans flock in for a minute.
- **Power cut:** the stoves stop for 15 seconds.
- **Tour bus:** three parties of four arrive at once.

## Menu

Burger ($12), Garden Mash ($10, quick to cook), Hearty Stew ($18), Veggie Burger ($16),
Steak Dinner ($30) and Glazed Ham ($38), plus **themed dishes** that need style points:
Croissant & Cafe and Crepes (French), Pasta and Margherita Pizza (Italian), Ramen and
Sushi (Japanese), and Afternoon Tea (Old Style). Add them in the **Menu** panel. Guests
order themed dishes more often when the restaurant leans into that style.

## Look and sound

- **Lighting and post-processing:** ACES filmic tonemapping, bloom on lamps, fire and
  string lights, colour grading, a soft vignette, soft high-resolution sun shadows,
  contact shadows under every character and piece of furniture, ambient occlusion where
  the floor meets walls and counters, and dust drifting through the dining room. Warm
  sconces light the front door at night.
- **Graphics setting** (Settings): **Auto** (default), **Low** (older phones), **Medium**, **High**.
  Auto reads the graphics chip, CPU cores and memory, picks Low for low-end phones, Medium for
  mid-range and high-end phones and High for computers, then watches the frame rate: if the
  device can't keep up it lowers the 3D resolution and then the preset, and raises them again
  when there's headroom. Phones run at 30 fps. Low uses 60% resolution, no sun shadows or
  bloom, lamps that glow without lighting the room, light rain, and updates character
  animations 15 times a second. While paused and untouched the game drops to 12 fps.
- **Transitions:** the game fades in, panels pop open and fade closed, Build mode slides up,
  the end-of-day summary dims the restaurant, and expansions fade while the wall comes down.
- **Music:** five seamless loops that crossfade by time of day: a music-box waltz on the
  title screen, a bright cafe morning, the lo-fi afternoon, bossa nova in the evening and
  late-night jazz (`python3 tools/make_music.py`).

## Audio (desktop and web)

All audio goes through the `AudioManager` autoload (`scripts/audio_manager.gd`), so it keeps
playing across scene reloads without doubling up:

- **Buses** (`default_bus_layout.tres`): Master, Music, SFX, and Ambience (which feeds into SFX).
  Settings has Master, Music and Effects volume sliders.
- **Music** crossfades between tracks; asking for the track that's already playing does nothing.
- **Effects** use a small pool of players per sound, so quick repeats overlap cleanly.
- **Ambience** (rain, wind, birds, crickets, the kitchen sizzle, thunder) are named loops that
  are created once and reused.
- **Web:** browsers keep sound locked until the first click, tap or key press; music and loops
  requested before that start on the first interaction. All sounds are WAV (QOA-compressed on
  import) so the browser plays them as samples, which never stutter at low frame rates. Godot
  can only play WAV this way; OGG would fall back to stream playback, which goes quiet when the
  frame rate drops. The synthesized OGG sources stay in `audio/` (excluded from exports);
  regenerate the WAVs with `sh tools/make_web_audio.sh`.

## Build mode and styles

Press **Build** (or **B**) to decorate. Pick an item from the tabs (Tables, Bistro,
Japanese, Old Style, Italian, French, Extras, Walls & Floors) and click to place it: the
green or red ghost shows whether it fits. A new item appears straight away on the nearest
free spot as a preview, and a spot that doesn't quite fit hops to the nearest one that does.
On touch screens, drag the preview (or tap the floor) to move it, then tap the preview or
press **Buy** to buy it; dragging never buys anything. After each purchase the next one of the
same item waits on the nearest free spot, turned the same way, so a row of tables is just
**Buy, Buy, Buy** (tap **Cancel** to stop; **Done** never buys that automatic next one). New items start beside the last thing you built,
and if the room is full the preview looks in your other areas. Finding a spot is time-boxed,
so even a packed restaurant with dozens of tables can't freeze the game. Pressing **Done** buys a preview
that's showing green instead of throwing it away. A soft grid
shows the buildable floor, with the item's footprint tinted green or red. **Swipe to move:**
drag the item you're placing, or tap a placed item and drag it to move it. **R** rotates, **Move** picks an item up,
**Sell** refunds 75%, and **Esc** or right-click cancels. **Undo** (or **Ctrl+Z**) takes back
the last 20 buys, moves, turns and sales, with the money refunded or charged back. The game
pauses while you build. Buying, selling, rotating and undoing each have their own sound, and
the first time you open Build a short three-step card shows how it works (Settings >
**Replay tutorial hints** brings it back).

- **Tables** set the seats: bistro rounds (4), French cafe tables (2), Italian trattoria
  tables (4), Japanese low tables with floor cushions (4), Old Style banquet tables (6)
  and parasol tables (4).
- **Decorations** add ambience (guests wait longer, tip more and visit more often):
  lanterns, bonsai, koi pond, stone lanterns, fireplace, chandeliers, piano, grandfather
  clock, olive trees, wine barrels, fountain, Eiffel model, flower cart, wall art,
  mirrors, rugs, pendant lights and more. Fireplaces flicker, ponds and fountains ripple,
  lamps glow at night.
- **Walls & Floors:** each style has a wall finish and a floor finish.
- **Style points:** every item counts toward its style, and each finish counts 3. A style
  with 6+ points adds +5% tips (12+ adds +10%), unlocks themed dishes and changes the
  awning and sign out front. Mix styles freely.
- Placement keeps the door, service strip, host stand and every seat reachable.

## Languages

Settings > **Language** switches between **English**, **简体中文** (Simplified Chinese) and
**繁體中文** (Traditional Chinese, Taiwan wording). The game reloads in the new language and
keeps your progress. On the first run it follows the device language.

The translations are in `assets/i18n/` (English text is the key). To add or change one,
edit `tools/i18n_zh_cn.py` and run it with `opencc-python-reimplemented` installed: it writes
`zh_CN.json` and converts `zh_TW.json`. `python3 tools/i18n_extract.py` lists any text still
missing a translation. The Chinese fonts (Noto Sans SC/TC, SIL Open Font License) are cut
down to the characters the game uses by `tools/make_cjk_fonts.sh`, so they add under 1 MB.

## Kitchen

- **Most urgent first:** free chefs cook the order whose guest has the least patience left (VIPs
  and the food critic jump ahead), and waiters carry the most urgent plate first.
- **Order tickets** above the pass: dishes on the stove (with a progress bar) then the ones
  waiting, turning red as the guest gets impatient and grey when their ingredients run out.
  Warnings above them: *Out of ...!*, *Pass full!*, *Waiters busy!* (a plate waited over 12 s),
  *Messy kitchen!*.
- **Sounds per tool:** pans sizzle, pots bubble, knives chop; a ding when a plate reaches the
  pass; an alarm and smoke for a pan fire.
- **Batch cooking:** a chef who gets two orders of the same dish cooks both together (30% longer).
- **Dish stars (1-3):** specialist chefs (their kind of dish) and level 5+ chefs cook 3-star food; a messy
  kitchen costs a star. Stars change the tip (x0.85 / x1 / x1.25) and the review.
- **Kitchen cleanliness:** every dish adds mess; idle chefs (and the busser) clean up, so it builds
  up in a rush and clears when it's quiet (and the night cleaners scrub it). Over 60% mess the
  kitchen cooks slower, costs a star and fails the health inspection. A dishwasher cuts mess by 40%.
  The pantry bars and "Kitchen % clean" sit under the stats in the top-left panel.
- **Station upgrades** (Upgrades > Kitchen): wok burner, steamer & stockpot, charcoal grill, cold
  prep counter and stone oven each make one kind of dish 20% faster, and appear in the kitchen
  between the stoves (the cold prep board on the counter by the pass).
- **No wasted cooking:** a chef stops at once if the guest walks out or is sent home.
- **The pass grows** with each wing (6 plate spots, 14 with both wings); chefs use the nearest spot.
- **Cooking tools** match the dish: a pot for noodles, soups and curries, a pan for the grill, a
  cutting board for sushi and salads, a baking tray, a bowl for cold desserts.
- **Specialist chefs** (sushi master, pizza maker, pastry chefs, grill masters...) cook their kind
  of dish 30% faster; head chefs are 10% faster at everything. Shown on the chef's card.
- **Pantry:** four ingredient groups (noodles & rice, meat & fish, fresh produce, baking &
  sweets), each with its own crate by the kitchen that empties as it is used. Every dish uses one
  portion of its group. The pantry is refilled overnight at the day's market prices (they change
  every day); **Restock** refills it during the day for 50% more. Chefs skip dishes they are out of.
- **Mishaps** (from day 2, occasional): a pan can catch fire (tap the stove to put it out, or the
  dish burns and the rating dips) and a waiter can drop a plate (the dish is made again).

## Kitchen upgrades, staff and layout

- **Station levels:** the wok, steamer, charcoal grill, cold prep and stone oven go to level 3
  (20 / 30 / 40% faster for their kind of dish; level 3 also adds a star). Price x2.5 then x5, and
  each level needs 3 more restaurant levels.
- **Kitchen Extension:** a second cook at every stove (on the right-hand burners): twice the chefs.
- **Walk-in Fridge** (pantry +50%), **Extractor Hoods** (60% fewer pan fires, 30% less mess, hoods
  over the stoves), **Fire Sprinklers** (pan fires go out by themselves after ~2 s, dish saved).
- **Plates cool down:** a plate left on the pass for 12 s loses a star ("Cold!"); **Heat Lamps**
  over the pass make that 36 s.
- **Plate Shelf** (Upgrades > Kitchen, level 4, $900): a steel shelf with a brass edge over the
  pass, with room for six more finished dishes. Chefs fill the counter first and use the shelf
  when it gets busy, so "Pass full!" happens much less.
- **Hire from three candidates:** Hire Chef / Hire Server shows three people with their
  specialty, level (1-3), wage and price; more experienced ones cost more.
- **Kitchen staff** (Upgrades > Kitchen staff, with daily wages): a Kitchen Porter washes up at the
  sink (keeps the kitchen clean), a Prep Cook chops at the counter (every dish 10% faster), a Sous
  Chef goes to help the busiest chef (everyone 15% faster).
- **Chef perks:** at levels 3 and 5 a chef picks a perk on their card (a star bubble shows over
  them): Quick hands (12% faster), Careful (never starts a pan fire) or Flair (guests pay 15% more).
- **Recipe mastery:** a dish cooked 150 times is mastered: +20% price and one star better (progress
  in the Menu).
- **Chef report:** the day summary lists each chef's dishes, average stars, fires and burnt dishes.
- **Cooking motions:** pans are tossed, pots turn and bubble, the knife chops on the board, and
  the chef's pose matches the tool.
- **Kitchen layout** (Build mode, or Upgrades > Kitchen): tap two things on the kitchen's back wall (stoves and
  stations) to swap their places; chefs move with their stove.

## Staff energy

Chefs, waiters, food runners and bussers get tired as they work. Above half energy they work at
full speed; below that they slow down, to 75% when worn out, and a sleepy bubble shows over a
tired worker. Tap a worker to see their energy on their card. Everyone comes in rested each
morning. With the **Staff Break Room**, a tired worker with nothing to do slips off for a short
coffee break (about 15 seconds) and comes back fresh. Only a quarter of the kitchen or floor
staff take a break at the same time.

## Waiters

- **Order at the table:** seated guests wait for a waiter, who walks over and takes the order
  (guests order at the counter if nobody is free within a few seconds; they never walk out
  while holding the menu).
- **Two plates at once** when two dishes go to the same or a nearby table.
- **Sections:** each waiter prefers tables near their own spot, and tidies empty tables there
  when there is nothing else to do.
- **Status icons** over their heads (carrying a plate, taking an order, cleaning) and an
  "Enjoy!" when serving.
- **Specialties** from the character: runner (walks 25% faster), host (queue waits 20% longer),
  VIP server (+25% VIP tips), sommelier and barista (sell wine or coffee with meals).
- **Upselling:** any waiter can sell a drink or dessert with a meal; better with experience.
- **Tips:** guests tip more for good dishes and experienced waiters; each waiter's card shows
  their tips today.
- **Busser** (Upgrades > Kitchen): clears dirty tables and scrubs the kitchen (shown as a Cleaner).
- **Clearing first when guests queue:** if guests are waiting and every table is taken or dirty,
  waiters clear a table before taking the next order, so the queue can sit down.

## Staff panel: chefs, waiters, cleaners and the cashier

The **Staff** button in the dock shows every role in one place: what each one does, how many you
have, and what the restaurant needs right now (tables to clear, guests waiting, guests lost
today, plus a tip such as "dirty tables are piling up: hire a Cleaner").

- **Chefs and Waiters:** the same hiring as the dock buttons.
- **Cleaners** (level 2, $12/day each): only clear dirty tables, so new guests sit down sooner,
  and scrub the kitchen when it's quiet. Each one waits in their own part of the room. You can
  have 2 plus one for every five tables (up to 10, the Busser upgrades included).
- **Cashier** (level 3, $420, $14/day): stands at a register by the door. Bills are paid at
  once, the queue waits 25% longer, and guests tip 4% more.

In a busy seaside test day (17 tables, 4 chefs, 4 waiters), adding cleaners and a cashier took
the day from 95 served / 73 lost to 126 served / 0 lost.
- **Food Runner** (Upgrades > Kitchen staff, level 5, $25/day; a Second Food Runner at level 9):
  waits at the pass and only carries plates to the tables, three at a time, so the waiters have
  more time to take orders and clear up. Helps with "Pass full!" and "Waiters busy!".
- **Serving Trays** (Upgrades > Service & income, level 5): waiters carry three plates per trip
  instead of two.
- **Serving Trolley** (Upgrades > Service & income, level 8, $1600, after Serving Trays): waiters
  and food runners wheel out up to five plates at once on a two-shelf trolley, which they push
  back to the kitchen after the trip.

## Reviews and stars

Every guest reviews their visit on four parts, each 1-5: **Food** (their dish's stars: 2.5 / 4 / 5),
**Service** (patience left when they finish), **Ambience** (decorations and upgrades) and **Style**
(the strongest style's points). The star rating moves towards the weighted mix of these with every
guest. The stars are always exactly the weighted mix (food 30%, service 45%, ambience 15%,
style 10%) plus **News & events** (critics, inspections), which fades 5% per party and by half
overnight. Food and Service are running averages of guests' reviews (VIPs count double); walk-outs
give Service its lowest score and a burnt dish a poor Food score; Ambience and Style follow your
decorating at once. The Reviews page (Achievements) shows each part, its weight, any News & events
and the Overall, so the numbers add up.

## Moving your restaurant to another device

Settings > **Save file**:
- **Export save** downloads the save as a small `.json` file (in the browser), or saves it where you
  choose (Windows / Android app).
- **Import save** on the other device: pick that file (in the browser a "Choose save file" button
  appears, so phones' file pickers open reliably), check the restaurant's name, level and day, and
  tap Load. Works between the website, the Windows app and the Android app.
- **Save code**: the save as a short text code (about 1 KB) to copy, send to yourself and paste on
  the other device - handy when moving files on a phone is awkward.

Settings > **Frame rate**: Auto, 30 or 60. Settings > **Resolution**: Auto, 720p, 900p or 1080p (the 3D picture; menus stay sharp).

## Saves, events and the day's highlights

- **Save backup:** every save keeps the previous one as `bistro_save.bak.json`; if the save is
  ever damaged (e.g. the phone died while saving) the game loads the backup and says so. New Game
  removes both.
- **Event sounds:** a festival starts with a gong and drum roll and plays its own bright festival
  music while it lasts; wedding parties get wedding bells, the award judges a fanfare
  (`tools/make_event_audio.py`).
- **Highlights** on the day summary: the best dish (how many, average stars), the top chef, the top
  server and a new record day.
- **Kitchen crowding:** the sous chef stands just behind the chef they help, and two waiters never
  tidy the same table.

## Interface

- **Modern look:** soft rounded cards with hairline borders and soft shadows, flat buttons with
  no leftover outlines, and a set of line icons (`tools/make_ui_icons.py` draws them into
  `assets/ui/icons`).
- **Upgrade icons:** every upgrade and expansion has an illustrated badge: a rounded tile in its
  category's colour (green exterior, red dining, gold income, orange kitchen, blue staff, purple
  prestige, sky-blue areas) with a bold cartoon picture. `tools/make_upgrade_art.py` draws them
  into `assets/ui/upgrades` (pass ids to redraw only some).
- **Stats card** (top left): name, money, stars, level bar, day and clock, weather and a rush
  badge; **More** (the arrow) shows served / lost / today, the special, ambience, costs, the
  pantry bars and kitchen cleanliness (remembered).
- **Top right:** a speed switch (pause, 1x, 2x, 3x; the chosen one is filled orange) and round
  icon buttons: music, Guestbook, Achievements, Photo, Settings.
- **Shop dock** (bottom): each button has an icon, its name and its price (the description is
  the tooltip on computers).
- **Settings** in two columns with sections: Language, Sound, Display | Restaurant & save, Help.

- **Changing language** rebuilds the interface in place: guests, staff, the clock, the camera
  and the speed carry on (nothing reloads).
- **No overlapping labels:** every label over the restaurant (order tickets, warnings, chef
  progress, waiter bubbles, VIP tags, patience bars) asks for its own spot on screen each frame;
  it moves up a little if something is there and is left out if there is no room. Nothing is
  drawn under the HUD panels. Labels shrink when you zoom out.
- The toast sits below the top buttons between the stats and goal panels (wrapping if long),
  the character card on the right under the goal panel, PAUSED above the shop bar, and money
  popups step up instead of stacking.

## Late game

- **Prestige upgrades** (Upgrades > Prestige, level 10+): Copper Cookware (every dish 2+ stars,
  10% faster cooking), Wine Cellar (+$6 drink per guest), Chef's Table (twice as many VIPs),
  Golden Service (+20% tips) and Staff Academy (train staff up to level 8). Plus a Second Busser
  (level 8) for big dining rooms.
- **Master goals** after the 29-goal ladder, endless and getting harder: a big day's earnings,
  total guests served and VIP parties, in turn.
- **Late-game events** (level 10+): a festival rush (Gawai Dayak, Hari Raya, Chinese New Year,
  Deepavali, Christmas: twice the guests and +50% tips for a while), a wedding party (three VIP
  parties, every guest brings a $60 gift) and an awards panel of three judges.
- Order tickets sit on the wall above the stoves (smaller when zoomed out), with all warnings on
  one line above them; money popups are smaller and show stars only for 3-star meals.

## Sarawak style

A sixth decorating style from Sarawak, Malaysia (Build > **Sarawak**): 63 hand-drawn pieces
cut from the decor sheet (pua kumbu weavings and rugs, terabai shields, carved panels, a totem
pole and kenyalang statue, rattan and bamboo furniture, lanterns, gongs, orchids, bunga raya),
two belian tables with pua kumbu runners, and a Belian & Pua Kumbu wall and Woven Rattan floor.
Floor pieces stand up and face the camera (2.5D), wall pieces hang flat, rugs lie on the floor.
Sarawak style points unlock **29 Sarawak dishes** in the Menu (laksa, kolo mee, manok pansoh,
umai, kek lapis, ...), served as their pictures. Outside, the street has a longhouse on stilts,
coconut palms, banana plants, hibiscus, a hornbill pole, motif banners, a Selamat Datang arch
and a Kuching cat. Art: `art_src/*_green.png` cut by `tools/cut_green_sheet.py`
(names in `art_src/*_names.txt`); textures by `tools/make_sarawak_textures.py`.

## Upgrades

Table Flowers, Flower Planters, Awning & Sign (shows your restaurant's name), Waiting
Lounge, Host Stand, Fairy Lights, Jukebox, Dishwasher (tables cleared twice as fast),
Espresso Machine (+$4 per guest) and Prep Station (12% faster cooking).

### Dining room
- **Restaurant Rank** (levels 1-3: Fine Bistro, Fine Dining, Grand Restaurant): menu prices
  +12% a rank, more VIPs and candles on every table, but guests lose patience 6% faster a rank.
- **Comfy Seating** (levels 1-3): seated guests lose patience 10 / 20 / 30% slower.
- **Air Conditioning & Heaters**: bad weather no longer drains patience and keeps only half as
  many guests away. Patio heaters stand by the queue.
- **Restrooms**: +2 ambience and a slightly better service review.
- **Kids' Corner**: some groups of 3+ are families: 20% more patient, +$5 dessert each.
- **Live Music Stage**: a pianist plays outside from 17:00: +4 ambience and +8% tips in the
  evening ($30 a day).

### Service and income
- **Card Machine**: guests pay at once (without it they wait about 2 seconds for the bill) and
  tip 6% more.
- **QR Menus**: guests order from their phones after 2 seconds when no waiter is free.
- **Bar Counter**: guests in the queue buy $4 drinks (up to two each) and lose patience 20% slower.
- **Takeaway Window**: when it's full, parties of 1-2 may order at the window beside the door
  (10% cheaper, small tips) instead of queueing or leaving.
- **Delivery Rider**: phone orders from 11:00 to 21:30 (more with a better rating). The kitchen
  cooks them, a waiter brings them to the door and the rider scoots off: dish price + $4.
  Orders not ready in about 95 seconds are cancelled. $25 a day.
- **Reservations Book**: 2-3 parties book each day (shown when the day starts). A table is held
  with a "Reserved" sign a little before; on time they pay 20% more, but if they have to wait
  and walk out the review counts twice.

### More upgrades
- **Queue Benches** (levels 1-3): the queue holds 5 / 7 / 9 parties; the longer queue lines up
  down the path to the street.
- **Loyalty Cards**: 7% more guests, and returning guests (already in the Guestbook) tip 8% more.
- **Valet Parking** (needs the Car Park): 5% more VIPs, and VIPs lose patience 16% slower.
- **Food Truck**: parked out front; sells your dishes around town and sends money at closing.
  A cream-and-red retro van: glowing roof sign, striped awning over an open hatch with burgers,
  drinks and a cook inside, chrome trim, headlights, a warm underglow and a menu board beside it.
- **Gift Shop**: 1 party in 5 buys an $8 souvenir on the way out.
- **Seasonal Decorations**: +5 ambience; lanterns and bunting change with the season.
- **Dessert Display Case**: about 1 party in 3 buys a cake to take home ($6-10 a pair, more with the Bakery).
- **Catering Contracts**: some mornings a client asks for a big order (e.g. 8 bowls of ramen by
  17:00). Accept or decline; the kitchen cooks it between guests and you're paid when it's done.
  Missing the deadline costs rating.
- **Backup Generator**: the kitchen keeps cooking in a power cut.
- **Herb Garden**: groceries cost 15% less.
- **Staff Break Room**: tired staff take short coffee breaks (see Staff energy) and come back at
  full speed; staff also earn 30% more XP on average.
- **Head Waiter**: waiters walk 12% faster and take orders 30% quicker ($35 a day).
- **Michelin Star Challenge** (Prestige, needs Grand Restaurant): three secret inspectors visit
  over the next ten days. Serve each one well (patient and with a 3-star dish) to earn a star:
  prices +10% and 15% more guests for good. Disappoint one and you can try again.

### New areas and buildings
Bought in any order once the level is reached (Upgrades > New areas & buildings). Rent is 1% of
the price a day; the Second Restaurant has none.
- **Sidewalk Cafe** (level 3): open-air tables on the plot next door, along the front path.
  A wooden deck (or the floor style you pick for it) with lantern-post railings, flower planters
  with trailing vines, string lights, a hanging coffee-cup sign, a chalkboard menu and potted palms.
- **Car Park** (level 5): behind the restaurant: 8% more guests, unlocks Valet Parking.
- **Bakery Room** (level 7): a baker out back: sweets cook 30% faster and cakes sell for more.
- **Kitchen Wing** (level 9): a back kitchen with 4 more stoves. Wing chefs pass their plates
  through a hatch onto the pass.
- **East Wing** (level 10): an indoor annex on the plot next door for more tables.
- **Hawker Court** (level 11): an open-air food court past the East Wing, along the front path.
  It's self-service: guests order at the stalls, which cook, serve and clear the tables
  themselves (no waiters or kitchen needed). Big groups come twice as often.
  The three stalls (Laksa, Satay, Kolo Mee) are Sarawak-style: attap roofs with crossed gable
  horns and a hornbill on top, painted signs with the dish, striped awnings, carved-motif
  counters with a sloped display ledge out front so the food shows: big bowls of laksa with
  prawns and egg, a glowing satay grill full of skewers, plates of kolo mee with char siu. Pots
  steam and the grill smokes; lanterns, banners and hibiscus pots finish them.
- **Private Dining Rooms** (level 12): two rooms upstairs with banquet tables, only for VIPs and
  booked parties; they pay double but lose patience 20% faster. The rooms are warmly lit and
  can be furnished in Build (any table placed there is VIP/booking only); the banquet tables can
  be moved or sold. It's a penthouse floor: glass walls look out on the city towers and clouds.
- **Basement Wine Bar** (level 13, needs the Wine Cellar): after 18:00 about a third of parties go
  downstairs for a $10 nightcap. They sit at the bar stools or in the armchair lounges and the
  bartender pours them a glass; the bar has a back-bar of bottles, wine racks, barrels and a piano.
  The room is shown as a cut-away underground: soil layers, rocks and old pipes, with grass,
  a pavement, lamp posts and bushes at street level above.
- **Rooftop Dining** (level 14): tables on the roof, +15% tips after 18:00. A sky lounge above a
  sea of clouds, with glass railings, towers whose windows light up at night and blinking
  aircraft lights.
- **Second Restaurant** (level 16): a real second restaurant you run yourself. It starts from
  scratch (day 1, level 1, starting money, an empty room) and has its own save; your main
  restaurant is saved and kept exactly as it was. The Restaurants button (top right) opens a
  window showing both restaurants and their money. From there you can switch, and you can send
  money either way ($1000, $10000, $100000 or half): it arrives when you next open the other
  restaurant (you can even give the new one starting money before you open it). Switching shows a
  travel screen (a little van drives under the restaurant's name) that fades in, stays up while
  the other restaurant loads, then fades out.
  - **The Seaside Cafe:** the second restaurant is by the beach. Behind it, where the longhouse
    stands at the main restaurant, there are sand, umbrellas, loungers, a lifeguard tower, a
    wooden pier, sailboats, a lighthouse, circling seagulls and waves washing up the shore (pan
    the camera up to see it). It has its own seafood menu: Fish & Chips (its first dish),
    Coconut Smoothie, Clam Chowder, Mango Sorbet, Grilled Prawn Skewers, Grilled Squid, Lobster
    Roll and Seafood Platter. These dishes are only on its menu.
  - **Beach upgrades** (Upgrades > Beach, only at the Seaside Cafe):
    - **Ice-Cream Cart** (level 2, $600): the **Ice Cream Stall** on the sand, a thatched kiosk
      with a pink-and-white awning, a freezer case of gelato tubs, sundaes and cones, a chalkboard
      menu and a pink surfboard. Sells all day; busier in good weather, twice as busy in a
      heatwave, closed in the rain.
    - **Beach Bar** (level 4, $1400): the **Beach Stall**, a wide thatched stall with striped
      drapes, drink dispensers, coconuts (and a crate of them out front), towels, sun hats,
      sunscreen and floaties. Sells drinks from 11:00, twice as busy at sunset.
    - **Surfboard Rental** (level 6, $1800): the **Surf Stall**, rugged wood and rope with a wave
      sign, an arrow signpost, a rack of boards, sunglasses, wax and drinks, a lifebuoy on the
      counter, and surfers riding the waves. Pays out at closing, twice as much on windy days,
      nothing in a storm.
    - Each stall has a vendor behind the counter (9:00 to 21:30) and string lights and lanterns that glow at night. They are built by
      `scripts/beach_stalls.gd` (art from `tools/make_beach_stall_art.py` in `assets/beachstalls`)
      and merged into a few meshes each.
    - Beachgoers walk up to the stalls, queue (up to three per stall), pay, and walk off with an
      ice cream cone, a coconut drink or a surfboard (surfers head into the water). Each sale is
      a real customer, so the stalls look busy on sunny days and quiet in the rain.
    - Not everyone comes for the cafe: **beach visitors** walk down from the street past the
      Boathouse. Most buy something first (at a stall or the Beach Food Truck, which sells
      snacks to them as well as its daily round-town takings), then have fun on the sand:
      sunbathing on a towel, paddling at the water's edge, beach volleyball on the east court or
      building a sandcastle. Then some come back for a treat and the rest head home along the
      beach or back to the street. More come on sunny days, none in the rain.
    - The stalls stand in a row along the beach promenade (Beach Stall, Surf Stall, Ice Cream
      Stall), with the Beach Food Truck and the Beach Parking on the east lawn, so nothing stands
      in front of them.
    - **Sunset Happy Hour** (level 3, $900): from 17:30 to 19:30 a sunset rush brings 40% more
      guests and +15% tips (not in the rain); tiki torches light the promenade.
    - **Shade Umbrellas** (level 3, $700): big umbrellas over the open-air tables; guests out
      there lose patience 25% slower, rain or shine.
    - **Lifeguard on Duty** (level 5, $1000): a lifeguard with a flag and rescue board by the
      tower; 10% more guests on busy beach days.
    - **Sandcastle Contest** (level 7, $1200): castles, bunting and a judges' table on the sand;
      15% more guests on sunny days and in a heatwave.
    - **VIP Cabanas** (level 9, $2600): three shaded cabanas rented by the day (paid at closing,
      more on busy beach days), and VIPs come 50% more often.
    - The cart and bar takings, the surf rentals and the cabana rentals are listed on the day's summary.
  - **Its own beach expansions and upgrade names:** the Seaside Cafe keeps the same progression
    as the main restaurant (same levels, same effects, same save data), but every expansion and
    upgrade is re-themed for the beach, with its own name, description, price and picture:
    Ocean View Room, Sunset Hall, Dune Terrace, Beach Deck, Beach Parking, Gelato Parlour,
    Seafood Prep Kitchen, Boathouse Lounge, **Boardwalk Food Hall**, Sea View Suites, Sea Cave
    Bar and Sunset Roof Deck; upgrades such as Seashell Centrepieces, Steel-Drum Jukebox,
    Smoothie Counter, Cocktail Cabana, Fishing Boat Deal and Captain's Table. It also has an
    expansion of its own: the **Pier Restaurant** (level 15, $25000), tables out at the end of the
    pier with bobbing boats, lanterns and a bell (+20% tips there, closed in the rain). The Beach
    Deck, Boathouse Lounge, Sea View Suites and Sunset Roof Deck are built as a driftwood deck, a
    boathouse and rooms looking out over the bay, and a compact "Welcome to the Beach!" surfboard
    arch frames the path down to the Beach Deck. To keep that front yard clear, the Seashell
    Gift Shop is a little thatched kiosk on the lawn behind the front path, and the Beach Food
    Truck parks on the seafront past the Beach Parking.
  - **Boardwalk Food Hall:** six hand-built 3D stalls on a plank boardwalk, each with its own
    roof, painted sign, chalkboard menu, lamps, plants, props and cook: **Sarawak** (dark carved wood, an
    attap roof, a hornbill and rattan lamps; laksa and kolo mee), **Japanese** (a tiled roof,
    noren curtains, paper lanterns, a sushi case and ramen), **Italian** (stone walls, a
    terracotta roof with ivy, a wood-fired pizza oven and wine), **French** (a zinc roof, a
    striped awning with gold trim, a pastry case, baguettes and lavender), **Dessert & Drinks**
    (pastel pink, scallop tiles, globe lamps, cakes, juice dispensers and coffee) and **Grill &
    House Specials** (black iron and dark wood, pendant lamps, a smoking grill and barrels).
    Each stall is merged into a few meshes, so the hall stays fast on the GL Compatibility
    renderer. The art is painted by
    `tools/make_food_hall_art.py` into `assets/foodhall`.
  - **Its own HUD icons:** the Seaside Cafe uses a full-colour icon set (`assets/ui/icons_r2`, cut
    from the concept sheet by `tools/cut_r2_icons.py`); the main restaurant keeps its own icons.
  - **Carried over when it opens:** the main restaurant's recipes (every dish on its menu), the
    wall and floor finishes it bought, and its best chef, who helps open the cafe at the same
    level and with the same perks. Money, tables, other staff and upgrades start from scratch.

The Sidewalk Cafe, East Wing and Hawker Court are on the plots east of the restaurant, and
the Car Park, Bakery and Kitchen Wing behind it; the map and camera grow to fit them. The
rooftop, private rooms and wine bar are separate floors: guests and waiters take the stairs inside
the door, and the **Floors** button (top right) moves the camera between them. Build mode works in
every area with room for tables. Open-air areas close in rain, storms and snow (see Weather).
The Bakery and Kitchen Wing join the kitchen through doorways at the two ends of the stove line,
so no stove blocks them. Wing cooks carry plates out through their door to their own end of the
pass, and the wash-up (sink and porter) moves into the wing; the baker brings trays of cakes in.

**Build > Walls & Floors** styles one area at a time: pick the Dining Room, East Wing, Kitchen
Wing, Bakery, Private Dining, Wine Bar, Rooftop or Sidewalk Cafe, and the camera goes there. An
area follows the dining room until you give it its own finish (a finish bought once can be used
everywhere). Wall caps, pillars, the rooftop's low wall and the floor edges follow the area's
style too. The back rooms keep kitchen tiles until you choose a floor for them; the hawker court
has its own tiles.

Tips: all the tip bonuses multiply, but above 1x they count half, and a tip is never more than
60% of the bill. On a 20-day play test tips came to about 33-40% of food sales.

## Goals, rushes and specials

- **Weekly challenges:** every 7 days, three new challenges appear in the Achievements book,
  for example "Serve 80 guests", "Sell 13 × Burger", "Earn $220 in tips", "Serve 16 perfect
  3-star dishes" or "Finish a day with no guests lost". Targets grow with your level. Each one
  pays $150 + $50 per level and a badge, and finishing all three in a week pays double that
  again. A card pops up when one is done.
- **Goals:** a ladder of 20 goals with cash rewards appears in the top-right corner,
  for example "Serve 10 guests: $50" or "Open the West Wing: $400".
- **Lunch rush (11:30–13:30) and dinner rush (18:00–20:00):** more guests arrive,
  and they pay +20%.
- **Dish of the Day:** a random dish each day costs 30% more and is ordered twice as often.
- **Real-time sun:** the sun rises over the street, passes high over the restaurant at noon and
  sets in the west, so shadows swing round and stretch through the day.
- **Umbrellas:** in rain, storms and snow, guests outside carry an open umbrella (3D models from
  `assets/models3d/umbrellas`, themed by the restaurant's main style); it folds away as they step inside. The garden
  tables have 3D parasols in the same theme. (`assets/models3d` holds the whole GLB model pack;
  only the umbrellas, parasols and three Sarawak planters are used, the rest is left out of exports.)
- **Sunset:** the light turns golden and then dusky through the evening, and the lamps
  and fairy lights come on.

## How to play

| Upgrade        | Effect                                                     |
| -------------- | ---------------------------------------------------------- |
| Build          | place, move and sell furniture; walls and floors           |
| Hire Chef      | adds a stove and a cook (more with each expansion)         |
| Hire Waiter    | faster delivery and table clearing, $15/day                |
| Better Stoves  | 20% faster cooking per level                               |
| Menu           | add classic and themed dishes                              |
| Upgrades       | expansions, exterior, service and kitchen upgrades         |
| Marketing      | more guests arrive                                         |

The corner buttons open the **Guestbook**, **Achievements**, **Photo** mode and **Settings**
(where you can also rename your restaurant).

**Photo mode** hides the HUD. Move the camera, then tap **Take photo**: the screen flashes and
the picture is saved to the in-game **Album** (the newest 24 are kept; tap a thumbnail to see
it big). A copy is also saved for you to keep: in Pictures/Bistro Tycoon on Android and
computers, or as a download in a web browser. **Done** (or Escape) goes back to the game.

- Each **party shares one table**. If any guest in the group runs out of patience,
  the whole group walks out.
- The **star rating** goes up when guests are served quickly and down when they
  leave angry. A higher rating brings more guests.
- Each day runs from 07:00 to 23:00 (six minutes). At closing time you pay
  **rent, upkeep and staff wages**, and an **end-of-day summary** shows guests served and
  lost, VIPs, sales, tips, costs, your rating change and the day's profit.
- **Costs grow with the restaurant:** rent is $40 plus $12 per table and $200 per
  expansion, upkeep is 2% of the value of your furniture, and wages rise 25% per staff
  level. From level 3, new furniture costs 18% more per level and upgrades 25% more, so
  the late game stays a challenge. Expansions cost $2,000, $7,500 and $15,000.
- **Click a table with dirty plates** to clear it yourself when the waiters are busy.
- Press **M** or use the **Music** button to toggle the music.

## Saving

The game **autosaves every 10 seconds**, after every purchase, at closing time, and
when the window loses focus or closes. So even stopping the game from the Godot
editor keeps your progress. Next time it continues from the same day and time,
with your money, staff, upgrades and today's stats. Use **New Game** in the top-right
corner to start over.

The save file is `bistro_save.json` in Godot's user data folder (`user://`).

## Running

Open the folder in the Godot 4.7 editor and press **Play**, or run it from a terminal:

```sh
godot --path .            # play (continues your saved game)
godot --path . -- --new   # start fresh without loading the save
godot --path . -- --demo  # demo mode: buys upgrades by itself, runs at 1.5x, never saves
```

### Exporting

`export_presets.cfg` contains **Web** (single-threaded, so it runs on any static host
such as itch.io) and **Windows Desktop** presets. With Godot 4.7.2 export templates installed:

```sh
godot --headless --export-release "Web" export/web/index.html
godot --headless --export-release "Windows Desktop" export/windows/BistroTycoon.exe
```

The web build uses its own loading screen (`web/shell.html`): the title, a chef portrait,
a progress bar and rotating tips while the game downloads. It shows its text in the language chosen in the game
(or the browser's language on a first visit).

**Download size:** the 120 characters share one set of animations (stored once, in the head
chef's model) and the unused KayKit adventurer models are left out of the exports, so the web
game data is about 26 MB. The engine file (`index.wasm`, 39 MB) shrinks to about 10 MB when the
web host serves it compressed (gzip or Brotli), which most hosts do automatically.

To record a preview video (for example on a headless machine with Xvfb):

```sh
xvfb-run -a godot --path . --rendering-driver opengl3 --resolution 1280x720 \
  --write-movie preview.avi --fixed-fps 30 --quit-after 2700 -- --demo
```

## Code

- `scripts/main.gd`: builds the restaurant for its size, keeps the placed furniture, and runs the economy, parties, days, level, achievements, saving, routing, shop and HUD
- `scripts/catalog.gd`: every buildable item, finish, upgrade, expansion, themed dish and achievement
- `scripts/art.gd`: spawns the style models with seats, lights, fire, water and steam effects
- `scripts/build_mode.gd`: the build panel, placement ghost, move, rotate and sell
- `scripts/nav_grid.gd`: pathfinding around furniture
- `scripts/game_panels.gd`: Menu, Upgrades and Achievements (with the weekly challenges)
- `scripts/photo_studio.gd`: photo mode, saving photos and the Album
- `scripts/beach_biz.gd`: the Seaside Cafe's beach upgrades (ice-cream cart, beach bar, surf rental, sunset happy hour, shade umbrellas, lifeguard, sandcastle contest, VIP cabanas)
- `scripts/beach_stalls.gd`: the Seaside Cafe's Ice Cream Stall, Surf Stall and Beach Stall on the sand
- `scripts/food_hall.gd`: the Seaside Cafe's Boardwalk Food Hall (six 3D stalls, merged into a few meshes for speed)
- `scripts/sea_areas.gd`: the Seaside Cafe's beach versions of the extra areas (Beach Deck, Boathouse, bay views, the Pier Restaurant, the entrance arch)
- `scripts/challenges.gd`: weekly challenges
- `scripts/review_card.gd`: the newspaper-style card for critic reviews and finished challenges
- `scripts/chibi.gd` and `scripts/chibi_kit.gd`: build the chibi character models
- `tools/build_chibi.gd`: exports all 120 characters to GLB
- `tools/make_thumbnails.gd`: renders the build menu thumbnails
- `tools/make_portraits.gd`: renders the character portraits shown in the Guestbook and on character cards
- `scripts/actor.gd`: shared character base for outfits, path walking, animation and carrying
- `scripts/character_factory.gd`: `BistroCharacterFactory`, which reads the character catalog, picks characters by weight, builds them and animates walking and idling
- `scripts/outfits.gd`: per-character sizing from the catalog (and the shape helpers used by decorations)
- `assets/characters/models_catalog.json`: the 120-character catalog with gameplay stats
- `scripts/customer.gd` and `scripts/party.gd`: guest and group behaviour, plus patience
- `scripts/dining.gd`: the dining room and service upgrades (rank, bookings, takeaway, delivery, bar, live music)
- `scripts/staff.gd`: chef, waiter, food runner, cleaner (busser) and cashier behaviour
- `scripts/seaside.gd`: the Seaside Cafe's beach (sand, sea, pier, umbrellas, boats, gulls, lighthouse); `shaders/sea.gdshader` draws the water
- `tools/make_seaside_food.py`: draws the Seaside Cafe's dish pictures (`assets/seaside/food`)
- `scripts/zones.gd`: the extra areas (Sidewalk Cafe, East Wing, Rooftop, Private Dining, Wine Bar, Hawker Court): their buildings, walk grids and routes between floors
- `scripts/extras.gd`: the second batch of upgrades (queue benches to the Michelin challenge) and the back-lot buildings (Car Park, Bakery, Kitchen Wing, Second Restaurant)
- `scripts/decor.gd`: builders for the exterior upgrades (awning and sign, planters, lounge, fairy lights, table flowers)
- `scripts/goals.gd`: the goal ladder
- `shaders/outfit.gdshader`: recolors KayKit clothing while keeping skin, eyes and shading
- `shaders/wood_floor.gdshader`: procedural wooden planks for the dining room
- `scripts/ui_panels.gd`: title screen, speed controls, settings, character cards, Guestbook and tutorial hints
- `scripts/events.gd`: the random daily events
- `scripts/localization.gd`: the `Loc` autoload (language choice, translations, Chinese fonts)
- `tools/i18n_extract.py`, `tools/i18n_zh_cn.py`, `tools/make_cjk_fonts.sh`: translation keys, Chinese text and fonts
- `tools/make_build_sfx.py`: the build-mode sounds
- `tools/cut_illustrated.py`: cuts the illustrated asset sheets (`art_src/illustrated`) into guest umbrellas, garden parasols, build-card pictures and menu pictures; `tools/make_dish_icons.gd` renders menu pictures for the dishes the menu board doesn't show
- `tools/cut_reactions.py`: cuts the 57 reaction speech and thought bubbles out of the green-screen sheet `art_src/reactions_green.png`
- `tools/make_icon.gd` and `tools/make_icon.py`: render the head chef and build the game icon (`icon.png`, `icon.ico`); the title screen uses the same art
- `scripts/camera_rig.gd`: camera zoom and pan
- `scripts/neighborhood.gd`: the street, traffic, houses, garden, trees and seasonal props
- `scripts/weather.gd`: seasons, daily weather, rain, snow, leaf and petal particles, lightning, fog and ambient sounds
- `tools/make_audio.py`: synthesizes the music and all sound effects (`python3 tools/make_audio.py`, needs numpy and ffmpeg)

## Credits

The Chinese text uses Noto Sans SC and Noto Sans TC by Google (SIL Open Font License 1.1),
trimmed to the characters the game needs.

The music and sound effects are original and were synthesized from scratch by
`tools/make_audio.py`, so they're free to use with the game.

The 3D art comes from the Godot Asset Library and is CC0, made by
[Kay Lousberg](https://www.kaylousberg.com):

- **KayKit Restaurant Bits** (`addons/kaykit_restaurant_bits`)
- **KayKit Furniture Bits** (`addons/kaykit_furniture_bits`), used for the decorations
- **KayKit City Builder Bits** (`addons/kaykit_city_builder_bits`), used for the street, cars, lamps and houses
- **KayKit Character Pack: Adventurers** (`addons/kaykit_character_pack_adventures`):
  its humanoid rig and animations drive the chibi characters.

The style furniture, finishes, signs and themed food (`assets/styles`) come from the
Bistro Tycoon style asset pack supplied for this game; the chibi characters were modelled
for the game from the supplied chibi concept sheets.

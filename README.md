# Bistro Tycoon

A cozy 3D restaurant tycoon made with **Godot 4.7** (Compatibility renderer).

Guests arrive alone or in groups of up to four, wait for a table, order, and pay
with a tip based on how quickly they were served. Chefs cook at their stoves and
put plates on the pass, and waiters carry the food out and clear the tables. You
spend what you earn to grow the restaurant, and you pay rent and wages at the end
of every day.

## Who's who: 120 characters

Every chef, server and guest comes from `assets/characters/models_catalog.json`, a
catalog of **120 characters**: 20 chefs, 24 waitstaff, 52 customers and 24 VIPs. Each
one is built in the game's style from its catalog entry: palette colors, outfit
(chef coat, aprons, tuxedo, suit, dress, gown, kimono, royal robe and more), hairstyle,
hat, face accessory and the prop in their hand.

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
`animate_character()`) but builds rigged characters, so `animate_character()` drives
their skeletal walk and idle cycles every frame.

## Decor Shop

Open **Decor Shop** in the bottom bar to buy decorations. Each one appears in the
restaurant and adds **ambience**. Higher ambience makes guests more patient, makes
them tip more and brings more of them in.

| Decoration       | Ambience | Bonus                                  |
| ---------------- | -------- | -------------------------------------- |
| Potted Cacti     | +1       | plants in the corners and on counters  |
| Table Flowers    | +1       | a vase on every table                  |
| Table Rugs       | +1       | a rug under every table                |
| Bookshelf Nook   | +1       | bookcase and wall shelf                |
| Flower Planters  | +2       | flower boxes along the front           |
| Gallery Wall     | +2       | framed paintings                       |
| Floor Lamps      | +2       | lamps that glow in the evening         |
| Awning & Sign    | +1       | 15% more guests stop in                |
| Waiting Lounge   | +1       | guests in the queue wait 40% longer    |
| Fairy Lights     | +3       | string lights that twinkle at night    |

## Goals, rushes and specials

- **Goals:** a ladder of 20 goals with cash rewards appears in the top-right corner,
  for example "Serve 10 guests: $50" or "Buy every decoration: $800".
- **Lunch rush (11:30–13:30) and dinner rush (18:00–20:00):** more guests arrive,
  and they pay +20%.
- **Dish of the Day:** a random dish each day costs 30% more and is ordered twice as often.
- **Sunset:** the light turns golden and then dusky through the evening, and the lamps
  and fairy lights come on.

## How to play

| Upgrade        | Effect                                                     |
| -------------- | ---------------------------------------------------------- |
| New Table      | +4 seats (up to 6 tables), adds $12/day rent               |
| Hire Chef      | adds a stove and a cook (up to 4), $20/day wages           |
| Hire Waiter    | faster delivery and table clearing (up to 4), $15/day      |
| Better Stoves  | 20% faster cooking per level                               |
| Add dish       | unlocks Hearty Stew ($18) and then Steak Dinner ($30)      |
| Decor Shop     | opens the decoration catalog (see below)                   |
| Marketing      | more guests arrive                                         |

- Each **party shares one table**. If any guest in the group runs out of patience,
  the whole group walks out.
- The **star rating** goes up when guests are served quickly and down when they
  leave angry. A higher rating brings more guests.
- Each day runs from 09:00 to 21:00 (five minutes). At closing time you pay
  **rent and staff wages**, and an **end-of-day summary** shows guests served and
  lost, VIPs, sales, tips, costs, your rating change and the day's profit.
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

To record a preview video (for example on a headless machine with Xvfb):

```sh
xvfb-run -a godot --path . --rendering-driver opengl3 --resolution 1280x720 \
  --write-movie preview.avi --fixed-fps 30 --quit-after 2700 -- --demo
```

## Code

- `scripts/main.gd`: builds the restaurant and runs the economy, parties, days, saving, routing, shop and HUD
- `scripts/actor.gd`: shared character base for outfits, path walking, animation and carrying
- `scripts/character_factory.gd`: `BistroCharacterFactory`, which reads the character catalog, picks characters by weight, builds them and animates walking and idling
- `scripts/outfits.gd`: turns a catalog entry into a look (recolored clothes plus outfit details, hats, face accessories and props)
- `assets/characters/models_catalog.json`: the 120-character catalog with gameplay stats
- `scripts/customer.gd` and `scripts/party.gd`: guest and group behaviour, plus patience
- `scripts/staff.gd`: chef and waiter behaviour
- `scripts/decor.gd`: the Decor Shop catalog and the builders that place each decoration
- `scripts/goals.gd`: the goal ladder
- `shaders/outfit.gdshader`: recolors KayKit clothing while keeping skin, eyes and shading
- `shaders/wood_floor.gdshader`: procedural wooden planks for the dining room
- `tools/make_audio.py`: synthesizes the music and all sound effects (`python3 tools/make_audio.py`, needs numpy and ffmpeg)

## Credits

The music and sound effects are original and were synthesized from scratch by
`tools/make_audio.py`, so they're free to use with the game.

The 3D art comes from the Godot Asset Library and is CC0, made by
[Kay Lousberg](https://www.kaylousberg.com):

- **KayKit Restaurant Bits** (`addons/kaykit_restaurant_bits`)
- **KayKit Furniture Bits** (`addons/kaykit_furniture_bits`), used for the decorations
- **KayKit Character Pack: Adventurers** (`addons/kaykit_character_pack_adventures`).
  The game restyles these characters into chefs, waiters and guests.

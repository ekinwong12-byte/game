# Bistro Tycoon

A cozy 3D restaurant tycoon made with **Godot 4.7** (Compatibility renderer).

Guests arrive alone or in groups of up to four, wait for a table, order, and pay
with a tip based on how quickly they were served. Chefs cook at their stoves and
put plates on the pass, and waiters carry the food out and clear the tables. You
spend what you earn to grow the restaurant, and you pay rent and wages at the end
of every day.

## Who's who

- **Chefs** wear white jackets, a tall chef's hat and a red neckerchief. Steam
  rises from their stove while they cook.
- **Waiters** wear a white shirt, black vest, red bow tie and a black bistro apron.
- **Guests** are randomized: every outfit color, skin tone and hair color varies,
  with caps, beanies, sun hats, berets, hoodies, beards and glasses mixed in.
- **VIPs** wear a dark suit and top hat and carry a gold **VIP** tag. They pay
  2.2x and tip more, but they're impatient, and keeping them waiting hurts your
  rating twice as much.

## How to play

| Upgrade        | Effect                                                     |
| -------------- | ---------------------------------------------------------- |
| New Table      | +4 seats (up to 6 tables), adds $12/day rent               |
| Hire Chef      | adds a stove and a cook (up to 4), $20/day wages           |
| Hire Waiter    | faster delivery and table clearing (up to 4), $15/day      |
| Better Stoves  | 20% faster cooking per level                               |
| Add dish       | unlocks Hearty Stew ($18) and then Steak Dinner ($30)      |
| Cozy Decor     | guests wait longer before leaving                          |
| Marketing      | more guests arrive                                         |

- Each **party shares one table**. If any guest in the group runs out of patience,
  the whole group walks out.
- The **star rating** goes up when guests are served quickly and down when they
  leave angry. A higher rating brings more guests.
- Each day runs from 09:00 to 21:00 (two minutes). At closing time you pay
  **rent and staff wages**, and an **end-of-day summary** shows guests served and
  lost, VIPs, sales, tips, costs, your rating change and the day's profit.
- **Click a table with dirty plates** to clear it yourself when the waiters are busy.
- Press **M** or use the **Music** button to toggle the music.

## Saving

The game **saves automatically** at the end of every day and when you close the
window, and it picks up where you left off next time. Use **New Game** in the
top-right corner to start over.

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
- `scripts/outfits.gd`: chef, waiter, guest and VIP looks (recolored outfits plus hats and accessories)
- `scripts/customer.gd` and `scripts/party.gd`: guest and group behaviour, plus patience
- `scripts/staff.gd`: chef and waiter behaviour
- `shaders/outfit.gdshader`: recolors KayKit clothing while keeping skin, eyes and shading
- `shaders/wood_floor.gdshader`: procedural wooden planks for the dining room
- `tools/make_audio.py`: synthesizes the music and all sound effects (`python3 tools/make_audio.py`, needs numpy and ffmpeg)

## Credits

The music and sound effects are original and were synthesized from scratch by
`tools/make_audio.py`, so they're free to use with the game.

The 3D art comes from the Godot Asset Library and is CC0, made by
[Kay Lousberg](https://www.kaylousberg.com):

- **KayKit Restaurant Bits** (`addons/kaykit_restaurant_bits`)
- **KayKit Character Pack: Adventurers** (`addons/kaykit_character_pack_adventures`).
  The game restyles these characters into chefs, waiters and guests.

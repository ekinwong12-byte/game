# Bistro Tycoon

A cozy 3D restaurant tycoon made with **Godot 4.7** (Compatibility renderer).

Guests walk in, wait for a seat, order, and pay with a tip based on how quickly
they were served. Chefs cook at their stoves and put plates on the pass, and
waiters carry the food out and clear the dirty tables. You spend what you earn
to grow the restaurant.

## How to play

| Upgrade        | Effect                                                   |
| -------------- | -------------------------------------------------------- |
| New Table      | +2 seats (up to 6 tables)                                |
| Hire Chef      | adds a stove and a cook (up to 4)                        |
| Hire Waiter    | faster delivery and table clearing (up to 4)             |
| Better Stoves  | 20% faster cooking per level                             |
| Add dish       | unlocks Hearty Stew ($16) and then Steak Dinner ($28)    |
| Cozy Decor     | guests wait longer before leaving                        |
| Marketing      | more guests arrive                                       |

- The **star rating** goes up when guests are served quickly and down when they
  leave angry. A higher rating brings more guests.
- **Click a dirty plate** to clear the table yourself when the waiters are busy.
- A chill lo-fi soundtrack plays in the background. Press **M** or use the
  **Music** button in the top-right corner to turn it on or off.
- Each day lasts two minutes, from 09:00 to 21:00.

## Running

Open the folder in the Godot 4.7 editor and press **Play**, or run it from a terminal:

```sh
godot --path .            # play
godot --path . -- --demo  # demo mode: the game buys upgrades for you and runs at 1.5x speed
```

To record a preview video (for example on a headless machine with Xvfb):

```sh
xvfb-run -a godot --path . --rendering-driver opengl3 --resolution 1280x720 \
  --write-movie preview.avi --fixed-fps 30 --quit-after 2400 -- --demo
```

## Code

- `scripts/main.gd`: builds the restaurant and runs the economy, routing, shop and HUD
- `scripts/actor.gd`: shared character base for model setup, path walking, animation and carrying
- `scripts/customer.gd`: guest behaviour and patience
- `scripts/staff.gd`: chef and waiter behaviour
- `tools/make_music.py`: synthesizes the soundtrack and coin chime (`python3 tools/make_music.py`, needs numpy and ffmpeg)

## Credits

The music (`audio/chill_bistro.ogg`) and the coin sound are original and were
synthesized from scratch by `tools/make_music.py`, so they're free to use with the game.

The 3D art comes from the Godot Asset Library and is CC0, made by
[Kay Lousberg](https://www.kaylousberg.com):

- **KayKit Restaurant Bits** (`addons/kaykit_restaurant_bits`)
- **KayKit Character Pack: Adventurers** (`addons/kaykit_character_pack_adventures`)

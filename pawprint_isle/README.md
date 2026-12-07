# Pawprint Isle

A cozy island life game made with **Godot 4.7** (Compatibility renderer). You move to a small
island of animal neighbours, catch bugs, go fishing, shake fruit from trees, collect shells,
plant flowers and trees, decorate the island and make friends.

This is a separate Godot project from Bistro Tycoon. Open `pawprint_isle/project.godot` in
Godot 4.7.x and press Play.

## What's in the first playable version

- **Make your own islander**: on the first start you pick a name, hair style and colour, skin,
  eye colour, shirt, pants and a hat (with a live, turning 3D preview; drag to spin it).
  The **Wardrobe** beside your house lets you change your look any time.
- **A round island** with a sandy beach, a pond, dirt paths, a plaza with a fountain, a notice
  board and the **Acorn Market**, run by Hazel the hedgehog.
- **Real-time clock**: the sky goes from dawn to sunset to starry night with your computer's
  clock. Some bugs and fish only come out at certain hours. (F2 skips ahead one hour for testing.)
- **Fruit trees**: shake them for apples, oranges, pears and coconuts on the beach palms. The fruit
  grows back after 4 hours. Plant any fruit and it grows into a new tree in 3 hours.
- **Bugs** (11 kinds): butterflies, ladybugs, bees, dragonflies, fireflies at night, cicadas
  and beetles on tree trunks, hermit crabs on the beach. Walk up slowly: running scares them off!
- **Fishing** (11 kinds in the sea and the pond): cast near a fish shadow, wait through the
  nibbles, and reel in on the real bite.
- **Beach finds and rocks**: shells wash up every day, wild flowers regrow, and rocks give
  pebbles, clay and the odd amethyst once a day.
- **5 neighbours** (Mochi the cat, Biscuit the dog, Pip the bunny, Bramble the bear, Lily the
  frog), each with a personality, a catchphrase and a favourite kind of gift. Chat and give gifts
  to raise friendship; they give you furniture as you become friends.
- **Acorn Market**: sell anything you find, buy seeds, a peach sapling and furniture.
- **Your house interior**: walk up to your front door to go inside. Place furniture from your
  pockets anywhere in the room, turn it or put it away (walk up to it and press E), and use the
  **Paint Kit** to switch between 7 wallpapers and 6 floors. You start with a bed, a nightstand,
  a rug and a crate. Step on the doormat to go back outside.
- **Decorate outside too**: place furniture and lamps anywhere on the island (lamps glow at
  night).
- **Phone and tablet controls**: a floating joystick on the left (push it to the edge to run),
  a big paw button to interact, and round Bag / Journal / Help buttons. They switch on by
  themselves on touch screens; press F3 on a computer to try them with the mouse.
- **Journal**: every bug, fish and find you've collected.
- **Music and sound**: three original music loops that follow the clock and crossfade
  ("Sunny Paws" by day, "Starry Pond" at night, "Cozy Corner" inside your house), plus sound
  effects for footsteps (grass, sand, wood), tree shakes, pickups, the bug net, fishing (cast,
  nibbles, the big splash), catches, coins, doors, buttons and little talking blips for
  every character. Music and sounds can be switched off in Help.
- Autosaves every 30 seconds and when you quit (`user://pawprint_save.json`).

## Controls

| Action | Keyboard | Gamepad |
| --- | --- | --- |
| Move | WASD / arrows | Left stick / D-pad |
| Run | Shift | B |
| Interact / talk / catch / cast | E, Space or Enter | A |
| Pockets (bag) | I or Tab | Y |
| Journal | J | X |
| Help | H or F1 | Back |
| Close / menu | Esc or Q | Start |
| Zoom | Mouse wheel, + / - | Shoulders |
| Touch controls on/off (testing) | F3 | |

## How it's made

Almost everything is built in code, so there are hardly any asset files:

| File | What it does |
| --- | --- |
| `scripts/data.gd` | All content: items, bugs, fish, villagers, shop stock, dialogue |
| `scripts/game.gd` | Autoload `Game`: pockets, acorns, journal, friendships, your look, clock, save, input map |
| `scripts/main.gd` | Builds the island and town, spawns bugs and fish, planting and placing |
| `scripts/island.gd` | Terrain mesh, beach, pond, paths, water shader, ground queries |
| `scripts/models.gd` | Procedural chibi animals, the player, trees, flowers, houses, the market |
| `scripts/player.gd` | Movement, interaction and fishing |
| `scripts/villager.gd` | Neighbour AI, chat, gifts, friendship rewards (also Hazel the shopkeeper) |
| `scripts/bug.gd`, `fish_shadow.gd` | Critters |
| `scripts/fruit_tree.gd`, `rock.gd`, `pickup.gd`, `prop.gd` | Things you interact with |
| `scripts/hud.gd`, `item_icon.gd` | All UI, including the character creator / wardrobe |
| `scripts/touch_controls.gd` | Joystick and buttons for phones and tablets |
| `scripts/home_interior.gd` | Your house's room: walls, wallpaper, floors, window, Paint Kit, doormat |
| `scripts/sky_clock.gd` | Real-time day and night lighting |
| `scripts/sound.gd` | Autoload `Sound`: sound effects and music crossfades |
| `tools/make_audio.py` | Synthesizes every sound and music loop into `assets/audio/` (numpy + ffmpeg) |

The furniture and outdoor decor are **KayKit** models by Kay Lousberg (CC0), copied from the
Furniture Bits and City Builder Bits packs into `assets/kaykit/`. The UI font is **Nunito**
(SIL Open Font License, `assets/fonts/OFL.txt`). More packs (KayKit, Kenney,
Quaternius, Tiny Treats) are on the Godot Asset Store at https://store.godotengine.org.

## Ideas for next steps

Hanging pictures on walls and putting things on tables, a museum, seasons and weather, more neighbours moving in,
more music.

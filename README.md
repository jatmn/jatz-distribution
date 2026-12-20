# Jat'z Distribution

[![The eight-wheel Quinityn on the left and the wheel-free Vortizer with its exposed copper coil on the right](portal/images/freighters.png)](portal/images/freighters.png)

**Heavy freighters. Your roads. A factory that supplies itself.**

Build depots where goods are made and where they're needed, then connect them by road. Armored **Quinityn freighters** haul cargo on eight wheels. With **Space Age**, **Vortizer freighters** glide along magnetic roads on space platforms. Both fleets share speed, item capacity and fluid capacity research.

Jat'z Distribution is a road logistics system for **Factorio 2.1**, inspired by Klonan's [Transport Drones](https://mods.factorio.com/mod/Transport_Drones) and rebuilt around big trucks, big loads and big factories.

- **Request** an item or fluid at a depot, and freighters fetch it from the provider that's nearest **by road**.
- **Haul** two stacks of items or 750 fluid a trip from the start, and up to 12 stacks or 4,500 fluid with research.
- **Fuel** your fleet with any fuel item or burnable fluid. Freighters top up at fuel depots on their own.
- **Scale** to hundreds of depots and thousands of freighters, with the work spread evenly over every second.
- **Run over** biters that get in the way of a ground delivery.

**Building in orbit?** [Set up your first Vortizer delivery](docs/guide.md#space-platform-freight) with three depots and one batch of magnetic road.

[![Quinityn freighters collecting cargo from provider depots in game](portal/images/jatz-distribution-in-game.gif)](portal/images/jatz-distribution-in-game.gif)

*Watch the Quinityns choose a provider in this 87-second recording. The provider on the left looks closer, but its road winds a long way round. The freighters take the shorter road. Click for full size.*

**[Get it on the Mod Portal](https://mods.factorio.com/mod/jatz-distribution)** · **[Player guide](docs/guide.md)** · **[Report a bug](https://github.com/jatmn/jatz-distribution/issues)**

[![Support jatmn on Ko-fi](https://img.shields.io/badge/Ko--fi-Donate%20-hotpink?logo=kofi&logoColor=white)](https://ko-fi.com/jatmn)

---

## Coming from Transport Drones?

You'll feel at home: roads, provider and request depots, buffers, fluids and fuel all work the way you expect. Here is what's different.

**Not a drop-in replacement.** Jat'z Distribution is its own mod, not an update or fork of Transport Drones, and the two can't be enabled together. Nothing is migrated: Transport Drones' roads, depots, drones and their settings don't turn into ours. If you remove Transport Drones from a save, Factorio deletes everything it placed, along with the items stored in its depots, so empty them first and plan to rebuild your network with our depots and road. Back up your save before switching.

| | Transport Drones | Jat'z Distribution |
| --- | --- | --- |
| **The vehicle** | Small drones | The eight-wheel Quinityn and the wheel-free Vortizer (Space Age), both rendered in 64 directions |
| **Load per trip** | 1 stack (or 500 fluid) to start | **2 stacks** (or 750 fluid) to start, up to 12 stacks (or 4,500 fluid) with research |
| **Fuel** | Delivered to each request depot, which fuels its drones | **Each freighter carries its own tank** and stops at the nearest fuel depot by road when it runs low. Nothing has to deliver fuel to your request depots |
| **What burns** | One fuel fluid, petroleum gas by default | **Any fuel item or burnable fluid**, from any mod: coal, solid fuel, rocket fuel, petroleum gas and more |

**Built for megabases.** On the project's stress map (600 depots and over 16,000 vehicles across three surfaces, both mods at default settings on the same PC), Jat'z Distribution took **1.5 ms a tick** against Transport Drones 2.1.4's 21.8 ms, and delivered **almost three times as many items a minute** with an eighth as many vehicles on the road. [See the benchmark and how it was run](docs/benchmark.md).

**And on top of that:**

- **Cargo you can read at a glance.** A freighter's cargo bays are light grey while empty, then take the color of what it picked up: copper orange, sulfur yellow, water blue. In alt mode, loaded freighters show their cargo's icon.
- **Cargo stays intact.** Armor keeps its equipment and food keeps track of its spoilage on the way.
- **You choose who supplies whom.** Set the priority of providers, buffers and storage depots from 1 to 10. All start at 5. Freighters prefer reachable storage, then use the request depot's buffer preference to choose between buffers and providers. A startup setting lets buffers pull from lower-priority buffers, to gather stock centrally.
- **Road tunnels** take Quinityns under buildings and cliffs. Vortizers need continuous magnetic road.
- **Circuit control built in.** Depots send their stock, their request and their freighters present and wanted on their wires, with signals of their own. Switch provider, request, buffer and storage depots on or off with a circuit condition that reads the network or just the depot's own contents. The **road network monitor** reads what a whole road network holds, or what its request depots still need.
- **See your whole network.** The **Freighter network** button on the shortcut bar shows your freighters and depots, and every item and fluid: what your depots hold, how many request it, and what is still needed. With Space Age, pick a planet or platform.
- **Robots welcome, if you want them.** Tick a box to let logistic robots use providers as passive provider chests and buffers as buffer chests. Storage depots can supply robots and accept their surplus through the same four filters their freighters use.
- **Replace lost freighters.** Depots order replacements from construction robots on the ground or the hub on a platform. Keep a spare Vortizer in the hub in case an asteroid hits.
- **Blueprint everything.** Copy and paste and blueprints keep requests, priorities, circuit conditions and freighter counts. The new depot orders the right vehicle for its route.

---

## The depots

Both fleets use the same 3×3 depots. Turn the loading zone sign toward the road. A ground depot lays ordinary road under its sign if needed. On a platform, pave the sign yourself with magnetic road.

[![Seven depots on ordinary road, item depots on the left, liquid depots and the fuel depot on the right](portal/images/depots-on-road.jpg)](portal/gallery/01-depots-on-road.png)

*The top row faces north and the bottom row faces south. Look for the loading zone signs along the road. The storage depot was added later.*

| Depot | What it does |
| --- | --- |
| **Provider** (red) | Offers its items to freighters |
| **Request** (blue) | Keeps an item in stock. Holds up to 100 freighters of its own |
| **Buffer** (green) | Stocks an item from providers, close to where it's needed |
| **Storage** | Collects unrequested items from item request and buffer depots and offers its stock to freighters |
| **Fuel** (amber) | Freighters fill up here with any fuel item, or any burnable fluid piped in |
| **Liquid provider** | Offers fluids to freighters |
| **Liquid request** | Keeps a fluid in stock. Fluids keep their temperature on the way |
| **Liquid buffer** | Stocks a fluid from liquid providers. Two pipe connections |

Every depot takes red and green wires. Item depots and the fuel depot have 48 slots, and liquid depots connect to ordinary pipes and hold 25,000 fluid. You can change the slots of the provider, request, buffer, storage and fuel depots, and the tanks of liquid provider, liquid request, liquid buffer and fuel depots, in the startup settings.

Item request and buffer depots replace each other in place, as chests do: build one over the other, or use an upgrade planner, and it keeps its stock, request and freighters.

**More pictures** · [Vortizer in daylight](portal/gallery/01a-vortizer.jpg) · [Quinityn with its depots](docs/images/depots-with-freighter.jpg) · [every depot in every rotation](docs/images/depots-all-rotations.jpg) · [recoloring each paint layer](docs/images/depots-paint-channels.jpg) · [freighter colors](docs/images/freighter-palettes.jpg) · [freighters driving](docs/images/freighter-driving.jpg) · [the Mod Portal gallery](portal/gallery/)

---

## Up and running in five steps

Start on the ground with the **Quinityn freighter**. The base game has everything you need.

1. **Research Freight system** (after Engine, with red and green science).
2. **Lay ordinary road.** Five stone and five iron ore make ten tiles.
3. **Place a provider depot** and fill it with goods.
4. **Place a request depot**, choose an item and how many to keep in stock, then put a Quinityn in its **Freighters** slot.
5. **Place a fuel depot** beside the same road, with its sign on the pavement. Load it with coal or any other fuel.

The Quinityn sets off, loads up and brings the goods home. If a delivery stalls, hover over the status light at the request depot. See the [player guide](docs/guide.md#the-status-light) for each light's meaning.

---

## Your first Vortizer delivery

With **Space Age**, research **Maglev freight** after Freight system, Space platform, Electric engine and Space science pack. Ship any missing parts up by rocket. Use an assembling machine **on the platform** to make a Vortizer and ten magnetic road tiles.

[![A Vortizer on a wide magnetic road with recessed copper coils and striped outer edges at night](portal/gallery/01b-magnetic-road.jpg)](assets/maglev/masters/night.png)

*Night render of a magnetic junction. One tile is wide enough for a Vortizer. On wider roads the caution stripes follow the outside edge.*

Follow the [ten-tile layout](portal/images/platform-route.jpg). Pave each loading zone over platform foundation. Stock the provider with 100 iron plates, the fuel depot with carbon and the platform hub with a Vortizer.

In remote view, open the request depot. Hover over **Freighters**, press **Q** for the ghost and **right-click** the slot to order one Vortizer. A left-click with the ghost orders a full slot. Request 100 iron plates and watch the Vortizer bring them back. The [platform guide](docs/guide.md#space-platform-freight) has the recipes and step-by-step layout.

---

## Recipes and research

**Freight system** (after Engine, 200 × red and green) unlocks the item and fuel depots, the Quinityn and ordinary road. The alternative carbon recipe in Space Age builds the same wheeled Quinityn. **Liquid freight**, **Road network monitor** and **Road tunnels** follow. See the [recipes on the Mod Portal](https://mods.factorio.com/mod/jatz-distribution) and the [research tree](docs/guide.md#research).

**Speed and capacity research applies to both fleets.** Your first Vortizer gets every level you've already researched. Each speed level adds 20%, even in transit. Capacity upgrades take effect on the next trip, up to 12 stacks or 4,500 fluid.

---

## Circuit signals

Wire any depot and it sends what it holds, as a chest or tank does. Request, buffer and storage depots also send signals of their own, as the table shows. Find them in any signal picker, in the **Signals** tab, in the row right under **Everything**, **Anything** and **Each**:

| Signal | Its icon | Sent by | The amount |
| --- | --- | --- | --- |
| **Depot requested amount** | ![Depot requested amount: the request depot icon with a blue "i"](portal/images/signal-requested.png) | Request and buffer depots, item and liquid | The amount the depot asks for |
| **Freighters present** | ![Freighters present: the freighter icon with a green check mark](portal/images/signal-freighters.png) | Request, buffer and storage depots | Freighters in its slot plus those out on trips |
| **Freighters wanted** | ![Freighters wanted: the freighter icon with a plus](portal/images/signal-freighters-wanted.png) | Request, buffer and storage depots | Target fleet size including outstanding orders, otherwise the freighters present |

They look like the depot and the freighter with a small mark in the corner. They're not the game's own check mark, plus or info signals, so they never mix with your other wiring. The request is never added to the item's own signal: a depot holding 50 wood with a request for 125 sends 50 wood and a **Depot requested amount** of 125, even with no wood at all. A depot's panel lists what it sends under **Also sends**.

Some uses:

- **Feed a depot only while it's short.** Wire an inserter to the request depot with *wood < Depot requested amount*: it loads wood until the chest holds the request, then stops.
- **Spot a depot missing freighters.** Light a lamp with *Freighters present < Freighters wanted* while the depot waits for a delivery or replacement.
- **Count both fleets.** Wire depots together to add up **Freighters present** across Quinityns and Vortizers. Each road network monitor follows just the connected road of its own type.

Fuel depots also send the liquid fuel in their tank, and liquid depots send their own tank, never their whole pipe segment, plus, while **Use freighter storage** is ticked, the fluid parked in their freighters. The [player guide](docs/guide.md#circuit-network) has the details.

---

## Fuel that works like fuel

Vortizers burn fuel too. Give each magnetic network a fuel depot of its own. Try carbon from asteroid processing to save rocket space.

- A new freighter comes with a full tank: 20 MJ, about 2,000 tiles of driving.
- Before each leg of a trip it checks its tank against the road ahead. If it's short, it **re-routes to the fuel depot nearest by road**, fills up, then carries on, cargo and all.
- One that runs dry anyway crawls on at a tenth of its speed, so it's never stranded.

**Where you put fuel depots matters.** Put them along the routes your freighters already drive, near busy depots: a fuel depot across the map ties up every freighter that runs low. The [player guide](docs/guide.md#fuel) has the details.

---

## Compatibility

- **[Asphalt Roads Patched](https://mods.factorio.com/mod/AsphaltRoadsPatched)** lets Quinityns use plain and marked asphalt alongside ordinary road.
- **Space Age** adds two switches under **Settings → Mod settings → Startup**.
  - **Enable Vortizer freighters** is on by default. Back up your save before turning it off. Disabling it removes magnetic roads, items and vehicles.
  - **Allow Vortizer freighters on planets** is off by default. Turn it on to use magnetic roads and Vortizers on planets. Both recipes still require a platform. Ship the finished items down and pave the loading zones. Empty a depot's existing fleet before switching road types.
- **Road stack size** applies to both ordinary and magnetic roads. The default is 250 tiles per stack. **Road rocket capacity (stacks)** applies only to ordinary road and defaults to two stacks.
- **[Blueprint Sandboxes](https://mods.factorio.com/mod/blueprint-sandboxes)** supports both fleets in personal and force labs. With Space Age and maglev enabled, use platform foundation and magnetic roads to test Vortizer freighters even when planetary use is off.
- **Quality:** optional. Requests can name a quality, compare qualities or take any quality, whatever the quality of the depots and freighters carrying them. Better freighters carry more, drive faster and hold more fuel; better depots hold more. Changing a depot's quality keeps its settings and freighters; its request stays within what the new depot holds.
- **[Mining Drones](https://mods.factorio.com/mod/Mining_Drones)**, **[Mining Drones 2 Remastered](https://mods.factorio.com/mod/Mining_Drones_Remastered)** and **[Mining Drones Mod](https://mods.factorio.com/mod/Mining_Drones_Mod)**: every mining depot becomes a provider depot for whatever its drones mine.
- **[Milestones](https://mods.factorio.com/mod/Milestones)** tracks your first Quinityn, 100 Quinityns and 1,000 ordinary road tiles, whichever preset you use.

  ![Milestones announcing it added milestones from Jat'z Distribution](portal/images/milestones.png)
- **Overhaul mods:** cargo colors come from game data, not a fixed list, so most items from overhauls such as Bob's and Angel's get a color too. Mods can also declare their items' colors themselves (see below).
- **Not compatible** with Transport Drones or its forks, since they do the same job. Factorio won't let you enable them together.

---

## For mod authors: cargo colors

Factorio items have no color of their own, so Jat'z Distribution works out each item's cargo color from game data: its ore's map color, the fluid in a barrel, or a recipe that makes it. That covers most items, but not all. A by-product that no recipe makes on its own gets the truck's plain slate blue, and an item made from many unrelated materials takes the color of whichever recipe comes first.

Your mod can declare its items' colors instead. Jat'z Distribution uses a declared color before any of its own rules, and items made from that item follow it. Add a `mod-data` prototype with `data_type = "item-colors"`:

```lua
-- data.lua (or data-updates.lua) of your mod
data:extend({
  {
    type = "mod-data",
    name = "my-mod-item-colors", -- any unique name
    data_type = "item-colors",
    data = {
      items = {
        ["my-slag"] = { r = 0.55, g = 0.36, b = 0.17 },
        ["my-crystal"] = { r = 0.25, g = 0.62, b = 0.84 },
      },
    },
  },
})
```

- **Colors** are ordinary Factorio colors: `{ r, g, b }` or `{ 0.5, 0.2, 0.8 }`, from 0 to 1, or 0 to 255 if any value is above 1. Alpha is ignored, and a value that isn't a table is skipped.
- **When to declare:** in `data.lua` or `data-updates.lua`. Jat'z Distribution reads the colors in its `data-final-fixes.lua`, which may run before yours.
- **No dependency needed.** Without Jat'z Distribution the prototype is simply unused, and other mods can read the same `item-colors` data.
- **Several mods** may declare colors. Prototypes are read in name order, and the first one to name an item wins.
- **Fluids** already have a color, their `base_color`, so they need nothing.
- **Painting:** freighters are painted from a fixed palette of 216 colors (each channel in steps of 0.2), so close colors share a paint.

For an example, [Yuoki Industries is adding a declaration for all its items](https://github.com/jatmn/Yuoki-Factorio-2.x/pull/34), with colors read from their icons by a small generator script.

---

## Install

Built for Factorio **2.1** (tested on 2.1.25). The Quinityn works with the base game. The Vortizer and magnetic roads require Space Age. Quality is optional.

Install **Jat'z Distribution** from the in-game mod browser (**Mods → Install**), or download it from the [Factorio Mod Portal](https://mods.factorio.com/mod/jatz-distribution). You'll find everything in the crafting menu's Logistics tab, in the row just above the car and tank.

**Before you play**

- This is an **early release**. Balance may still change between versions, so **read the [changelog](changelog.txt) before updating** and back up your saves.
- Bug reports and feedback are welcome on [GitHub](https://github.com/jatmn/jatz-distribution/issues) or in the Mod Portal's Discussion tab.

To try the latest changes from `main` instead, build the mod from this repository with Python 3.13:

```sh
python3 tools/package_mod.py
```

Then copy the zip from `dist/` into your [Factorio mods folder](https://wiki.factorio.com/Application_directory#User_data_directory) and enable it in place of the Mod Portal version.

---

## Credits

- **Gameplay:** inspired by [Transport Drones](https://mods.factorio.com/mod/Transport_Drones) by Klonan.
- **Visual style** draws on the Yuoki Industries family of mods. Both freighters and the depots are original models built in Blender for this mod. The concept art and design references are in [concepts/](concepts/README.md).
- **Ordinary road item icon and monitor badge** from [Yuoki Industries - Railways](https://github.com/jatmn/Yuoki-Railways-Factorio-2.0), © YuokiTani and others, used under [CC BY-NC-SA 4.0](https://creativecommons.org/licenses/by-nc-sa/4.0/).
- Made by **jatmn**. Enjoying it? [Support jatmn on Ko-fi](https://ko-fi.com/jatmn).

## License

Jat'z Distribution is licensed under the [GNU LGPL v3.0](COPYING.LESSER), the same license as Transport Drones. You're welcome to use, modify and share it, including in modpacks; modified versions you share must stay under the LGPL-3.0, with their source available and these notices intact.

The original slag path artwork in `assets/roads/yuoki-railways/` retains its CC BY-NC-SA 4.0 licence. Use it only for non-commercial purposes and share changes under the same licence. The in-game screenshots also show Factorio's own artwork, which remains Wube Software's. See [NOTICE](NOTICE) for the full details and attributions; the GPL text the LGPL builds on is in [COPYING](COPYING).

---

## Contributing

Start with [CONTRIBUTING.md](CONTRIBUTING.md), and read [AGENTS.md](AGENTS.md) before changing anything: it holds the project rules for human and AI contributors, and links the [design notes](docs/design/) for each part of the mod. Report vulnerabilities privately using [SECURITY.md](SECURITY.md).

| Folder | Contents |
| --- | --- |
| `info.json`, `settings.lua`, `data.lua`, `data-final-fixes.lua`, [`prototypes/`](prototypes/), `control.lua`, [`scripts/`](scripts/), [`locale/`](locale/), [`migrations/`](migrations/) | The mod itself. The repository root is the mod's root, so it uses the sprite helpers and sheets in `assets/` directly |
| [`assets/quinityn-freighter/`](assets/quinityn-freighter/README.md) | Quinityn Blender model, game sprites, Lua helper and render tools |
| [`assets/maglev/`](assets/maglev/README.md) | Vortizer Blender model, magnetic roads, game sprites and render tools |
| [`assets/depots/`](assets/depots/README.md) | Depot, road network monitor and road tunnel Blender models, pipe connector, wrecks, game sprites, Lua helpers and render tools, plus the archived 1×1 depots |
| [`assets/roads/`](assets/roads/README.md) | Worn pavement, crushed-stone edges and the Yuoki item icon |
| [`concepts/`](concepts/README.md) | Approved concept art for the depots, with links to the freighter concept |
| [`docs/`](docs/) | [Player guide](docs/guide.md), [design notes](docs/design/), [runtime states](docs/runtime-state.md), [testing](docs/testing.md), [test results](docs/test-results.md), [UPS benchmark](docs/benchmark.md), [releases](docs/releases.md) and README images |
| [`portal/`](portal/README.md) | The Mod Portal page: summary, description and screenshots, synced by each release. This README follows it |
| [`tests/`](tests/) | Lua test harnesses and the Factorio test mods |
| [`tools/`](tools/) | Mod packager, test runners, UPS benchmark and CI tools |

You need Python 3.13 and Factorio 2.1; the free [headless server](https://factorio.com/download) is enough for the automated checks. Blender 4.3.2 is only needed to edit models and re-render sprites. [docs/testing.md](docs/testing.md) has the full list of checks.

```sh
python3 tools/test_mod_setup.py                                             # Lua harnesses and setup checks, no Factorio needed
python3 tools/test_mod.py --factorio /path/to/factorio/bin/x64/factorio     # the mod in Factorio: craft, place, drive, deliver
python3 -m venv .venv
.venv/bin/python -m pip install -r requirements.txt
.venv/bin/python assets/quinityn-freighter/tools/validate_assets.py
python3 tools/test_factorio.py --factorio /path/to/factorio/bin/x64/factorio     # freighter artwork
python3 tools/test_depot_art.py --factorio /path/to/factorio/bin/x64/factorio    # depot artwork
```

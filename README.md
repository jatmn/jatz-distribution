# Jat'z Distribution

[![A Quinityn on ordinary road at left and a Vortizer on magnetic road at right](portal/images/freighters.png)](portal/images/freighters.png)

Jat'z Distribution adds automated freight deliveries to **Factorio 2.1**. Tell a request depot to keep 200 copper plates in stock. As your factory uses them, the depot sends freighters to pick up more from suppliers on the same road network.

| Freighter | Where it runs | What to research |
| --- | --- | --- |
| **Quinityn** · armored truck | Ordinary roads and tunnels on the ground | **Freight system** (base game or Space Age) |
| **Vortizer** · maglev freighter | Magnetic roads on space platforms by default | **Maglev freight** (Space Age) |

Both fleets haul items and fluids, refuel automatically and share speed and capacity upgrades. A normal-quality freighter starts with room for **two stacks of items or 750 units of fluid**. Research raises that to **12 stacks or 4,500 units**.

[![Two deliveries in parallel, a Quinityn carrying copper through a tunnel and a Vortizer carrying sulfur on a space platform](portal/images/jatz-distribution-in-game.gif)](portal/images/jatz-distribution-in-game.gif)

*In the top view, a Quinityn takes copper plates through a tunnel under four belts. In the bottom view, a Vortizer delivers sulfur across a space platform.*

**[Get it on the Mod Portal](https://mods.factorio.com/mod/jatz-distribution)** · **[Player guide](docs/guide.md)** · **[Report a bug](https://github.com/jatmn/jatz-distribution/issues)**

[![Support jatmn on Ko-fi](https://img.shields.io/badge/Ko--fi-Donate%20-hotpink?logo=kofi&logoColor=white)](https://ko-fi.com/jatmn)

---

## Coming from Transport Drones?

Klonan's [Transport Drones](https://mods.factorio.com/mod/Transport_Drones) inspired this mod. If you've used it, you'll recognize the provider and request depots. The vehicles, loads and refueling work differently.

**Back up your save before switching.** The two mods can't run together. Empty your Transport Drones depots before removing the mod, or you'll lose their contents. You'll need to rebuild the roads and depots, set the requests again and supply new freighters.

| | Transport Drones | Jat'z Distribution |
| --- | --- | --- |
| **Vehicles** | Small drones | Eight-wheeled Quinityns and, with Space Age, Vortizers that glide on magnetic roads. Both are rendered in 64 directions |
| **Load per trip** | 1 stack (or 500 fluid) to start | **2 stacks** (or 750 fluid) to start, up to 12 stacks (or 4,500 fluid) with research |
| **Refueling** | Fuel is delivered to each request depot | Each freighter carries its own fuel and stops at the nearest reachable fuel depot when it runs low |
| **Fuel options** | One fuel fluid, petroleum gas by default | Any fuel item or burnable fluid, including coal, carbon, rocket fuel and petroleum gas |

**Built for megabases.** On the project's stress map (600 depots and over 16,000 vehicles across three surfaces, both mods at default settings on the same PC), Jat'z Distribution took **1.5 ms a tick** against Transport Drones 2.1.4's 21.8 ms, and delivered **almost three times as many items a minute** with an eighth as many vehicles on the road. [See the benchmark and how it was run](docs/benchmark.md).

## Managing your fleet

- **Spot a loaded freighter.** Empty cargo bays are light grey on a Quinityn and slate blue on a Vortizer. Both take on the color of their cargo, such as orange for copper or yellow for sulfur. Alt mode shows the cargo icon.
- **Cargo keeps its properties.** Armor retains its equipment, and food continues to spoil in transit.
- **Choose suppliers.** Request depots check reachable storage first. You can give buffers precedence over providers and set priorities from 1 to 10 within each group. The shortest route breaks ties. See [how freighters choose a supplier](docs/guide.md#how-freighters-choose-where-to-go).
- **Plan a route.** Quinityns can drive through tunnels and run over biters in their path. Vortizers glide along continuous magnetic roads.
- **Control deliveries with circuits.** Read the contents of any depot. Use circuit conditions to switch providers, request depots, buffers and storage depots on or off. A **road network monitor** reports supply or demand on its network.
- **Check stock and demand.** Open **Freighter network** from the shortcut bar to see your depots, vehicles and outstanding requests. With Space Age, you can switch between planets and platforms.
- **Share stock with logistic robots.** Enable robot access to providers, buffers and storage depots. The same four storage filters apply to robot and freighter deliveries.
- **Replace lost freighters.** Depots order replacements from construction robots on the ground or from the hub on a platform.
- **Reuse a layout.** Blueprints and copy-paste preserve requests, priorities, circuit conditions and fleet size. A new depot orders the vehicle that matches its road.

---

## The depots

All eight depot types work with both fleets. Each depot occupies a 3×3 area. Point its loading zone sign toward the road. Ordinary and magnetic roads form separate networks even where they touch.

The **Freighters** slot in a request, buffer or storage depot shows which vehicle it accepts. On planets, the road under the sign determines the type for an empty fleet. To switch types, let all trips finish and remove the parked freighters first.

[![All eight depots facing the road, with three Quinityns between the rows](portal/images/depots-on-road.jpg)](portal/gallery/01-depots-on-road.png)

*Across the top, from left to right, are the provider, request, buffer and storage depots. Below the road are fuel, liquid provider, liquid request and liquid buffer. Each sign marks a loading zone.*

| Depot | What it does |
| --- | --- |
| **Provider** (red) | Offers its items to freighters |
| **Request** (blue) | Sends freighters to keep one item in stock |
| **Buffer** (green) | Stocks an item from providers, close to where it's needed |
| **Storage** (yellow) | Collects unrequested items from item request and buffer depots and offers its stock to freighters |
| **Fuel** (amber) | Freighters fill up here with any fuel item, or any burnable fluid piped in |
| **Liquid provider** | Offers fluids to freighters |
| **Liquid request** | Keeps a fluid in stock. Fluids keep their temperature on the way |
| **Liquid buffer** | Stocks a fluid from liquid providers. Two pipe connections |

Each request, buffer and storage depot can hold up to **100 freighters** of one type. Every depot accepts red and green wires. By default, item and fuel depots have 48 inventory slots, and liquid depots hold 25,000 units of fluid. You can change inventory and tank sizes in startup settings.

You can build an item buffer depot over an item request depot or swap them with an upgrade planner. The swap works both ways and keeps the stock, request and freighters.

**More pictures** · [Vortizer in daylight](portal/gallery/01a-vortizer.jpg) · [Quinityn with its depots](docs/images/depots-with-freighter.jpg) · [every depot in every rotation](docs/images/depots-all-rotations.jpg) · [recoloring each paint layer](docs/images/depots-paint-channels.jpg) · [Quinityn colors](docs/images/freighter-palettes.jpg) · [a Quinityn leaving the provider](docs/images/freighter-driving.jpg) · [the Mod Portal gallery](portal/gallery/)

---

## Up and running in five steps

1. **Unlock your freighter.** Research **Freight system** after Engine for the Quinityn and depots. For the Vortizer, also research [**Maglev freight**](docs/guide.md#space-platform-freight) and craft the vehicle and magnetic road in an assembling machine on a space platform.
2. **Place a provider and a request depot.** Supply the provider with copper plates. Set the request depot to keep 200 plates in stock.
3. **Connect the loading zones.** For a Quinityn, lay ordinary road between the signs. The depots pave their own loading zones. For a Vortizer, lay a continuous strip of magnetic road over the platform foundation, including both loading zones.
4. **Add a fuel depot** on the same road. On the ground, give it coal. On a platform, pave its loading zone with magnetic road and feed it carbon from asteroid processing.
5. **Assign a freighter.** On the ground, put a Quinityn in the request depot's **Freighters** slot. On a platform, stock the hub with a Vortizer and [order it from the same slot](docs/guide.md#the-freighter-slot).

The freighter picks up the plates, delivers them and parks until the depot needs more. If it stays parked, hover over the request depot's [status light](docs/guide.md#the-status-light) to see why.

---

## Road tunnels

[![A Quinityn emerging from the right tunnel portal with copper plates after crossing under four belts](portal/images/road-tunnel.jpg)](portal/gallery/01c-road-tunnel.png)

To cross a belt line, place a [tunnel portal](docs/guide.md#road-tunnels) on each side with the ramps opening onto ordinary road. Quinityns can pass under up to 18 tiles of belts, buildings or cliffs. Vortizers need a continuous magnetic road around obstacles.

---

## Vortizer freighter (Space Age)

[![Blue lights under a Vortizer on a magnetic road at dusk](portal/gallery/01b-magnetic-road.jpg)](portal/gallery/01b-magnetic-road.jpg)

One magnetic lane can serve both item and liquid depots. If an asteroid destroys a Vortizer, its depot can order a replacement from the platform hub. Keep a spare there.

To [run Vortizers on planets](docs/guide.md#startup-settings), enable **Allow Vortizer freighters on planets** and ship the finished vehicles and magnetic road tiles down from a platform. Both recipes always require a platform.

---

## Recipes and research

**Freight system** takes 200 automation science packs and 200 logistic science packs. Five stone and five iron ore make ten ordinary road tiles. **Liquid freight**, **Road network monitor** and **Road tunnels** each unlock their own recipes.

Space Age adds a carbon recipe for the same eight-wheeled Quinityn. Research **Maglev freight** to unlock the Vortizer and magnetic road. See the [recipes on the Mod Portal](https://mods.factorio.com/mod/jatz-distribution) and the [research tree](docs/guide.md#research).

**Speed and capacity research applies to both fleets.** Your first Vortizer gets every level you've already researched. Each speed level adds 20%, even in transit. Capacity upgrades take effect on the next trip, up to 12 stacks or 4,500 fluid.

---

## Circuit signals

Wire a depot to read its contents. Request, buffer and storage depots also send the signals below. Both fleets use the same signals. Find them in the **Signals** tab just below **Everything**, **Anything** and **Each**.

| Signal | Its icon | Sent by | The amount |
| --- | --- | --- | --- |
| **Depot requested amount** | ![Depot requested amount: the request depot icon with a blue "i"](portal/images/signal-requested.png) | Request and buffer depots, item and liquid | The amount the depot asks for |
| **Freighters present** | ![Freighters present: the freighter icon with a green check mark](portal/images/signal-freighters.png) | Request, buffer and storage depots | Freighters in its slot plus those out on trips |
| **Freighters wanted** | ![Freighters wanted: the freighter icon with a plus](portal/images/signal-freighters-wanted.png) | Request, buffer and storage depots | Target fleet size including outstanding orders, otherwise the freighters present |

Each signal is distinct from the game's check mark, plus and info signals. A depot holding 50 wood with a target of 125 sends **50 wood** and a **Depot requested amount** of **125**. When the last wood is used, the target stays at 125. Check **Also sends** in the depot window to see its signals.

### Wiring examples

- **Top up a depot with an inserter.** Wire the inserter to the request depot and set *wood < Depot requested amount*. It stops when the depot reaches its target.
- **Spot a depot missing freighters.** Light a lamp with *Freighters present < Freighters wanted* while the depot waits for a delivery or replacement.
- **Count both fleets.** Wire depots together to sum **Freighters present** across Quinityns and Vortizers. A road network monitor reports on a single network, even where ordinary and magnetic roads meet.

Fuel depots report the fluid in their tank. Liquid depots report their own tank contents and, with **Use freighter storage** enabled, any fluid in parked freighters. See the [circuit network guide](docs/guide.md#circuit-network).

---

## Refueling both fleets

Quinityns and Vortizers both burn fuel. Connect a stocked fuel depot to each network. A Vortizer can only reach fuel depots on its magnetic road, even if an ordinary road runs alongside it.

- A new normal-quality freighter starts with a full 20 MJ tank, enough for about 2,000 tiles at default settings. Higher-quality freighters hold more.
- Before each leg, the freighter checks whether it has enough fuel. If it needs more, it takes the shortest road route to a fuel depot, fills up and resumes the delivery with its cargo.
- A freighter that runs dry keeps moving at a tenth of its normal speed.

Place fuel depots near busy routes to keep detours short. See the [fuel guide](docs/guide.md#fuel) for tank settings and fuel choices.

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

  ![Milestones Progress panel with goals for one Quinityn, 100 Quinityns and 1,000 road tiles](portal/images/milestones.png)
- **Overhaul mods:** cargo colors come from game data, not a fixed list, so most items from overhauls such as Bob's and Angel's get a color too. Mods can also declare their items' colors themselves (see below).
- **Not compatible** with Transport Drones or its forks, since they do the same job. Factorio won't let you enable them together.

---

## For mod authors: cargo colors

Factorio items have no color of their own, so Jat'z Distribution works out each item's cargo color from game data: its ore's map color, the fluid in a barrel, or a recipe that makes it. That covers most items, but not all. A by-product that no recipe makes on its own uses the default slate blue, and an item made from many unrelated materials takes the color of whichever recipe comes first.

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

Built for Factorio **2.1** (tested on 2.1.28). The Quinityn works with the base game. The Vortizer and magnetic roads require Space Age. Quality is optional.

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

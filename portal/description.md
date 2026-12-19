[![The eight-wheel Quinityn on the left and the wheel-free Vortizer with its exposed copper coil on the right](images/freighters.png)](images/freighters.png)

**Heavy freighters. Your roads. A factory that supplies itself.**

Build depots where goods are made and where they're needed, then connect them by road. Armored **Quinityn freighters** haul cargo on eight wheels. With **Space Age**, **Vortizer freighters** glide along magnetic roads on space platforms. Both fleets share speed, item capacity and fluid capacity research.

Jat'z Distribution is a road logistics system for **Factorio 2.1**, inspired by Klonan's [Transport Drones](https://mods.factorio.com/mod/Transport_Drones) and rebuilt around big trucks, big loads and big factories.

- **Request** an item or fluid at a depot, and freighters fetch it from the provider that's nearest **by road**.
- **Haul** two stacks of items or 750 fluid a trip from the start, and up to 12 stacks or 4,500 fluid with research.
- **Fuel** your fleet with any fuel item or burnable fluid. Freighters top up at fuel depots on their own.
- **Scale** to hundreds of depots and thousands of freighters, with the work spread evenly over every second.
- **Run over** the biters in your way. Freighters don't stop for anything.

[![Jat'z Distribution in game: setting a request depot's request and freighters, freighters driving the road to the provider depots and back, and the depot panels](images/jatz-distribution-in-game.gif)](images/jatz-distribution-in-game.gif)

*87 seconds in game, uncut: a request depot sends its freighters along the road to the provider depots, they load and bring the goods home, and the depots' panels show what's going on. Watch which provider they pick: distance is measured along the road, not in a straight line. The provider on the left looks closer, but its road winds a long way round, so the freighters head for the one the road reaches sooner. Click for full size. It's a large animation, so give it a moment to load.*

**[Player guide](../docs/guide.md)** · **[Report a bug](https://github.com/jatmn/jatz-distribution/issues)** · **[Source code](https://github.com/jatmn/jatz-distribution)**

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

**Built for megabases.** On the project's stress map (600 depots and over 16,000 vehicles across three surfaces, both mods at default settings on the same PC), Jat'z Distribution took **1.5 ms a tick** against Transport Drones 2.1.4's 21.8 ms, and delivered **almost three times as many items a minute** with an eighth as many vehicles on the road. [See the benchmark and how it was run](../docs/benchmark.md).

**And on top of that:**

- **Cargo you can read at a glance.** A freighter's cargo bays are light grey while empty, then take the color of what it picked up: copper orange, sulfur yellow, water blue. In alt mode, loaded freighters show their cargo's icon.
- **Cargo stays intact.** Armor keeps its equipment and food keeps track of its spoilage on the way.
- **You choose who supplies whom.** Set the priority of providers, buffers and storage depots from 1 to 10. All start at 5. Freighters prefer reachable storage, then use the request depot's buffer preference to choose between buffers and providers. A startup setting lets buffers pull from lower-priority buffers, to gather stock centrally.
- **Road tunnels.** Like underground belts for your roads: freighters drive in at one end and come out at the other, under whatever stands between.
- **Circuit control built in.** Depots send their stock, their request and their freighters present and wanted on their wires, with signals of their own. Switch provider, request, buffer and storage depots on or off with a circuit condition that reads the network or just the depot's own contents. The **road network monitor** reads what a whole road network holds, or what its request depots still need.
- **See your whole network.** The **Freighter network** button on the shortcut bar shows your freighters and depots, and every item and fluid: what your depots hold, how many request it, and what is still needed. With Space Age, pick a planet or platform.
- **Robots welcome, if you want them.** Tick a box to let logistic robots use providers as passive provider chests and buffers as buffer chests. Storage depots can supply robots and accept their surplus through the same four filters their freighters use.
- **Losses replace themselves.** A request depot that loses a freighter asks construction robots for a new one.
- **Blueprint everything.** Copy and paste and blueprints keep requests, priorities, circuit conditions and freighter counts, and construction robots bring the trucks.

---

## The depots

Every depot is 3×3, can face any direction, and has a worn "no parking: loading zone" marking where freighters load. On ordinary ground a depot lays road under that marking. On space platforms, pave the marked tile yourself.

[![All seven depots on the road, item depots on the left, liquid depots and the fuel depot on the right](images/depots-on-road.jpg)](gallery/01-depots-on-road.png)

*Top row turned north, bottom row facing south with their loading zone markings. Click for full size.*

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

---

## Up and running in five steps

1. **Research Freight system** (after Engine, with red and green science).
2. **Lay road.** Freighters drive only on road, which you craft like stone path.
3. **Place a provider depot** and fill it with goods.
4. **Place a request depot**, open it, choose an item and how many to keep in stock, and put freighters in its freighter slot.
5. **Place a fuel depot** on the road and load it with coal or any other fuel.

That's it. Freighters set off, load up and bring the goods home. A status light on each request depot shows at a glance whether anything is wrong, and hovering it tells you what. The **[player guide](../docs/guide.md)** covers everything else.

---

## Recipes

Every recipe uses things you can already make when its research finishes. Click a sheet for full size.

**Item and fuel depots** (Freight system)

[![Factoriopedia recipes for the provider, request, buffer and fuel depots](images/recipes-depots.jpg)](images/recipes-depots.jpg)

The Storage depot takes one steel chest, one transport belt, six iron gears, four electronic circuits and four stone bricks.

**Freighter, road and road network monitor** (Freight system; the monitor has its own research)

[![Factoriopedia recipes for the Quinityn freighter, its Space Age carbon version, road and the road network monitor](images/recipes-freighter-road-monitor.jpg)](images/recipes-freighter-road-monitor.jpg)

**Road tunnels** (Road tunnels research): 20 stone brick, 10 steel plate and 10 iron gear wheels make a pair.

The 5 coal in a freighter is its first full tank. With **Space Age**, you can make freighters with 10 carbon instead, for planets without coal. Road is cheap slag: 5 stone and 5 iron ore make 10 tiles. It stacks to 250, and a Space Age rocket carries two stacks of it; both are startup settings.

**Maglev freight** (Space Age)

Use an assembling machine on a platform. Send up missing components by rocket.

| Product | Ingredients | Time |
| --- | --- | --- |
| 10 magnetic road tiles | 20 steel plates, 60 copper cables, 5 advanced circuits, 5 batteries | 10 s |
| 1 Vortizer freighter | 20 low density structures, 10 electric engine units, 10 processing units, 20 batteries, 50 copper cables, 10 carbon | 30 s |

Connect the depot loading zones with magnetic road over platform foundation. A single lane works. Wider roads share a striped perimeter. Stock the hub with Vortizer freighters and request them from the receiving depot. They carry items and fluids and use the usual Fuel depots and upgrades. Ordinary roads and tunnels cannot bridge a magnetic route.

**Liquid depots** (Liquid freight)

[![Factoriopedia recipes for the liquid provider, liquid request and liquid buffer depots](images/recipes-liquid-depots.jpg)](images/recipes-liquid-depots.jpg)

---

## Research

| Technology | Requires | Cost | Gives you |
| --- | --- | --- | --- |
| **Freight system** | Engine | 200 × red and green, 30 s | Provider, request, buffer, storage and fuel depots, the freighter and road |
| **Liquid freight** | Freight system, Fluid handling | 200 × red and green, 30 s | The three liquid depots |
| **Road network monitor** | Freight system, Circuit network | 500 × red and green, 30 s | The road network monitor |
| **Road tunnels** | Freight system, Logistics | 300 × red and green, 30 s | Road tunnels |
| **Maglev freight** (Space Age) | Freight system, Space platform, Electric engine, Space science pack | 200 × red, green, blue and space, 30 s | Magnetic road and the Vortizer freighter |
| **Freighter speed** 1–4, then infinite | Freight system | From 200 × red and green | +20% freighter speed per level, freighters already on the road included |
| **Freighter item capacity** 1–10 | Freight system | From 200 × red and green | +1 stack per trip per level |
| **Freighter fluid capacity** 1–10 | Liquid freight | From 200 × red and green | +375 fluid per trip per level |

Upgrade levels add science packs as they climb, from red and green up to utility. The infinite speed levels take every pack through space science, and each costs twice the last.

---

## Circuit signals

Wire any depot and it sends what it holds, as a chest or tank does. Request, buffer and storage depots also send signals of their own, as the table shows. Find them in any signal picker, in the **Signals** tab, in the row right under **Everything**, **Anything** and **Each**:

| Signal | Its icon | Sent by | The amount |
| --- | --- | --- | --- |
| **Depot requested amount** | ![Depot requested amount: the request depot icon with a blue "i"](images/signal-requested.png) | Request and buffer depots, item and liquid | The amount the depot asks for |
| **Freighters present** | ![Freighters present: the freighter icon with a green check mark](images/signal-freighters.png) | Request, buffer and storage depots | Freighters in its slot plus those out on trips |
| **Freighters wanted** | ![Freighters wanted: the freighter icon with a plus](images/signal-freighters-wanted.png) | Request, buffer and storage depots | How many it is being brought up to by robots, or else the freighters present |

They look like the depot and the freighter with a small mark in the corner. They're not the game's own check mark, plus or info signals, so they never mix with your other wiring. The request is never added to the item's own signal: a depot holding 50 wood with a request for 125 sends 50 wood and a **Depot requested amount** of 125, even with no wood at all. A depot's panel lists what it sends under **Also sends**.

Some uses:

- **Feed a depot only while it's short.** Wire an inserter to the request depot with *wood < Depot requested amount*: it loads wood until the chest holds the request, then stops.
- **Spot a depot missing freighters.** Light a lamp with *Freighters present < Freighters wanted* while robots are still bringing trucks or replacing lost ones.
- **Watch a whole fleet.** Several depots on one wire add up, so a combinator reading **Freighters present** from all of them counts every truck on that wire.

Fuel depots also send the liquid fuel in their tank, and liquid depots send their own tank, never their whole pipe segment, plus, while **Use freighter storage** is ticked, the fluid parked in their freighters. The [player guide](../docs/guide.md#circuit-network) has the details.

---

## Fuel that works like fuel

- A new freighter comes with a full tank: 20 MJ for a normal freighter, about 2,000 tiles of driving. With Quality, a better freighter's tank holds more.
- Before every leg of a trip (setting off from home, leaving the provider, or heading for a new provider after a reroute) a freighter checks its tank against that leg's road distance, plus 25% to spare and a 10% reserve.
- If it's short, it **re-routes to the fuel depot nearest by road** from where it stands, fills up, then carries on to where it was going, cargo and all.
- Freighters that can't reach a provider on what they have wait at home until there is fuel to get, rather than queueing at an empty fuel depot. The request depot's light tells you why.
- A freighter that runs dry anyway crawls on at a tenth of its speed, so it's never stranded.
- Fuel in other depots is ordinary cargo: freighters deliver it like anything else and never burn it.
- Hover a freighter to see its fuel. Tank size and use per tile are map settings, and setting the use to 0 turns fuel off.
- Piped in something that doesn't burn? The fuel depot's window says so, with a button to flush it.

**Where you put fuel depots matters.** A freighter low on fuel goes to the nearest fuel depot by road, however far away that is, before it finishes its delivery. If your only fuel depot is on the other side of the factory, every freighter that runs low drives all the way over there, then all the way to where it was going, and its delivery waits the whole time. Put fuel depots along the routes your freighters already drive, near busy provider and request depots, and add more as your road network grows. A detour of a few tiles costs almost nothing. One across the map ties up freighters, and on a large network a freighter can even run dry on the way and crawl the rest at a tenth of its speed.

[![A fuel depot's window warning that the water piped into it doesn't burn, with a flush button](images/fuel-depot-flush.jpg)](gallery/09-fuel-depot-flush.png)

---

## Compatibility

- Freighters can use plain and marked asphalt as part of the road network when the optional Asphalt Roads Patched mod is installed. [Asphalt Roads Patched](https://mods.factorio.com/mod/AsphaltRoadsPatched)
- **Space Age** adds the carbon recipe for the Quinityn. **Enable Vortizer freighters** is on by default. **Allow Vortizer freighters on planets** is off by default. Enable it to send the finished items down from a platform and use them on planets. Both recipes always require a platform. **Road stack size** sets the stack size for both ordinary and magnetic roads (250 tiles by default).
- **[Blueprint Sandboxes](https://mods.factorio.com/mod/blueprint-sandboxes)** supports both fleets in personal and force labs. With Space Age and maglev enabled, use platform foundation and magnetic roads to test Vortizer freighters even when planetary use is off.
- **Quality:** optional. Requests can name a quality, compare qualities or take any quality, whatever the quality of the depots and freighters carrying them. Better freighters carry more, drive faster and hold more fuel; better depots hold more. Changing a depot's quality keeps its settings and freighters; its request stays within what the new depot holds.
- **[Mining Drones](https://mods.factorio.com/mod/Mining_Drones)**, **[Mining Drones 2 Remastered](https://mods.factorio.com/mod/Mining_Drones_Remastered)** and **[Mining Drones Mod](https://mods.factorio.com/mod/Mining_Drones_Mod)**: every mining depot becomes a provider depot for whatever its drones mine.
- **[Milestones](https://mods.factorio.com/mod/Milestones):** tracks your first freighter, 100 freighters and 1,000 road, whichever preset you use.

  ![Milestones announcing it added milestones from Jat'z Distribution](images/milestones.png)
- **Overhaul mods:** cargo colors come from game data, not a fixed list, so most items from overhauls such as Bob's and Angel's get a color too. Mods can also declare their items' colors themselves (see below).
- **Not compatible** with Transport Drones or its forks, since they do the same job. Factorio won't let you enable them together.

**For mod authors: cargo colors.** Factorio items have no color, so freighters work their cargo's color out from game data. A by-product no recipe makes, or an item made from many different materials, can come out the plain slate blue or the wrong color. Declare your items' colors instead, in your `data.lua` or `data-updates.lua`. No dependency on Jat'z Distribution is needed:

```lua
data:extend({ {
  type = "mod-data", name = "my-mod-item-colors", data_type = "item-colors",
  data = { items = { ["my-slag"] = { r = 0.55, g = 0.36, b = 0.17 } } },
} })
```

A declared color comes before every other rule, and items made from it follow it. Colors are ordinary Factorio colors (0 to 1, or 0 to 255). When several mods name the same item, the first prototype by name wins. Fluids keep their `base_color`. [More details](../README.md#for-mod-authors-cargo-colors).

---

## Requirements

- Factorio **2.1** (tested on 2.1.24). Only the base game is needed.

**Before you play**

- This is an **early release**. Balance may still change between versions, so **read the [changelog](https://mods.factorio.com/mod/jatz-distribution/changelog) before updating** and back up your saves.
- Bug reports and feedback are welcome on [GitHub](https://github.com/jatmn/jatz-distribution/issues) or in the Discussion tab.

---

## Credits

- **Gameplay:** inspired by [Transport Drones](https://mods.factorio.com/mod/Transport_Drones) by Klonan.
- **Visual style:** inspired by the Yuoki Industries family of mods. The freighter and depots are original models built in Blender for this mod.
- **Road item icon and monitor badge:** from [Yuoki Industries - Railways](https://github.com/jatmn/Yuoki-Railways-Factorio-2.0), © YuokiTani and others, used under [CC BY-NC-SA 4.0](https://creativecommons.org/licenses/by-nc-sa/4.0/).
- Made by **jatmn**. Enjoying it? [Support jatmn on Ko-fi](https://ko-fi.com/jatmn).
- Licensed under the **[GNU LGPL v3.0](../COPYING.LESSER)**, the same licence as Transport Drones, except for the road artwork. See [NOTICE](../NOTICE) for every attribution.

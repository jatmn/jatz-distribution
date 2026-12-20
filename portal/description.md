[![The eight-wheel Quinityn on the left and the wheel-free Vortizer with its exposed copper coil on the right](images/freighters.png)](images/freighters.png)

**Heavy freighters. Your roads. A factory that supplies itself.**

Build depots where goods are made and where they're needed, then connect them by road. Armored **Quinityn freighters** haul cargo on eight wheels. With **Space Age**, **Vortizer freighters** glide along magnetic roads on space platforms. Both fleets share speed, item capacity and fluid capacity research.

Jat'z Distribution is a road logistics system for **Factorio 2.1**, inspired by Klonan's [Transport Drones](https://mods.factorio.com/mod/Transport_Drones) and rebuilt around big trucks, big loads and big factories.

- **Request** an item or fluid at a depot, and freighters fetch it from the provider that's nearest **by road**.
- **Haul** two stacks of items or 750 fluid a trip from the start, and up to 12 stacks or 4,500 fluid with research.
- **Fuel** your fleet with any fuel item or burnable fluid. Freighters top up at fuel depots on their own.
- **Scale** to hundreds of depots and thousands of freighters, with the work spread evenly over every second.
- **Run over** biters that get in the way of a ground delivery.

**Building in orbit?** [Set up your first Vortizer delivery](../docs/guide.md#space-platform-freight) with three depots and one batch of magnetic road.

[![Quinityn freighters collecting cargo from provider depots in game](images/jatz-distribution-in-game.gif)](images/jatz-distribution-in-game.gif)

*Watch the Quinityns choose a provider in this 87-second recording. The provider on the left looks closer, but its road winds a long way round. The freighters take the shorter road. Click for full size.*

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
- **Road tunnels** take Quinityns under buildings and cliffs. Vortizers need continuous magnetic road.
- **Circuit control built in.** Depots send their stock, their request and their freighters present and wanted on their wires, with signals of their own. Switch provider, request, buffer and storage depots on or off with a circuit condition that reads the network or just the depot's own contents. The **road network monitor** reads what a whole road network holds, or what its request depots still need.
- **See your whole network.** The **Freighter network** button on the shortcut bar shows your freighters and depots, and every item and fluid: what your depots hold, how many request it, and what is still needed. With Space Age, pick a planet or platform.
- **Robots welcome, if you want them.** Tick a box to let logistic robots use providers as passive provider chests and buffers as buffer chests. Storage depots can supply robots and accept their surplus through the same four filters their freighters use.
- **Replace lost freighters.** Depots order replacements from construction robots on the ground or the hub on a platform. Keep a spare Vortizer in the hub in case an asteroid hits.
- **Blueprint everything.** Copy and paste and blueprints keep requests, priorities, circuit conditions and freighter counts. The new depot orders the right vehicle for its route.

---

## The depots

Both fleets use the same 3×3 depots. Turn the loading zone sign toward the road. A ground depot lays ordinary road under its sign if needed. On a platform, pave the sign yourself with magnetic road.

[![Seven depots on ordinary road, item depots on the left, liquid depots and the fuel depot on the right](images/depots-on-road.jpg)](gallery/01-depots-on-road.png)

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

---

## Up and running in five steps

Start on the ground with the **Quinityn freighter**. The base game has everything you need.

1. **Research Freight system** (after Engine, with red and green science).
2. **Lay ordinary road.** Five stone and five iron ore make ten tiles.
3. **Place a provider depot** and fill it with goods.
4. **Place a request depot**, choose an item and how many to keep in stock, then put a Quinityn in its **Freighters** slot.
5. **Place a fuel depot** beside the same road, with its sign on the pavement. Load it with coal or any other fuel.

The Quinityn sets off, loads up and brings the goods home. If a delivery stalls, hover over the status light at the request depot. See the [player guide](../docs/guide.md#the-status-light) for each light's meaning.

---

## Your first Vortizer delivery

With **Space Age**, research **Maglev freight** after Freight system, Space platform, Electric engine and Space science pack. Ship any missing parts up by rocket. Use an assembling machine **on the platform** to make a Vortizer and ten magnetic road tiles.

[![Diagram of a ten-tile magnetic road with the provider on tile 1, fuel depot on tile 5 and request depot on tile 10](images/platform-route.jpg)](images/platform-route.jpg)

1. **Pave the loading zones.** Lay ten magnetic tiles in a row over platform foundation. Face the three depots toward the road as shown, with their signs on tiles 1, 5 and 10.
2. **Stock the depots.** Feed 100 iron plates into the red provider and 10 carbon into the amber fuel depot. Put the Vortizer in the platform hub.
3. **Order one Vortizer.** In remote view, open the blue request depot. Hover over the **Freighters** slot, press **Q** to pick up the ghost and **right-click** the slot once. Left-clicking with the ghost orders enough to fill the slot.
4. **Request 100 iron plates** at the blue depot. The Vortizer collects the plates, unloads them and parks there until the next request.

For fluids, connect liquid depots to the same magnetic road. Keep every loading zone paved, including the fuel depot's. Ordinary road, asphalt and tunnels can't connect two magnetic lanes.

[![A Vortizer on a wide magnetic road with recessed copper coils and striped outer edges at night](gallery/01b-magnetic-road.jpg)](../assets/maglev/masters/night.png)

*Night render of a magnetic junction. One tile is wide enough for a Vortizer. On wider roads the caution stripes follow the outside edge.*

---

## Recipes

Every recipe uses things you can already make when its research finishes. Click a sheet for full size.

**Item and fuel depots** (Freight system)

[![Factoriopedia recipes for the provider, request, buffer and fuel depots](images/recipes-depots.jpg)](images/recipes-depots.jpg)

The Storage depot takes one steel chest, one transport belt, six iron gears, four electronic circuits and four stone bricks.

**Quinityn freighter and ordinary road** (Freight system) and **road network monitor** (separate research)

[![Factoriopedia recipes for the Quinityn freighter, its Space Age carbon version, road and the road network monitor](images/recipes-freighter-road-monitor.jpg)](images/recipes-freighter-road-monitor.jpg)

The 5 coal in a Quinityn fills its first tank. With **Space Age**, the alternative recipe uses 10 carbon for planets without coal. Both recipes make the same eight-wheel Quinityn.

After researching **Road tunnels**, use 20 stone bricks, 10 steel plates and 10 iron gear wheels to make a pair of portals for your Quinityns.

**Maglev freight** (Space Age, platform assembly only)

> Originally designed for cargo handling aboard the merchant vessel Vortizer. Rated for continuous industrial service. Passenger evacuation is excluded under the terms of your contract.

| Product | Ingredients | Time |
| --- | --- | --- |
| 10 magnetic road tiles | 20 steel plates, 60 copper cables, 5 advanced circuits, 5 batteries | 10 s |
| 1 Vortizer freighter | 20 low density structures, 10 electric engine units, 10 processing units, 20 batteries, 50 copper cables, 10 carbon | 30 s |

[![Daylight view of the Vortizer's exposed copper winding, open frame and three cargo bays](gallery/01a-vortizer.jpg)](../assets/maglev/masters/day.png)

*Vortizer freighter, daylight render. The induction rails under the cab and cargo frame replace the Quinityn's wheels.*

**Liquid depots** (Liquid freight)

[![Factoriopedia recipes for the liquid provider, liquid request and liquid buffer depots](images/recipes-liquid-depots.jpg)](images/recipes-liquid-depots.jpg)

---

## Research

| Technology | Requires | Cost | Gives you |
| --- | --- | --- | --- |
| **Freight system** | Engine | 200 × red and green, 30 s | Provider, request, buffer, storage and fuel depots, the Quinityn and ordinary road |
| **Liquid freight** | Freight system, Fluid handling | 200 × red and green, 30 s | The three liquid depots |
| **Road network monitor** | Freight system, Circuit network | 500 × red and green, 30 s | The road network monitor |
| **Road tunnels** | Freight system, Logistics | 300 × red and green, 30 s | Road tunnels |
| **Maglev freight** (Space Age) | Freight system, Space platform, Electric engine, Space science pack | 200 × red, green, blue and space, 30 s | Magnetic road and the Vortizer freighter |
| **Freighter speed** 1–4, then infinite | Freight system | From 200 × red and green | +20% freighter speed per level, freighters already on the road included |
| **Freighter item capacity** 1–10 | Freight system | From 200 × red and green | +1 stack per trip per level |
| **Freighter fluid capacity** 1–10 | Liquid freight | From 200 × red and green | +375 fluid per trip per level |

**Both fleets share all three upgrades.** Look for both freighters on the upgrade icons. Your first Vortizer inherits every level already researched. Speed changes even during a trip. Extra item and fluid capacity applies from the next trip.

Upgrade levels add science packs as they climb, from red and green up to utility. The infinite speed levels take every pack through space science, and each costs twice the last.

---

## Circuit signals

Wire any depot and it sends what it holds, as a chest or tank does. Request, buffer and storage depots also send signals of their own, as the table shows. Find them in any signal picker, in the **Signals** tab, in the row right under **Everything**, **Anything** and **Each**:

| Signal | Its icon | Sent by | The amount |
| --- | --- | --- | --- |
| **Depot requested amount** | ![Depot requested amount: the request depot icon with a blue "i"](images/signal-requested.png) | Request and buffer depots, item and liquid | The amount the depot asks for |
| **Freighters present** | ![Freighters present: the freighter icon with a green check mark](images/signal-freighters.png) | Request, buffer and storage depots | Freighters in its slot plus those out on trips |
| **Freighters wanted** | ![Freighters wanted: the freighter icon with a plus](images/signal-freighters-wanted.png) | Request, buffer and storage depots | Target fleet size including outstanding orders, otherwise the freighters present |

They look like the depot and the freighter with a small mark in the corner. They're not the game's own check mark, plus or info signals, so they never mix with your other wiring. The request is never added to the item's own signal: a depot holding 50 wood with a request for 125 sends 50 wood and a **Depot requested amount** of 125, even with no wood at all. A depot's panel lists what it sends under **Also sends**.

Some uses:

- **Feed a depot only while it's short.** Wire an inserter to the request depot with *wood < Depot requested amount*: it loads wood until the chest holds the request, then stops.
- **Spot a depot missing freighters.** Light a lamp with *Freighters present < Freighters wanted* while the depot waits for a delivery or replacement.
- **Count both fleets.** Wire depots together to add up **Freighters present** across Quinityns and Vortizers. Each road network monitor follows just the connected road of its own type.

Fuel depots also send the liquid fuel in their tank, and liquid depots send their own tank, never their whole pipe segment, plus, while **Use freighter storage** is ticked, the fluid parked in their freighters. The [player guide](../docs/guide.md#circuit-network) has the details.

---

## Fuel that works like fuel

Vortizers burn fuel too. Give each magnetic network a fuel depot of its own. Try carbon from asteroid processing to save rocket space.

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

- **[Asphalt Roads Patched](https://mods.factorio.com/mod/AsphaltRoadsPatched)** lets Quinityns use plain and marked asphalt alongside ordinary road.
- **Space Age** adds two switches under **Settings → Mod settings → Startup**.
  - **Enable Vortizer freighters** is on by default. Back up your save before turning it off. Disabling it removes magnetic roads, items and vehicles.
  - **Allow Vortizer freighters on planets** is off by default. Turn it on to use magnetic roads and Vortizers on planets. Both recipes still require a platform. Ship the finished items down and pave the loading zones. Empty a depot's existing fleet before switching road types.
- **Road stack size** applies to both ordinary and magnetic roads. The default is 250 tiles per stack. **Road rocket capacity (stacks)** applies only to ordinary road and defaults to two stacks.
- **[Blueprint Sandboxes](https://mods.factorio.com/mod/blueprint-sandboxes)** supports both fleets in personal and force labs. With Space Age and maglev enabled, use platform foundation and magnetic roads to test Vortizer freighters even when planetary use is off.
- **Quality:** optional. Requests can name a quality, compare qualities or take any quality, whatever the quality of the depots and freighters carrying them. Better freighters carry more, drive faster and hold more fuel; better depots hold more. Changing a depot's quality keeps its settings and freighters; its request stays within what the new depot holds.
- **[Mining Drones](https://mods.factorio.com/mod/Mining_Drones)**, **[Mining Drones 2 Remastered](https://mods.factorio.com/mod/Mining_Drones_Remastered)** and **[Mining Drones Mod](https://mods.factorio.com/mod/Mining_Drones_Mod)**: every mining depot becomes a provider depot for whatever its drones mine.
- **[Milestones](https://mods.factorio.com/mod/Milestones)** tracks your first Quinityn, 100 Quinityns and 1,000 ordinary road tiles, whichever preset you use.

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

- Factorio **2.1** (tested on 2.1.25). The Quinityn works with the base game. The Vortizer and magnetic roads require Space Age.

**Before you play**

- This is an **early release**. Balance may still change between versions, so **read the [changelog](https://mods.factorio.com/mod/jatz-distribution/changelog) before updating** and back up your saves.
- Bug reports and feedback are welcome on [GitHub](https://github.com/jatmn/jatz-distribution/issues) or in the Discussion tab.

---

## Credits

- **Gameplay:** inspired by [Transport Drones](https://mods.factorio.com/mod/Transport_Drones) by Klonan.
- **Visual style** draws on the Yuoki Industries family of mods. Both freighters and the depots are original models built in Blender for this mod.
- **Ordinary road item icon and monitor badge** from [Yuoki Industries - Railways](https://github.com/jatmn/Yuoki-Railways-Factorio-2.0), © YuokiTani and others, used under [CC BY-NC-SA 4.0](https://creativecommons.org/licenses/by-nc-sa/4.0/).
- Made by **jatmn**. Enjoying it? [Support jatmn on Ko-fi](https://ko-fi.com/jatmn).
- Licensed under the **[GNU LGPL v3.0](../COPYING.LESSER)**, the same licence as Transport Drones, except for the original slag path artwork. See [NOTICE](../NOTICE) for every attribution.

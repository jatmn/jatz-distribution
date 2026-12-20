# Player guide

Start with [a Quinityn delivery on the ground](../README.md#up-and-running-in-five-steps) or [a Vortizer delivery on a space platform](#space-platform-freight). Both fleets use the same depots, fuel and upgrades. Each needs its own roads.

- [Research](#research)
- [Roads](#roads)
- [Space platform freight](#space-platform-freight)
- [Road tunnels](#road-tunnels)
- [Setting up a delivery](#setting-up-a-delivery)
- [The freighter slot](#the-freighter-slot)
- [How freighters choose where to go](#how-freighters-choose-where-to-go)
- [Fuel](#fuel)
- [The status light](#the-status-light)
- [When roads or depots change](#when-roads-or-depots-change)
- [Buffer depots](#buffer-depots)
- [Storage depots](#storage-depots)
- [Priority](#priority)
- [Logistic robots](#logistic-robots)
- [Liquid depots](#liquid-depots)
- [Quality](#quality)
- [Mining Drones](#mining-drones)
- [Freighter network window](#freighter-network-window)
- [Circuit network](#circuit-network)
- [Milestones](#milestones)
- [Copy, paste and blueprints](#copy-paste-and-blueprints)
- [The release date](#the-release-date)
- [Good to know](#good-to-know)

## Research

Research **Freight system** (after Engine, with red and green science) to unlock the provider, request, buffer, storage and fuel depots, the Quinityn and ordinary road. **Liquid freight** (after Freight system and Fluid handling) adds the liquid depots. **Road network monitor** (after Freight system and Circuit network) unlocks the [road network monitor](#road-network-monitor). In a game started before research came to the mod, these three are already researched. **Road tunnels** (after Freight system and Logistics) unlocks [road tunnels](#road-tunnels).

Space Age adds [Maglev freight](#space-platform-freight). Each of its 200 research units takes 30 seconds and one automation, logistic, chemical and space science pack. When Vortizers are enabled, look for both vehicles on the upgrade icons and in the Bonuses window. Your first Vortizer benefits from every level you've already researched for the Quinityn.

- **Freighter speed:** each level makes delivering freighters 20% faster, those already on the road included. After four levels it goes on forever, each level costing twice the last.
- **Freighter item capacity:** each of ten levels adds one stack of items (two to start with, twelve at the last).
- **Freighter fluid capacity:** after Liquid freight, each of ten levels adds 375 fluid (750 to start with, 4,500 at the last).

A freighter already out keeps the load size it set off with. A **Freighters** panel beside the game's Bonuses window lists these bonuses.

## Roads

**Quinityn freighters** drive on ordinary road. Craft and place it like stone path. You run 50% faster on it. With Space Age, a rocket carries two stacks of ordinary road by default (500 tiles). For Vortizers, use [magnetic road](#space-platform-freight).

- Look for dark, patched pavement edged with crushed stone. The stones overlap nearby concrete but add no driving space. One tile is wide enough for a freighter.
- A depot lays a road tile under its loading zone sign when the tile needs road, except on space platforms. Road that ends one tile away connects. Removing the depot puts back the ground that was there, unless you laid your own tile over it.
- Only belts, pipes and train tracks can be built on Jat'z road. Nothing else can, not even depots (only their loading zone sits on road), and road can't be laid under buildings.
- Road can't be laid through cliffs: use [road tunnels](#road-tunnels).
- On the map and minimap, road shows light green and freighters violet.

With [Asphalt Roads Patched](https://mods.factorio.com/mod/AsphaltRoadsPatched) installed, Quinityns can drive on plain and marked asphalt. These tiles connect to Jat'z roads and work at loading zones, tunnel mouths, and beside road network monitors. Asphalt keeps its own building placement rules. A wall across an asphalt lane blocks freighter traffic until the lane is clear or another route is available.

## Space platform freight

> Originally designed for cargo handling aboard the merchant vessel Vortizer. Rated for continuous industrial service. Passenger evacuation is excluded under the terms of your contract.

With Space Age enabled, research **Maglev freight** after Freight system, Space platform, Electric engine and Space science pack. Set up assembling machines aboard the platform. Send up any missing components by rocket. Even if you allow Vortizers on planets, both recipes require a platform. The carbon alternative to the Quinityn recipe still makes a wheeled Quinityn.

| Product | Ingredients | Time |
| --- | --- | --- |
| 10 magnetic road tiles | 20 steel plates, 60 copper cables, 5 advanced circuits, 5 batteries | 10 s |
| 1 Vortizer freighter | 20 low density structures, 10 electric engine units, 10 processing units, 20 batteries, 50 copper cables, 10 carbon | 30 s |

### Move 100 iron plates with one Vortizer

![Diagram of the provider, fuel and request loading zones on tiles 1, 5 and 10 of a straight magnetic road](../portal/images/platform-route.jpg)

1. **Build the lane.** Lay one batch of ten magnetic road tiles in a row on platform foundation. Leave room for the three 3×3 depots above the lane. Place the red provider, amber fuel and blue request depots so their loading zone signs sit on tiles 1, 5 and 10 respectively. A sign beside the lane still needs its own magnetic tile.
2. **Stock the route.** Use inserters to feed the provider 100 iron plates and the fuel depot 10 carbon. A new Vortizer starts with a full tank. It will stop at the fuel depot on its own when it needs more.
3. **Order one vehicle.** Put the Vortizer in the platform hub. In remote view, open the blue request depot, hover over its **Freighters** slot and press **Q**. With the Vortizer ghost on your cursor, **right-click the slot once**. Left-clicking with a ghost orders enough to fill the slot, up to 100 vehicles.
4. **Set the request** to 100 iron plates. The Vortizer heads to the provider, collects the plates and parks at the blue depot after unloading. Take plates out of the depot to send it back for more once the provider restocks.

**Parked but going nowhere?** A platform hub can supply the vehicle before the road is built. Check the marked tile at each end and follow the copper coils all the way between them. Bare foundation, ordinary roads, asphalt and tunnels interrupt the route. Hover over the [status light](#the-status-light) to check the request.

A single tile is wide enough. Wider runs share a striped outside edge. Mining a magnetic tile uncovers the foundation. For fluids, use [liquid depots](#liquid-depots) on the same magnetic road. An asteroid can destroy a Vortizer and its cargo. Keep a spare in the hub so the depot can replace the vehicle.

### Startup settings

Under **Settings → Mod settings → Startup**, look for the two switches with the Vortizer icon when Space Age is active.

- **Enable Vortizer freighters** starts on. Back up your save before turning it off because it removes magnetic roads, items and vehicles.
- **Allow Vortizer freighters on planets** starts off. Turn it on to ship the finished items down and use them on planets. Switching it off again stops planetary deliveries. You can still remove parked vehicles and mine the roads.

**Seeing a Quinityn at a planetary depot?** The road under the loading zone selects the vehicle for an empty fleet. A depot keeps its fleet type while it has parked vehicles or trips in progress. Let them return and take them out before changing the road. Orders for an empty fleet switch to the new type and keep their quality.

**Road stack size** shows both road icons in Space Age. It sets how many ordinary or magnetic road tiles fit in one slot, with a default of 250. **Road rocket capacity (stacks)** applies only to ordinary road.

### Testing in a sandbox

In a [Blueprint Sandboxes](https://mods.factorio.com/mod/blueprint-sandboxes) lab, put platform foundation under the marked loading zone. An empty depot shows the Vortizer there. Lay magnetic road over the foundation to run deliveries. Click the slot with a Vortizer in hand to park it, or press **Q** over the slot to pick up the matching freighter or its ghost. Ordinary roads in the same lab still use the Quinityn. You can leave planetary use off.

## Road tunnels

Quinityns can drive under buildings and cliffs using road tunnels. Tunnels work like underground belts. Vortizers need a continuous magnetic surface to travel.

- A road tunnel is one tile wide and two deep. Build one at the end of a road, its mouth to the road: the tile in front of it must be road. Build a second one facing it, up to 18 tiles away, at the end of the other road. Each craft makes two.
- Whatever stands between the two ends doesn't matter: buildings, belts, water, cliffs.
- A freighter drives into a tunnel's mouth, disappears, and comes out of the other end after as long as driving that far takes. It can go through several tunnels on one trip.
- A tunnel counts like any other road, with no penalty, both for the way a freighter takes and for which provider or fuel depot is nearest. A freighter may pause a moment before setting off on a new way while the game measures it.
- A freighter that is on fire, or splashed with acid or slowed, waits at the mouth until that wears off. One already under ground always comes out, even if you remove a tunnel meanwhile.

## Setting up a delivery

Look for the round hatch on item depots. Red marks a provider, blue a request depot, green a buffer and yellow a storage depot. Liquid depots have a handwheel on top of the tank. The Fuel depot pairs a small tank with a fan over the fuel hopper.

1. Lay road between a provider depot's loading zone and a request depot's.
2. Open the request depot and choose an item and an amount to keep in stock. A request can't be more than fills every slot of the depot (with the default 48 slots, 4,800 of an item that stacks to 100). The amount field removes leading zeros when you press Enter or pause typing. Choosing an item without typing an amount requests one stack (**Default item request (stacks)** under **Settings → Mod settings → Startup**); a fluid starts at 1,000 (**Default fluid request**). Changing these doesn't change requests already set.
3. Put the matching vehicle in the [freighter slot](#the-freighter-slot) or order it from the platform hub.

Within a second, a freighter sets off for a provider depot that has the item. It stops for about a second to load what the request depot still needs and has room for, up to two stacks (more with item capacity research), then drives back, unloads and parks in the slot again. If one freighter or one provider isn't enough, the depot sends more, usually one a second, each to the next provider that still has some.

If the depot fills up while a freighter is on the road, it unloads what fits and waits at the loading zone. It tries again every second. The depot sends no new pickups until all waiting freighters have unloaded.

Look at the three cargo bays behind the cab to spot a loaded freighter. The lids and side doors are light grey when empty and take on the cargo's color when loaded, such as blue for water, orange for copper or yellow for sulfur. Cargo without an obvious color keeps the truck's slate blue.

### Full loads only

Tick **Full loads only** on a request or buffer depot (item or liquid) to keep freighters from driving out for a handful of items: they set off only when they can come back full: a depot they fetch from has a whole load to give (two stacks of the item, or 750 of a fluid, more with capacity research), and the requesting depot has room for one. A request smaller than one load is fetched whole. Providers holding less than a load are passed by, even when nearer. The check is made when a freighter sets off; if the stock changes while it is on its way, it still brings back what fits rather than come home empty. It's off by default. **Full loads only by default** under **Settings → Mod settings → Startup** ticks it on new depots; depots already built keep their own.

### Minimum items per load

Use the slider or type a whole number on an item request or buffer depot. The freighter sets off when a source has that many items available, the freighter can carry them, and the depot needs and has room for them. It can bring more when stock, capacity and demand allow. If it takes 45 items on a request for 60 with a minimum of 30, the remaining 15 wait until the depot needs 30 again.

The slider covers one load of the selected item. You can type a higher amount to wait for a larger freighter or higher capacity. If the minimum controls are greyed out, untick **Full loads only**. A positive minimum keeps both inputs editable and greys out the checkbox, even if the box is ticked. Set the minimum to 0 or press Enter in the empty field to restore the checkbox's previous setting.

### Trash unrequested

Tick **Trash unrequested** on an item request or buffer depot to offer items it doesn't ask for. This includes leftover items after a request changes and items added by players or inserters. Items matching the current request and its quality filter stay in the depot, including stock above the requested amount. With an empty request or an amount of zero, every item in the chest is eligible. The checkbox is off by default. [Storage depots](#storage-depots) send freighters to collect it.

### Use freighter storage

Tick **Use freighter storage** on a liquid request or buffer depot to count its freighters as storage: 50 freighters carrying 2,625 each hold 131,250, so with a 25,000 tank they add 106,250. Adding or losing freighters, or researching fluid capacity, changes it, and the request you typed follows the limit. Fluid in the parked freighters is shown under the checkbox and goes into the tank as soon as there is room, even after you untick it. If you change the request to another fluid, the freighters keep the old fluid until you ask for it again. Fluid the freighters hold is lost if the depot is removed. It's off by default.

With freighter storage on, a liquid request or buffer depot looks for the next load as soon as a freighter sets off. It can send the whole fleet if there is enough unreserved supply and room for the deliveries. Each trip still pauses to load and unload.

## The freighter slot

Each request, buffer and storage depot holds up to **100 freighters** in its freighter slot. The icon shows which vehicle the depot accepts. Hover over the slot and press **Q** to pick up that vehicle or its ghost.

| To… | Do this |
| --- | --- |
| Insert by hand | Click the slot with the matching vehicle to put in the held stack. Right-click to put in one. |
| Fill the slot of a request or buffer depot | Ctrl+click freighters in your inventory while the depot is open, or ctrl+click the depot. Any that don't fit stay with you. Freighters put in the depot's chest move to the slot too, as does one dropped in with Z, before an inserter can take it. |
| Order vehicles | With a matching ghost, right-click the slot for one or left-click to fill it. Construction robots deliver them on the ground. On a platform, the hub supplies them. |
| Cancel or remove remotely | In remote view with an empty cursor, left-click to cancel incoming orders. Right-click to request removal and right-click again to cancel removal. |
| Get parked freighters back in person | Click the slot with an empty hand to take up to a stack or Shift-click to move parked freighters into your inventory. |

To fill a storage depot's fleet by hand, put the freighter item directly in its freighter slot. Freighters in the main chest are stored cargo.

The line beside the slot shows how many freighters are out, and a green **+N** while N more are requested. For the full count, open or point at the depot and type `/jatz-freighters` in the console.

## How freighters choose where to go

Of the depots that have the item and can be reached by road, freighters go to the one that comes first in this order:

1. **Storage depots first** at any slider setting.
2. **Buffer depots before providers** for a request depot with **Request from buffer depots** ticked. Providers come before buffers when it's unticked. See [Buffer depots](#buffer-depots).
3. **Higher priority before lower**, even when the lower one is nearer. See [Priority](#priority).
4. **Shortest road route among equals**.

If no road leads to a depot, the depot that asked shows why and tries the next one in this order.

## Fuel

Both Quinityns and Vortizers burn fuel as they drive. Connect a **fuel depot** to each road network, including magnetic routes. On a platform, carbon from asteroid processing makes a convenient fuel.

- A new freighter comes with a full tank (20 MJ for a normal freighter, about 2,000 tiles of driving; better freighters hold more). It keeps what is left when it parks; the depot sends its best freighters first (see [Quality](#quality)), and of those the one with the most fuel.
- Hover a freighter to see its fuel: green, yellow when low, red when dry. The request depot's window shows its freighters' fuel under the slot.
- Load a fuel depot with **any fuel item**, by hand, inserter or robot, or **pipe in any fluid that burns**. Freighters take the fluid first, then whole items. An item worth more than a tank goes in whole and lasts a very long way. In the base game, **petroleum gas** burns for freighters: 50 fill a normal tank, as with Transport Drones. Fuel that burns into something (a fuel cell, say) leaves that in the depot.
- Before each leg of a trip a freighter checks its tank will last, with some to spare. If not, it first drives to the **fuel depot nearest by road**, fills up, then carries on, cargo and all. If it runs dry anyway, it crawls on at a tenth of its speed.
- Freighters only fill up at fuel depots. Fuel in other depots is ordinary cargo, never burned.
- A freighter too low to reach the provider stays home. The request depot's light turns yellow if the fuel depots are empty, red if none is connected by road.
- If a fluid that doesn't burn gets into a fuel depot, the **flush** button in its window empties it and the pipes joined to it.
- A fuel depot has 48 slots and a 25,000 tank by default (**Settings → Mod settings → Startup**). Making either smaller on an existing save can lose what no longer fits.
- The tank size and the fuel burned per tile are **Settings → Mod settings → Map** options. Setting the use to 0 turns fuel off.

## The status light

A light beside the request shows at a glance whether it can be filled. Hover it for the details. In this table, a provider also means a buffer depot for a request depot, and a lower-priority buffer depot for a buffer depot with **Buffers pull by priority**.

| Light | Meaning |
| --- | --- |
| 🟢 Green | Stocked, a freighter is on its way, or it's finding a provider by road |
| 🟡 Yellow | Waiting on something in the way: no room in the depot, waiting for the minimum items per load, a full load or, for a liquid depot, for at least 100, its loading zone isn't on road, no road route to a provider that has it, no freighters (or none could be sent), freighters too low on fuel while the fuel depots are empty, or a liquid depot's tank holds another fluid |
| 🔴 Red | No provider with road at its loading zone has it, its freighters need fuel and no fuel depot is connected by road, or the depot is switched off by its circuit condition |
| ⚪ Grey | Nothing requested |

## When roads or depots change

- As soon as you lay road, or build or turn a depot, waiting requests try again. Otherwise they try again after 10 seconds.
- Removing road re-routes the freighters whose way it was on within a second or so. A loaded freighter cut off from home takes the cargo back to the provider.
- Removing a depot destroys every freighter out on a trip for it, even an empty one heading for a pickup. Each explodes where it is and drops any items still aboard. Fluids are lost.
- Changing or clearing the requested item, fluid or quality filter has the same effect. The depot orders replacements from construction robots or the platform hub. Changing only the amount keeps the trips going.
- If a provider is removed while a freighter is heading there, the freighter goes on to the next one.
- A request or buffer depot marked for deconstruction fetches nothing, so robots can empty it.

## Buffer depots

Buffer depots keep stock close to where it's needed. They work like request depots, with their own request and freighters, and fetch from storage and provider depots by default.

Turn on **Buffers pull by priority** under **Settings → Mod settings → Startup** (off by default) to let buffer depots also fetch from buffer depots with a strictly lower priority: local buffers at priority 3 can supply a central buffer at priority 8. Buffers of equal priority never send freighters to each other. A buffer depot ranks those buffers and provider depots together, by priority, then by road distance; providers stay in the running whatever their priority.

Request depots take from buffer depots too. After storage, the **Request from buffer depots** checkbox (like a requester chest's "request from buffer chests") decides whether buffers or providers come first:

- **Ticked:** buffer depots first, even when a provider is nearer.
- **Unticked** (the default): provider depots first. Buffers supply only what no provider can: none has it, none can be reached, or theirs is already promised.

Item request and buffer depots replace each other in place, as chests do: by hand, by robots from a ghost, a blueprint pasted with super-forced building (Ctrl+Shift+click) or an upgrade planner, and by undo and redo. The depot keeps its chest, request, settings and freighters, including those out on trips, and does its new job at once. A request too big for the new chest is cut to what fills it. Logistic robots are kept out of a new buffer depot until you let them in.

## Storage depots

Connect the Storage depot to the road network and put freighters in its slot. Its freighters collect **Trash unrequested** offers from reachable item request and buffer depots on the same force. They take one item and quality per trip, checking the source again when they load. Collection waits while storage has no room.

Set up to four **Storage filters** to limit collection to those items and qualities. Empty slots add no filter. Clear all four to accept any item from eligible trash offers.

Tick **Logistic robots can use it** to let logistic robots deliver surplus that matches the same filters. Use an empty filter list for general robot storage. The depot supplies all stock in its main chest, including items added by hand and by inserters.

## Priority

Provider, buffer and storage depots have a **priority** slider from 1 to 10. New depots start at 5.

- Within each dispatch tier, freighters take from the highest-priority reachable depot and choose the shortest road route among equals.
- A storage depot at 5 still comes before a provider or buffer at 10. For request depots, **Request from buffer depots** orders the provider and buffer tiers.

## Logistic robots

Item provider, buffer and storage depots can join the logistic network. Tick **Logistic robots can use it** in the depot's window (off on every new depot):

- A **provider depot** then works like a passive provider chest. Freighters still fetch from it, skipping what robots have taken.
- A **buffer depot** then works like a buffer chest, and its freighters keep its own request stocked as before.
- A **storage depot** offers its stock to robots and accepts their surplus according to its storage filters.
- If the game's own **Enable/disable** condition in the depot's circuit network settings is on, that decides, and the checkbox only shows it.
- Request depots and liquid depots are not part of the logistic network.

## Liquid depots

Liquid depots work the same way for fluids. Research **Liquid freight** to unlock them.

- A liquid depot's window shows your inventory beside its tank, so on a liquid request or buffer depot you can move freighters into the slot (see its tooltip). It has no chest for items.
- A **liquid request** depot keeps a fluid in its tank, fetching from liquid provider and liquid buffer depots, 750 units at a time (more with fluid capacity research).
- A **liquid buffer** depot fills from liquid providers, and with **Buffers pull by priority**, from lower-priority liquid buffers too.
- Liquid provider and buffer depots have the same priority slider.
- Every liquid depot's tank holds 25,000 by default; each kind's size is set under **Settings → Mod settings → Startup**. Making a tank smaller on an existing save can lose the fluid above the new size. A request can't be more than the tank holds (unless it uses [freighter storage](#use-freighter-storage)), and freighters set off only for what still fits, counting what is already on its way: a 25,000 tank with freighters carrying 2,625 has room for 9 full loads out at once and a tenth for the last 1,375 (not with **Full loads only**). A request set in an older version at 25,000 on a liquid request depot, or at a liquid buffer depot's unchanged tank size, now asks to fill the depot.
- Fluids keep their temperature on the way.
- A liquid depot whose tank holds a different fluid waits until it is emptied.
- Freighters never set off for less than **100** of a fluid, so the last drops in a tank don't keep them driving back and forth. A request below 100 is fetched whole.
- Items and fluids never mix: item depots only deal with item depots, liquid depots with liquid depots.

## Quality

With the Quality mod (it comes with Space Age), depots and freighters can be of any quality, and requests can name the quality they want. Without it, everything is normal quality.

- **Requesting by quality.** The **Quality** row in an item request or buffer depot's panel works like the game's logistic requests. A request for *iron plate ≥ rare* fetches rare, epic and legendary plates and counts them all towards the amount. Fluids have no quality.
- **Only the request decides what is fetched**, not the quality of the freighter or depots.
- **Highest first.** Freighters take the highest quality the provider has first. Each quality fills its own cargo stacks.
- **Better freighters** are 30% better per quality level (uncommon 1.3×, rare 1.6×, epic 1.9×, legendary 2.5×): more health, more cargo stacks (rounded down, as chest slots are: two stacks become 3 for rare and 5 for legendary), more fluid, more speed and a bigger fuel tank. A depot sends its best freighters first.
- **Better depots** have the game's bigger chests and tanks, a better Fuel depot's liquid tank included.
- **Upgrading a depot** to another quality keeps everything: request, settings, freighters and what they are bringing. A request is still limited to what the depot holds.
- Robots asked for freighters bring the quality of the ghost in your cursor. Replacement orders keep the lost freighter's type and quality.
- A road network monitor reading **Unmet request demand** gives each need the quality the request names (normal for **Any quality**).

## Mining Drones

With [Mining Drones](https://mods.factorio.com/mod/Mining_Drones), [Mining Drones 2 Remastered](https://mods.factorio.com/mod/Mining_Drones_Remastered) or [Mining Drones Mod](https://mods.factorio.com/mod/Mining_Drones_Mod) installed, every mining depot is also an item provider depot for whatever its drones mine.

- Freighters load at the tile just behind the depot, on the side away from its mining area. The depot lays road there, so connect your road to it.
- Mining depots have the same priority slider and circuit condition as provider depots, in a panel beside their window.

## Freighter network window

After **Freight system** research, the **Freighter network** button on the shortcut bar opens an overview of your freighters, depots and stock. Hover any icon or number for its exact amount, breakdown and meaning.

- **At the top:** the toolbar holds the surface selector, filter drop-down and resource picker. Below it, a compact summary strip shows **Freighters** (total and **Active** on the road) alongside a count for every depot type. Click a freight depot count to show or hide that type in the table. All freight types start selected each time you open the window. Item and liquid depot buttons control their own tabs, and the Fuel count is informational.
- **Surface:** with Space Age, or with depots on more than one surface, a drop-down picks **All surfaces** or one. The window opens on the surface you're on or, in remote view, the planet or platform you're looking at; where you have no depots, on **All surfaces**. It keeps your choice across window rebuilds. If a shared snapshot hasn't counted that surface's first depot yet, it shows **All surfaces** until the next snapshot includes it. Choosing **All surfaces** keeps that choice. Stock on another planet isn't available to a request depot here.
- **Pin:** the pin button beside × keeps the window open while you play: E, Esc and opening other windows no longer close it. Click it again to unpin. The shortcut and × close it either way, and it opens unpinned.
- **Items** and **Fluids** tabs list one row per item or fluid. Each selected depot type shows **Stock** held and a count (**Depots** or **Requests**). The Items tab has a separate **Storage** column. Mining Drones depots contribute to **Providers** while their button is selected. **Still needed** sums the shortage at the selected request and buffer depots, after what they hold and what is on its way.
- **Finding things:** rows with the most still needed come first. The other drop-down shows **All stock and requests**, only shortages (**Unmet demand first — only shortages**), or **Stock without configured requests** across the selected depot types. The button above the rows picks one item or fluid; right-click it to show all again.
- The numbers are a snapshot: the window counts the depots a few at a time, then waits five seconds before counting again, only while a connected player has it open. Its age shows beside the page arrows.

## Circuit network

Every depot takes red and green wires at its own connector, and sends on them:

| Depot | Sends |
| --- | --- |
| Item provider, request, buffer and storage | The items in its chest, each quality its own signal, as a chest does. |
| Fuel | The fuel items in its chest, and the liquid fuel in its tank (whole units). |
| Liquid provider, request and buffer | The fluid in its own tank (whole units), not its whole pipe segment. While **Use freighter storage** is ticked, fluid waiting in its parked freighters is added to it. |
| Request and buffer, item and liquid | **Depot requested amount**: the amount of its request. |
| Request, buffer and storage | **Freighters present** counts parked vehicles and those out on trips. **Freighters wanted** includes outstanding orders from robots or the hub. |

**Depot requested amount** (the request depot icon with an "i"), **Freighters present** (the freighter with a check mark) and **Freighters wanted** (the freighter with a plus) are signals of their own: pick them in a combinator, lamp, inserter or depot condition from the row right under **Everything**, **Anything** and **Each** in the **Signals** tab. They are not the game's own check mark, plus or info signals. The request never adds to the item or fluid signal: a depot holding 50 wood with a request for 125 sends 50 wood and a **Depot requested amount** of 125, and that 125 is there while it holds no wood at all. They update once a second. Signals from several depots on one wire add up.

The **Also sends** line at the bottom of a request, buffer or storage depot's panel shows these signals and their amounts for that depot; hover one for its name.

The depot's own circuit settings in its window still apply: unticking **Read contents** (or choosing not to send a tank's contents) leaves out the fuel or parked fluid as well, and choosing which wire colors it sends on applies to all of these signals. A liquid depot set to send its whole pipe segment's fluid sends its own tank's instead.

Provider, request and buffer depots, item and liquid, also have an **Enable/disable** circuit condition at the bottom of their panel, like a logistic chest's:

- Tick **Enable/disable** and set the condition. **Everything** means every signal must match, **Anything** at least one.
- Choose what the condition reads:
  - **Circuit network**: the red and green wires, leaving out what this depot sends itself, so a depot asking for *wood > 3000* doesn't count its own wood, nor its own **Depot requested amount** or freighters. Without a wire, the condition does nothing.
  - **This depot's contents**: only what this depot holds. No wire needed. A provider with *iron plate > 200* supplies only while it holds more than 200. For sending freighters, it counts what freighters on their way will take as gone.
- The depot takes part in deliveries only while the condition holds. Freighters a switched-off request or buffer depot already sent finish their trips; those heading to a provider or buffer depot that switches off go to another one, or home.
- When a request or buffer depot gets what it asked for some other way, or a provider loses stock some other way, freighters it no longer needs go elsewhere or come home. A freighter is sent elsewhere only once per trip.
- The light beside the checkbox is green while the depot is on, red while the condition switches it off, and grey while the condition has no effect.

### Road network monitor

The monitor follows either ordinary or magnetic road. Even where the two touch, they stay separate. **Freighters present** and **Freighters wanted** use the same signals for both fleets.

To switch depots on what the road network holds or needs, build a **road network monitor** right beside a road, as you would a depot's loading zone, and wire it to the depots. Once a second it sends one reading of the depots on that road network, like a roboport. Open it to choose the reading and inspect its road/wire status, enabled matching depot count, and live **Output signals**:

- **All supply stock** (the default): what provider, storage and buffer depots hold (all stock freighters can fetch).
- **Provider & storage stock**: what provider and storage depots hold, excluding buffer depots.
- **Request depot stock**: what item and liquid request depots hold; fluid waiting in a liquid request depot's parked freighters (**Use freighter storage**) counts with its tank's.
- **Unmet request demand**: what active request depots still need (requested amount minus stock on hand and inbound freighters).

More about it:

- Its road network is all the road joined to one of the four tiles beside it. A depot is on it when its loading zone is.
- Storage depots connect to the road network and count alongside provider depots in both supply readings. Freighters on the road and depots switched off by their circuit condition aren't counted.
- Switching readings updates the monitor's combinator output and live signal preview immediately.
- Use one monitor per reading, each on its own wire, so a condition reads one thing at a time.

For example, wire a backup provider to a monitor and give it the condition *iron plate < 100*: it supplies only while the other providers on the road run low.

## Milestones

With [Milestones](https://mods.factorio.com/mod/Milestones) installed, its list (in the Progress group) also tracks your first Quinityn, then 100 Quinityns and 1,000 ordinary road tiles and every tenfold after those, alongside whatever preset it uses.

## Copy, paste and blueprints

- Open a depot ghost in remote view to configure it before construction. At a depot with a fleet, set **Freighters to request**. The new depot orders those vehicles from construction robots on the ground or the hub on a platform.
- Copy and Paste settings, copy and paste and blueprints carry a depot's request (with its quality), **Request from buffer depots**, **Full loads only**, **Minimum items per load**, **Trash unrequested**, **Use freighter storage**, storage filters, priority, circuit condition and **Logistic robots can use it**, and the number of freighters on request, buffer and storage depots. A road network monitor keeps its reading.
- Clones keep a depot's request, storage filters, priority and circuit condition.
- Undoing the removal of a depot or road network monitor brings back its settings, and depots with a fleet order their freighters again.
- Blueprint parametrisation works on request and buffer depots: a depot's item or fluid, its quality, its amount and its number of freighters become parameters. The blueprint lists one "Depot request settings" per depot; it never stays in the world. Pasting a newly saved blueprint over a request or buffer depot of the same kind applies its settings, including checkboxes that are off and default priority on buffer depots. It also sets the freighter count and clears the request if the blueprint has none. A request above 2,147,483,647 is kept but can't be parametrised.

## The release date

The in-game mod browser shows a day beside each version in the changelog. That day is the Pacific calendar day (America/Los_Angeles, written `YYYY-MM-DD`) of the last time that version was prepared. The same day is stored as `date` in the installed mod's `info.json`. Older versions keep the days they were published with. A version that is still being prepared can show a later day after another refresh. A development build's newest notes have no day, and that build's `info.json` has no `date`.

## Good to know

- Depots dispatch freighters automatically. To drive a Quinityn yourself, turn on **Place freighters as cars** under **Settings → Mod settings → Startup**. Quinityns already placed stay drivable either way. Only depots can dispatch Vortizers.
- Construction robots repair damaged freighters, mostly while they stop to load or unload.
- Enemies can destroy freighters. Freighters never fight back or turn aside, and run over enemy units in their way, as a train does, but never harm players or other freighters.
- A Quinityn destroyed by enemies leaves a wreck for 15 minutes and is lost with its cargo. Its request depot asks construction robots for a replacement.
- Freighters taken out of a depot and put back come with a full tank again.
- Freighters out on deliveries make a little pollution.
- Cargo keeps its data on the way: armor keeps its equipment, food how far it has spoiled.
- In alt mode, a loaded freighter shows the icon of what it carries.
- Provider, request, buffer, storage and fuel depots have 48 slots each by default, like a steel chest. Each kind's slot count (1 to 1,000) is under **Settings → Mod settings → Startup**. Making it smaller on an existing save can lose the items in the slots taken away.
- Provider depots are red, request depots blue, buffer depots green, storage depots yellow and the fuel depot amber. See [the depot art](../assets/depots/README.md#paint-layers) for the paint layers.

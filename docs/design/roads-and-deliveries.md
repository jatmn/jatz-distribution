# Roads and deliveries

Freighters drive only on road: every other tile is off-road for the freighter unit, so the engine's pathfinder keeps them on road and Lua keeps no road bookkeeping for ordinary driving. Request and buffer depots send freighters to suppliers that have what they ask for. Storage depots send their own freighters to collect unrequested items.

Trip, search, undo and road states: [runtime state](../runtime-state.md). Related: [spreading the work](spreading-the-work.md), [fuel](fuel.md), [road tunnels](road-tunnels.md), [prototypes and placement](prototypes-and-placement.md), [circuit network](circuit-network.md), [depots, robots and replacing](depots-robots-and-replacing.md), [compatibility](compatibility.md), [quality](quality.md), [cargo paint](cargo-paint.md), [player guide](../guide.md).

## Code

- `prototypes/`: `roads.lua`, `off-road.lua` (from `data-final-fixes.lua`), `freighter-drone.lua`, `truck-chest.lua`.
- `scripts/`: `logistics.lua`, `depot-config.lua`, `fleet.lua`, `depot-lifecycle.lua`, `routes.lua`, `promises.lua`, `trash.lua`, `storage-depot.lua`, `cargo.lua`, `trip-state.lua`, `freighter-requests.lua`, `blueprints.lua`, `depot-settings.lua`, `undo.lua`, `impact.lua`, `request-gui.lua`, `depot-gui-circuit.lua`, `depot-gui-fleet.lua`.
- `control.lua`: every event registration (Factorio keeps one handler per event).

## Road tiles and collision layers

Both Jat'z tiles share [one repeating pavement texture](../../assets/roads/README.md). The depot tile merges its edges with the player tile so a loading zone does not get a border across the lane. Their crushed-stone overlays use ground-artificial layers 61 and 62, above concrete and its hazard markings. Only the pavement tile counts for routing.

- `jatz-road` and the hidden `jatz-depot-road` carry `jatz_road`. Asphalt Roads Patched's plain and marked tiles also count as road when installed, and keep their native collision masks. `prototypes/off-road.lua` gives every remaining tile `jatz_off_road`.
- `scripts/road-tiles.lua` derives the runtime road set from the pathfinder's collision layer when Asphalt Roads Patched is enabled. Loading zones, tile events, tunnels and monitors share it.
- `scripts/asphalt-obstacles.lua` registers structures that stand on asphalt, including when the asphalt is laid under a structure or already occupied in a save. It remembers their footprint so Factorio's destruction notification can reopen routes even after a script removes a structure silently. Monitors continue to count depots by connected road tiles.
- It adds `jatz_road` to every buildable entity, so nothing else, depots included, can be built on Jat'z road. Exceptions: belts, pipes, rails, vehicles, and masks that collide with nothing.
- Cliffs get `jatz_road` too, so road can't cross one; a tunnel goes under (the owner's report, November 14, 2026).
- The layer goes in every ground mask, including a gate's `opened_collision_mask`. Add any ground-level alternate mask a future type has.

### The freighter unit

- `jatz-freighter-drone` collides with `jatz_off_road` tiles. With Asphalt Roads Patched, it also checks the `jatz_road_obstacle` layer on structures that block Jat'z roads. Asphalt keeps its own placement rules. The freighter variants share the same mask and can pass each other.
- Its box is 0.4 tiles: units overshoot right-angle turns, and a 0.8-tile box pinned freighters against junction corners (the owner's choice, November 6, 2026).
- Keep `path_resolution_modifier` at the default: at 1 the engine found no path for the 0.8-tile box on a one-tile road.
- It is repairable by construction robots (the owner's report, November 6, 2026).

## Magnetic roads

`jatz-magnetic-road` carries `jatz_off_road`. Every other tile carries `jatz_off_maglev` when maglev is active. A Vortizer and its route searches collide with that second layer. The road monitor walks each connected set separately. Only the ground network has tunnel links.

The marked loading tile selects the vehicle type on planets. Platforms can request a Vortizer from the hub before paving. In a [Blueprint Sandboxes lab](compatibility.md#blueprint-sandboxes), the marked tile selects the fleet even with planetary use off. A depot keeps its current fleet type while it has any parked or dispatched vehicles. Dispatch waits for matching pavement. Painting and refuelling use the same trip state on both networks. Scripted tile changes carry only the new tile. Replacing a magnetic tile with ordinary paving cuts the magnetic route even though both tiles count as road.

On full opt-out Factorio substitutes grass for the missing tile prototype. The configuration change handler restores the hidden platform foundation and any terrain under tracked planetary and lab paving before the depot and route caches rebuild. Mining during play uses the engine's normal tile restoration.

## Depots and requests

Roles are in `logistics.depots`. Request and buffer depots fetch configured stock. Buffers and storage also supply items, and storage dispatches a collection fleet. Providers send nothing. A supplier must be the same kind (`depot.fluid`), so items and fluids never meet.

- Deliveries read depot sizes (startup settings) from the entity, never a constant.
- An item request is capped at slots times stack size. A liquid request keeps the amount set (`request.asked`) and asks for it as far as the depot holds (`logistics.fit_request`); a request saved before `asked` gets it when first fitted.
- New requests start at `jatz-default-item-request` / `jatz-default-fluid-request` (the owner's request, November 13, 2026).
- Full loads only was the owner's request (November 7, 2026); its default setting came November 13, 2026. Tags record `false` for full loads and freighter storage whatever the setting, so a depot set off stays off. A priority change restarts its surface's searches.
- An item request or buffer depot with **Trash unrequested** offers its current chest stock that matches no positive request, by item and quality. `trash.contents(depot)` returns unpromised counts from the same ledger used by ordinary buffer deliveries. It reads inventory only on demand. A collector checks `trash.is_unrequested(depot, name, grade)` again at pickup and applies the usual provider and promise checks. The checkbox is off by default. The `jatz_trash_unrequested` blueprint tag keeps both settings, including in the hidden settings entity that handles a paste over a standing depot of the same type.

## Picking a provider

`search_providers` looks for the supplier nearest **by road** holding the item unpromised; both loading zones must be road.

- Buffers take from storage and providers. With `jatz-buffer-priority-pull`, they also take from other buffers of strictly lower priority (`logistics.buffer_source`), ranked with providers.
- Storage has its own supplier index role and ranks first at every slider value. After storage, a request depot ranks buffers ahead of providers with `from_buffers` set, and providers ahead when unset. Slider priority orders depots within a tier and defaults to 5 for all suppliers.
- Within a rank: straight-line distance, then unit number, so every player's game agrees.
- One candidate at a time is asked of the pathfinder; the search stops once a rank has a road, or at a candidate farther in a straight line than the best road. No route puts it on a 10 s cooldown for that depot.
- Each search has a token held by its owner; changes or the 10 s timeout replace it, so stale answers neither set cooldowns nor send freighters ([runtime state](../runtime-state.md)). A busy pathfinder ends a depot's search; a freighter's asks the same question again at its next check, keeping answered candidates: restarting re-asked all of them and kept the pathfinder busy for good.

### Changes take effect at once

Changing a request clears that depot's cooldowns and cancels its search (`logistics.set_request`). Laying road clears the surface's cooldowns (`retry_now`) and restarts its searches. Building, turning or flipping a depot does both and re-plans the trips to or from it (`on_depot_changed`). Removed or covered road marks the surface's freighters (`trip.road_cut`) and each re-plans at its own next check (`logistics.replan_cut`), so a lost route fails within a second rather than after the engine's ~6 s stuck timeout. Never re-plan inside the tile event, nor while road is still being removed (`cut_quiet`): one event per tile froze a large save for seconds.

## Sending freighters

Once a second, each requesting depot absorbs freighters into the slot, trims robot requests, drains freighter storage and checks for a delivery (`dispatch`). After a liquid storage fleet commits a load, the depot immediately checks for the next one against the new reservations. The search still goes through the route queue. Loading and each unloading attempt take 60 ticks.

- A depot marked for deconstruction needs nothing and lets its promises go: freighters refilled what robots were emptying, for ever (the owner's report, November 14, 2026).
- Each trip promises the rest of the need, as far as the provider has it unpromised and the freighter carries, so large requests gather from several providers.
- A freighter goes to another provider at most once a trip; after that a failed pickup goes home (the owner: no going back and forth).
- Excess (filled some other way) cuts outbound promises, last first (`logistics.release_excess`). Untouched: trips loading, trips bringing cargo, and trips sent for a larger request than now (`trip.request_count`): typing 200 used to pass through 2 and 20 and cut freighters for good (the owner's decision, November 7, 2026).
- Full loads only (`logistics.full_load`): the least to set off for is the freighter's capacity, or the whole request if smaller, deliberately not what is missing. Every send decision applies it: dispatch, candidates, `finish_search`, `reroute`.
- Minimum items per load takes precedence over Full loads only on item depots. It uses the same threshold checks and waits if the current need, destination room, freighter capacity, or supplier stock is below the configured amount. A missing value on an existing depot means off.
- Least fluid: a liquid depot not on full loads still waits for `logistics.least_fluid` (100, the owner's choice, November 8, 2026), or its request if smaller.
- At the provider a freighter loads what fits whatever the threshold: something beats driving home empty.

## Storage collection

- Storage fleets search live trash offers from other depots. The search reuses the road candidate heap and chooses the nearest reachable source with a usable offer. Each trip loads one eligible item and quality. The four storage filter slots limit offers at search, dispatch and pickup. Copy and Paste settings and the `jatz_storage_filters` tag carry the selected slots.
- Recheck the offer at dispatch and pickup. Source promises use the ordinary ledger. Destination room reserves slots for the storage depot's outbound and returning freighters. When space is scarce, Factorio probes the actual stack data in a temporary copy of the unreserved space and lets compatible source stacks share a cargo slot. For tools and magazines, remaining durability or ammo room limits which quantities need probing. Split off only the authorised source quantity before packing, then check the packed cargo in unload order. If other stock fills the depot during a trip, the collector waits to unload like any other delivery.
- The main chest is supply. A freighter item collected as trash stays in the chest. The fleet's freighter slot and hidden truck chest are separate.
- Storage uses normal fleet, priority and robot-access tags. It has no configured item request.

## The trip

- Every command goes through `logistics.command` (counted in `trip.command_id`), with `distraction = none`.
- For pickups and deliveries, `loading_zone.is_bay` recognises a sign with no matching road to either side and a lane across the next tile out. The result shares the loading tile's cache and invalidation. If a saved route resumes after a configuration change cleared that cache, the final leg rebuilds it. A drive to a tunnel mouth or a Fuel depot keeps its ordinary command.
- A fast unit aiming directly at a bay starts turning too late and can oscillate past the opening. Above 0.15 tiles per tick, `drive` gives it 12 ticks of travel to slow to that speed before the turn. The unit's speed setting limits its top speed, so changing it at the corner leaves too much momentum.
- At any speed two ordinary movement commands aim at the same sign. The first radius (1.1 tiles) puts the freighter beside the opening. On success the second command (0.2 tiles) puts its centre on the sign, allowing for the unit's collision box. The turn limit holds across both commands even when research finishes. Only the final arrival starts the usual one-second stop.
- A freighter loads only what its depot still needs and has room for, if the request is unchanged and promises ahead leave some (`logistics.honoured`).
- At home, unload what fits. If cargo remains, update the incoming ledger, cancel the depot’s pending pickup search and repeat the stop command. Dispatch stays paused at this depot until its last blocked stop ends.

## Liquid deliveries

- After filling the tank and any enabled freighter storage, the freighter waits with the remaining fluid at its original temperature.
- Freighter storage (the owner's request, November 14, 2026): the limit is the larger of the tank and all its freighters' capacity, not the sum. Overflow stays in `depot.reserve`; `drain_reserve` pumps it into the tank each second, ticked or not, so unticking never loses fluid. A reserve of a fluid no longer requested waits rather than entering another's pipes; one whose mod was removed is forgotten.

## Failed commands

- `replan` replaces the command, so `behavior_result.deleted` completions are ignored.
- Killed by enemies, a freighter fails its command at 0 health; it is lost once gone (`on_object_destroyed`).
- Killed by a script (`LuaEntity::die`), a freighter fails with its health still showing (probed on 2.1.24). Failures wait a tick in `storage.failed_trips`. A freighter gone by then is lost. For a live one, only the latest command (`trip.command_id`) can fail its route.
- A loaded freighter that misses a turn or loses its route stops in place. It keeps its incoming reservation and plans again from there at its next road-cut check, as often as needed. Completing the wait cannot start an unload. A failed stop at the requester repeats the stop there.
- The first failed drive cancels the requester's pending pickup search and pauses new pickups until all affected trips end. A provider disappearing after pickup has no effect on the load.

## Cargo integrity

- Cargo moves as real stacks (`transfer_stack`, `insert` of the stack), never name and count, so item data (equipment, spoilage, health) survives. Keep it that way.
- First-version saves carried cargo as a number: `upgrade(trip)` converts it on use.
- `on_configuration_changed` clears requests and ends trips for items or fluids whose mod was removed.

## Refunds when a depot goes

- Mining returns parked freighters to the miner. Destroying the depot drops them at the depot. [In-place replacements](depots-robots-and-replacing.md) keep the fleet.
- Removing a depot, clearing its request or changing the item, fluid or normalized quality filter destroys every trip it owns, including outbound and blocked trips. Quantity edits preserve the trips. `logistics.destroy_trips` spills remaining item stacks at each unit’s current position and discards fluids. Trip teardown releases reservations and detaches the unit before `die` raises events. A surviving depot uses the usual robot replacement requests.
- Cloned freighters and truck chests are removed.

## Enemies and wrecks

- The freighter is a military target that never fights back. Every 20 ticks (`IMPACT_INTERVAL`, the owner's choice, November 6, 2026) a moving freighter damages enemy units it crossed (`scripts/impact.lua`); never players (characters), buildings or other freighters. Damage runs other mods' handlers at once, so check validity before reading anything.
- Wrecks: [assets/depots/README.md](../../assets/depots/README.md).

## Freighters at the depot

- The slot is a script inventory with one extra stack per quality, since qualities never share a stack. Older slots are resized.
- Each has a hidden truck chest (`jatz-truck-chest`) ignored by inserters; `truck_chest()` makes it for older saves. Robots bring freighters into it, never into the depot: storage tanks have no item inventory, and inserters took robot-delivered freighters from item depots, so the depot asked for more, over and over (the owner's video, November 7, 2026).
- Robots can't reach a script inventory, so freighters are requested like modules: an insert plan on an `item-request-proxy` targeting the truck chest. Requests remember their target (`depot.replenishment.target`), so a chest short of free stacks delays them rather than losing them.
- Every dispatch keeps requests to the target (`trim_freighter_requests`): Factorio drops an item request a player fills even partly by hand. Requests without a target adopt the depot's total. Old proxies targeting an item depot's own chest are moved to its truck chest.

## Blueprints and parametrisation

- Blueprints keep the request as `jatz_request` and freighters as `jatz_freighters`, never as an insert plan: parametrisation would offer that item to swap, and robots would bring it as cargo.
- Item request and buffer depots carry `jatz_minimum_load` (zero records off) along with the saved Full loads only preference. Copy and Paste settings carries both. Pasting over a standing request or buffer depot does not rebuild it. The hidden settings entity carries the depot’s saved settings to `blueprints.apply_tag_table` and keeps its own identity and parametrisation fields. New blueprints record off and default values for applicable settings. An absent ordinary tag on an older blueprint leaves that setting alone.
- 2.1.24 has no API for blueprint parameters, so `setup_blueprint` also puts each requesting depot's request and freighters in `jatz-depot-settings`, a hidden decider combinator that exists only in blueprints (the game refuses entities no item places, hence a hidden item). Reported by the owner, November 7, 2026.
- The freighters are a condition with only a constant (the owner's choice, November 7, 2026): a constant combinator slot needs a signal, so it offered an item to swap.
- A constant is an int32: a larger request is held in a `jatz_request` tag.
- Probed on 2.1.24: a blueprint's ghosts are all placed before their build events, and a combinator ghost reads its conditions, so the settings ghost writes them into the depot (ghost) and destroys itself. Settings built at once (the editor) carry tags only in their own build event.
- Nothing stays in the world, so saves need no migration. `require` works only while loading, so `scripts/depot-settings.lua` installs its hooks.

## Undo

Factorio records a removal from the entity alone, so undo would bring back a bare ghost. `scripts/undo.lua` snapshots a removed depot's or road network monitor's settings as a blueprint keeps them and tags the `removed-entity` action (`set_undo_tag`).

- Marked for deconstruction, the action is made just after `on_marked_for_deconstruction` and keeps its tags through robot removal (probed on 2.1.24), so the tag is written at `on_robot_pre_mined` / `on_space_platform_pre_mined`.
- Each tag is bound to its removal (`jatz_removal_of`): history places aren't identities (items are pushed on top, and at 100, probed on 2.1.24 and not in the API docs, the oldest drops).
- `get_undo_tag` on an out-of-range index raises, so call it in `pcall`.
- Hand mining makes its undo item only after `on_player_mined_entity`, so the settings wait for the next tick.
- Not handled: redo, and editor instant building.
- The mod's own entities and tiles are made and removed without `player` or `undo_index`, so they never reach an undo queue.
- Pressing undo can't be scripted (`game.simulation` is nil and `LuaUndoRedoStack` can't apply an item, probed on 2.1.24), so `on_undo_applied` is covered only by Lua checks and the graphical client.

## The depot panel

- `scripts/request-gui.lua`: a relative GUI on `container_gui` or `pipe_gui` (2.1 removed `storage_tank_gui`).
- Delivery depot ghosts get the editable sections of the same panel through a ghost-only relative anchor. The panel writes to the ghost's blueprint tags in `scripts/blueprints.lua`, preserving unrelated tags. A numeric freighter target takes the place of the inventory slot until construction. The normal depot build event applies the tags and requests the freighters.
- Opening a ghost resolves a matching blueprint settings overlay left by script placement. If an older item blueprint stores freighters solely in its insert plan, the panel shows that count. Editing a circuit condition, on a built depot or a ghost, changes one field at a time, so a draft still on screen does not replace a value saved elsewhere.
- The panel uses an `inside_shallow_frame` split into labeled sections in a fixed order across all depot types—what the depot handles (**Request** or **Liquid fuel**), **Pickup & load rules**, **Network & priority**, **Freighters & fuel**, and **Circuit control**—omitting any section with no controls for that type. The first section opens with `subheader_frame` and subsequent sections use `repeated_subheader_frame`, each with `subheader_caption_label` and a padded vertical flow. `frame.tags.layout` triggers a rebuild in `refresh()` for panels left open across a layout update. Every 30 ticks `refresh` writes each control from the depot, ghosts included: the item or fluid chooser, the circuit editor, the freighter line (zero in the slot is still a count), and a ghost's tags. The request amount, the circuit constant and the ghost fleet target are left alone while they are being typed.
- `FluidPrototypeFilter` has no `is-parameter`; parameter fluids are left out by their `parameters` subgroup.
- A pipe window doesn't show the character inventory, so a liquid depot's panel adds the player's main inventory.
- The amount field keeps the text while the player types. On Enter or after typing stops, it removes leading zeros and shows any capacity limit. An empty field stays empty when it asks for zero.
- The minimum-load slider and field stay in sync, and the minimum field strips leading zeros immediately. A positive minimum keeps both inputs editable and disables the full-load checkbox. An active full-load rule disables both minimum inputs. The panel preserves the saved full-load preference when a minimum overrides it. With that preference saved, an empty edit keeps the positive minimum until another value is typed or Enter confirms zero.
- Every `logistics.status` needs an entry in `request_gui.lights` (`tests/lua/control-events.lua` checks).

## Debugging and tests

- `/jatz-freighters` explains a depot's freighter requests.
- Tests: `tests/lua/logistics.lua` and the files it runs, `depot-swap.lua`, `control-events.lua`; the check mod ([testing](../testing.md)).

## Known engine traps

- An open container window doesn't redraw requested-item ghosts for script changes; reopening it by script flashes, and the owner chose no flash.
- 2.1 removed `LuaEntity::fluidbox`: use `get_fluid(1)`, `get_fluid_capacity(1)`, `remove_fluid` and `insert_fluid`.
- `on_object_destroyed` comes at the end of the tick or the next; check entities valid before then.
- Lua 5.2 allows 200 active locals per function: read "Top-level locals" in [AGENTS.md](../../AGENTS.md) before adding any to `scripts/logistics.lua`.

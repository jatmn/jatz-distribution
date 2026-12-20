# Prototypes and placement

## Code

- `prototypes/constants.lua`: asset paths, `freighter_scale`.
- `prototypes/depots.lua`, `prototypes/orientation.lua`: depots, facing, loading zone marking.
- `scripts/loading-zone.lua`, `scripts/depot-road.lua`, `prototypes/roads.lua`: loading zone, depot road.
- `prototypes/freighter-art.lua`: the freighter's scale and boxes.
- `prototypes/placement.lua`: the crafting-menu row.

Prototypes load sprites straight from `assets/`; the mod never copies art. `prototypes/depot-definitions.lua` exists only because `depot-pictures.lua` requires that path.

## Depot chest sizes

The provider, request, buffer, Storage and Fuel depots read their chest sizes from the startup settings in `settings.lua`. Each defaults to 48 slots and accepts 1 to 1,000 slots.

## Depot orientation and the loading zone

Placed unrotated, every depot loads from the south, one tile beyond its 3x3 footprint. Item depots and the Fuel depot are turned half a turn from their artwork, ports included, so their opening faces south; liquid depots keep their pipes north. The loading zone marking is the depot's `integration_patch`, so it rotates with the depot.

Some decoratives draw on `floor` or `object`, above any ground layer, so `scripts/loading-zone.lua` clears decoratives from the loading zone whenever a depot is built by any means or turned, and on `on_init` and `on_configuration_changed`.

The Storage depot uses the Provider depot's geometry and sprite layers with yellow identification paint. The generated definition names the shared sheets for both the mod and the standalone artwork fixture. The same palette gives the Storage icon and cargo wreck their yellow paint.

The Rotary depots keep the 3×3 footprint and the same ground pivot in every view. Blender shortens the raised machinery along the viewing direction and projects its shadow from the model's sun. The game draws the shadow separately at the same scale and shift as the body. Lowering the roof leaves the loading zone, circuit attachments and pipe positions in place.

## Platform foundation and Vortizer freighter

The [maglev artwork](../../assets/maglev/README.md) uses separate sheets for the three paint regions, shadow, body and blue glow. `constants.truss_scale` scales all six together. The Vortizer freighter is a depot unit with no player placement result. The item and recipe keep the ID `jatz-truss-freighter`. All cargo colors use the same localized vehicle name and description.

The two Vortizer switches and the shared road stack setting use GUI sprites from the item icons. Space Age loads these sprites before the startup opt-out check in `prototypes/maglev.lua` so the menu can still show the icons when the items are disabled. Without Space Age the stack setting keeps its ordinary road label and icon.

The optional magnetic tile covers platform foundation. The dedicated `jatz_platform_deck` layer identifies the foundation for the placement condition and keeps ordinary ground coverings off it. Mining the pavement lets the engine restore the underlying foundation. Depots leave platform foundation bare, including simulated decks in [Blueprint Sandboxes](compatibility.md#blueprint-sandboxes) labs.

## Depot road

A depot lays `jatz-depot-road` under its loading zone when the tile needs road (`scripts/depot-road.lua`), so road a tile away connects. Existing road, including supported asphalt, stays in place. This hidden copy of `jatz-road` mines to nothing, so it can't be farmed; being its own tile marks it as the depot's. Laying and lifting it counts as road laid and removed ([roads and deliveries](roads-and-deliveries.md), [road tunnels](road-tunnels.md)).

- Nothing is laid over existing road, on water, on `out-of-map`, or on space platforms.
- When the depot goes or turns, the covered ground comes back, but only if its road is still there and no other depot loads from that tile. Depots sharing a tile share the road until the last goes.
- A tile placed, mined or set by a script over depot road gives the spot up for good; the road is laid again only when the depot is turned.
- Unowned depot road (from a cloned area) is adopted. A replaced depot passes its record on (`depot_road.replaced`).
- Old records migrate (`storage.depot_roads_version`).

## Freighter artwork and size

The drivable car and delivery units use the same [Shutter freighter](../../assets/quinityn-freighter/README.md). Its short hood and steel bumper turn with the body around the original pivot. The broad lids and side doors use the cargo mask. The locks, grille, lamps and bumper stay in the base layer. The renderer projects the ground shadow from the model’s fixed sun, as it does for the Rotary depots.

The freighter is drawn at 60% of the artwork's scale (the owner's choice). One scale serves the drivable and delivering freighters, so they match. The delivering freighter's collision box is a fixed 0.2 tiles each way so it fits a one-tile road. Change the size only via `constants.freighter_scale`, never in the artwork's helper (`assets/quinityn-freighter/factorio/freighter-animation.lua`), which keeps its own scale and checksum.

## The drivable freighter

The freighter item places a drivable car only with the `jatz-freighter-drivable` startup setting ("Place freighters as cars", off by default). Without it, `prototypes/freighter.lua` leaves the item without a `place_result` and hides the car. The car stays defined, so freighters placed while the setting was on survive and can still be driven and picked up.

## Crafting-menu row

The mod's row (subgroup `jatz-distribution`) sits directly above the vanilla `transport` row. `data-final-fixes.lua` runs `prototypes/placement.lua` after every other mod, which takes `transport`'s group and sorts ours just before it; without `transport`, the placeholder from `prototypes/item-groups.lua` stays.

Tests: `tests/lua/depot-road.lua`, `tests/lua/control-events.lua`, `tools/test_mod_setup.py`, the check mod.

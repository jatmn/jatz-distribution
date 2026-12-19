# Compatibility

Mining Drones, Milestones, Asphalt Roads Patched and Blueprint Sandboxes are optional dependencies in `info.json`. The Transport Drones mods are marked incompatible. What players see is in the [guide](../guide.md).

## Code

- `info.json`: `? Mining_Drones`, `? Mining_Drones_Remastered`, `? Mining_Drones_Mod`, `? Milestones`, `? AsphaltRoadsPatched` and `? blueprint-sandboxes`.
- `scripts/loading-zone.lua`, `scripts/logistics.lua`, `scripts/request-gui.lua`: the mining depot.
- `control.lua`: the `jatz-distribution-milestones` remote interface.
- `prototypes/off-road.lua` and `scripts/road-tiles.lua`: asphalt collision and routing.

## Space Age

Space Age supplies both maglev startup settings. Disabling maglev omits the research, vehicle family, road, recipes and collision layers. In the default configuration only platform foundation accepts the magnetic pavement. The planetary option also allows ordinary land. Planetary delivery requires a planet surface and a magnetic loading zone.

## Blueprint Sandboxes

[Blueprint Sandboxes](https://github.com/cameronleger/blueprint-sandboxes/blob/HEAD/scripts/lab.lua) creates personal and force labs as plain surfaces. With that mod and maglev enabled, `scripts/road-tiles.lua` recognizes the `bpsb-lab-p-` and `bpsb-lab-f-` prefixes on surfaces without a planet. An empty depot on lab foundation or magnetic road selects the Vortizer for the slot, pipette and robot orders. Only the road permits dispatch. Other loading zones in the lab keep their ordinary fleet. This does not change recipe conditions or planetary use.

## Mining Drones

All three Mining Drones mods name their depot `mining-depot`, an `assembling-machine`. It is an item provider depot.

- It is added only when `prototypes.entity["mining-depot"]` exists. Engine trap: event filters and entity searches refuse unknown names.
- Its loading zone is just past its back end, opposite its mining area, where Transport Drones puts its road node.
- Its stock is its output inventory (`inventory()`).
- In "network" mode, what it sends on its own wires isn't subtracted: an assembling machine's control behavior isn't worked out ([circuit network](circuit-network.md)).
- It is not a logistic container, so it has no robot access setting.

## Milestones

`control.lua` answers Milestones' `milestones_preset_addons` call with the addon "Jat'z Distribution", added to whichever preset is in use.

- Engine trap: Milestones drops names that aren't prototypes without a word, so keep them our real item names.
- Milestones tracks only forces with players, so reaching a milestone is checked in the graphical client.

## Asphalt Roads Patched

The optional dependency loads Asphalt Roads Patched's tile definitions before the road collision pass. The base asphalt and the markings that merge into it keep their own collision masks. The runtime reads the drivable tile prototypes, so markings disabled at startup never enter the road network. Freighters also collide with the structures that block Jat'z roads. Building and removing those structures on asphalt updates deliveries through the existing route logic. See [roads and deliveries](roads-and-deliveries.md#road-tiles-and-collision-layers).

## Tests

`tests/lua/logistics.lua`, `tests/lua/control-events.lua`, and the check mod (`setup_mining`, `check_milestones`). Run `tools/test_mod.py --mod <zip>` with the other mod ([testing](../testing.md)); CI doesn't download these mods, so these runs are local. With Asphalt Roads Patched enabled, the check mod also exercises deliveries over asphalt, road cuts and repairs, tunnels, depot loading zones and monitor readings.

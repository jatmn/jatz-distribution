# Depots

![All seven depots in four rotations](previews/all-depots-3.png)

Seven 3×3 depot models: Provider, Request, Buffer, Fuel, Liquid Provider, Liquid Request and Liquid Buffer. Each one is rendered from an editable Blender model in four directions (north, east, south, west), with three tintable paint layers and a separate ground shadow. Storage uses the Provider model's layers with yellow identification paint from `storage-paint.json`. The four fluid designs use a shared pipe connector that lines up with vanilla Factorio pipes.

## Files

| Path | Contents |
| --- | --- |
| `source/<role>-3.blend` | **The editable models**, one per depot. Open these in Blender to make changes. |
| `source/pipe-connector.blend` | Editable model of the shared exterior pipe connector |
| `<role>/3/sheets/` | **Game sprites.** 2048×512 atlases (north, east, south, west) for `base`, three paint masks, `shadow` and a default-color `preview` |
| `<role>/3/masters/hero-default-palette.png` | 2048px presentation render |
| `loading-zone/loading-zone.png` | The 1×1 loading zone ground marking (64 px, drawn at scale 0.5). It's drawn by `tools/make_loading_zone.py`, which is its source; `loading-zone.json` records both hashes |
| `icons/<role>-depot.png` | In-game icons: each depot facing south. `tools/make_icons.py` uses the south preview frame or composites the Provider layers with Storage paint. 64 px with three custom mipmaps (120 × 64); `icons/icons.json` records their sources |
| `technology/liquid-provider-depot.png` | Technology icon (Liquid freight research): the liquid provider depot's south frame at 256 px, no mipmaps, made by `tools/make_icons.py`; `technology/icons.json` records its source |
| `technology/road-monitor.png` | Technology icon (Road network monitor research): the road network monitor's north frame, as its item icon shows it, at 256 px, no mipmaps, made by `tools/make_icons.py` |
| `technology/road-tunnel.png` | Technology icon (Road tunnels research): the road tunnel's south frame, as its item icon shows it, at 256 px, no mipmaps, made by `tools/make_icons.py` |
| `<role>/3/previews/four-directions.png` | Four-direction preview strip |
| `<role>/3/asset.json` | Palette, scale, pipe-port positions and source model |
| `connectors/sheets/` | Connector game sprites and shadow |
| `connectors/frames/` | Individual connector frames, used by the preview and packaging tools |
| `connectors/validation.json` | Connector registration data. **Tools read this file**, so keep it. |
| `factorio/` | Lua helpers for depot pictures and pipe pictures, plus generated definitions |
| `previews/` | All depots in a grid, all depots at in-game scale, and `recolor.html`, a recoloring viewer you open in a browser |
| `tools/` | Builders, renderers, packagers, geometry and junction inspectors, the connector and mask-probe checks, the preview generator, the generated Lua writer (`depot_lua.py`), the loading zone's drawer (`make_loading_zone.py`) and `lower_depots.py`, which lowered the masters (see below) |
| `remnants/<name>/` | What destroyed depots and the freighter leave; see [Remnants](#remnants) |
| `archive/1x1/` | Retired 1×1 versions of all seven depots; see its [README](archive/1x1/README.md) |
| `*validation.json` | Results from the most recent geometry, junction and packaging checks |

Roles are `provider`, `request`, `buffer`, `fuel`, `liquid-provider`, `liquid-request` and `liquid-buffer`.

The 1×1 **road network monitor** (`road-monitor/1/`, `source/road-monitor-1.blend`) is built, rendered and packaged with the same tools, in the liquid depots' finish: grey housing like their tank shells, bronze skid, lid rim and strap, and a brown band (`MONITOR_PALETTE` in `build_depots.py`), with two terminal posts for its wires and a status lens on its lid. The builder records in its `asset.json` where the wires meet the posts, their shadows and the lens for each direction (`points`); `prototypes/road-monitor-points.lua` copies them, and `tools/test_mod_setup.py` checks the copy. The mod draws its `preview` and `shadow` sheets. Its icon, `icons/road-monitor.png`, shows it facing north, as it is placed. It has no loading path or pipes, so the geometry and junction inspectors skip it.

The **road tunnel** (`road-tunnel/1/`, `source/road-tunnel-1.blend`; one tile wide and two deep, rendered over 3.5 tiles, `TUNNEL_VIEW`) is built the same way, like the item depots' loading side at its mouth, in their dark steel (no bronze), with the monitor's grey housing and brown band (`TUNNEL_PALETTE`). It stands on a two-tile version of the item depots' foundation pan. Its mouth has their corner castings, sloped shoulders and orange locks, vertical guides with orange wear shoes, lintel and retracted shutter with a band, an inward chevron and a violet lens, over a dark ramp going down. From there its roof and walls slope down to the ground at the back, so it reads as a ramp going under ground. Everything on the slope follows it: a steel coping along the top of each side wall, the brown band parallel to it, panel seams below the band, a vent grille only where the wall is tall, and at the back a threshold where the slope meets the ground and two orange clamps bolted to the slope. Its mouth faces north (+Y), as the portal does placed unrotated, so the south view looks into it; its icon and technology icon (`icons/road-tunnel.png`, `technology/road-tunnel.png`) show that view. The mod draws its `preview` and `shadow` sheets. It has no loading path or pipes, so the geometry and junction inspectors skip it.

## Paint layers

The packaging pipeline is shared with the freighter, so the files keep the freighter's mask names:

| File | Palette field | Painted parts |
| --- | --- | --- |
| `mask-cab` | `role` | Identification belts and roof panels (red, blue, green, yellow or amber by default) |
| `mask-trim` | `clamps` | Retention clasps and brackets |
| `mask-cargo` | `housing` | Cargo walls and tank shells |

Masks are neutral grayscale with alpha, so any tint color works. Bare metal, copper, brass, rubber, paint chips, gauges and lenses stay in `base` and are never tinted. Draw the layers in this order: shadow, base, role, clamps, housing. All layers share one canvas and ground pivot.

## Using it in Factorio

**In Jat'z Distribution**, every depot placed unrotated has its loading zone to the south (`prototypes/orientation.lua`):
- Provider, Request, Buffer, Storage and Fuel load through an opening at their front, so the mod shows their `south` artwork by default and turns their pipe ports with it. The Fuel depot's port is then on the east.
- The liquid depots keep their pipes to the north and load from the opposite, south side.
- The loading zone marking is the depot's `integration_patch`, drawn on the `ground-patch-higher2` render layer one tile beyond the footprint. It rotates with the depot, shows on ghosts and disappears with it.

The rest of this section describes the helpers for any mod, using the artwork's own direction names.

Copy each depot's `sheets/` into your mod as `graphics/depots/<role>/3/`, copy `connectors/sheets/` to `graphics/depots/connectors/`, and copy the three Lua files from `factorio/` into its prototypes. To keep the sheets somewhere else, pass their location: `pictures(...)` takes an optional fifth argument, a `string.format` pattern for (role, size) such as `"assets/depots/%s/%d/sheets/"`, and `pipe_pictures(mod_name, directory)` takes the connector folder. Jat'z Distribution itself does this; see `prototypes/depots.lua`. Then:

```lua
local pictures = require("prototypes.depot-pictures")
local sprite = pictures("your-mod", "liquid-provider", 3, {
  role = {0.6, 0.1, 0.2},
  clamps = {0.8, 0.6, 0.2},
  housing = {0.4, 0.5, 0.6}
})
```

For fluid depots, add the connector helper inside each `fluid_box`:

```lua
local pipe_pictures = require("prototypes.depot-pipe-pictures")
-- pipe_picture = pipe_pictures("your-mod"),
-- secondary_draw_orders = {north = -1},
-- pipe_covers = pipecoverspictures(),
```

- **Scale:** 0.46875 for the building (512px frames) and 0.15625 for the connector. Pivot is the ground center with zero shift.
- **Pipe ports** (unrotated, in Factorio tile coordinates; they turn with the building):

  | Depot | Port | Faces |
  | --- | --- | --- |
  | Fuel | (−1, 0) | West |
  | Liquid Provider, Liquid Request | (0, −1) | North |
  | Liquid Buffer | (−1, −1) and (1, −1) | North |

- **Connector origin:** `pipe_picture` draws from the neighboring pipe's center. The Lua helper already corrects for this. Don't remove that correction or apply the building's scale to it.
- The artwork test fixture in `tests/factorio/depot-art-check_0.1.0` is a complete working example using containers and storage tanks.

## Editing a model

You need Blender 4.3.2, whose Python must include NumPy, plus Python 3.13 with the packages in the repository's `requirements.txt`.

Open `source/<role>-3.blend`. Things to preserve:

- **`Depot | rotate this assembly`** holds the building and rotates it through 0°, 90°, 180° and 270°.
- **`PROJECTION | tile grid compensation`** stretches world Y by √2 so ground tiles project evenly. Keep it above the rotating assembly.
- **`Raised machinery`** holds the hatch or tank hardware. Its drivers shorten the axis facing the camera as the assembly turns. Fuel uses separate pivots for the tank and hopper so both stay centered on their supports. The foundation, belt and pipe sockets stay on the square tile grid.
- **Round tanks** sit on circular bases. The Liquid Buffer shell has a flat seat below the rim for the two front adapters. Fuel has a separate foundation for the hopper and round pads for the circuit connection. Keep the space beside the tank free so the exposed fitting stays visible.
- **`Depot sunlight`** lights the model from the left. The rotating assembly's `shadow_sun` property points to this light. The renderer projects every part of the assembly along its rays, including the driven roof and pipe adapters.
- **The camera** is fixed: orthographic, 45° elevation, scale 7.5. One Blender unit is one game tile, and the model faces +Y (north).
- **`SOCKET` empties** mark the pipe ports. Pipes must visibly reach the tank.
- **Pipe shape keys and drivers** keep the pipe diameter and seam matched to vanilla pipes in every direction. They read the assembly rotation, so preserve them when editing tanks or pipe routes.
- **Liquid Provider and Liquid Request** have a cast collar that follows the connector picture's vertical offset. Leave 0.115 tile of pipe between the collar and the socket sleeve in the front and both side views. The north fitting sits behind the tank.
- **Paint materials** feed the role, clamp and housing coverage outputs. Wear lives in the untinted materials.

**Edit the Rotary models directly.** Running `tools/build_depots.py` for a depot overwrites the master with an older design. The original frame was already scaled by 0.6 above a `height_pivot` of 0.75 tile. Rotary lowered that frame again. The combined `height_scale` for the inspector’s clearance probes is 0.201 for item depots (0.6 × 0.335) and 0.216 for Fuel and liquid depots (0.6 × 0.36). Preserve those values. `lower_depots.py` is a one-time pass for older, unlowered models and rejects these masters. The new hatches and valves have their own geometry above this frame.

## Re-rendering the sprites

Rendering creates EXR masters, PNG layers and frames under each `<role>/3/masters/` and `<role>/3/frames/`. These are regenerated and not stored in Git. Run from the repository root; the scripts that read or write images need the `.venv` from [docs/testing.md](../../docs/testing.md), while the render drivers and `check_connector_registration.py` use only the standard library:

```sh
T=assets/depots/tools
blender -b --python-exit-code 1 --python $T/inspect_depots.py
blender -b --python-exit-code 1 --python $T/inspect_junctions.py
python3 $T/render_depots.py            # add --role <role> for one depot
.venv/bin/python $T/package_depots.py   # add --role <role> to package one, keeping the others' records
.venv/bin/python $T/create_preview.py
.venv/bin/python tools/make_icons.py   # the icons are made from the packaged sprites
```

The road network monitor alone:

```sh
blender -b --python-exit-code 1 --python $T/build_depots.py -- --role road-monitor --size 1
python3 $T/render_depots.py --role road-monitor
.venv/bin/python $T/package_depots.py --role road-monitor
.venv/bin/python tools/make_icons.py
```

Then copy the new `points` from `road-monitor/1/asset.json` into `prototypes/road-monitor-points.lua`.

The road tunnel alone:

```sh
blender -b --python-exit-code 1 --python $T/build_depots.py -- --role road-tunnel --size 1
python3 $T/render_depots.py --role road-tunnel
.venv/bin/python $T/package_depots.py --role road-tunnel
.venv/bin/python tools/make_icons.py
```

After changing the pipe connector:

```sh
blender -b --python-exit-code 1 --python $T/build_connector.py   # only if rebuilding from the builder
blender -b assets/depots/source/pipe-connector.blend --python-exit-code 1 --python $T/render_connector.py
.venv/bin/python $T/package_connector.py
python3 $T/check_connector_registration.py
```

- `render_depots.py` runs two Blender processes with six threads each, at 2048px and 64 samples. It records the model's and the renderer's hashes and the render settings in a local `masters/render-inputs.json`. If any of them changed since an earlier local render, it stops. Delete that depot's local `masters/exr`, `masters/shadow-silhouettes`, `masters/layers`, `frames` and `masters/render-inputs.json`, then run it again.
- The presentation render is only created when `masters/hero-default-palette.png` is missing. Delete it to get a new one.
- `inspect_depots.py` checks footprints, port positions, loading paths and belt heights. `inspect_junctions.py` checks that every pipe seats into its tank at the native diameter with no clipping in any direction. `package_depots.py` checks the masks, frame edges and atlas contents.
- Optional quick check before a full render: `render_mask_probe.py` (in Blender) followed by `check_mask_probe.py` (with the `.venv` Python, as it reads EXR files) makes low-resolution renders of all 28 views to catch hidden paint areas.

Afterwards, test in game; see [docs/testing.md](../../docs/testing.md).

## Remnants

What a destroyed depot or freighter leaves: a wreck of the building or vehicle itself, as the game's own machines leave theirs (base Factorio's destroyed assembling machine, chemical plant and storage tank were the reference, looked at, never copied). Five wrecks serve the eight depots, plus one for the freighter, which lives with the freighter's art so each art area holds its own wrecks:

| `remnants/<name>/` | Wrecked from | Left by |
| --- | --- | --- |
| `cargo` | `source/provider-3.blend` | Provider, Request and Storage depots |
| `buffer` | `source/buffer-3.blend` | Buffer depot |
| `fuel` | `source/fuel-3.blend` | Fuel depot |
| `liquid` | `source/liquid-provider-3.blend` | Liquid Provider and Liquid Request depots |
| `liquid-buffer` | `source/liquid-buffer-3.blend` | Liquid Buffer depot |
| `../quinityn-freighter/remnants/freighter` | `../quinityn-freighter/source/quinityn-freighter.blend` | The freighter, delivering or driven |

The masters and `tools/build_remnants.py` are the wrecks' source; no wrecked `.blend` is committed. The builder opens a master and wrecks it with the seed in the wreck's `asset.json`, so the same master and seed always make the same wreck: everything above the lower body is crushed down and crumpled, a blast from one side caves it in and tears ragged holes over a burnt-out inside, loose fittings are thrown off and lie tumbled around it with bent shards of its own plating and paint, everything is sooted with paint burnt off, and the ground under it is scorched. Pipe stubs (the shape-keyed pipe adapters) stay whole. Thrown parts and shards land no farther from the centre than the profile's `reach`; `package_remnants.py` refuses any frame with something on its edge, so nothing is cut off.

The wrecks keep the depots' three paint masks, so each depot's corpse (`prototypes/remnants.lua`, one per depot) draws its shared wreck in its own colours: a red Provider leaves a red wreck, a blue Request a blue one. Each `sheets/<layer>.png` is one row of 512 px frames in the order the game turns the entity (north, then clockwise): four for depots, eight for the freighter. A corpse takes the direction of what died, so for the depots the mod shows half a turn from their artwork (Provider, Request, Buffer, Fuel), `sheet_order` in `asset.json` puts the artwork's south frame first. `previews/directions.png` shows every frame.

```sh
python3 assets/depots/tools/render_remnants.py      # add --name cargo for one; builds masters/wreck.blend, then renders
                                                    # (every wreck, the freighter's too)
.venv/bin/python assets/depots/tools/package_remnants.py    # add --name cargo for one
```

Rendering takes about a minute a frame. Like `render_depots.py`, it stops if that wreck's local renders came from other inputs: delete its `masters/` contents and `frames/`, then run it again. `validation.json` records the hashes of the wreck's `asset.json` (seed, directions, `sheet_order`), its master, the builder and the renderer, which `tools/check_blender_sources.py` compares with the committed files, so changing any of them needs the wreck rendered again. Each area's art check covers its own wrecks; CI's art checkout of an area also fetches the other area's `tools/`, and a change to the builder or renderer runs both art checks.

## Not yet implemented

These are static loading-state sprites. Moving belts and shutter animation are not drawn. Native tank ports are two-way.

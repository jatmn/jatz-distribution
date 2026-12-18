# UPS benchmark

The in-game benchmark packages the mod. Install [the pinned Bun release](releases.md) alongside Python before running it.

Players may run hundreds of depots and thousands of freighters on several surfaces for hundreds of hours, so the deliveries' cost per game tick matters as much as their behaviour. This page describes the benchmark, the baseline it was established with, and what pull requests must report.

## The map

`tests/factorio/ups-benchmark_0.1.0` builds the map when the save is created, from `layout.lua` and `presets.lua`. Both are plain Lua, so the in-game benchmark and the engine-free emulator build exactly the same map. On each surface (lab tiles, nothing else):

- a grid of junctions 16 tiles apart, joined by a randomised maze, so routes wind through U and S bends and branches end in dead ends;
- 12% of the remaining grid links added back as extra crossings, and dead-end spurs at 15% of junctions;
- every 8th grid line a 5-tile-wide road, with 30% of its links missing so traffic must drive around the gaps; all other roads 1 tile wide;
- provider and request depots in equal numbers beside 1-tile roads, with their loading zone on the road. 10% of request depots face a provider across the same road tile, so some deliveries cross a single tile; the rest go anywhere on the surface, up to about 500 tiles away in a straight line and much farther by road;
- 5 to 100 freighters (Transport Drones: drones) in each request depot; ten different items;
- every fourth provider keeping a minimum: a circuit condition on its own contents (`item > half a full chest`) switches it on only while it holds more than half a chest, so freighters' promises count against it and its promises are checked in full every second (the case of PR #67). They are chosen by their order, not by a random draw, so every depot stands where it did. Transport Drones has no circuit conditions, so its providers stay plain, and so do a revision's from before circuit conditions (#34) benchmarked with `--compare`; the report then gives each side's count;
- Fuel depots, one for every ten depots, kept full of solid fuel. Jat'z freighters fill up there by themselves; Transport Drones keeps its drones' fuel in the request depot, so it doesn't build them. They are placed last, from a random stream of their own, so the other depots stand in exactly the same places for both mods.

The benchmark mod keeps every depot busy: once a second each provider and Fuel depot is filled up and each request depot is emptied, a sixtieth of the depots each tick, so demand never stops. Jat'z request depots ask for a full chest (48 stacks) of their item. A full tank lasts 2,000 tiles, longer than the measured window, so each Jat'z request depot's freighters start with part of a tank, spread evenly from 5% to full across the depots, as after hours of play; some of them go to fill up during the run.

| Preset | Surfaces | Depots | Freighters | Road tiles | Warm-up | Measured |
| --- | --- | --- | --- | --- | --- | --- |
| `quick` | 1 (160 × 160) | 40 (5 of 20 providers keeping a minimum), and 4 Fuel depots | 1,048 | 4,443 | 1,800 ticks | 1,800 ticks |
| `standard` | 2 (352 × 352) | 160 (20 of 80 providers keeping a minimum), and 16 Fuel depots | 4,403 | 35,141 | 7,200 ticks | 3,600 ticks |
| `stress` | 3 (352 × 352) | 600 (75 of 300 providers keeping a minimum), and 60 Fuel depots | 16,293 | 52,476 | 7,200 ticks | 3,600 ticks |

The warm-up lets traffic reach a steady state before measuring (Transport Drones sends one drone per depot per second, so its fleets take about two minutes to get going). Results are only comparable on the same preset and the same map: changing `presets.lua`, `layout.lua` or the nauvis seed means recording the baseline again.

**Nauvis.** The benchmark builds its own surfaces, but nauvis, the game's first surface, still comes from the map generator, with biters. `tools/benchmark_ups.py` creates every save with the same seed (`NAUVIS_SEED`, passed as `--map-gen-seed`), so every save has the same nauvis: 35 enemy units near the spawn throughout the measured window, for both mods. Without a fixed seed, saves without biters measured about 0.45 ms less Jat'z script on the stress map, because freighters look for enemy units to run over only while there are some. Biters are part of real games, so that cost is always in the numbers.

## Running it

You need Factorio 2.1 (the free headless server is enough) and Python 3.13. Add `--data-dir` if your install keeps its data elsewhere, and `--timeout` (seconds per run, default 3600) for slow machines.

```sh
# Your branch against main, on your machine: what a pull request reports.
python3 tools/benchmark_ups.py --factorio /path/to/factorio/bin/x64/factorio --compare origin/main

# Only the working tree, or another preset.
python3 tools/benchmark_ups.py --factorio /path/to/factorio --preset stress --runs 1

# Transport Drones on the same map (a mod folder or zip), for the baseline.
python3 tools/benchmark_ups.py --factorio /path/to/factorio --preset stress --transport-drones /path/to/Transport_Drones
```

`--compare` packages the mod at the given revision with that revision's own `tools/package_mod.py` (from a temporary Git worktree) and the working tree with the current one, creates a save for each and runs them alternately, three runs each by default (`--runs`), so both meet the same machine state. Each run is Factorio's `--benchmark` over the warm-up plus measured ticks; only the measured ticks count. Workspaces, logs and saves stay under `.local/ups-benchmark/`. `--output FILE` also writes everything as JSON.

The table's columns, all medians over the runs:

| Column | Meaning |
| --- | --- |
| Mean update | Mean whole game update per tick, in ms. 16.67 ms is the most a tick can take for 60 UPS. |
| UPS | 1000 / Mean update: how fast this map alone could run. |
| Script | Mean `scriptUpdate`: all Lua, mostly the mod (the benchmark's own stocking is the same for every run). |
| Pathfinder | Mean `pathFinder`: the engine's path requests, including the mod's provider searches. |
| p99, Max | The 99th percentile and the slowest tick. A slow single tick is a visible stutter even when the mean is low. |
| Run spread | Slowest minus fastest run's mean: the noise on your machine. A change smaller than this isn't measurable. |
| Vehicles out | Mean freighters (drones) on the map, sampled every 10 s. |
| Delivered/min | Items emptied from request depots per minute. |

## Baseline

Recorded on November 7, 2026, when providers keeping a minimum were added to the map (PR #67), and not recorded again since. It predates the change to freighter loads of November 8, 2026 (PR #87): freighters then carried 10 stacks a trip, and now carry 2 before capacity research (the benchmark researches nothing), so today's numbers don't match these tables. Judge a pull request by its own `--compare` table; record a new baseline when the map changes. The recorded runs: all on nauvis seed 1340776561 (`NAUVIS_SEED`). Jat'z Distribution 0.1.4 from PR #67, run with `--compare` against `main` at `af9e714`, three runs each on both presets. Transport Drones 2.1.4 (Klonan/Transport_Drones `2.1-update` branch, commit `c5d0ce2`, the source of the 2.1.4 release): three standard runs and one stress run. Factorio 2.1.24 headless, base game only, on Linux with an AMD Ryzen 7 8845HS (16 threads) and 30 GB of memory, the machine of the earlier baseline. Both mods ran with their default settings, and nothing is researched. Transport Drones' request depots were kept fuelled, so its fuel bookkeeping ran but no fuel deliveries did; Jat'z freighters filled up at the Fuel depots. A first Transport Drones stress run, the last of a long series, measured 35.406 ms a tick with exactly the same vehicles and deliveries; run again on its own it measured 21.873 ms, as on November 6, so the first is left out as the machine's, not the mod's.

`main` takes the same conditions, but before PR #67 a provider's condition read only what it holds, and the benchmark fills every provider to a full chest each second, so they never switched off: `main`'s deliveries are the same as on the earlier map. With PR #67 freighters' promises count against them, so a provider keeping a minimum gets no more freighters once those already sent would take it to half a chest or below (the last one admitted takes its whole load, which may take it below), and fewer items are delivered (the change working, not a cost).

### Stress (medians)

| | Mean update | UPS | Script | Pathfinder | p99 | Max | Vehicles out | Delivered/min |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| Transport Drones 2.1.4 | 21.873 | 46 | 0.403 | 1.021 | 26.771 | 40.415 | 12,961 | 985,560 |
| Jat'z Distribution (PR #67) | 1.471 | 680 | 0.633 | 0.122 | 5.078 | 8.584 | 1,586 | 2,543,520 |
| Jat'z Distribution (`main`, `af9e714`) | 1.424 | 702 | 0.604 | 0.110 | 4.953 | 8.752 | 1,592 | 2,757,840 |

### Standard (three runs each, medians): what pull requests run

| | Mean update | UPS | Script | Pathfinder | p99 | Max | Run spread | Vehicles out | Delivered/min |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| Transport Drones 2.1.4 | 3.597 | 278 | 0.106 | 0.285 | 5.624 | 9.167 | 0.133 | 3,736 | 203,940 |
| Jat'z Distribution (PR #67) | 0.430 | 2,323 | 0.150 | 0.020 | 1.378 | 2.499 | 0.016 | 408 | 521,880 |
| Jat'z Distribution (`main`, `af9e714`) | 0.422 | 2,367 | 0.144 | 0.019 | 1.342 | 3.034 | 0.005 | 387 | 686,040 |

### What the baseline shows

- **Transport Drones' cost is its drones.** Almost all of its time is the engine moving about 13,000 units (`entityUpdate`); its script stays under half a millisecond.
- **Jat'z Distribution's script is small and spread out.** It keeps far fewer freighters on the road (each trip then carried up to 10 stacks, and the request depot's 48-slot chest limits what is still needed). Each depot and freighter is checked once a second in its own share of the second ([Spreading the work](design/spreading-the-work.md)), so the stress map's script takes under a millisecond a tick with no once-a-second spike. Its slowest ticks are Lua garbage collections in the mod's own state, whose last steps take longer the more engine objects the mod makes, so it makes few ([Spreading the work](design/spreading-the-work.md)): depots remember road lengths instead of asking the pathfinder for every search (each answer builds the whole route in the mod's state), and keep what they would otherwise read again. p99 is about 5 ms and the worst tick about 9 ms.
- **Providers keeping a minimum** cost about 2 to 3% more a tick with PR #67 (their promises are checked in full every second, in one pass), with no worse a worst tick, and deliver less because they now keep their minimum.
- Jat'z delivered more per vehicle (10-stack trips then, against Transport Drones' single stacks), so compare `Delivered/min` alongside the times.

### Earlier baseline (November 6, 2026, before providers kept a minimum)

On the map before providers kept a minimum, so not comparable with the tables above, kept for its history. Recorded all on nauvis seed 1340776561: Jat'z Distribution 0.1.1 making fewer engine objects per tick (mod code at `c7755e3`, run with `--compare` against `main` at `e207e78`, which has #49's spread checks), with the numbers from before #49 (`e54e75d`, recorded the same day), three runs each; fuel, research, circuit conditions and cargo paint; and Transport Drones 2.1.4 (`c5d0ce2`), one stress run and three standard runs, on the same machine and settings.

#### Stress (medians)

| | Mean update | UPS | Script | Pathfinder | p99 | Max | Vehicles out | Delivered/min |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| Transport Drones 2.1.4 | 21.806 | 46 | 0.411 | 1.024 | 26.925 | 37.561 | 12,961 | 985,560 |
| Jat'z Distribution (`c7755e3`) | 1.499 | 667 | 0.657 | 0.113 | 5.481 | 11.065 | 1,629 | 2,882,880 |
| Jat'z Distribution with #49 only (`e207e78`) | 2.487 | 402 | 0.999 | 0.332 | 11.969 | 19.389 | 1,640 | 2,474,400 |
| Jat'z Distribution before #49 (`e54e75d`) | 18.215 | 55 | 16.038 | 0.465 | 894.883 | 1,273.251 | 1,575 | 2,347,200 |

#### Standard (three runs each, medians)

| | Mean update | UPS | Script | Pathfinder | p99 | Max | Run spread | Vehicles out | Delivered/min |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| Transport Drones 2.1.4 | 3.543 | 282 | 0.106 | 0.278 | 5.436 | 10.171 | 0.098 | 3,736 | 203,940 |
| Jat'z Distribution (`c7755e3`) | 0.428 | 2,337 | 0.145 | 0.021 | 1.269 | 2.861 | 0.005 | 385 | 692,040 |
| Jat'z Distribution with #49 only (`e207e78`) | 0.611 | 1,635 | 0.221 | 0.046 | 2.747 | 4.752 | 0.021 | 416 | 494,280 |
| Jat'z Distribution before #49 (`e54e75d`) | 1.050 | 952 | 0.635 | 0.047 | 31.510 | 44.944 | 0.012 | 412 | 484,320 |

Before #49, every request depot's once-a-second dispatch ran in the same tick, and each provider's unpromised stock was worked out by looking at every trip in the game. The earlier baselines (random nauvis) agree within noise: on November 5, `df05b7e` took 18.237 ms a tick on the stress map (worst tick 1,251.193 ms) and Transport Drones 21.968 ms. The first baseline (November 4, `e157cec`, before fuel) had Jat'z at 39.638 ms mean and a 2,800.848 ms worst tick on the stress map, and 1.538 ms and 73.421 ms on the standard map. `--compare e157cec` on the standard map gives 1.630 ms before and 1.056 ms after (-35.2%), with the worst tick from 73.724 to 45.566 ms. It comes with far fewer deliveries, though: freighters drive at half their old speed since #31, and items delivered per minute fell from 1,173,360 to 484,320 with about the same number of freighters out, so that drop wasn't a fix of the dispatch cost.

## Pull requests

A pull request that can change what the game does each tick includes the before and after table from `tools/benchmark_ups.py --compare origin/main`, run on the contributor's machine (`.github/pull_request_template.md`). That means changes to:

- `control.lua` or `scripts/`;
- `data-final-fixes.lua`, or prototypes the game simulates: entities, units, tiles and collision layers (the freighter, the depots, roads, the off-road layer);
- what runtime settings do, or their defaults;
- the benchmark or the emulator themselves.

Changes that can't touch a tick's work don't need it, and the section says "Not applicable" with the reason (the owner's call, November 6, 2026). These include recipes, technology costs and unlocks, item order and stack sizes, locale, icons and artwork, documentation, and tooling outside the benchmark.

Because both columns come from the same machine, the percentage change in Mean update, and the p99 and Max, are what reviewers judge; the baseline above shows where those numbers sit against Transport Drones on the stress map. A change that adds work per depot, freighter or trip should also be tried on `--preset stress`.

## CI: the UPS benchmark check

Dependabot-authored pull requests skip this job and its comment. Pushes to `main` and merge groups still run the job.

CI has no Factorio, so its **UPS benchmark** check (the `ups` job in `.github/workflows/ci.yml`) runs `tools/test_emulate_ups.py`, then `tools/emulate_ups.py --base <base>` on the `standard` preset, for pull requests that change the Mod area (which includes the benchmark and emulator) and adds its table to the check's summary and to a comment on the pull request (one comment, edited on later pushes; pull requests from forks get a read-only token, so for them the table is only in the summary). `tests/lua/ups-emulator.lua` loads the real `control.lua` and `scripts/` (and reads `prototypes/`), from each revision, with Lua 5.2 against a fake runtime on the same map, with the same stocking: path requests are answered a tick later with the shortest road route, freighters drive it at the speed the mod gives them (so fuel burns, and a dry freighter crawls), stop commands complete after their wait, and `on_tick` runs every tick before the `on_nth_tick` handlers, as in the game. There are no enemies, so no freighter looks for any to run over. It counts exactly the Lua instructions the mod's own code executes in each measured tick, and nothing of the fake's: every function and computed property of the fake runtime is wrapped in one boundary that stops counting while the fake works (inventory loops, path answers, freighter movement) and takes off the boundary's own few instructions. It reports the mean, the 99th percentile and the worst tick. Instruction counts don't depend on the machine, so before and after differ only by the change, and repeated runs agree exactly. It also reports calls into the runtime's functions (`get_item_count`, `request_path`, `create_entity` and the like; property reads aren't counted), path requests and unit commands, which stand for work in the game's C++ that the emulation can't time. `tools/test_emulate_ups.py` checks the boundary: inert work added to a fake method or property must change nothing, and a loop added to a mod handler must add exactly its own instructions. Fake prototypes are plain tables, and a method on one may run only before the measured ticks (the mod caches what it reads), where no count would show it missing the boundary. So the emulator checks before it runs that every function in them is wrapped, and the test checks that an unwrapped one is refused.

It can't measure the engine's own cost (pathfinding, unit movement), so it complements the in-game benchmark rather than replacing it. A rise of more than 5% (`--warn`) in the mean or worst tick is flagged as a warning; the check fails only if `tools/test_emulate_ups.py` fails or the emulator itself breaks on the pull request. If the base revision can't be emulated, the table shows only the pull request's numbers. To run it locally: `python3 tools/emulate_ups.py --base origin/main` (the default preset is `standard`, about 20 seconds for each of the two revisions; `--preset quick` takes about a second; `--lua` names the Lua 5.2 interpreter, `lua5.2` by default).

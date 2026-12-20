# Test results

The latest test result for each area of the mod. When you test an area again, replace its entry rather than adding another; superseded rounds stay in git history. Screenshots and reports from before November 3, 2026 are kept in the private `jatz-distribution-archive` repository.

## Space platform freight (December 19, 2026)

On an L-shaped magnetic road, a Vortizer with 100 kJ ran dry returning with a copper plate. On `b5fa03c` it failed the eastbound heading check at tick 710. With the correction it faced east within half a sprite direction throughout the sampled tile and delivered the plate. A longer headless run measured 180° south and 90° east on the two straight sections at a crawl speed of 0.0066 tiles per tick.

Factorio 2.1.25 headless on Linux passed the packaged 0.1.15 development build with and without Space Age. The base game had no maglev settings or prototypes. The Space Age run checked the technology, science cost, two recipe unlocks, English names, bills of materials and startup defaults. Platform assemblers crafted both products. On Nauvis, player settings paste and handcrafting failed for both recipes, including with planetary use enabled.

A separate headless scenario compared 16 deliveries by normal-quality Quinityns on Nauvis and Vortizers on a platform. Both fleets changed speed in transit at levels 1, 4 and 6, reaching 1.2, 1.8 and 2.2 times base speed. Each trip kept its original load. At capacity levels 0, 1 and 10, each fleet delivered 200, 300 and 1,200 iron plates per trip or 750, 1,125 and 4,500 water.

The check mod verified the vehicle icons on all 25 upgrade entries and their effects. The Bonuses panel also showed both vehicles with Vortizers enabled, including with planetary use on. Opting out or disabling Space Age left just the Quinityn in all three places.

A Vortizer delivered 100 iron plates and parked again whether the hub paved the road before or after supplying the vehicle. On bare foundation, the Vortizer waited for paving.

A platform hub paved 52 tiles and supplied a replacement after a Vortizer was destroyed. The replacement delivered 25 iron plates. An uncommon Vortizer delivered 500 water on a separate three-wide lane. On Nauvis, a depot had a rare Quinityn awaiting pickup when magnetic paving arrived. Its order for one uncommon truck switched to exactly one uncommon Vortizer and the rare Quinityn pickup stayed intact. A break in the route blocked the delivery until repaired. Reloading the same save with planetary use disabled stopped only planetary trips. Disabling the whole feature restored the platform foundation and the original sand on Nauvis.

Headless translation checks resolved **Enable Vortizer freighters** and **Allow Vortizer freighters on planets** with the Vortizer icon. **Road stack size** showed both icon references with Space Age. Both sprites stayed available after opt-out. Without Space Age, the ordinary road setting kept its original label and icon. The two road items matched at 1, 80, 250 and 10,000 tiles per stack. Magnetic road kept its original weight.

The packaged item, recipe and vehicle translated to **Vortizer freighter** with the approved description. All 218 vehicle variants shared the vehicle keys. Both suites also passed with Blueprint Sandboxes 3.3.0 loaded. Before the fix, a force lab with magnetic paving showed a Quinityn in the slot and on the pipette. Right-clicking with two Vortizers left both in hand. The corrected panel requested one Vortizer in remote view and accepted one from the cursor in god mode. Without the mod, a surface with the same name kept a Quinityn.

In a personal lab with planetary use off, a Vortizer parked on bare foundation and delivered 25 iron plates after paving. The same delivery passed with Blueprint Sandboxes building the road from tile ghosts. An ordinary depot in the same lab still ordered a Quinityn.

The six sprite sheets passed clipping and layer checks across all 64 headings. The owner approved the daylight and night artwork shown in Blender renders. The [platform delivery](../portal/gallery/01a-vortizer.jpg) and [magnetic road at dusk](../portal/gallery/01b-magnetic-road.jpg) were captured in the full client during the [December 20 check](#in-game-media-december-20-2026).

The standard in-game benchmark delivered 265,200 items per minute with 1,512 vehicles out on both `4881bb9` and the feature branch. The table gives medians over three runs per version.

| Build | Mean update | 99th percentile | Slowest tick |
| --- | --- | --- | --- |
| `4881bb9` | 1.208 ms | 3.255 ms | 5.983 ms |
| With shared research icons | 1.220 ms (+1.0%) | 2.958 ms | 7.247 ms |

## Depot panel refresh (December 8, 2026)

Branch `cursor/panel-refresh-0a5a` (PR #170), rebased onto `main` after #177 split the depot GUI into `scripts/depot-gui-circuit.lua` and `scripts/depot-gui-fleet.lua`. Lua 5.2.4. No Factorio binary in this environment, so the headless GUI scenario was not re-run.

- `tests/lua/panel-refresh.lua` (via `tests/lua/control-events.lua`) passes with refresh writing every open control from the depot, including ghost tags, while leaving circuit constants and ghost fleet counts alone during typing.
- `python3 tools/test_mod_setup.py PanelRefreshTests` passes after updating the guard for the split modules.
- StyLua, Luacheck and Ruff clean on the touched Lua files.

## Missed turns, blocked deliveries and depot removal (December 20, 2026)

In a 10,600-tick replay on Quinityn, a fast freighter missed the turn into a one-tile loading bay. On `2343bf4` it returned to a full provider and dropped 1,200 copper plates. With the fix the same truck stopped, retried the turn and delivered all 1,200 plates. Neither run left a wreck. The replay used Space Age and the save's versions of Yuoki, Yuoki Engines and Yuoki Quinityn, with other third-party mods omitted.

Factorio 2.1.28 headless on Linux passed the packaged mod in the base game and Space Age. The same loaded truck waited through a six-second road closure and delivered all 20 gears after repair. A freighter carrying equipped armor retried a failed approach, waited for space and delivered the armor intact. Changing the request killed an empty truck and robots replaced it. Removing a depot mid-trip dropped all ten wooden chests beside the truck and left only the two parked freighters at the depot.

The Lua 5.2 tests covered repeated route failures, a late pickup search answer, priority until unloading finishes, interrupted fluid stops and continued delivery after the provider disappears. A saved provider return resumed delivery when the request matched and ended when the requested item had changed.

On `7a8447a`, the researched truck overshot a provider bay one tile off the road in both the base game and Space Age. With the approach fix it stopped on the marked tiles nine tiles apart and delivered five loads of 400 plates. The force raised its speed to five times base during the first turn. The approach limit held until the truck stopped and it regained its full speed at every stop. The Lua tunnel test also checked that the last leg still slows for the bay after a configuration change during a crossing.

In a separate headless sweep of 26 speed levels and ten spacings from 3 to 39 tiles, the old drive logged 18 failed commands and left nine deliveries unfinished after 1,800 ticks. With the fix, all 260 deliveries finished without a failed command. Every stop was within half a tile of the sign's centre. Closing the request bay for 360 ticks during the turn kept the truck and its cargo waiting until the tile was restored.

## Release tooling (December 8, 2026)

Branch `cursor/backport-release-metadata-guards-c5d2`. Python 3.12.3 and Lua 5.2.4 on Linux. No Factorio run: the change is release metadata, the release workflow, and documentation. `info.json`'s `date` is not read while the game runs.

- Backported the shared guards from Yuoki Engines #32 and Yuoki #55 that this repository did not already have. Note paths are read with `git ls-tree -r -z` into a checked file, so a failed listing fails the job and a name such as `café.txt` is copied intact. Both regular blob modes, `100644` and `100755`, are notes. `validate_notes` treats one entry as the bullet plus its continuation lines, so two different bullets may share a wrapped line, and it rejects an empty category and a repeated whole entry. A local retry with no `--date` and no new fragments validates before it updates `info.json` or clears fragments. The stable-date check rejects a later impossible `YYYY-MM-DD` in the newest section. A local `--date` restamp is refused when that version's release tag exists locally or on origin, when the origin lookup fails, or when the checkout has a `.git` entry Git cannot read. A directory with no `.git` entry still accepts `--date`. The release workflow still does not pass `--date`. The stamp test uses `2031-02-04` when the committed newest date is already `2031-02-03`. The stale-main test runs the workflow's real `read_main_tip` and comparison for a failed `ls-remote`, a moved `main`, and the current `main`.
- `tools/test_releases.py`: 45 tests passed. `tools/test_ci_changes.py`: 22 passed. `tools/test_portal_page.py`: 7 passed. Also passed: `test_apply_rulesets.py` 5, `test_art_dependencies.py` 1, `test_check_blender_sources.py` 20, `test_depot_lua.py` 3, `test_emulate_ups.py` 7, `test_mod_setup.py` 16, `test_pullfrog_command.py` 12.
- Ruff 0.17.3 on `tools/release_metadata.py` and `tools/test_releases.py` passed. actionlint 1.7.12 passed. `git diff --check` passed.
- `tools/test_mod.py`, `tools/test_factorio.py`, and `tools/test_depot_art.py` were not run: this machine has no Factorio binary. The UPS benchmark is not applicable. The change does not affect what the game does each tick.

## Liquid freighter storage dispatch (December 6, 2026)

Factorio 2.1.26 headless and Lua 5.2.4 on Linux. With 75 freighters and enough demand and supply for the whole fleet, the capped PR head `148b6b5` sent 12 freighters per depot in three seconds. Both the base game and Space Age checks dispatched all 75 per depot after removing the cap. The liquid request and buffer depots each received 56,250 fluid from two suppliers.

The Lua scheduling tests check that an ordinary depot can take the nearby load when its answer comes first and that the storage fleet immediately uses the farther supplier. A fleet that changes its requested fluid waits for the new group's check. The loading and unloading stops still last 60 ticks each.

A headless dispatch burst with 12 water fleets and 500 steam suppliers on the same surface sent 253 freighters in 180 ticks on both revisions. Sharing the liquid supplier scan took median mean script time from 1.066 to 0.445 ms per tick across three paired runs. The Lua test checks that two simultaneous follow-ups share one scan and reserve only the five loads available. When both depots go for the last remembered load, the losing depot reports no supply.

## Standing depot blueprint overlays (December 6, 2026)

PR #167, Factorio 2.1.25 headless on Linux and Lua 5.2.4. The original PR head kept the standing buffer's non-default priority and left Request from buffer depots enabled in the Lua fixture.

- The packaged base game and Space Age checks passed. Pasting over a buffer restored default priority, turned off robot access, and reset the circuit condition. A liquid request depot applied its blueprint's freighter storage and buffer preference.
- The Lua control-event suite checks the saved settings payload, preserves a legacy overlay's missing preference, and verifies that an identity tag on the source blueprint entry cannot redirect the settings entity. The test also detects a broken tag copy and a tag read without applying the setting.
- Mod setup, UPS emulator tests, release and portal tests, package verification, and static checks passed.

## Asphalt Roads Patched compatibility (December 5, 2026)

Factorio 2.1.25 headless on Linux. The check mod reproduced the off-road collision on `c442d7e`. The packaged change passed the base game and Space Age suites with Asphalt Roads Patched absent, with its 1.6.0 source build, and with that build's marking groups disabled through startup settings.

- The checks cover plain and marked asphalt collision masks, loading-zone tiles left in place by depots, deliveries along mixed roads and through asphalt tunnel mouths, and road monitor readings across asphalt.
- The road cut and repair fixtures use marked asphalt when available. Freighters returned cargo after the cut and resumed service after the repair.
- A wall across the only lane blocks dispatch. Dispatch resumes after silent destruction of a wall built on asphalt or paved under later, and after raised destruction of a wall created without a build event. The silent-removal checks failed with the original obstacle handlers. Updating a save containing the blocked lanes also restored dispatch on removal.
- The Lua 5.2 setup suite, emulator tests, release and portal tests, package verification, and static checks passed.

## Depot ghost configuration (December 5, 2026)

Branch `fix/configure-depot-ghosts` based on `c442d7e`. Factorio 2.1.26 headless on Linux and Lua 5.2.4.

- The remote-view regression fails on the base and passes in the packaged mod. The engine opens the request and liquid buffer ghost GUIs. The fixture edits their actual fields through the registered handlers and reopens the item panel to verify persistence.
- Building the item depot by hand keeps its request, minimum load and buffer preference, and queues three freighters. A construction robot builds the liquid buffer with its fluid request, priority, freighter storage and circuit condition. Both scenarios passed with the base game and Space Age.
- The review regression checks that script-placed blueprint settings populate the ghost before editing, that a legacy freighter insert plan supplies the displayed count until edited, and that a stale circuit editor preserves a signal when editing the constant.
- The follow-up regression also checks that a stale item or fluid chooser preserves the saved amount (including zero), that a ghost request fits the chest it builds at normal and rare quality, and that an incomplete circuit constant leaves the saved condition intact. Changing Full loads only to true survives construction, and a blueprint overlay's explicit zero replaces an earlier fleet target. The packaged suite passed with the base game and Space Age.
- Pressing Enter during an incomplete ghost circuit edit restores the saved constant in the field. The new assertion failed on `c2282dc` and passes with the confirmation handler.
- Mod setup, release, portal and static checks passed. Graphical layout and physical mouse input remain unverified.

## Depot settings sections and road network monitor (December 4, 2026)

Issue #148 on `feat/depot-settings-sections` (PR #150), based on `342a4aa`. Lua 5.2.4 harness on Linux (`tools/test_mod_setup.py`, `tools/test_emulate_ups.py`, `tools/test_releases.py`, `tools/test_portal_page.py`, `luacheck`, `stylua`, `ruff`); Factorio 2.1.26 headless suite verified via Pullfrog on PR #150 (`412ddba`) in both the base game and Space Age.

- `tests/lua/control-events.lua` verifies the Concept C `inside_shallow_frame` / `subheader_frame` / `repeated_subheader_frame` section ordering and empty-section omission across all eight depot types plus the Mining Drones depot, legacy untagged panel rebuilds on `refresh()`, and strict Factorio 2.1 `LuaStyle` spacing validation on GUI elements.
- Road network monitor regressions verify that `connect()` includes storage depots in both `supply` and `providers` readings, that switching readings updates both the combinator output and the live `Output signals` grid immediately (confirming buffer-only signals drop from the grid), and that virtual signals (`virtual-signal/<name>` sprites and `prototypes.virtual_signal` tooltips) and omitted-type item signals render cleanly.
- All 16 `tools/test_mod_setup.py` tests, 7 `tools/test_emulate_ups.py` tests, 14 `tools/test_releases.py` tests, 7 `tools/test_portal_page.py` tests, and locale rich-text/placeholder checks passed. Engine-free UPS emulation (`tools/emulate_ups.py --base origin/main`, preset `standard`) measured +0.0% across all metrics; no local Factorio binary was available on this host to run `tools/benchmark_ups.py --factorio`.
- The [December 20 captures](#in-game-media-december-20-2026) show the depot panels and monitor. Interactive tooltip checks remain open.

## Depot circuit outputs (December 4, 2026)

Issue #152 on `fix/depot-circuit-outputs`, based on `843eba9`. Factorio 2.1.25 (build 88022) headless on Linux, with Lua 5.2.4 for the harness.

- `tests/lua/circuit-outputs.lua` fails on `843eba9` and passes with the change: requested amount, freighters present and wanted (a lost freighter's replacement target), storage depot cargo not counted as fleet, Fuel depot liquid fuel, liquid own tank and parked fluid (only while Use freighter storage is ticked), segment mode updated on load, wire colors and player wires (also after another mod destroys the combinator), network-mode conditions leaving out the depot's own signals, replacement and clones. `tests/lua/control-events.lua` checks the panel's "Also sends" row.
- A headless probe with powered combinators: a decider reading "Depot requested amount > 100" from a request depot for 125 wood output its signal, and an arithmetic combinator turned Freighters present 3 into 30.
- **Graphical client (owner, December 4, 2026):** no terminal or icon on wired depots, the signals on the wire (item and liquid request and buffer depots), the three signal icons in the picker, and the panel's "Also sends" line. A first try showed the old terminal because the zip was the earlier build (both are `jatz-distribution_0.1.11.zip`).
- `tools/test_mod.py` passed with the base game and Space Age. On the depots' own red wire: a request depot with 50 wood and a request for 125 sent 50 wood and Depot requested amount 125, with its green wire (output off) empty and signal-E equal to its empty slots; Fuel depot coal and petroleum gas; a liquid provider set to send its pipe segment switched to its own tank. No combinator for an item provider or an unwired depot, and none once a wire was removed.
- Setup, emulator, release, portal, CI-routing and lint checks passed. Engine benchmark mean update -0.3%; emulation +0.5% Lua instructions per tick.

## Depot request quantity (December 3, 2026)

Issue #138 on `queue/depot-138`, based on `fa6e8ec`. Factorio 2.1.25 (build 88022) headless on Linux, with Lua 5.2.4 for the event harness.

- The control event harness reproduced leading zeros on Enter and after a pause before the fix. Both checks now pass. The harness also verifies that the field preserves text during typing, keeps an empty zero-quantity field blank, and displays capacity limits.
- The packaged mod passed `tools/test_mod.py` with the base game and Space Age. The `drop-freighters` scenario supplies GUI input to the production handlers and confirms `0000` becomes `0` in the real numeric textfield on both item depot panels. The scenario failed when the original request GUI was substituted.

## Freighter network window (December 5, 2026)

Branch `fix/network-depot-filters` based on `45dd7c8`. Factorio 2.1.26 headless on Linux and Lua 5.2.4.

- The network scenario reproduced Storage stock appearing under Providers on the base branch. The packaged changes passed in the base game and Space Age. The scenario checks separate Storage stock and depot counts, initial selections, provider-only and storage-only rows, request and buffer shortages, an empty selection, and liquid filters that leave the Items tab alone.
- The Lua control-event harness verifies filtering without rescanning, independent Mining Drones selection, preserving the current page when toggling a depot type on the other tab, and rebuilding a saved window with a snapshot from before the Storage split. Repository-wide static checks passed.
- The graphical client check is pending for the button states, column alignment and seven-row fit.
- Moving the Lua network event fixture into `tests/lua/network-events.lua` kept all 711 control-event checks passing and brought the tracked tests below the CI size limit.

## Z-key freighter drops: passed (November 16, 2026)

Branch `fix/z-drop-freighter-absorption`, based on `51c25b6`; Factorio 2.1.25 (build 88022) headless on Linux, Lua 5.2.4.

- The Lua event regression (the single-item-drop registration) and the leftover-removal regression fail before the fix and pass with it. `tools/test_mod.py` passed with base and Space Age, including the `drop-freighters` scenario. Setup, emulator, release, portal, package and lint checks passed; engine benchmark and emulation unchanged.
- **Graphical check passed (owner-confirmed):** Z-dropping loads the depot and loaders do not immediately extract the dropped freighter.
- **Known gaps:** the exact event order was not instrumented, and modded inserter and loader variants were not recorded. The headless scenario supplies the event payload to the production handler because the engine cannot raise this event by script.

## Minimum items per load (December 4, 2026)

Issue #139 on `queue/depot-139`. Factorio 2.1.25 (build 88022) headless on Linux and Lua 5.2.4.

- The Lua GUI and logistics suites passed. They verify input normalization, two-way control updates, settings persistence, and thresholds for stock, demand, and vehicle capacity.
- The packaged mod passed `tools/test_mod.py` with the base game and Space Age. A buffer leaves 20 items at the nearer provider, collects 35 from a farther source with a minimum of 30, and waits with 15 still needed.
- The headless depot-panel scenario verified the actual slider and text field, including a value that expands the slider range. The blueprint overlay fixture applied positive and zero settings to a standing depot, and clearing a pasted minimum restored the saved Full loads only preference. Graphical layout remains unverified.

Issue #155 on `fix/minimum-load-controls-155`, based on `208db3f`, used the same Lua and Factorio versions.

- The Lua event regression failed on the original request panel and passed with the fix. It covers open panels, refreshes, stale input events, and both directions of the exclusion on item request and buffer depots. A saved positive minimum stays editable when it overrides a saved Full loads only preference.
- The packaged mod passed with the base game and Space Age. The `drop-freighters` scenario checked both real minimum inputs on each item depot and verified replacing a positive minimum after temporarily emptying the field.
- The review regressions failed on the original PR head and pass after the follow-up. They check immediate restoration after rejected input, replacing a saved minimum, and preserving newer settings changed before a blank edit or before it is confirmed.
- **Graphical check passed (owner-confirmed).** The item request and buffer depot panels passed the manual control checks.

## Storage depot paint (December 4, 2026)

Issue #146 on `fix/storage-depot-yellow`, based on `f2d1b50`. Factorio 2.1.25 (build 88022) headless on Linux.

- The data-stage check rejected the original red paint. The packaged mod passed with the base game and Space Age, including checks for matching yellow paint on all four building directions and the wreck, and the Storage icon on the item, building and wreck. The placement fixture still checks the facing of each spawned Storage wreck.
- The regenerated icon matched its committed pixels at all four mipmap levels.
- The standalone artwork fixture's sprite references resolve against the sheets staged by its runner. Its headless placement, rotation, pipe and save reload checks passed.
- **Graphical check passed (owner-confirmed).** The Storage depot's yellow building, icon and wreck were verified in game.

## Storage depots (December 5, 2026)

Storage filters on `feat/storage-depot-logistic-filters`, based on `c442d7e`. Factorio 2.1.26 (build 88119) headless on Linux x86-64 and Lua 5.2.4.

- The packaged base game and Space Age checks passed. Storage freighters left nonmatching trash and actively requested stock at the source. The Lua quality fixture changed a filter's quality after dispatch and verified that the freighter left the excluded cargo at pickup.
- Real logistic robots delivered all four filtered items to the opted-in depot, including a matching quality with Space Age. They placed items outside the filter in ordinary storage, accepted an additional item after the filters were cleared, and left the depot with robot access off alone. The same fixture failed on `c442d7e`. The follow-up case failed on `b347b28` and passed with the repair in both modes. With the only usable slot partly filled, robots could add matching plastic while a battery waited in the intake. When another slot opened, the battery moved into the depot.
- The headless depot panel created four Factorio item-and-quality pickers. The scenario supplied the GUI change payload directly to the registered handler, captured a sparse fourth-slot filter in a real blueprint, and verified that it survived applying the tags. A storage ghost could clear its first slot and select the fourth, and building it kept the edited filter. Settings paste and recovery of staged stock when mined also passed. Graphical-client layout has yet to be checked.
- Base game and Space Age also passed the storage intake transition checks. The real clone event kept the selected filter and installed its intake. A road circuit condition left robot access alone. Force changes moved the intake on the next mod tick, and the native chest circuit closed and reopened it as its signal changed. A Lua regression confirmed that edits to a filter snapshot leave the depot and captured settings alone until the validated setter is called.
- A second native circuit case wired a storage depot while its access was off. After the regular check found it, a brief signal between scheduled checks opened and closed its intake. The case failed on `d3122c5` and passed with the discovery fix in both Factorio modes.
- The initial standard engine UPS comparison against `c442d7e` measured 1.308 to 1.325 ms per update (+1.3%), with the same freight throughput. This preset uses provider and request depots.

Issue #147 against `main` at `a278f6d`. Factorio 2.1.25 (build 88022) headless on Linux x86-64 and Lua 5.2.4.

- The packaged mod passed with the base game and Space Age. Storage collected trash from both eligible depot types, left the current requests and opted-out stock alone, and supplied the request depot from storage at priority 5 ahead of a nearer provider and preferred buffer, both at 10. With one usable slot holding damaged furnaces, storage skipped a nearer intact load and combined seven matching single furnaces from a farther mixed offer into one trip.
- The headless storage fixtures also checked that limited pickups preserve the wear on repair packs and magazines, that a count-full stack can absorb remaining durability, and that three partly used repair packs fit across the freighter's cargo without a return trip.
- With two collectors sharing one source, the nearer freighter took its two promised repair packs and left one for the farther collector. A separate fit case collected twenty packs in one trip where the earlier search collected four.
- The Lua dispatch fixture rejects four stacks of intact repair packs without allocating a temporary inventory when the full collector has room for only 50 durability.
- The headless depot panel showed the default of 5. The default left no blueprint priority tag, and an explicit priority of 8 survived blueprint tags and settings paste. Freighters and robot requests in the main cargo inventory did not affect the saved fleet count.
- The Lua dispatch harness confirmed that storage at 5 beats a provider at 10 with the buffer preference off. Between storage depots, higher priority wins and equal priorities use the shortest road, including when the closest depot in a straight line needs a detour.
- Lua regressions confirmed that a full collector with eligible trash allocates no temporary inventories, that search completion and pickup recheck eligibility, that in-flight collection reserves destination capacity, and that overflow returns to the source with its quality when storage fills in transit. The rendered scene was not checked in the graphical client.

Issue #153 on the same engine verified the Storage depot chest at its default 48 slots and at a distinct 64-slot startup override, in both the base game and Space Age. The regression failed on the original code because the startup setting was missing.

## Buffers pull by priority: passed (automated)

PR #112: the feature on November 15, 2026 (against `main` at `a826850`), its review repair on November 16 (`7bbe417`, against `51c25b6`); Factorio 2.1.24 headless on Linux, base game and Space Age.

- `tools/test_mod.py` passed: with the startup setting on, item and liquid buffers at priorities 2, 5 and 8 moved stock upward, and the liquid kept its 80 degrees. A buffer pull whose source was replaced by a request depot on the way now takes nothing there; the new check fails on the previous revision.
- `tools/test_mod_setup.py`, the emulator tests, lint, release, portal and package checks passed. The benchmark (default settings, existing map) was unchanged; it does not measure a large network of opt-in buffer chains.
- No graphics changed; no graphical-client check was done.

## Trash unrequested (December 3, 2026)

Issue #140 on `queue/depot-140`, based on `fa6e8ec`. Factorio 2.1.25 (build 88022) headless on Linux and Lua 5.2.4.

- The packaged mod passed `tools/test_mod.py` with base and Space Age. Both item depot types offer unrequested stock as inventory and requests change. Disabling the checkbox stops the offer. Pasting a blueprint over an existing request depot applies both on and off settings.
- Lua logistics checks verify quality matching and existing promises. The control-event suite verifies the panel, settings paste and blueprint restoration with the checkbox on and off.
- Graphical layout remains unverified. Storage depot collection is tracked in #141.

## Quality: passed (automated)

**November 14, 2026.** Rebased onto `016bc60`; Factorio 2.1.24 (build 87808) headless on Linux, base game and Space Age with Quality.

- `tools/test_mod.py` passed, including the `quality` and `bonuses` scenarios; against the base the quality scenario fails. `tools/test_mod_setup.py` passed, including `tests/lua/quality.lua`. Lint and emulator tests passed. Seven review rounds' defects are fixed, each with a check that fails before its fix.
- The owner found the panel's comparator between the item and its amount; a "Quality" row under them now holds it.
- Benchmark against `016bc60`: same vehicles and deliveries; the emulator reports +2.7% mean Lua instructions.
- **Not checked:** the request panel and freighter slot tooltip in the graphical client, and an open panel's save and load in the engine (checked with the real handlers only).

## Explicit runtime states: passed (automated)

**November 9, 2026.** Refactor against `af0429c`; Factorio 2.1.24 headless on Linux. See [Runtime state and transition ownership](runtime-state.md).

- `tools/test_mod_setup.py` passed, with lifecycle invariants at each logistics checkpoint. `tools/test_mod.py` passed with base and Space Age, including the `undo` scenario. Lint, release, package and emulator tests passed.
- **Known gap:** the engine runs use fresh scenarios; migration callback ordering is covered by the Lua harness, not by a captured player save.
- The emulator reports +3.3% mean Lua instructions with identical deliveries; the in-game comparison establishes no speed change.

## Mod: passed (automated)

**November 3–8, 2026.** `tools/test_mod.py` with Factorio 2.1.24 (build 87808) headless on Linux, loading the packaged `jatz-distribution_0.1.0.zip`, base game and Space Age: every check passed, as did the Lua harnesses against a fake runtime. Notes:

- The freighter's 0.9 × 2.7 box is stored by the engine as 0.898 × 2.695.
- A freighter killed by a script (`LuaEntity::die`) fails its command with its health still showing; it is counted as lost and replaced.
- Factorio drops a freighter request when part of it is filled by hand (5 asked, 1 put in); the rest is requested again. Seen in the owner's game too.
- The undo key press can't be scripted (test scenarios aren't simulations; no call applies an undo item).
- Mining Drones (November 5, on `3267fc0`): passed with Mining_Drones 2.1.1, Mining_Drones_Remastered 2.3.0 and Mining_Drones_Mod 2.1.1. The ore was put in the output by script, not mined by drones.
- Milestones 1.5.2 (November 5, on `d0caa8f`, zipped from its GitHub release commit `45532bd` since the portal zip needs a login): the preset addon loaded with no warnings.
- Cargo colors with overhaul mods (data stage only): measured with Bob's and Angel's `dev2.1` branches. Krastorio 2 has no 2.1 version and its data stage fails on 2.1, so it is unmeasured.
- Corner turns: the delivering freighter's box was narrowed from 0.8 to 0.4 tiles; `rotation_speed` and splitting the command at the corner left the path unchanged.
- A save made by the PR's first version, with a freighter on its way, loads and finishes the delivery (one-off check).

In the graphical client:

| Check | Result |
| --- | --- |
| Freighter at 60% size (sprites and boxes) | Untested. The owner saw 75% in play up to November 3, 2026, then asked for 60% |
| 64 px icons: depots face south, the freighter heads south-east | **Passed:** owner, November 3, 2026 (inventory and Factoriopedia) |
| Loading zone marking | **Passed:** owner, November 3, 2026. Moved from `decals` to `ground-patch-higher2` after the owner saw plants drawn over it: untested since. Decoratives cleared from the zone: untested |
| Menu placement, directly above the car and tank row | **Passed:** owner, November 3, 2026, alongside the Yuoki mods |
| Request panel, and Copy and Paste settings between request depots | **Passed:** owner, November 3, 2026 (first version; unchanged since) |
| Freighter slot in the request panel: remote-view requests and removal, pipette (Q) | **Passed:** owner, November 3, 2026 |
| Buffer depot panel and "Request from buffer depots" | **Passed:** owner, November 3, 2026 |
| Priority slider | Buffer panel seen by the owner, November 3, 2026 (slider moved above the request at their request); provider panel untested |
| Liquid depot panels, deliveries and robot-delivered freighters | **Failed** for the owner, November 3, 2026: no liquid provider panel, and a liquid request depot crashed (`Unknown filter type: is-parameter`). Fixed: panels anchor to `pipe_gui` (2.1 removed `storage_tank_gui`) and the fluid chooser uses fluid filters only. Retest pending |
| Request ghosts after a freighter is put in by hand | Factorio doesn't redraw them for script changes; reopening the window flashed it, so (owner's choice) the ghost updates on the next open and the panel's "+N" shows the live count. Owner checked the flash version; panel version untested |
| Freighters stopping to load and unload | Retest pending. The owner reported the original pause too long and the truck disappearing; the loss did not reproduce headless |
| Enemies, freighter wreck, slower driving | Retest pending |
| Corner turns with the 0.4-tile box | Untested. The owner chose the swerve as more natural from a replay of the measured paths, November 6, 2026 |
| Wrecks (look, size, shadow, paint, facing) | Untested; packaged frames in `assets/depots/remnants/*/previews/directions.png` |
| Cargo paint colors; alt-mode icon size and placement | Untested |
| Status light; compact freighter line; Copy and Paste settings and blueprints; ctrl+click into a request depot | Untested |
| Undo of removed depots | Untested (the key press can't be scripted) |
| Depot road when turning or mining by hand; its art blending into player road; road tile art, transitions and item icon | Untested |
| Fuel on hover (whether the status line shows on a unit's hover) and the panel's fuel line; Fuel depot panel, refuelling, a dry freighter crawling | Untested |
| Mining depot priority panel and real drone-mined stock | Untested |
| Milestones reached and shown | Untested (Milestones tracks only forces with players) |

## Rotary depots (December 11, 2026)

Blender 4.3.2 on Linux. The geometry and junction inspectors passed for all seven masters. Storage uses Provider with yellow paint. The mask probe passed on 84 layers across 28 views.

- The round pressure walls, loading paths, socket projections and pipe clearances passed in all four directions. The Fuel drum stays centered as it turns. Liquid Provider and Liquid Request leave 0.115 tile between the cast collar and the connector sleeve in the front and side views.
- The [render comparison](../assets/depots/previews/all-depots-3.png) shows the exported sprites and connector pictures. All 28 views cover less of the row behind the depot than the previous sheets at `bd7be2c`.
- Factorio 2.1.25 headless on Linux passed `tools/test_depot_art.py` with 28 default placements, seven alternate palettes, 28 ghosts, 112 rotation steps, 20 pipe connections and a save reload.
- The packaged mod passed `tools/test_mod.py` with the base game and with Space Age. Each run placed 32 depots, rotated them 128 times and checked 20 pipe connections. The freighter artwork fixture also passed.

| Check | Result |
| --- | --- |
| All eight roles in four rotations | [Captured in Factorio 2.1.28](images/depots-all-rotations.jpg) |
| Clearance, pipe connections, shadows, ghosts and circuit attachments | Full graphical checklist pending |

## Pavement and Shutter freighter (December 11, 2026)

The worn pavement repeats every 16 tiles. The five crushed-stone transition sheets cover sides, both corner shapes, three-sided gaps and enclosed tiles. A local Factorio 2.1.25 headless fixture checked player and depot roads one, two and four tiles wide against stone path and concrete in both placement orders. All 108 base and 144 Space Age layouts preserved the tiles and ranked road edges above the adjoining floors. Check the edges, loading-zone joins and darker tires on dry dirt and concrete in the graphical client.

Blender 4.3.2 on Linux rendered [all 64 headings](../assets/quinityn-freighter/previews/all-64-directions.png) and the [eight wreck views](../assets/quinityn-freighter/remnants/freighter/previews/directions.png). The fan cleared the cargo bays by 0.055 Blender units and the cab by 0.065. The sprite validator checked all 384 atlas cells, including the three neutral paint masks, against the exported frames.

On December 20, the validator at `0c1d515` passed all 384 committed cells on Debian 13 with Python 3.13.5, both standalone and with the sprite packager pointed at the maglev directory. Both runs wrote identical reports under Quinityn and left maglev untouched. This tooling check used no render intermediates, Factorio or graphics backend.

Factorio 2.1.25 headless passed the freighter fixture with all 64 directions and the alternate palette. The packaged mod passed with the base game and Space Age. In both runs the drivable freighter covered 28.5 tiles and the delivery freighter delivered 30 iron plates by road.

The [December 20 check](#in-game-media-december-20-2026) covered the road, cargo colors and driving. The turn through north and day and night shadow checks remain open. Use the packaged mod to check selection and collision boxes. The art fixture inherits the base car’s boxes, which cover only the middle of the truck.

## In-game media (December 20, 2026)

Factorio 2.1.28 on Windows, Space Age, 0.1.16 development package built from `f215dbb`. The [recording](../portal/images/jatz-distribution-in-game.gif) shows both trips at game speed. A [Quinityn](images/freighter-driving.jpg) delivered 200 copper plates between two roads joined only by a [tunnel under four belts](../portal/gallery/01c-road-tunnel.png). A Vortizer delivered 100 sulfur on a platform.

The [gallery](../portal/gallery/) shows all eight depot panels, a request with a freighter out, the water flush warning, the wired road network monitor and the Factoriopedia rows. These checks used scripted openings in the graphical client. Mouse interaction and save reloads were outside this pass.

[All four loading directions](images/depots-all-rotations.jpg) run left to right from north through east, south and west. The [paint comparison](images/depots-paint-channels.jpg) uses the same row order of provider, request, buffer, storage, fuel, liquid provider, liquid request and liquid buffer. Each row starts with the normal colors, then shows magenta on the role, clamps and housing in turn.

The [Quinityn palette comparison](images/freighter-palettes.jpg) shows the default, alternate, white and black palettes above separate cab, trim and cargo tests and a second alternate palette. These color tests use a private fixture with the packaged sprite layers.

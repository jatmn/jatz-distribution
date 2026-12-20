#!/usr/bin/env python3
# SPDX-License-Identifier: LGPL-3.0-only
"""Unit tests without Factorio: test_mod.py's expansion resolution and locale parsing, the English
names, the icon size the prototypes declare, the depots' orientation and loading zones, the
dispatcher's provider searches, the depots' own road and the freighters' cargo paint (tests/lua/)."""
import json
from pathlib import Path
import re
import shutil
import subprocess
import tempfile
import unittest

from test_mod import enabled_with, locale_keys, locale_strings

# The dependencies Factorio 2.1.24 ships for its bundled mods.
BUNDLED = {
    'base': {'dependencies': []},
    'elevated-rails': {'dependencies': ['base >= 2.1.0']},
    'recycler': {'dependencies': ['base >= 2.1.0']},
    'quality': {'dependencies': ['base >= 2.1.0', 'recycler >= 2.1.0']},
    'space-age': {'dependencies': ['base >= 2.1.0', 'elevated-rails >= 2.1.0', '+ quality >= 2.1.0',
                                   'recycler >= 2.1.0']},
}


class ExpansionTests(unittest.TestCase):
    def test_space_age_brings_its_required_and_recommended_mods(self):
        self.assertEqual(enabled_with('space-age', BUNDLED),
                         {'space-age', 'base', 'elevated-rails', 'recycler', 'quality'})

    def test_missing_space_age_or_a_required_mod_skips_the_run(self):
        self.assertIsNone(enabled_with('space-age', {k: v for k, v in BUNDLED.items() if k != 'space-age'}))
        self.assertIsNone(enabled_with('space-age', {k: v for k, v in BUNDLED.items() if k != 'recycler'}))

    def test_optional_and_incompatible_dependencies_are_not_enabled(self):
        bundled = {'a': {'dependencies': ['? b', '(?) c', '! d', '~ e']}, 'b': {}, 'c': {}, 'd': {}, 'e': {}}
        self.assertEqual(enabled_with('a', bundled), {'a', 'e'})


class IconTests(unittest.TestCase):
    def test_prototypes_declare_the_checked_icon_format(self):
        # prototypes/constants.lua sets icon_size for every icon; check_blender_sources.py checks
        # the icon files against ICON_SIZE. The two must agree.
        from check_blender_sources import ICON_SIZE
        constants = (Path(__file__).resolve().parents[1] / 'prototypes/constants.lua').read_text()
        self.assertEqual(re.findall(r'^\s*icon_size = (\d+),', constants, re.MULTILINE), [str(ICON_SIZE)])


ROOT = Path(__file__).resolve().parents[1]
# Runs prototypes/orientation.lua on the real depot definitions, as the data stage does.
ORIENTATION_CHECK = r"""
package.path = "./?.lua;" .. package.path
local orientation = require("prototypes.orientation")
local definitions = require("prototypes.depot-definitions")
local VECTOR = { [0] = { 0, -1 }, [4] = { 1, 0 }, [8] = { 0, 1 }, [12] = { -1, 0 } }
local DIRECTIONS = { "north", "east", "south", "west" }
local function turn(x, y, quarter_turns)
  for _ = 1, quarter_turns do
    x, y = -y, x
  end
  return x, y
end
for role, sizes in pairs(definitions) do
  local ports = orientation.ports(role, sizes[3].ports)
  -- Unrotated: the loading zone is to the south.
  local zone = orientation.loading_zone_shift.north
  assert(zone[1] == 0 and zone[2] == 2, role .. ": unrotated loading zone must be south")
  for quarter, direction in ipairs(DIRECTIONS) do
    local turns = quarter - 1
    -- The loading zone follows the entity as it rotates clockwise.
    local zx, zy = turn(0, 2, turns)
    local shift = orientation.loading_zone_shift[direction]
    assert(shift[1] == zx and shift[2] == zy, role .. ": loading zone doesn't follow rotation " .. direction)
    for _, port in ipairs(ports) do
      local vector = VECTOR[port.direction]
      local px, py = turn(port.position[1] + vector[1], port.position[2] + vector[2], turns)
      assert(not (px == zx and py == zy), role .. ": a pipe connects on the loading zone tile")
    end
  end
  if role:find("^liquid") then
    for _, port in ipairs(ports) do
      assert(port.direction == 0, role .. ": liquid depot pipes must face north, opposite the loading zone")
    end
  end
  print(role, orientation.half_turn[role] and "half-turn" or "as-drawn", #ports)
end
-- The marking each depot draws: the sprite on the loading zone tile for every entity direction.
local patch = orientation.loading_zone({ filename = "marking.png", size = 64, scale = 0.5 })
for quarter, direction in ipairs(DIRECTIONS) do
  local x, y = turn(0, 2, quarter - 1)
  local sprite = patch[direction]
  assert(sprite and sprite.filename == "marking.png" and sprite.size == 64 and sprite.scale == 0.5,
    "marking sprite " .. direction)
  assert(sprite.shift[1] == x and sprite.shift[2] == y, "marking drawn off the loading zone tile facing " .. direction)
end
print("layer", orientation.loading_zone_render_layer)
local fuel = orientation.ports("fuel", definitions.fuel[3].ports)[1]
assert(fuel.position[1] == 1 and fuel.position[2] == 0 and fuel.direction == 4, "fuel port must be on the east")
local art = { north = "N", east = "E", south = "S", west = "W" }
local shown = orientation.pictures("provider", art)
assert(shown.north == "S" and shown.east == "W" and shown.south == "N" and shown.west == "E", "half turn")
assert(orientation.pictures("liquid-provider", art) == art, "liquid depots keep their artwork")
"""


class OrientationTests(unittest.TestCase):
    @unittest.skipUnless(shutil.which('lua5.2'), 'the Mod CI job installs Lua 5.2')
    def test_loading_zone_is_south_by_default_and_never_on_a_pipe(self):
        result = subprocess.run(['lua5.2', '-'], input=ORIENTATION_CHECK, cwd=ROOT, capture_output=True, text=True)
        self.assertEqual(result.returncode, 0, result.stderr)
        roles = dict(line.split('\t', 1) for line in result.stdout.splitlines())
        layer = roles.pop('layer')
        self.assertEqual(len(roles), 8, result.stdout)
        # Factorio 2.1 RenderLayer order (types/RenderLayer), lowest first: the marking must draw over
        # decoratives and ground patches, and under rails, belts, items and objects.
        order = ['decals', 'decorative', 'ground-patch', 'ground-patch-higher', 'ground-patch-higher2',
                 'rail-chain-signal-metal', 'remnants', 'transport-belt', 'item', 'object']
        self.assertIn(layer, order)
        self.assertGreater(order.index(layer), order.index('ground-patch-higher'))
        self.assertLess(order.index(layer), order.index('rail-chain-signal-metal'))
        for role in ('provider', 'request', 'buffer', 'storage', 'fuel'):
            self.assertTrue(roles[role].startswith('half-turn'), role)
        for role in ('liquid-provider', 'liquid-request', 'liquid-buffer'):
            self.assertTrue(roles[role].startswith('as-drawn'), role)


class RoadMonitorArtTests(unittest.TestCase):
    @unittest.skipUnless(shutil.which('lua5.2'), 'the Mod CI job installs Lua 5.2')
    def test_wire_points_and_lens_follow_the_model(self):
        # build_depots.py works the points out from the model; the prototype's copy must match.
        lua = ('package.path = "./?.lua;" .. package.path '
               'local p = require("prototypes.road-monitor-points") '
               'for d = 1, 4 do for _, kind in ipairs({ "wire", "wire_shadow" }) do '
               'for _, colour in ipairs({ "red", "green" }) do local v = p[kind][d][colour] '
               'print(kind, d, colour, v[1], v[2]) end end '
               'print("lens", d, "-", p.lens[d][1], p.lens[d][2]) end')
        result = subprocess.run(['lua5.2', '-e', lua], cwd=ROOT, capture_output=True, text=True)
        self.assertEqual(result.returncode, 0, result.stderr)
        points = json.loads((ROOT / 'assets/depots/road-monitor/1/asset.json').read_text())['points']
        expected = []
        for d in range(4):
            for kind in ('wire', 'wire_shadow'):
                for colour in ('red', 'green'):
                    expected.append((kind, d + 1, colour, *points[kind][d][colour]))
            expected.append(('lens', d + 1, '-', *points['lens'][d]))
        actual = [(kind, int(d), colour, float(x), float(y))
                  for kind, d, colour, x, y in (line.split('\t') for line in result.stdout.splitlines())]
        self.assertEqual(actual, expected)


class LogisticsSearchTests(unittest.TestCase):
    @unittest.skipUnless(shutil.which('lua5.2'), 'the Mod CI job installs Lua 5.2')
    def test_deliveries_survive_callback_races_and_keep_their_freighters(self):
        # tests/lua/logistics.lua plays out search races (stale answers after a request or road
        # change, a busy pathfinder, timeouts, reroutes) and request depots' freighters (several in
        # series, across providers, returned, lost, handed back when mined) against a fake runtime.
        result = subprocess.run(['lua5.2', 'tests/lua/logistics.lua'], cwd=ROOT, capture_output=True, text=True)
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        self.assertIn('all logistics checks passed', result.stdout)

    @unittest.skipUnless(shutil.which('lua5.2'), 'the Mod CI job installs Lua 5.2')
    def test_quality_deliveries(self):
        # tests/lua/quality.lua: requests by quality, highest first, room by quality, better
        # freighters, robot requests by quality and qualities a mod change removed, against the
        # same fake runtime (tests/lua/harness.lua).
        result = subprocess.run(['lua5.2', 'tests/lua/quality.lua'], cwd=ROOT, capture_output=True, text=True)
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        self.assertIn('all quality checks passed', result.stdout)

    @unittest.skipUnless(shutil.which('lua5.2'), 'the Mod CI job installs Lua 5.2')
    def test_request_and_buffer_depots_replace_each_other(self):
        # tests/lua/depot-swap.lua: a depot's new role, promises of freighters on their way to load
        # there, and its request capped at the new chest, against the same fake runtime
        # (tests/lua/harness.lua).
        result = subprocess.run(['lua5.2', 'tests/lua/depot-swap.lua'], cwd=ROOT, capture_output=True, text=True)
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        self.assertIn('all depot swap checks passed', result.stdout)

    @unittest.skipUnless(shutil.which('lua5.2'), 'the Mod CI job installs Lua 5.2')
    def test_depot_road_is_laid_and_lifted_only_where_the_depot_owns_it(self):
        # tests/lua/depot-road.lua: turning, mining and covering by hand, shared tiles, upgrades.
        result = subprocess.run(['lua5.2', 'tests/lua/depot-road.lua'], cwd=ROOT, capture_output=True, text=True)
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        self.assertIn('all depot road checks passed', result.stdout)

    @unittest.skipUnless(shutil.which('lua5.2'), 'the Mod CI job installs Lua 5.2')
    def test_control_routes_game_events_to_depot_roads(self):
        # tests/lua/control-events.lua loads the real control.lua and fires the game's events at
        # the handlers it registers: build, turn, flip, remove, and tiles placed, mined or set over
        # a depot's road by players, robots and scripts.
        result = subprocess.run(['lua5.2', 'tests/lua/control-events.lua'], cwd=ROOT, capture_output=True, text=True)
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        self.assertIn('all control event checks passed', result.stdout)

    @unittest.skipUnless(shutil.which('lua5.2'), 'the Mod CI job installs Lua 5.2')
    def test_property_invariants_hold_under_randomized_interleavings(self):
        # tests/lua/property-invariants.lua runs deterministic stateful property fuzzers across the
        # core historical bug classes and asserts conservation and structural invariants at every step.
        result = subprocess.run(['lua5.2', 'tests/lua/property-invariants.lua'], cwd=ROOT, capture_output=True, text=True)
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        self.assertIn('all property invariant checks passed', result.stdout)


# Lua 5.2 compiles at most 200 active locals in one function, and a file's main chunk is one: every
# top-level local stays active to the end of the file. Each runtime script must still compile with
# LOCALS_HEADROOM more, put just before its closing `return <module>`; for one that doesn't, the
# check prints how many it has.
LOCALS_HEADROOM = 20
LOCALS_CHECK = r"""
local headroom = tonumber(arg[1])
local function with_probes(source, count)
  local probes = {}
  for index = 1, count do
    probes[index] = "local __probe" .. index .. " = " .. index
  end
  local replaced, found = source:gsub("\nreturn ([%w_]+)%s*$", "\n" .. table.concat(probes, "\n") .. "\nreturn %1")
  return found == 1 and load(replaced) or nil, found
end
for index = 2, #arg do
  local path = arg[index]
  local file = assert(io.open(path))
  local source = file:read("*a")
  file:close()
  local compiled, found = with_probes(source, headroom)
  if found ~= 1 then
    print(path .. ": doesn't end with return <module>")
  elseif not compiled then
    local extra = 0
    while with_probes(source, extra + 1) do
      extra = extra + 1
    end
    print(path .. ": " .. (200 - extra) .. " top-level locals, room for " .. extra .. " more")
  end
end
"""


class PanelRefreshTests(unittest.TestCase):
    def test_refresh_writes_every_control_the_panel_shows(self):
        # #94 refreshed the quality row and left the item chooser. #159 stopped stale load
        # controls writing the old rule back, and left the circuit editor as the status light.
        # #161 added ghost panels and refresh skipped them. The freighter line stays in refresh
        # so a zero count (a real count) is still written.
        source = (ROOT / 'scripts/request-gui.lua').read_text()
        start = source.index('local function refresh()')
        body = []
        for line in source[start:].splitlines():
            if body and (line.startswith('function ') or line.startswith('local function ')):
                break
            body.append(line)
        refresh = '\n'.join(body)
        self.assertNotIn(
            'entity.type ~= "entity-ghost"',
            refresh,
            'refresh() must update ghost panels too (#161). Write each control from the depot '
            'in refresh(), including a ghost\'s tags.',
        )
        for name in (
            'show_request_item',
            'circuit_gui.show_condition',
            'fleet_gui.show_freighters',
            'fleet_gui.show_ghost_freighters',
        ):
            self.assertIn(
                name,
                refresh,
                f'refresh() must call {name}. A control drawn once and never written again stays '
                'stale, and the next edit puts that stale value back (#94, #159, #161).',
            )


class LocalsLimitTests(unittest.TestCase):
    @unittest.skipUnless(shutil.which('lua5.2'), 'the Mod CI job installs Lua 5.2')
    def test_runtime_scripts_have_room_for_more_top_level_locals(self):
        # scripts/logistics.lua reached the limit (issue #69), and the next local stopped the mod
        # from loading. Split a script along its seams into modules under scripts/ before it gets
        # this close, so the limit shows up in review rather than as a load error mid-feature.
        scripts = sorted(str(path.relative_to(ROOT)) for path in (ROOT / 'scripts').glob('*.lua'))
        result = subprocess.run(['lua5.2', '-', str(LOCALS_HEADROOM), *scripts], input=LOCALS_CHECK, cwd=ROOT,
                                capture_output=True, text=True)
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(result.stdout, '', f'fewer than {LOCALS_HEADROOM} locals of headroom left')

class FreighterColorTests(unittest.TestCase):
    @unittest.skipUnless(shutil.which('lua5.2'), 'the Mod CI job installs Lua 5.2')
    def test_items_and_fluids_get_the_paint_of_their_color(self):
        # tests/lua/freighter-colors.lua: the palette, and each rule of prototypes/freighter-colors.lua
        # against a fake data.raw.
        result = subprocess.run(['lua5.2', 'tests/lua/freighter-colors.lua'], cwd=ROOT, capture_output=True, text=True)
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        self.assertIn('all freighter color checks passed', result.stdout)


class LocaleTests(unittest.TestCase):
    def test_keys_are_section_qualified(self):
        root = Path(tempfile.mkdtemp(prefix='jatz-locale-'))
        self.addCleanup(shutil.rmtree, root)
        (root / 'locale/en').mkdir(parents=True)
        (root / 'locale/en/a.cfg').write_text('[entity-name]\nx=X\n; y=comment\n\n[item-name]\nz=Z = still Z\n')
        self.assertEqual(locale_keys(root), {'entity-name.x', 'item-name.z'})

    def test_every_mod_entity_has_a_name(self):
        keys = locale_keys()
        roles = ('provider', 'request', 'buffer', 'storage', 'fuel', 'liquid-provider', 'liquid-request', 'liquid-buffer')
        for name in ['jatz-quinityn-freighter', 'jatz-freighter-drone'] + [f'jatz-{role}-depot' for role in roles]:
            with self.subTest(name=name):
                self.assertIn(f'entity-name.{name}', keys)
                self.assertIn(f'entity-description.{name}', keys)

    def test_maglev_translations(self):
        keys = locale_keys()
        for section, names in {
            'technology': ('jatz-maglev',),
            'mod-setting': ('jatz-maglev', 'jatz-maglev-on-planets', 'jatz-road-stack-size-space-age'),
            'tile': ('jatz-magnetic-road',),
            'item': ('jatz-magnetic-road', 'jatz-truss-freighter'),
            'entity': ('jatz-truss-freighter',),
        }.items():
            for name in names:
                for part in ('name', 'description'):
                    self.assertIn(f'{section}-{part}.{name}', keys)
        for key in ('surface-property-name.jatz-space-platform', 'surface-property-unit.jatz-space-platform',
                    'jatz-request-status.no-magnetic-road', 'jatz-request-status.wrong-fleet'):
            self.assertIn(key, keys)

    def test_vortizer_startup_labels(self):
        text = locale_strings()
        for key in ('jatz-maglev', 'jatz-maglev-on-planets'):
            label = text[f'mod-setting-name.{key}']
            self.assertIn(text['item-name.jatz-truss-freighter'], label)
            self.assertIn('[img=jatz-vortizer-icon]', label)
        road = text['mod-setting-name.jatz-road-stack-size-space-age']
        self.assertIn('[item=jatz-road]', road)
        self.assertIn('[img=jatz-magnetic-road-icon]', road)

    def test_roads_and_request_panel_have_text(self):
        keys = locale_keys()
        for key in ('tile-name.jatz-road', 'tile-description.jatz-road', 'item-name.jatz-road',
                    'jatz-gui.request-title', 'jatz-gui.section-request', 'jatz-gui.section-fuel',
                    'jatz-gui.section-rules', 'jatz-gui.section-network', 'jatz-gui.section-freighters',
                    'jatz-gui.section-circuit', 'jatz-gui.monitor-output', 'jatz-gui.monitor-depots',
                    'jatz-gui.monitor-status-no-road', 'jatz-gui.monitor-status-no-wire',
                    'jatz-gui.monitor-status-red', 'jatz-gui.monitor-status-green',
                    'jatz-gui.monitor-status-both', 'jatz-gui.monitor-output-empty',
                    'jatz-gui.monitor-output-more', 'jatz-gui.monitor-signal-tooltip',
                    'jatz-gui.monitor-signal-quality-tooltip'):
            self.assertIn(key, keys)
        # Every status the dispatcher can show (scripts/logistics.lua) has a line in the panel.
        source = (Path(__file__).resolve().parents[1] / 'scripts/logistics.lua').read_text()
        table = source[source.index('logistics.status = {'):]
        statuses = re.findall(r'^\s+\w+ = "([a-z-]+)",$', table[:table.index('}')], re.MULTILINE)
        self.assertGreaterEqual(len(statuses), 5)
        for status in statuses:
            self.assertIn(f'jatz-request-status.{status}', keys)


if __name__ == '__main__':
    unittest.main()

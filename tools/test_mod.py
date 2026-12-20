#!/usr/bin/env python3
# SPDX-License-Identifier: LGPL-3.0-only
"""Load the packaged mod in Factorio and check that everything can be crafted, placed and driven.

Builds the mod zip with tools/package_mod.py, installs it in an isolated workspace
under .local/mod-check/ with the check mod from tests/factorio/, creates a save
(placing every depot in four directions with pipes, a fuelled, driven freighter
and road-connected provider and request depots) and runs it until the deliveries
are done. Then runs the check mod's scenarios, which have a player: undo (the undo stack is a
player's), bonuses (the freighter bonuses beside a player's Bonuses window), network (the
freighter network window), drop-freighters (freighters dropped into depots with Z) and, with
the Quality mod, quality.
Runs once with the base game only and,
when the installation includes Space Age and everything it needs, once more with
Space Age. Also checks that every item, recipe and entity name the game shows has
an English translation. Works with the free headless server.

python3 tools/test_mod.py --factorio /path/to/factorio/bin/x64/factorio

--mod adds another mod's zip to both runs. With one of the Mining Drones mods
(Mining_Drones, Mining_Drones_Remastered or Mining_Drones_Mod), a request depot must
also fetch iron ore from a mining depot's output, at the road it lays behind the depot.
With Milestones, Milestones must load our preset addon.
"""
import argparse
import json
from pathlib import Path
import re
import shutil
import subprocess
import tempfile
import zipfile

from package_mod import build

ROOT = Path(__file__).resolve().parents[1]
CHECK = ROOT / 'tests/factorio/jatz-distribution-check_0.1.0'
OURS = ('jatz-distribution', 'jatz-distribution-check')
# Dependency prefixes Factorio loads with the mod: required ('' and '~') and recommended ('+').
LOADED_WITH = re.compile(r'^\s*(?:~|\+)?\s*([A-Za-z0-9_-]+)')
# The recipes (time in seconds, ingredients, how many it makes), as the owner approved them on
# November 6, 2026.
RECIPES = {
    'jatz-provider-depot': {'time': 5, 'made': 1, 'ingredients': {
        'steel-chest': 1, 'transport-belt': 1, 'iron-gear-wheel': 6, 'iron-plate': 10, 'stone-brick': 4}},
    'jatz-request-depot': {'time': 5, 'made': 1, 'ingredients': {
        'steel-chest': 1, 'transport-belt': 1, 'iron-gear-wheel': 6, 'electronic-circuit': 4, 'stone-brick': 4}},
    'jatz-buffer-depot': {'time': 5, 'made': 1, 'ingredients': {
        'steel-chest': 1, 'transport-belt': 2, 'iron-gear-wheel': 6, 'electronic-circuit': 4, 'stone-brick': 4}},
    'jatz-storage-depot': {'time': 5, 'made': 1, 'ingredients': {
        'steel-chest': 1, 'transport-belt': 1, 'iron-gear-wheel': 6, 'electronic-circuit': 4, 'stone-brick': 4}},
    'jatz-liquid-provider-depot': {'time': 5, 'made': 1, 'ingredients': {
        'storage-tank': 1, 'pipe': 1, 'iron-gear-wheel': 6, 'stone-brick': 4}},
    'jatz-liquid-request-depot': {'time': 5, 'made': 1, 'ingredients': {
        'storage-tank': 1, 'pipe': 1, 'pump': 1, 'electronic-circuit': 4, 'stone-brick': 4}},
    'jatz-liquid-buffer-depot': {'time': 5, 'made': 1, 'ingredients': {
        'storage-tank': 1, 'pipe': 4, 'pump': 2, 'electronic-circuit': 8, 'stone-brick': 4}},
    'jatz-fuel-depot': {'time': 5, 'made': 1, 'ingredients': {
        'steel-chest': 1, 'transport-belt': 1, 'engine-unit': 1, 'pipe': 1, 'iron-gear-wheel': 5, 'stone-brick': 4}},
    'jatz-quinityn-freighter': {'time': 4, 'made': 1, 'ingredients': {
        'engine-unit': 2, 'steel-plate': 5, 'iron-gear-wheel': 5, 'electronic-circuit': 2, 'coal': 5}},
    'jatz-road': {'time': 1, 'made': 10, 'ingredients': {'stone': 5, 'iron-ore': 5}},
    'jatz-road-monitor': {'time': 5, 'made': 1, 'ingredients': {
        'constant-combinator': 1, 'electronic-circuit': 5, 'copper-cable': 5}},
    # Approved with road tunnels (November 8, 2026): a pair of portals.
    'jatz-road-tunnel': {'time': 10, 'made': 2, 'ingredients': {
        'stone-brick': 20, 'steel-plate': 10, 'iron-gear-wheel': 10}},
}
# With Space Age, the freighter can be fuelled with 10 carbon instead, also by the freight system.
CARBON_RECIPE = 'jatz-quinityn-freighter-carbon'
RECIPES_SPACE_AGE = {**RECIPES,
    'jatz-truss-freighter': {'time': 30, 'made': 1, 'ingredients': {
        'low-density-structure': 20, 'electric-engine-unit': 10, 'processing-unit': 10, 'battery': 20,
        'copper-cable': 50, 'carbon': 10}},
    'jatz-magnetic-road': {'time': 10, 'made': 10, 'ingredients': {
        'steel-plate': 20, 'copper-cable': 60, 'advanced-circuit': 5, 'battery': 5}},
    CARBON_RECIPE: {'time': 4, 'made': 1, 'ingredients': {
        'engine-unit': 2, 'steel-plate': 5, 'iron-gear-wheel': 5, 'electronic-circuit': 2, 'carbon': 10}}}
EXPECTED = {'recipes': RECIPES,
            # Research: the freight system (after engine) unlocks the item
            # and fuel depots, the freighter and road; liquid freight, after it and fluid handling,
            # the liquid depots; and the road network monitor research, after it and the circuit
            # network, the monitor; each locked until then. Freighter speed has 4 levels then an
            # infinite one; item capacity 10 and fluid capacity 10. A force with speed 1-4 and the infinite level written to 7, item
            # capacity 1-2 and fluid capacity 1-3 has 6, 2 and 3 levels; a new force none. Its
            # freighter leaves at 2.2 times the speed, slows to 1.6 times on the road when speed
            # level 4 is undone, and brings 4 stacks (400 iron plates) a trip, 2000 in all.
            'research_unlocks': {
                'jatz-freight-system': {'prerequisites': ['engine'], 'locked': 7, 'unlocked': 7, 'recipes': [
                    'jatz-provider-depot', 'jatz-request-depot', 'jatz-buffer-depot', 'jatz-storage-depot', 'jatz-fuel-depot',
                    'jatz-quinityn-freighter', 'jatz-road']},
                'jatz-liquid-freight': {'prerequisites': ['fluid-handling', 'jatz-freight-system'], 'locked': 3,
                                        'unlocked': 3, 'recipes': [
                    'jatz-liquid-provider-depot', 'jatz-liquid-request-depot', 'jatz-liquid-buffer-depot']},
                'jatz-road-network-monitor': {'prerequisites': ['circuit-network', 'jatz-freight-system'], 'locked': 1,
                                              'unlocked': 1, 'recipes': ['jatz-road-monitor']},
                # Road tunnels, after the freight system and underground belts (logistics).
                'jatz-road-tunnels': {'prerequisites': ['jatz-freight-system', 'logistics'], 'locked': 1,
                                      'unlocked': 1, 'recipes': ['jatz-road-tunnel']}},
            'speed_infinite': True, 'research_levels': {'jatz-freighter-speed': 5, 'jatz-freighter-item-capacity': 10,
                                                        'jatz-freighter-fluid-capacity': 10},
            'researched_levels': {'speed': 6, 'item_capacity': 2, 'fluid_capacity': 3, 'fresh': 0},
            'researched_speed': 2.2, 'researched_speed_reversed': 1.6, 'researched_first_load': 400,
            'researched_received': 2000,
            'ghosts': 32, 'placed': 32, 'rotations': 128, 'pipe_connections': 20,
            # Each depot destroyed facing east, south and west leaves its own wreck, facing as it did.
            'wrecks': {f'jatz-{role}-depot-remnants/{heading}': True for role in (
                'provider', 'request', 'buffer', 'storage', 'fuel', 'liquid-provider', 'liquid-request', 'liquid-buffer')
                for heading in (4, 8, 12)},
            'cleared_zones': 32,
            # Deliveries (tests/factorio/jatz-distribution-check_0.1.0/control.lua): 30 of the
            # provider's 50 iron plates reach the request over the road; the request on an
            # isolated road tile gets nothing, and the one without road sends no freighter.
            'delivered': 30, 'provider_left': 20, 'island_received': 0, 'request_status': 'satisfied',
            'island_status': 'unreachable', 'unpaved_status': 'no-road',
            # Cargo keeps item data; a full request depot fetches nothing; a freighter killed by a
            # script is lost and replaced by robots, never put back for free; robots repair a damaged
            # freighter; a changed request doesn't load the old item; cargo cut off from its
            # destination arrives after road repair; only the orphaned delivery spills; requests are
            # validated, cloned and cleared; road is laid on ground but not water.
            'armor_equipment': 1, 'full_status': 'full', 'full_provider_left': 50,
            'redelivered_after_destroy': 30, 'destroyed_replacement_requested': 1, 'destroyed_restocked': 3,
            'freighter_repaired': True, 'changed_provider_left': 20, 'changed_received': 0,
            'changed_status': 'no-provider',
            # A request depot filled some other way while its freighter is out lets its promise go:
            # the freighter turns home before reaching the provider, which keeps its stock.
            'filled_reached_provider': False, 'filled_provider_left': 20, 'filled_received': 10,
            # So does one marked for deconstruction, and it sends no other: freighters refilled what
            # robots emptied.
            'deconstructing_reached_provider': False, 'deconstructing_provider_left': 20,
            'deconstructing_received': 0, 'deconstructing_still_marked': True,
            'cut_provider_left': 10, 'cut_received': 20, 'cut_status': 'satisfied',
            'spilled': 0, 'bad_item_rejected': True, 'refused_request_kept': True, 'cloned_request': 'wood x5', 'request_cleared': True, 'road_on_grass': True,
            'road_on_water': False,
            # Road stacks to 250, and a rocket lifts 2 stacks of it: the startup settings' defaults.
            'road_stack_size': 250, 'road_rocket_capacity': 500,
            # Nothing but belts, pipes, train tracks and vehicles can be placed on road: not depots,
            # nor their ghosts, though their loading zone can be road.
            'depot_on_road': False, 'depot_ghost_on_road': False, 'depot_zone_on_road': True,
            'on_road': {'small-electric-pole': False, 'inserter': False, 'wooden-chest': False,
                        'transport-belt': True, 'pipe': True, 'straight-rail': True, 'jatz-quinityn-freighter': True,
                        'jatz-road-monitor': False, 'jatz-road-tunnel': False},
            # Nor can road be laid under any of them, a gate included while it stands open.
            'road_under': {'open_gate': 'grass-1', 'closed_gate': 'grass-1', 'pole': 'grass-1',
                           'gate_still_open': True, 'gate_closed': True},
            # Nor through a cliff, though a road tunnel goes under one.
            'road_through_cliff': {'laid': False, 'from_ghost': False, 'tunnel_under': True},
            # Road and depot changes take effect at once: a mended road is used, a removed provider
            # is replaced by the next one, an orphaned load drops on the road.
            'rerouted_received': 10, 'rerouted_from_farther': 10, 'orphaned_provider_left': 0,
            'rerouted_same_freighter': True,
            # The provider nearest by road wins over the one nearest in a straight line, and a
            # request with no road route to any provider sends no freighter at all.
            'shortest_from_far': 10, 'shortest_from_near': 0, 'island_freighter_sent': False,
            # A road tunnel's two portals pair up and join two road networks under the walls between
            # them: the freighter goes under, unseen, and brings the radars.
            'tunnel_paired': True, 'tunnel_received': 10, 'tunnel_went_under': True,
            # Where road round the walls joins the two sides too, the shorter way through the tunnel
            # is taken, there and back: a tunnel counts as road.
            'shortcut_received': 10, 'shortcut_went_under': True, 'shortcut_drove_round': False,
            # Two such tunnels one after the other: through both, there and back, never round.
            'series_received': 10, 'series_went_under': True, 'series_drove_round': False,
            # The freighter is drawn at 60% of the artwork's scale (1.5 x 4.5 tiles measured): 0.9 x 2.7,
            # as the engine stores it, in 1/256 tiles rounded towards the centre.
            'freighter_box': [0.8984375, 2.6953125],
            # Players can't place the freighter as a car unless the jatz-freighter-drivable startup
            # setting, off by default, is on.
            'freighter_placeable': False,
            # The freighter's cargo is light grey on the way to the provider; loading iron plates
            # swaps it for the freighter in iron ore's map color, which drives them home. Water
            # takes its own color.
            'paint_out': 'jatz-freighter-drone', 'paint_home': 'jatz-freighter-drone-233', 'paint_swapped': True,
            'paint_iron_plate': True, 'paint_water': True,
            # A freighter with a sticker (like fire) stuck to it loads without being swapped, so the
            # sticker and its damage go on untouched, and is painted on the way home once the
            # sticker wears off; its 10 iron plates arrive.
            'sticker_kept': True, 'sticker_then_painted': True, 'sticky_received': 10,
            # Depots lay road under their loading zone, connecting road a tile away, and take it
            # away when removed, putting back what it covered; road that was already there, or
            # laid over theirs, stays; a shared tile keeps road until the last depot goes; nothing
            # is laid on water.
            'depot_road_laid': 'jatz-depot-road', 'depot_road_hides': 'grass-1', 'connected_by_depot_roads': 5,
            'concrete_restored': 'concrete', 'grass_restored': 'grass-1', 'road_kept_on_build': 'jatz-road',
            'road_kept_on_removal': 'jatz-road', 'covered_kept': 'stone-path', 'water_left': 'water',
            'shared_kept': 'jatz-depot-road', 'shared_restored': 'concrete',
            # Request depots send their own freighters: as many as needed, one after another, from
            # more than one provider, all back in the slot after; none without freighters;
            # freighters put in the chest go to the slot; removed depots leave parked trucks behind.
            'multi_freighters_sent': 2, 'multi_received': 60, 'multi_from_near': 30, 'multi_from_far': 30,
            'multi_freighters_home': 5, 'no_trucks_status': 'no-trucks', 'absorbed': 2, 'absorbed_left_in_chest': 0,
            'orphaned_freighters_dropped': 2, 'destroyed_freighters_dropped': 102,
            # A provider switched on while it holds more than 25 of its 30 counts the 10 one freighter
            # promised: a second request depot sends none.
            'minimum_delivered': 10, 'minimum_kept': 20,
            # A slot holding 3 takes 97 more (a depot holds 100), however many are asked for; more
            # than a stack (10) is requested and taken away a stack at a time.
            'add_beyond_limit': 97, 'requested_many': 25, 'requested_many_pending': 25, 'removing_many': 25,
            'removing_many_pending': 25, 'removing_many_left': 0,
            # Freighters requested (as from remote view) within the slot's limit, cancelled and
            # requested again; construction robots bring the 3 from storage into the slot.
            'requested': 4, 'requested_beyond_limit': 95, 'cancelled': 99, 'requested_again': 3,
            'robots_delivered': 4,
            # Then 2 taken away again by robots (as by a right-click in remote view): 2 stay in
            # the slot, storage is back to 4. A removal marked and cancelled at the start put its
            # freighter back.
            'removal_marked': 1, 'removal_cancelled': 1, 'robots_removal_marked': 2, 'slot_after_removal': 2,
            'storage_after_removal': 4,
            # A request depot an inserter empties: robots' freighters reach its slot, and the
            # inserter takes none of them.
            'unloaded_slot': 3, 'unloaded_taken': 0,
            # Freighters asked of a depot's own chest by a proxy that item_request_proxy doesn't name
            # (an iron plate's does) are asked of its truck chest; the iron plate's plan stays.
            'two_proxies_named': 'iron-plate', 'two_proxies_left_on_depot': 0, 'two_proxies_other_kept': 1,
            'two_proxies_requested': 5,
            # Enemies: a freighter runs over a biter on the road (impact damage) and delivers
            # anyway, leaving the player beside it unhurt; biters destroy another freighter, which
            # explodes and leaves the freighter's own wreck where it died, facing as it drove. Its depot asks robots for a
            # replacement at once, is filled by its other freighters, and the robots bring the
            # replacement (3 again). Freighters out show up in the pollution statistics.
            'runover_received': 10, 'runover_biter': 'jatz-freighter-drone/impact', 'bystander_unhurt': True,
            'ambush_killed_by': 'behemoth-biter/physical', 'ambush_exploded': True, 'ambush_wrecks': 1,
            'ambush_wreck_faces_freighter': True,
            'ambush_replacement_requested': 1, 'ambush_received': 10,
            'ambush_freighters_home': 3, 'freighters_polluted': True,
            # The request panel's status light: the game's four status indicator sprites exist.
            'status_lights': 4,
            # Every depot takes a red wire in all four directions. A provider switched off by its
            # circuit condition supplies nothing (its request depot finds no provider) until a
            # combinator switches it on at tick 300; a request depot switched off sends nothing
            # until then. The road network monitor, beside one road, shows what its provider and
            # liquid provider hold, leaving out a switched-off provider, request depots and the
            # other road. Only delivery depots take a condition; players can't open the monitor.
            # The monitor opens, to its own panel (its reading); its signals stay its own.
            'wired_depots': 32, 'circuit_refused_elsewhere': False, 'monitor_operable': True,
            # Monitors reading request depots: before tick 300 the wall request depot holds none
            # and still needs all 10 (its provider is switched off); afterwards it holds 10 and
            # needs none. An unknown reading is refused; the default is providers and buffers.
            'monitor_readings_refused': False, 'monitor_reading_default': 'supply',
            'circuit_readings_after': {'requests': 'stone-wall=10', 'needs': ''},
            # A combinator's settings pasted onto a monitor: the monitor shows its own reading, in its
            # own switched-on, unmultiplied section, and the shared group keeps signal-A = 123.
            'monitor_pasted': {'shows': 'stone-wall=10,water=1000', 'own': True,
                               'group': {'source': 'signal-A=123', 'other': 'signal-A=123'}},
            # Each depot condition agrees with the game's own (a lamp's) on the same wires.
            'condition_parity': {'anything_ge_b': {'native': False, 'depot': False},
                                 'everything_gt_b': {'native': True, 'depot': True},
                                 'overflow': {'native': False, 'depot': False},
                                 'wildcard_wrap': {'native': True, 'depot': True}},
            'monitor_beside_road': True,
            'circuit_before': {'walls': 0, 'lamps': 0, 'walls_status': 'no-provider', 'lamps_status': 'disabled',
                               'monitor': {'walls': 0, 'water': 1000, 'lamps': 0},
                               # The switched-off provider's hover panel says so with a red light;
                               # the request depot, which has no condition, shows its own status.
                               'gated_status': {'red': True, 'label': 'jatz-circuit-status.entity-off'},
                               'readings': {'requests': '', 'needs': 'stone-wall=10'},
                               'request_status': False,
                               # The modes road's monitor leaves out another force's 50 copper.
                               'merged_monitor': 'wood=2800'},
            # Once that force merges into the player's, the monitor counts its copper, with no road
            # or depot changing.
            'monitor_after_merge': 'copper-plate=50,wood=2800',
            # 200 wood taken out of the wired depot this tick: the wire still carries its 300 (3100),
            # and the 2800 elsewhere is not more than 2900, before or after.
            'circuit_transfer': {'before': False, 'after': False, 'wire': 3100, 'held': 100},
            # A monitor counting a provider's 100 iron, cloned at tick 301 and wired to it: the clone
            # puts nothing on the wire before its first update (200: the provider's own 100 and the
            # monitor's count), so the provider's iron plate > 0 doesn't hold.
            'monitor_clone': {'before': {'wire': 200, 'fulfilled': False, 'monitor': 'iron-plate=100'},
                              'after': {'wire': 200, 'fulfilled': False, 'clone_shows': ''}},
            # Switched on at tick 300, the provider shows its own status again.
            'circuit_status_after': True,
            'circuit_walls': 10, 'circuit_lamps': 10, 'circuit_after': {'walls': 10, 'water': 1000, 'lamps': 0},
            # Reading the circuit network, a depot leaves out its own wood: 300 here and 2800 at the
            # depot wired to it (or counted by the monitor) is not more than 3000, but is more than
            # 2700. Reading its own 200 wood: more than 100, not more than 300. An unknown mode is
            # refused.
            'circuit_modes': {'wired_wire': 3100, 'monitored_wire': 3100, 'wired': False, 'monitored': False,
                              'own': True, 'own_mode': 'contents', 'wired_2700': True, 'monitored_2700': True,
                              'own_300': False},
            'circuit_mode_refused': False,
            # Blueprints keep a request depot's request (tag) and freighters (insert plan): the
            # ghost built from one asks for 7 wood and has robots bring 3 freighters. Copy and Paste
            # settings has robots bring what the destination lacks (1 -> 3). Freighters put in by
            # hand count towards what was requested: requests beyond it go (6 asked, 7 put in ->
            # 0; 5 asked, 5 put in -> 0; 5 asked, 2 put in -> 3; the blueprint's 3, put in -> 0).
            # Parametrisation: the blueprint also holds the request and freighters as request
            # settings (7 wood, and 3 freighters as a number with no signal, so parametrising
            # offers no item for them); changed to 11 iron plates and 5 freighters as parametrising
            # would and pasted, the depot built asks for 11 iron plates and 5 freighters, and no
            # settings stay in the world. A settings ghost placed without a build event gives a
            # depot built over its ghost without tags its request (13 iron plates, 2 freighters)
            # and goes. A request at a condition's int32 limit goes in the settings; one above
            # goes in tags only, the blueprint still made.
            'blueprint_settings': 'wood x7', 'blueprint_freighter_settings': 'no signal x3',
            'parametrised_request': 'iron-plate x11', 'parametrised_freighters': 5, 'settings_left': 0,
            'quiet_settings_request': 'iron-plate x13', 'quiet_settings_freighters': 2, 'quiet_settings_left': False,
            # A request-free blueprint pasted over a depot asking for 7 wood and 5 freighters
            # clears both; a forced paste of an item depot's blueprint over a liquid depot places
            # only the settings' ghost, which leaves the liquid depot's request and freighter
            # requests alone and goes.
            'empty_pasted_over_request': 'none', 'empty_pasted_over_freighters': 0,
            'forced_over_liquid': '0 depot ghosts, water x1000, 5 freighters requested',
            'forced_over_liquid_settings_left': 0,
            'blueprint_count_limit': ['2147483647: made, tag 2147483647, settings 2147483647',
                                      '2147483648: made, tag 2147483648, settings freighters only'],
            # Pasted over a depot standing there, that blueprint sets its request from the
            # settings' tag, and asks for its 3 freighters. (The check mod's item stacking to 100
            # million: a chest full of a base item never passes the int32.)
            'pasted_over_oversized': 'jatz-check-crate x2147483648', 'pasted_over_freighters': 3,
            # Freighters ride in the tag, not an insert plan. A depot requesting freighter items as
            # cargo with 3 freighters keeps both in its settings, and the depot built asks for both.
            'freighter_cargo_settings': 'jatz-quinityn-freighter x30, no signal x3',
            'freighter_cargo_request': 'jatz-quinityn-freighter x30', 'freighter_cargo_freighters': 3,
            'blueprinted': 1, 'blueprint_tag': 'wood', 'blueprint_freighters': 3, 'blueprint_freighter_plan': False,
            'built_request': 'wood x7',
            'built_freighters_requested': 3, 'matched': 2, 'trimmed_requests': 0, 'filled_by_hand_requests': 0,
            'partly_filled_requests': 3, 'built_filled_requests': 0,
            # Blueprint setup keeps other items' plans, drops a freighter plan from before and
            # settings the depot no longer has, counts freighters still in the chest; malformed tags build
            # harmlessly; pasting a smaller count cancels the excess requests; filling by hand
            # trims at once.
            'blueprint_kept_other_items': True, 'blueprint_dropped_freighter_plan': True, 'blueprint_cleared': True,
            'blueprint_counts_chest': 5, 'malformed_tags_built': True, 'matched_down': 3, 'trimmed_at_once': 0,
            # Ctrl+click of freighters into a depot's window fills the slot (95 -> 100) and gives
            # the rest back (10), leaving none in the chest.
            'ctrl_click_taken': 5, 'ctrl_click_returned': 10, 'ctrl_click_slot': 100, 'ctrl_click_left_in_chest': 0,
            'ctrl_click_pockets': 10,
            # Other items moved in the same way stay in the depot's chest, as in any container.
            'ctrl_click_other_items_kept': 20, 'ctrl_click_other_items_returned': 0,
            # Only freighters the player just moved: ones already in the chest stay (2 new ones
            # back, 3 old ones kept); newcomers merged into a stack waiting for robots go to the
            # slot (3), the 5 waiting stay.
            'ctrl_click_only_new_returned': 2, 'ctrl_click_existing_kept': 3, 'ctrl_click_merged_taken': 3,
            'ctrl_click_marked_left': 5,
            # A request Factorio dropped when part of it was filled by hand (5 asked, 1 put in) is
            # asked again for the rest (4); taking freighters away stops topping up (3 stay).
            'dropped_requested_again': 4, 'dropped_slot': 1, 'sent_away_requested': 3,
            # The same for a depot built without its tags over a ghost of a blueprint from before,
            # which held the freighters as an insert plan.
            'untagged_requested_again': 4,
            # /jatz-freighters describes a depot's freighter slot from the real request proxies.
            'described': True,
            # Buffer depots: a request depot set to request from them takes its 20 from a buffer 20
            # tiles away rather than a provider 10 away; a buffer fills from the provider (15), not
            # from the other buffer; buffers have no request-from-buffers setting.
            'buffered_request': 20, 'buffer_taken_from': 20, 'buffer_filled': 15, 'buffer_provider_left': 85,
            'buffer_has_no_from_buffers': False,
            'upward_buffers': [[0, 20, 20, 0], [0, 300, 300, 0]],
            'upward_temperature': 80,
            # Priority: a provider 30 tiles away at priority 9 supplies all 10, not one 10 tiles away
            # at priority 2; providers start at 5; request depots have no priority.
            'priority_from_far': 10, 'priority_from_near': 0, 'priority_default': 5,
            'request_has_no_priority': False,
            # Logistic robots (scripts/robot-access.lua): off on a new depot; robots take 10 iron plates
            # from a provider depot let in, nothing from one left as built, and 10 stone from a buffer
            # depot let in, for a requester set to request from buffers; liquid depots have no such
            # setting; a blueprint keeps it as a tag and the depot built from it is let in. An item
            # provider depot from before (built facing west) and the ghost of one (facing south, with
            # its priority tag) become the depot.
            'robot_access_default': False, 'liquid_has_no_robot_access': False,
            'robots_from_open': 10, 'robots_from_closed': 0, 'robots_from_buffer': 10,
            'robots_requested': [10, 0, 10], 'blueprint_robot_access': True, 'built_robot_access': True,
            'legacy_built': ['jatz-provider-depot', 12, False], 'legacy_ghost': ['jatz-provider-depot', 8, 4],
            # Their chest settings as set before they were replaced: contents not read, empty slots
            # on Z, the red wire only, 5 slots open (bar 6); the depot built from the ghost too.
            'legacy_built_settings': [False, True, 'signal-Z', True, False, 6],
            'legacy_ghost_settings': [False, True, 'signal-Z', True, False, 6],
            'legacy_ghost_built_settings': [False, True, 'signal-Z', True, False, 6],
            # And a buffer depot, its ghost, and the depot built from it, with the empty-slot signal
            # cleared: it stays cleared (no E for the empty slots).
            'legacy_cleared_signal': [
                ['jatz-buffer-depot', [False, True, False, True, False, 6]],
                ['jatz-buffer-depot', [False, True, False, True, False, 6]],
                ['jatz-buffer-depot', [False, True, False, True, False, 6]],
            ],
            # Full loads only: a request depot set to it, asking for 30 (less than a load), takes
            # all 30 from a provider 24 tiles away holding 40, passing by one 10 tiles away holding
            # only 10; off by default; provider depots have no such setting.
            'full_loads_default': False, 'provider_has_no_full_loads': False,
            'full_loads_received': 30, 'full_loads_from_near': 0, 'full_loads_from_far': 30,
            'minimum_load_received': 35, 'minimum_load_near_left': 20, 'minimum_load_far_left': 0,
            # Storage collects only opt-in trash, then wins over the nearer max-priority suppliers.
            'storage_delivery': {'collected_left': 28, 'source_left': 0, 'buffer_left': 20, 'opted_out_left': 20,
                                 'provider_left': 20, 'requested_iron': 12, 'requested_copper': 14, 'fleet': 2},
            'storage_stack_fit': {'collected': 7, 'intact_left': 10, 'far_left': 3, 'health': 0.5},
            'storage_charged': {'limited_repair': {'count': 100, 'charge': 60, 'left': 1},
                                'limited_ammo': {'count': 100, 'charge': 2, 'left': 1},
                                'full_stack': {'count': 100, 'charge': 60, 'left': 0},
                                'packed': {'count': 100, 'charge': 300, 'left': 0},
                                'largest': {'left': 0}},
            'storage_promises': {'left': 1, 'far_out': 1, 'delivered': 1},
            # Liquid depots: 1200 water in loads of 750 from a liquid provider holding 2000; a liquid
            # request depot set to request from buffers takes 300 steam from a liquid buffer, at its
            # 500 degrees, not from a nearer provider; only liquid request depots get a truck chest;
            # robots bring a liquid depot's 2 freighters through it; items and fluids don't mix.
            'water_delivered': 1200, 'water_provider_left': 800, 'truck_chests': 1, 'provider_truck_chests': 0,
            'liquid_refuses_items': False, 'item_depot_refuses_fluids': False,
            # A liquid request above the tank's size is capped at it (the check mod's 35,000; 15,000
            # for its liquid buffer).
            'liquid_request_capped': 35000, 'liquid_buffer_request_capped': 15000,
            # An item request above what a depot's slots hold is a full chest, with the check
            # mod's slot settings: 56 x 200 copper cable for a buffer, 52 x 10 nuclear reactors for
            # a request depot.
            'item_buffer_request_capped': 11200, 'item_request_capped': 520,
            'steam_delivered': 300, 'steam_temperature': 500, 'steam_buffer_left': 700,
            'steam_provider_left': 1000, 'liquid_requested': 2, 'liquid_robots_delivered': 2,
            # Not set to request from buffers, with the only liquid provider empty, a liquid request
            # depot falls back to the liquid buffer for its 300 crude oil.
            'fallback_from_buffers': False, 'fallback_delivered': 300, 'fallback_buffer_left': 700,
            # Freighter storage: a liquid request depot whose 35,000 tank is full asks for its
            # tank's size, off by default; using its 50 freighters of 750 as storage, 37,500. All
            # 2,000 water its provider holds comes, and waits in its parked freighters.
            'storage_default': False, 'storage_request_before': 35000, 'storage_request': 37500,
            'storage_held': {'tank': 35000, 'freighters': 2000}, 'storage_provider_left': 0,
            # A hand-placed freighter lowers the same request proxy (5 -> 4) instead of replacing
            # it, so an open window keeps showing the request.
            'hand_fill_same_proxy': True, 'hand_fill_requested': 4,
            # Slots and tank sizes: the check mod sets the depots' settings to these
            # (settings-updates.lua).
            'slot_counts': {'provider': 60, 'request': 52, 'buffer': 56, 'storage': 64, 'fuel': 24},
            'tank_sizes': {'fuel': 30000, 'liquid-provider': 40000, 'liquid-request': 35000,
                           'liquid-buffer': 15000},
            # Fuel: a freighter short of fuel for the leg fills up at a Fuel depot first (5 of 10
            # coal, 20 MJ) and still delivers, parking with 19 MJ left; with liquid fuel it takes
            # 50 of 100 petroleum gas (the mod makes it burn at 0.4 MJ); with no fuel to be had it
            # stays home saying so, and goes at once (delivering a second later, not after its
            # 10-second wait) when coal is put in the Fuel depot. A Fuel depot
            # turned by script turns its hidden tank too.
            # Low on the way, the freighter's hover shows its fuel as a yellow status.
            'fuel_stop_first': True, 'fuel_delivered': 10, 'fuel_coal_left': 5, 'fuel_left_mj': 19,
            'fuel_hover': 'jatz-gui.freighter-fuel', 'fuel_hover_diode': 'yellow',
            'liquid_fuel_delivered': 10, 'liquid_fuel_taken': 50, 'no_fuel_status': 'no-fuel',
            'no_fuel_received_before': 0, 'no_fuel_status_after_coal': 'delivering',
            'no_fuel_received_after': 10, 'no_fuel_coal_left': 0,
            'fuel_tank_turned': True,
            # A Fuel depot cloned alone, or with its hidden tank, keeps its coal and its liquid,
            # with one tank; the original keeps its own.
            'fuel_clone_alone': 'water 1234, 10 coal, 1 tank(s)',
            'fuel_clone_with_tank': 'water 1234, 10 coal, 1 tank(s)',
            'fuel_clone_source': 'water 1234, 10 coal, 1 tank(s)',
            # Our Milestones preset addon names only real items.
            'milestones': ['jatz-quinityn-freighter x1', 'jatz-quinityn-freighter x100', 'jatz-road x1000'],
            # What depots send on their wires besides their contents (scripts/circuit-output.lua),
            # through their own connector: the request as its own signal (125 wood asked for is
            # never added to the 50 held), freighters present and wanted, a Fuel depot's liquid
            # fuel beside its coal, a liquid depot's own tank instead of its pipe segment; nothing
            # added for an item provider. The request depot sends on red only, so its green wire
            # carries nothing, and its empty slots (signal-E) are as the game counts them. A hidden
            # combinator for each wired request, buffer, storage and Fuel depot, none for the depot
            # never wired, and none once a depot's wire is taken away. Reading the network, the
            # request depot leaves out its own 125: "Depot requested amount > 100" holds only once
            # 200 come from elsewhere.
            'circuit_outputs': {
                'red': {
                    'provider': 'item:iron-plate=20',
                    'request': 'item:wood=50, virtual:jatz-signal-freighters-wanted=5, '
                               'virtual:jatz-signal-freighters=5, virtual:jatz-signal-requested=125, '
                               'virtual:signal-E=51',
                    'buffer': 'virtual:jatz-signal-freighters-wanted=2, virtual:jatz-signal-freighters=2, '
                              'virtual:jatz-signal-requested=30',
                    'storage': 'item:jatz-quinityn-freighter=7, virtual:jatz-signal-freighters-wanted=2, '
                               'virtual:jatz-signal-freighters=2',
                    'fuel': 'fluid:petroleum-gas=50, item:coal=20',
                    'water': 'fluid:water=1000',
                },
                'request_green': '', 'empty_slots': 51, 'water_mode': 'send_contents', 'combinators': 4,
                'unwired': True, 'fulfilled': False, 'fulfilled_with_200': True, 'unwired_buffer': '',
                'combinators_after': 3}}
# With a Mining Drones mod: the mining depot's road, and 30 of its 40 iron ore delivered.
MINING_DRONES = {'Mining_Drones', 'Mining_Drones_Remastered', 'Mining_Drones_Mod'}
EXPECTED_MINING = {'zone': 'jatz-depot-road', 'delivered': 30, 'left': 10}
# With Milestones: its log line when a new game loads our preset addon (control.lua).
MILESTONES_LOADED = re.compile(r'Preset addons loaded: \{[^}]*"Jat\'z Distribution"')
# Long enough for the check mod's deliveries (it fails itself at tick 2500).
TICKS = 2600
# The undo scenario (tests/factorio/jatz-distribution-check_0.1.0/scenarios/undo), run with a player:
# a cut depot changed before robots took it, and one mined by hand with freighters in its chest,
# keep their settings as they went on the player's undo actions, and the ghosts given them are
# rebuilt (by robots, and by the player) with their request and freighters; a cut depot a player
# fails to mine by hand stays marked, and keeps the request it has when robots take it; a depot
# mined by hand and a bare replacement marked at its spot in the same tick each keep their own, and
# two mined by hand at one spot in a tick at the undo history's limit (100 items) too, and in
# adjacent ticks. A request depot replaced by a buffer depot from the player's hand, and a buffer
# depot by a request depot from a ghost robots build, a request depot by a buffer depot from an
# upgrade planner, and a request depot upgraded to a buffer depot at once by a script
# (apply_upgrade), keep their request, freighters and chest, and the player is handed no freighters.
# A request depot marked for that upgrade but destroyed outright by a script leaves all 3 of its
# freighters on the ground, the 2 in its chest too.
EXPECTED_UNDO = {
    'cut_removed': True,
    'cut_settings': {'request': {'item': 'wood', 'count': 8}, 'freighters': 5},
    'mined_settings': {'freighters': 3},
    'failed_mining_left_it': True,
    'kept_settings': {'request': {'item': 'wood', 'count': 9}, 'freighters': 1},
    # Newest first: the bare replacement marked at the spot, then the depot mined there by hand.
    'swapped_kept': [0, 2],
    # Newest first: a depot mined by hand with 2 freighters, then a bare one at its spot the next tick.
    'next_tick_kept': [0, 2],
    # Newest first: two depots mined by hand at one spot in a tick, the undo history at its limit.
    'limit_kept': [0, 2],
    'cut_rebuilt': {'request': {'item': 'wood', 'count': 8}, 'freighters': 5},
    'mined_rebuilt': {'freighters': 3},
    'hand_freighters_given': 0,
    'by_hand': {'request': {'item': 'wood', 'count': 4}, 'freighters': 2, 'iron': 7},
    'by_robots': {'request': {'item': 'wood', 'count': 6}, 'freighters': 3, 'iron': 9},
    'by_planner': {'request': {'item': 'wood', 'count': 3}, 'freighters': 1, 'iron': 5},
    'by_script': {'request': {'item': 'wood', 'count': 5}, 'freighters': 4, 'iron': 6},
    'destroyed_marked_left': 3}
# With Space Age, also a liquid request depot cut on a space platform, which takes it at once, and
# rebuilt there by the platform from the ghost given its settings.
EXPECTED_UNDO_PLATFORM = {
    'platform_settings': {'request': {'item': 'water', 'count': 1000}, 'freighters': 2},
    'platform_removed': True,
    'platform_rebuilt': {'request': {'item': 'water', 'count': 1000}, 'freighters': 2}}
UNDO_TICKS = 1300
# The freighter bonuses beside the Bonuses window, kept open while research changes: none before
# research; after two speed levels, three item capacity levels and one fluid capacity level, each;
# with an item capacity level undone, one stack fewer, and the same opened again; none once the force
# is reset; a closed window's left alone when research finishes; and, open, another force's once the
# player is moved to it, and the first force's again once that force is merged back into it.
def bonus_panel(stacks):
    return {'beside_bonuses': True, 'title': 'jatz-bonus.title', 'lines': [
        # The game reads a localised string's numbers back as text.
        ['jatz-bonus.freighter-speed', '40'],
        ['jatz-bonus.freighter-item-capacity', stacks],
        ['jatz-bonus.freighter-fluid-capacity', '375']]}


EXPECTED_BONUSES = {
    'unresearched': 'none',
    'researched': bonus_panel('3'),
    'reversed': bonus_panel('2'),
    'reopened': bonus_panel('2'),
    'reset': 'none',
    'closed': 'none',
    'moved': {'beside_bonuses': True, 'title': 'jatz-bonus.title', 'lines': [
        ['jatz-bonus.freighter-item-capacity', '1']]},
    'merged': {'beside_bonuses': True, 'title': 'jatz-bonus.title', 'lines': [
        ['jatz-bonus.freighter-speed', '20']]}}
BONUS_TICKS = 10

# The quality scenario (tests/factorio/jatz-distribution-check_0.1.0/scenarios/quality), run when the
# Quality mod is on: requests by quality whatever the depots' and freighters' quality (rare only,
# any quality highest first, at least rare), a rare freighter's health, speed, cargo and tank, rare
# depots' chest and tanks, a depot upgraded to rare by robots and one replaced by a player keeping
# their settings (the player's on the removal's undo action too), a rare request depot a player
# builds a normal one over keeping its request, cut to the smaller chest, and a blueprint keeping a
# request's quality.
EXPECTED_QUALITY = {
    'rare_received': {'rare': 15},
    'rare_left': {'normal': 40, 'epic': 5},
    'any_first': {'legendary': 30, 'rare': 15},
    'any_received': {'legendary': 30, 'rare': 15, 'normal': 40},
    'at_least_received': {'rare': 10, 'epic': 10},
    'at_least_left': {'normal': 20},
    'freighter': {'health': 800, 'speed': 1.6},
    'freighter_first_load': 150,
    'freighter_tank': 32,
    'rare_request_slots': True,
    'rare_liquid_capacity': 56000,
    'rare_liquid_request_capped': 56000,
    'rare_fuel_tank': True,
    'upgraded_by_robots': {'quality': 'rare', 'request': 'wood x7', 'freighters': 3},
    'replaced_by_player': {'quality': 'rare', 'new': True, 'priority': 7, 'robot_access': True},
    'replaced_undo': {'priority': 7},
    'downgraded_request': {'quality': 'normal', 'new': True, 'fits': True},
    'blueprint_tag': {'quality': 'rare', 'comparator': '≥'},
    'blueprint_settings': {'quality': 'rare', 'comparator': '≥'},
    'blueprint_built': {'quality': 'rare', 'comparator': '≥'}}
QUALITY_TICKS = 1900


def run(command, log, timeout=300):
    with log.open('w') as handle:
        return subprocess.run(command, stdout=handle, stderr=subprocess.STDOUT, timeout=timeout).returncode


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument('--factorio', required=True, type=Path)
    parser.add_argument('--data-dir', type=Path)
    parser.add_argument('--mod', action='append', default=[], type=Path,
                        help="another mod's zip to load too, such as one of the Mining Drones mods or Milestones (repeatable)")
    args = parser.parse_args()
    binary = args.factorio.expanduser().resolve()
    data = args.data_dir.resolve() if args.data_dir else binary.parents[2] / 'data'
    if not binary.is_file() or not (data / 'base/info.json').exists():
        parser.error('Factorio executable or data directory missing')
    bundled = bundled_mods(data)
    space_age = enabled_with('space-age', bundled)
    setups = {'base game': {'base'}, **({'Space Age': space_age} if space_age else {})}
    if not space_age:
        print('Space Age, or a mod it needs, is not installed: checking the base game only.')
    extra = {mod_name(path): path.resolve() for path in args.mod}
    failed = False
    for label, enabled in setups.items():
        failed |= not check(binary, data, bundled, enabled, label, extra)
    raise SystemExit(1 if failed else 0)


def bundled_mods(data):
    """The mods shipped in the data directory (base, Space Age and its parts), with their info.json."""
    return {path.parent.name: json.loads(path.read_text()) for path in data.glob('*/info.json')
            if path.parent.name != 'core'}


def enabled_with(name, bundled):
    """name and every bundled mod Factorio loads with it, or None if one is missing."""
    found, pending = set(), [name]
    while pending:
        mod = pending.pop()
        if mod in found:
            continue
        if mod not in bundled:
            return None
        found.add(mod)
        for dependency in bundled[mod].get('dependencies', []):
            if dependency.lstrip().startswith(('!', '?', '(?)')):
                continue
            match = LOADED_WITH.match(dependency)
            if match:
                pending.append(match.group(1))
    return found


def mod_name(path):
    """The name in a mod zip's info.json (in its one top-level folder)."""
    with zipfile.ZipFile(path) as archive:
        info = [name for name in archive.namelist() if name.count('/') == 1 and name.endswith('/info.json')
                and not name.startswith('__MACOSX/')]
        return json.loads(archive.read(info[0]))['name']


def locale_strings(root=ROOT):
    """English translations indexed by section.key."""
    strings = {}
    for path in (root / 'locale/en').glob('*.cfg'):
        section = ''
        for line in path.read_text(encoding='utf-8').splitlines():
            line = line.strip()
            if line.startswith('[') and line.endswith(']'):
                section = line[1:-1]
            elif '=' in line and not line.startswith((';', '#')):
                name, value = line.split('=', 1)
                strings[f'{section}.{name}'] = value
    return strings


def locale_keys(root=ROOT):
    return set(locale_strings(root))


def expected_for(enabled_mods):
    """EXPECTED, with Space Age's carbon and maglev recipes when enabled."""
    if 'space-age' not in enabled_mods:
        return EXPECTED
    system = dict(EXPECTED['research_unlocks']['jatz-freight-system'], locked=8, unlocked=8)
    system['recipes'] = [*system['recipes'][:6], CARBON_RECIPE, *system['recipes'][6:]]
    maglev = {'prerequisites': ['electric-engine', 'jatz-freight-system', 'space-platform', 'space-science-pack'],
              'locked': 2, 'unlocked': 2, 'recipes': ['jatz-magnetic-road', 'jatz-truss-freighter']}
    return {**EXPECTED, 'recipes': RECIPES_SPACE_AGE,
            'research_unlocks': {**EXPECTED['research_unlocks'], 'jatz-freight-system': system, 'jatz-maglev': maglev}}


def check_maglev_save(workspace, command, write, wrong):
    """Load the same save with the original settings, planetary use off and all maglev off."""
    modes = [('planets', True, True), ('platform', True, False), ('off', False, True)]
    save = workspace / 'maglev-save.zip'
    result = write / 'script-output/maglev-save.json'
    for mode, enabled, planets in modes:
        variant = workspace / ('maglev-' + mode)
        # Only change the private check mod, after its regular scenario has finished.
        shutil.copyfile(CHECK / 'maglev-save.lua', variant / CHECK.name / 'control.lua')
        run_game = [*command[:-1], str(variant)]
        if mode == 'planets' and run(run_game + ['--create', str(save)], workspace / 'maglev-create.log'):
            wrong['maglev-create'] = 'failed'
            return
        result.unlink(missing_ok=True)
        load = run_game + ['--benchmark', str(save), '--benchmark-ticks', '801', '--benchmark-runs', '1']
        success = run(load, workspace / f'maglev-reload-{mode}.log') == 0
        actual = json.loads(result.read_text()) if success and result.exists() else None
        if actual != {'enabled': enabled, 'planets': planets}:
            wrong['maglev-reload-' + mode] = actual


def check(binary, data, bundled, enabled_mods, label, extra=None):
    parent = ROOT / '.local/mod-check'
    parent.mkdir(parents=True, exist_ok=True)
    workspace = Path(tempfile.mkdtemp(prefix='run-', dir=parent))
    mods = workspace / 'mods'
    mods.mkdir()
    package, _ = build(mods)
    shutil.copytree(CHECK, mods / CHECK.name)
    extra = extra or {}
    for path in extra.values():
        shutil.copy(path, mods / path.name)
    # List every bundled mod explicitly: Factorio enables installed ones that aren't listed.
    enabled = {name: name in enabled_mods for name in sorted(bundled)}
    enabled.update({name: True for name in (*OURS, *extra)})
    (mods / 'mod-list.json').write_text(json.dumps({'mods': [
        {'name': name, 'enabled': state} for name, state in enabled.items()]}))
    write = workspace / 'write'
    write.mkdir()
    config = workspace / 'config.ini'
    config.write_text(f'[path]\nread-data={data.as_posix()}\nwrite-data={write.as_posix()}\n')
    save = workspace / 'jatz-distribution-check.zip'
    command = [str(binary), '--config', str(config), '--mod-directory', str(mods)]
    report_path = write / 'script-output/jatz-distribution-check.json'
    created = run(command + ['--create', str(save)], workspace / 'create.log')
    driven = created == 0 and save.exists() and run(
        command + ['--benchmark', str(save), '--benchmark-ticks', str(TICKS), '--benchmark-runs', '1'],
        workspace / 'drive.log') == 0
    # Factorio logs a checksum for every active mod, including ones without data stage files.
    loaded = sorted(set(re.findall(r'Checksum (?:for|of) ([A-Za-z0-9_-]+): \d+$',
                                   (workspace / 'create.log').read_text(), re.MULTILINE)))
    if not driven or not report_path.exists():
        for log in ('create.log', 'drive.log'):
            if (workspace / log).exists():
                print(f'--- {log}\n' + (workspace / log).read_text()[-6000:])
        print(f'{label}: FAILED. Evidence kept at {workspace}')
        return False
    report = json.loads(report_path.read_text())
    report['loaded_mods'] = loaded
    expected = expected_for(enabled_mods)
    wrong = {key: report.get(key) for key, value in expected.items() if report.get(key) != value}
    undo_path = write / 'script-output/jatz-undo-check.json'
    undone = run(command + ['--test-scenario', f'{CHECK.name.rsplit("_", 1)[0]}/undo', '--test-ticks', str(UNDO_TICKS)],
                 workspace / 'undo.log') == 0
    undo = json.loads(undo_path.read_text()) if undone and undo_path.exists() else None
    expected_undo = {**EXPECTED_UNDO, **(EXPECTED_UNDO_PLATFORM if 'space-age' in enabled_mods else {})}
    if undo != expected_undo:
        wrong['undo'] = undo
    bonuses_path = write / 'script-output/jatz-bonuses-check.json'
    bonused = run(command + ['--test-scenario', f'{CHECK.name.rsplit("_", 1)[0]}/bonuses', '--test-ticks',
                             str(BONUS_TICKS)], workspace / 'bonuses.log') == 0
    bonuses = json.loads(bonuses_path.read_text()) if bonused and bonuses_path.exists() else None
    if bonuses != EXPECTED_BONUSES:
        wrong['bonuses'] = bonuses
    network_path = write / 'script-output/jatz-network-check.json'
    networked = run(command + ['--test-scenario', f'{CHECK.name.rsplit("_", 1)[0]}/network',
                              '--test-ticks', '30'], workspace / 'network.log') == 0
    network = json.loads(network_path.read_text()) if networked and network_path.exists() else None
    if network != {'passed': True}:
        wrong['network'] = network
    drop_path = write / 'script-output/jatz-drop-check.json'
    dropped = run(command + ['--test-scenario', f'{CHECK.name.rsplit("_", 1)[0]}/drop-freighters',
                            '--test-ticks', '900'], workspace / 'drop-freighters.log') == 0
    drop = json.loads(drop_path.read_text()) if dropped and drop_path.exists() else None
    if drop != {'passed': True}:
        wrong['drop_freighters'] = drop
    if 'quality' in enabled_mods:
        quality_path = write / 'script-output/jatz-quality-check.json'
        graded = run(command + ['--test-scenario', f'{CHECK.name.rsplit("_", 1)[0]}/quality',
                                '--test-ticks', str(QUALITY_TICKS)], workspace / 'quality.log') == 0
        quality = json.loads(quality_path.read_text()) if graded and quality_path.exists() else None
        if quality != EXPECTED_QUALITY:
            wrong['quality'] = quality
    if 'space-age' in enabled_mods:
        # Use private copies for the two non-default startup configurations.
        for mode, enabled, planets in [('platform', True, False), ('planets', True, True), ('off', False, True)]:
            variant = workspace / ('maglev-' + mode)
            shutil.copytree(mods, variant, ignore=shutil.ignore_patterns('mod-settings.dat'))
            with (variant / CHECK.name / 'settings-updates.lua').open('a') as overrides:
                if planets:
                    overrides.write('data.raw["bool-setting"]["jatz-maglev-on-planets"].default_value = true\n')
                    # Exercise the shared stack setting with a non-default size.
                    overrides.write('data.raw["int-setting"]["jatz-road-stack-size"].default_value = 80\n')
                if not enabled:
                    overrides.write('data.raw["bool-setting"]["jatz-maglev"].default_value = false\n')
            result = write / 'script-output/maglev.json'
            result.unlink(missing_ok=True)
            scenario = [*command[:-1], str(variant), '--test-scenario', 'jatz-distribution-check/maglev',
                        '--test-ticks', '1560']
            success = run(scenario, workspace / f'maglev-{mode}.log') == 0
            actual = json.loads(result.read_text()) if success and result.exists() else None
            if actual != ({'enabled': True, 'planets': planets} if enabled else {'enabled': False}):
                wrong['maglev-' + mode] = actual
        check_maglev_save(workspace, command, write, wrong)
    expected_mods = sorted(enabled_mods | set(OURS) | set(extra) | {'core'})
    translations = locale_keys()
    untranslated = sorted({key for names in report.get('localised_names', {}).values()
                           for key in names.values() if key not in translations})
    if report.get('menu_tab') != 'logistics':
        wrong['menu_tab'] = report.get('menu_tab')
    if MINING_DRONES & set(extra) and report.get('mining') != EXPECTED_MINING:
        wrong['mining'] = report.get('mining')
    if 'Milestones' in extra and not MILESTONES_LOADED.search((workspace / 'create.log').read_text()):
        wrong['milestones_addon'] = 'not loaded by Milestones'
    if wrong or report.get('driven_tiles', 0) <= 1 or loaded != expected_mods or untranslated:
        problems = wrong or {'loaded': loaded, 'expected': expected_mods, 'untranslated': untranslated,
                             'driven_tiles': report.get('driven_tiles')}
        print(f'{label}: FAILED with {problems}. Evidence kept at {workspace}')
        return False
    (workspace / 'result.json').write_text(json.dumps(report, indent=2) + '\n')
    print(f'{label}: {package.name} passed: {report["placed"]} depots placed, {report["rotations"]} rotations, '
          f'{report["pipe_connections"]} pipe connections, {len(report["recipes"])} recipes, '
          f'freighter drove {report["driven_tiles"]:.1f} tiles, {report["delivered"]} iron plates delivered by road '
          f'(a {report["detour"]:.0f}-tile detour, {report["road_samples"]} on-road samples), menu row {report["menu_row_order"]!r} directly above '
          f'the car row {report["car_row_order"]!r} in {report["menu_tab"]}. Mods loaded: {", ".join(loaded)}'
          + (f'. Mining depot: {report["mining"]["delivered"]} iron ore delivered' if 'mining' in report else '')
          + ('. Milestones loaded our preset addon' if 'Milestones' in extra else ''))
    return True


if __name__ == '__main__':
    main()

# Roads

Player roads (`jatz-road`) and loading zones (`jatz-depot-road`) use the same worn pavement in [roads.lua](../../prototypes/roads.lua). The cracks, sand and repairs run across tile boundaries. Neither the surface nor the crushed stone needs a runtime script.

## Rebuild the pavement

Run from the repository root with a C++17 compiler and libpng 1.6 development headers. [The generator](tools/pavement.cpp) draws the material and all five overlays from fixed seeds. Keep the source and the resulting PNGs together in a change.

```sh
mkdir -p .local
c++ -std=c++17 -O2 -ffp-contract=off assets/roads/tools/pavement.cpp -lpng -o .local/draw-pavement
(cd assets/roads/pavement && ../../../.local/draw-pavement)
```

The generator writes all six sheets into `.pavement-staging` before replacing any PNGs. Packaging stops if that directory exists. If a run was interrupted, first check that the generator has stopped. Move the staging directory outside the repository, then rerun the generator to completion before packaging.

- `asphalt.png` covers 16 by 16 tiles at 64 pixels per tile. Its noise and relief lighting wrap across both axes.
- `side.png`, `inner.png`, `outer.png` and `u.png` have eight variations across and four orientations down, clockwise from north or northeast. The U opens south in the first row. `o.png` has a single row of eight enclosed edges.
- Check single lanes, wide stretches, junctions and loading zones on dirt, concrete, hazard stripes and refined concrete. Look for breaks where the material repeats and for concrete edges above the stones.

## Yuoki artwork

The road item icon and the badge on the road network monitor still use `yuoki-railways/pslag_icon.png`. Only that file and `Licence.txt` from this directory ship in the mod. The previous slag and concrete sheets remain unchanged in the repository.

Everything in `yuoki-railways/` comes unchanged from [Yuoki Industries - Railways](https://github.com/jatmn/Yuoki-Railways-Factorio-2.0/tree/7ae42338cad134849135b56ab98f404417e1d73a/graphics/path_tiles), © YuokiTani and others, 2016–2020. These files retain their [CC BY-NC-SA 4.0 licence](https://creativecommons.org/licenses/by-nc-sa/4.0/). Use them only for non-commercial purposes, preserve attribution and share adaptations under the same licence. See [NOTICE](../../NOTICE).

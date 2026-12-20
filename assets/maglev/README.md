# Vortizer freighter and magnetic road

The wheel-free Vortizer freighter uses its own master in [source/truss.blend](source/truss.blend). The Blender materials, build scripts and prototype IDs keep the original working name `truss`. Its folded bumper, visor, yoke, exposed winding, diagonal frame and induction rails rotate as one assembly. The model reuses the original freighter's camera, lighting rig and three paint channels. The [daylight](masters/day.png) and [night](masters/night.png) views are Blender renders. The game uses a higher camera and its own lighting.

The [glass shader](tools/glazing.py) uses local coordinates and the shelter of the window seals to break up reflections. The tiny chips sit on the rake of the windshield. Exposed pivot shoulders and steel edges pick up light, while oxidation in the recesses softens it. Check both ends after changing the geometry. The aft lamp bezels, foot sockets and towing pin have to clear the guide shoes.

[tools/dimensions.py](tools/dimensions.py) converts the three approved light lengths to model coordinates once. One emitter under each cab door and two on each cargo rail feed the visibility pass for the game. The glow sheet is generated from that pass, including occlusion at each heading.

## Road material

[The approved yard](source/yard.png) is the texture source. [The UV coordinates](tools/yard.py) follow the undamaged cassette, broken joints and flat scrap plates in the clear stretch of road ahead of the cab. The same joint supplies both edges of a repair where a strap spans two plates. [The Blender bake](tools/render_deck.py) produces an eight-by-eight repeating steel deck at 128 pixels per tile. The three copper traces are unlit. A separate pass samples eight lengths of weathered caution paint for Factorio to draw only around exposed edges.

The same materials and meshes are used in the [one-tile](masters/night-1.png), [two-tile](masters/night-2.png) and [three-tile](masters/night.png) junction views. The game uses its own camera, transition selection and lighting. The reference painting and the Blender scenes stay out of the installable archive.

## Rebuild

From the repository root, use Blender 4.3.2 and the Python environment in [testing](../../docs/testing.md). The first command replaces the master from the geometry builder. Skip it to render a master edited in Blender. Start a fresh render without the previous `masters/render-inputs.json` and with empty `masters/exr` and `masters/shadow-silhouettes` directories because the shared renderer resumes existing frames.

```sh
d=assets/maglev
blender -b assets/quinityn-freighter/source/quinityn-freighter.blend --python-exit-code 1 -P "$d/tools/build_truss.py"
mkdir -p "$d/masters/exr" "$d/masters/shadow-silhouettes"
blender -b "$d/source/truss.blend" --python-exit-code 1 -P "$d/tools/render_truss.py"
blender -b "$d/source/truss.blend" --python-exit-code 1 -P "$d/tools/render_deck.py"
blender -b "$d/source/truss.blend" --python-exit-code 1 -P "$d/tools/studio.py"
for width in 1 2 3; do
    blender -b "$d/source/truss.blend" --python-exit-code 1 -P "$d/tools/studio.py" -- --night --width "$width"
done
.venv/bin/python "$d/tools/package_truss.py"
```

Packaging uses the shared EXR extractor, checks every frame for clipping and mask coverage, and builds the six sheets in the order used by [the animation](../../prototypes/truss-art.lua). The shadow camera and sprite both use 12.5% extra width to fit the low sun projection. The project icon generator draws the item and technology icons from frame 24 and the road icon from the deck. The validation record includes the master and output hashes. Only the PNGs in this directory's top level ship.

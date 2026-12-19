# SPDX-License-Identifier: LGPL-3.0-only
"""Use the shared 64-direction renderer with room for the full projected shadow."""

import hashlib
import json
from pathlib import Path
import runpy
import sys

import bpy

ROOT = Path(__file__).resolve().parents[1]
master = ROOT / "source/truss.blend"
if Path(bpy.data.filepath).resolve() != master:
    raise SystemExit("Open the Truss master to render its sprites.")
record = ROOT / "masters/render-inputs.json"
frames = ROOT / "masters/exr"
frames.mkdir(parents=True, exist_ok=True)
renderer = ROOT.parent / "quinityn-freighter/tools/render_directions.py"
inputs = {
    "source_sha256": hashlib.sha256(master.read_bytes()).hexdigest(),
    "renderer_sha256": hashlib.sha256(renderer.read_bytes()).hexdigest(),
    "setup_sha256": hashlib.sha256(Path(__file__).read_bytes()).hexdigest(),
}
if record.exists() and json.loads(record.read_text()) != inputs:
    raise SystemExit(
        "Start a clean render after changing the model or renderer. See assets/maglev/README.md."
    )

# Both scenes share a camera in the source. Only widen the shadow view.
# The shadow layer in prototypes/truss-art.lua compensates for this overscan.
shadow = bpy.data.scenes["Ground shadow"]
camera = shadow.camera.copy()
camera.data = shadow.camera.data.copy()
shadow.collection.objects.link(camera)
shadow.camera = camera
camera.data.ortho_scale *= 1.125
record.write_text(json.dumps(inputs, indent=2) + "\n")
sys.argv = [
    str(renderer),
    "--",
    "--asset-root",
    str(ROOT),
    "--resolution",
    "768",
    "--samples",
    "40",
    "--threads",
    "16",
]
runpy.run_path(str(renderer), run_name="__main__")

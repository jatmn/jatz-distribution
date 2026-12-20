# SPDX-License-Identifier: LGPL-3.0-only
"""Package the rendered Truss directions, magnetic tile edges and icons."""

import hashlib
import json
from math import sin, tau
from pathlib import Path
import sys

import numpy as np
import OpenEXR
from PIL import Image, ImageDraw, ImageFilter

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT.parent / "quinityn-freighter/tools"))
sys.path.insert(0, str(ROOT.parents[1] / "tools"))
import package_sprites as sprites
from make_icons import icon

SIZE = 512
PALETTE = {"cab": [0.51, 0.29, 0.55], "trim": [0.86, 0.44, 0.19], "cargo": [0.34, 0.46, 0.59]}
LAYERS = ("base", "mask-cab", "mask-trim", "mask-cargo", "shadow", "light")


def borders():
    # Factorio overlays the adjacent tile. First row faces north, then clockwise.
    # Bake the same worn kerb used in the studio. Factorio overlays the
    # neighbouring tile at half resolution, including the outer mitre.
    with Image.open(ROOT / "masters/layers/edge.png") as proof:
        if proof.size != (1024, 12):
            raise ValueError("Render all eight road edge variants first")
        paint = proof.convert("RGBA").resize((512, 6), Image.Resampling.LANCZOS)
    for name, edges in [
        ("side", (0,)),
        ("inner_corner", (0, 1)),
        ("outer_corner", ()),
        ("u_transition", (0, 1, 3)),
        ("o_transition", (0, 1, 2, 3)),
    ]:
        rows = 1 if name == "o_transition" else 4
        sheet = Image.new("RGBA", (512, 64 * rows))
        for column in range(8):
            frame = Image.new("RGBA", (64, 64))
            band = Image.new("RGBA", frame.size)
            band.paste(paint.crop((column * 64, 0, (column + 1) * 64, 6)))
            if not edges:
                mask = Image.new("L", frame.size)
                ImageDraw.Draw(mask).polygon([(58, 0), (63, 0), (63, 5)], fill=255)
                frame.paste(band, (0, 0), mask)
            for edge in edges:
                frame.alpha_composite(band.rotate(-90 * edge))
            for row in range(rows):
                sheet.paste(frame.rotate(-90 * row), (column * 64, row * 64))
        yield name, sheet


def light_frame(direction):
    """Only visible parts of the actual emitters contribute to the light pass."""
    file = OpenEXR.File(str(ROOT / "masters/exr" / f"direction-{direction:02d}.exr"))
    channels = file.channels()
    mask = channels["Vehicle.strips.X"].pixels.astype(np.float32)
    core = np.clip(sprites.resize_float(mask, SIZE), 0, 1)
    coverage = np.clip(sprites.resize_float(channels["Vehicle.Combined"].pixels[..., 3], SIZE), 0, 1)
    aperture = Image.fromarray(np.uint8(core * 255 + 0.5))
    # A soft contact reflection outside the silhouette, separated from the
    # narrow core by the clearance between the skids and the road.
    glint = np.asarray(aperture.filter(ImageFilter.GaussianBlur(1.6)), dtype=float) / 255
    # At the game camera the reflection lands about 13 pixels below the core.
    # Project sideways towards the visible rail on diagonal headings, going
    # continuously through zero at a side view and at the ends of the truck.
    offset = round(6 * sin(2 * tau * direction / 64))
    reflected = Image.new("L", aperture.size)
    reflected.paste(aperture, (offset, 13))
    spill = np.asarray(reflected.filter(ImageFilter.GaussianBlur(10)), dtype=float) / 255
    light = np.zeros((SIZE, SIZE, 4), dtype=np.float32)
    light[..., :3] = (0.17, 0.65, 1)
    light[..., 3] = np.minimum(1, core * 0.87 + glint * 0.68 + spill * (1 - coverage) * 3.8)
    light[light[..., 3] < 0.5 / 255, :3] = 0
    return sprites.png(light)


def assemble():
    inputs = json.loads((ROOT / "masters/render-inputs.json").read_text())
    if inputs["source_sha256"] != hashlib.sha256((ROOT / "source/truss.blend").read_bytes()).hexdigest():
        raise SystemExit("The master changed. Render the Truss again before packaging.")
    sprites.ROOT = ROOT
    sprites.PALETTE = PALETTE
    directions = []
    for i in range(64):
        measurements = sprites.extract(i, [(SIZE, ROOT / "frames")])["sizes"][SIZE]
        for box in ("body_bbox", "shadow_bbox"):
            x, y, r, b = measurements[box]
            if min(x, y, SIZE - r, SIZE - b) < 1:
                raise ValueError(f"Clipped {box} in frame {i}")
        if min(measurements["mask_pixels"].values()) == 0 or measurements["alpha_max_error"] > 0.00001:
            raise ValueError(f"Invalid tint coverage in frame {i}")
        directions.append(measurements)
        light = light_frame(i)
        if not light.getbbox():
            raise ValueError(f"Missing emitter in frame {i}")
        x, y, r, b = light.getbbox()
        if min(x, y, SIZE - r, SIZE - b) < 1:
            raise ValueError(f"Clipped light in frame {i}")
        light.save(ROOT / f"frames/light-{i:02d}.png")

    for layer in LAYERS:
        atlas = Image.new("RGBA", (8 * SIZE, 8 * SIZE))
        for i in range(64):
            with Image.open(ROOT / f"frames/{layer}-{i:02d}.png") as frame:
                atlas.paste(frame, ((i % 8) * SIZE, i // 8 * SIZE))
        atlas.save(ROOT / (layer.removeprefix("mask-") + ".png"))
    for name, sheet in borders():
        sheet.save(ROOT / (name + ".png"))
    with Image.open(ROOT / "frames/preview-24.png") as frame:
        icon(frame, "Truss").save(ROOT / "truss.png")
        icon(frame, "Truss", 256, 1).save(ROOT / "technology.png")
    with Image.open(ROOT / "deck.png") as deck:
        icon(deck.crop((0, 0, 128, 128)).convert("RGBA"), "Magnetic road").save(ROOT / "road.png")

    record = {
        **inputs,
        "road_sources": {
            file: hashlib.sha256((ROOT / file).read_bytes()).hexdigest()
            for file in ("source/yard.png", "tools/yard.py", "tools/deck.py", "tools/render_deck.py")
        },
        "directions": directions,
        "outputs": {
            path.name: hashlib.sha256(path.read_bytes()).hexdigest() for path in sorted(ROOT.glob("*.png"))
        },
    }
    (ROOT / "validation.json").write_text(json.dumps(record, indent=2) + "\n")


if __name__ == "__main__":
    assemble()

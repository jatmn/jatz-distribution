#!/usr/bin/env python3
# SPDX-License-Identifier: LGPL-3.0-only
"""Build the installable mod zip, dist/jatz-distribution_<version>.zip.

The mod's root is the repository root, so the zip holds the mod source, the
Lua sprite helpers and only the game sprite sheets the helpers load, plus the
license files. Blender sources, tools, tests, docs and previews stay out
(see the licensing rules in AGENTS.md). Copy the zip into Factorio's mods folder.
"""
import argparse
import json
import hashlib
import os
from pathlib import Path
import shutil
import subprocess
import tempfile
import zipfile

from release_metadata import package_metadata

REPO = Path(__file__).resolve().parents[1]
# Every sprite layer the helpers draw; the preview atlases are for people, not the game.
LAYERS = ('base', 'mask-cab', 'mask-trim', 'mask-cargo', 'shadow')


def mod_files(root=REPO):
    # thumbnail.png is shown in the in-game mod browser and on the mod portal (tools/make_icons.py).
    files = [root / name for name in ('info.json', 'thumbnail.png', 'settings.lua', 'data.lua', 'data-final-fixes.lua',
                                      'control.lua', 'COPYING', 'COPYING.LESSER', 'NOTICE', 'changelog.txt')]
    files += sorted((root / 'prototypes').glob('*.lua'))
    files += sorted((root / 'scripts').glob('*.lua'))
    files += sorted((root / 'locale').rglob('*.cfg'))
    # Prototype renames (migrations/2026-11-07-logistic-depots.json) and one-time scripts
    # (migrations/2026-11-14-map-colors.lua) for saves from before.
    files += sorted((root / 'migrations').glob('*.json')) + sorted((root / 'migrations').glob('*.lua'))
    freighter = root / 'assets/quinityn-freighter'
    files += [freighter / 'factorio/freighter-animation.lua', freighter / 'icons/quinityn-freighter.png',
              freighter / 'technology/quinityn-freighter.png']
    files += [freighter / f'sheets/freighter-{layer}.png' for layer in LAYERS]
    depots = root / 'assets/depots'
    files += sorted((depots / 'factorio').glob('*.lua'))
    for metadata in sorted(depots.glob('*/3/asset.json')):
        files += [metadata.parent / f'sheets/{layer}.png' for layer in LAYERS]
        # One icon per depot, named from the depot itself, so a missing icon stops the build.
        files += [depots / f'icons/{json.loads(metadata.read_text())["role"]}-depot.png']
    files += [depots / 'icons/storage-depot.png']  # Storage uses the Provider sprite layers.
    # The road network monitor draws its default-colour preview and shadow (prototypes/road-monitor.lua).
    # So does the road tunnel's portal (prototypes/road-tunnel.lua).
    for small in ('road-monitor', 'road-tunnel'):
        files += [depots / f'{small}/1/sheets/{layer}.png' for layer in ('preview', 'shadow')]
        files += [depots / f'icons/{small}.png']
    files += [depots / f'technology/{name}.png' for name in ('liquid-provider-depot', 'road-monitor', 'road-tunnel')]
    files += [depots / f'connectors/sheets/{layer}.png' for layer in ('base', 'shadow')]
    files += [depots / 'loading-zone/loading-zone.png']
    # What destroyed depots and freighters leave (prototypes/remnants.lua).
    for metadata in sorted(depots.glob('remnants/*/asset.json')) + sorted(freighter.glob('remnants/*/asset.json')):
        files += [metadata.parent / f'sheets/{layer}.png' for layer in LAYERS]
    files += [root / 'assets/maglev' / f'{name}.png' for name in (
        'deck', 'inner_corner', 'outer_corner', 'side', 'u_transition', 'o_transition',
        'base', 'shadow', 'cab', 'trim', 'cargo', 'light', 'truss', 'road', 'technology')]
    roads = root / 'assets/roads'
    if (roads / 'pavement/.pavement-staging').exists():
        raise SystemExit('Incomplete pavement build. See assets/roads/README.md for recovery.')
    files += [roads / 'pavement' / f'{name}.png' for name in ('asphalt', 'inner', 'outer', 'side', 'u', 'o')]
    # The road item and monitor badge still use the Yuoki icon (CC BY-NC-SA 4.0).
    files += [roads / 'yuoki-railways' / name for name in ('pslag_icon.png', 'Licence.txt')]
    missing = [str(path.relative_to(root)) for path in files if not path.is_file()]
    if missing:
        raise SystemExit('Missing mod files: ' + ', '.join(missing))
    return files


def build(output, root=REPO):
    bun = shutil.which('bun')
    if not bun:
        version = (REPO / '.bun-version').read_text().strip()
        raise SystemExit(f'Install Bun {version} for packaging (see docs/releases.md).')
    info, notes = package_metadata(root)
    overrides = {'changelog.txt': notes.encode()}
    if info['version'] != json.loads((root / 'info.json').read_text())['version']:
        overrides['info.json'] = (json.dumps(info, indent=2) + '\n').encode()
    folder = f'{info["name"]}_{info["version"]}'
    output.mkdir(parents=True, exist_ok=True)
    target = output / f'{folder}.zip'
    files = mod_files(root)
    # Write and verify a private temporary file, then atomically replace the zip, so an
    # interrupted or overlapping build never leaves a partial zip under the real name.
    handle, temporary = tempfile.mkstemp(prefix=f'.{folder}-', suffix='.zip.tmp', dir=output)
    os.close(handle)
    try:
        # Factorio expects one top-level folder inside the zip.
        manifest = {
            'root': str(root.resolve()),
            'name': folder,
            'files': [path.relative_to(root).as_posix() for path in files],
            'overrides': {name: data.decode('utf-8') for name, data in overrides.items()},
        }
        with open(temporary, 'wb') as archive:
            subprocess.run(
                [bun, '--no-env-file', '--no-install', '--disable-warning=ExperimentalWarning',
                 str(REPO / 'tools/write-zip.mjs')],
                cwd=root, input=json.dumps(manifest).encode(), stdout=archive, check=True,
            )
        with zipfile.ZipFile(temporary) as archive:
            if archive.testzip() is not None or len(archive.namelist()) != len(files):
                raise SystemExit(f'Archive verification failed: {target}')
        # mkstemp files are private; give the zip normal permissions from the umask.
        umask = os.umask(0)
        os.umask(umask)
        os.chmod(temporary, 0o666 & ~umask)
        os.replace(temporary, target)
    finally:
        if os.path.exists(temporary):
            os.unlink(temporary)
    (output / 'SHA256SUMS').write_text(f'{hashlib.sha256(target.read_bytes()).hexdigest()}  {target.name}\n')
    return target, len(files)


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument('--output', type=Path, default=REPO / 'dist')
    args = parser.parse_args()
    target, count = build(args.output)
    print(f'{target.relative_to(REPO) if target.is_relative_to(REPO) else target}: {count} files, '
          f'{target.stat().st_size / 2**20:.1f} MiB')

#!/usr/bin/env python3
# SPDX-License-Identifier: LGPL-3.0-only
"""Assemble Factorio release notes and stamp the pending release date.

Player-facing notes for the next release live in changelog/unreleased/*.txt, one
file per change, so ordinary pull requests do not edit changelog.txt. The release
workflow folds those files into changelog.txt and then removes them.

Each refresh stamps the same calendar day on the newest changelog section and on
info.json's top-level "date". The day is today in the configured timezone,
America/Los_Angeles unless tools/release-metadata.json or --config sets another.
A later refresh overwrites that pending day. Older sections are copied through
unchanged, and the published zip uses the committed files with no second date
at merge time.

Copy this file into another mod as-is. Override paths or the timezone with
tools/release-metadata.json, or pass --config. Keys: timezone, info, changelog,
notes, version_file, manifest. Values are paths inside the repository.
"""
import argparse
from datetime import date, datetime, timezone
import json
import os
from pathlib import Path
import re
import tempfile
from zoneinfo import ZoneInfo

ROOT = Path(__file__).resolve().parents[1]
SEPARATOR = '-' * 99 + '\n'
PENDING = SEPARATOR + 'Version: Unreleased\n'
# Release Please's simple manifest layout. A copied repo can replace these.
DEFAULT_CONFIG = {
    'timezone': 'America/Los_Angeles',
    'info': 'info.json',
    'changelog': 'changelog.txt',
    'notes': 'changelog/unreleased',
    'version_file': '.github/version.txt',
    'manifest': '.github/release-please-manifest.json',
}
# Factorio shows categories in this order. Names outside it follow, alphabetically.
CATEGORY_ORDER = (
    'Major Features', 'Features', 'Minor Features', 'Graphics', 'Sounds', 'Optimizations',
    'Balancing', 'Combat', 'Circuit Network', 'Changes', 'Bugfixes', 'Modding', 'Scripting',
    'Gui', 'Info',
)


def load_layout(path=None):
    """Default paths, plus tools/release-metadata.json or an explicit config file."""
    layout = dict(DEFAULT_CONFIG)
    if path is None:
        bundled = Path(__file__).resolve().parent / 'release-metadata.json'
        path = bundled if bundled.is_file() else None
    if path is not None:
        overrides = json.loads(Path(path).read_text())
        if not isinstance(overrides, dict):
            raise ValueError('Release metadata config must be a JSON object')
        unknown = sorted(set(overrides) - set(DEFAULT_CONFIG))
        if unknown:
            raise ValueError('Unknown release metadata setting: ' + ', '.join(unknown))
        layout.update(overrides)
    for key in ('info', 'changelog', 'notes', 'version_file', 'manifest'):
        value = layout[key]
        if (not isinstance(value, str) or not value or Path(value).is_absolute() or '..' in Path(value).parts):
            raise ValueError(f'Release metadata path must stay inside the repository: {key}')
    if not isinstance(layout['timezone'], str) or not layout['timezone']:
        raise ValueError('Release metadata timezone must be a zone name')
    ZoneInfo(layout['timezone'])
    return layout


LAYOUT = load_layout()


def _copyable_day(value):
    """True when `value` is a real calendar day already written as YYYY-MM-DD.

    Factorio accepts any other date text. A parse failure is that text, not an error.
    """
    if not isinstance(value, str) or not re.fullmatch(r'\d{4}-\d{2}-\d{2}', value):
        return False
    try:
        parsed = date.fromisoformat(value)
    except ValueError:
        return False
    return parsed.isoformat() == value


def pacific_today(now=None, zone=None):
    """YYYY-MM-DD for an aware instant. The default zone is America/Los_Angeles."""
    if now is None:
        now = datetime.now(timezone.utc)
    if now.tzinfo is None or now.utcoffset() is None:
        raise ValueError('Clock instant must be timezone-aware')
    return now.astimezone(ZoneInfo(zone or LAYOUT['timezone'])).date().isoformat()


def version_parts(value):
    if not isinstance(value, str) or not re.fullmatch(r'(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)', value):
        raise ValueError('Expected a three-component numeric version')
    parts = tuple(int(part) for part in value.split('.'))
    if max(parts) > 65535 or parts == (0, 0, 0):
        raise ValueError('Version is outside Factorio limits')
    return parts


def split_notes(text):
    if not text.startswith(PENDING):
        return None, text
    notes, separator, history = text[len(PENDING):].partition(SEPARATOR)
    if any(line.startswith('Date:') for line in notes.splitlines()):
        raise ValueError('Unreleased notes must not have a date')
    return notes, separator + history


def notes_dir(root, layout=None):
    return root / (layout or LAYOUT)['notes']


def fragment_files(directory):
    """Regular *.txt note files, or an empty list when the directory is absent."""
    if not directory.exists():
        return []
    if directory.is_symlink() or not directory.is_dir():
        raise ValueError('changelog/unreleased must be a directory')
    files = []
    for path in sorted(directory.iterdir(), key=lambda item: item.name):
        if path.is_symlink() or not path.is_file() or path.suffix != '.txt':
            raise ValueError(f'Player notes must be .txt files in changelog/unreleased: {path.name}')
        files.append(path)
    return files


def released_history(text):
    notes, history = split_notes(text)
    if notes is not None:
        raise ValueError('Move player notes out of changelog.txt into changelog/unreleased/<name>.txt')
    return history


def category_rank(name):
    try:
        return (0, CATEGORY_ORDER.index(name))
    except ValueError:
        return (1, name)


def parse_fragment(text, label):
    if not text.endswith('\n'):
        raise ValueError(f'{label} must end with a newline')
    entries, order, current, has_entry = {}, [], None, False
    for line_number, line in enumerate(text.splitlines(), 1):
        if '\t' in line or line.rstrip() != line:
            raise ValueError(f'{label}:{line_number} contains tabs or trailing whitespace')
        if not line:
            continue
        if re.fullmatch(r'  \S.*:', line):
            if current is not None and not has_entry:
                raise ValueError(f'{label} category {current} has no entry')
            current, has_entry = line[2:-1], False
            if current not in entries:
                entries[current] = []
                order.append(current)
            continue
        if line.startswith('    - ') or line.startswith('      '):
            if current is None or (line.startswith('      ') and not has_entry):
                raise ValueError(f'{label}:{line_number} lacks a category or preceding entry')
            entries[current].append(line)
            has_entry = True
            continue
        raise ValueError(f'{label}:{line_number} is not a changelog entry')
    if current is None or not has_entry:
        raise ValueError(f'{label} has no changelog entries')
    return [(name, entries[name]) for name in order]


def assemble(files):
    grouped = {}
    for path in files:
        for category, lines in parse_fragment(path.read_text(), path.name):
            grouped.setdefault(category, []).extend(lines)
    parts = []
    for category in sorted(grouped, key=category_rank):
        parts.append(f'  {category}:\n' + '\n'.join(grouped[category]) + '\n')
    return ''.join(parts)


def collect_notes(directory):
    files = fragment_files(directory)
    if not files:
        return None
    return assemble(files)


def has_pending_notes(root, layout=None):
    layout = layout or LAYOUT
    if split_notes((root / layout['changelog']).read_text())[0] is not None:
        return True
    return bool(fragment_files(notes_dir(root, layout)))


def load_pending(root, source, layout=None):
    layout = layout or LAYOUT
    if source is None:
        return collect_notes(notes_dir(root, layout)), released_history((root / layout['changelog']).read_text())
    source = Path(source)
    if source.is_symlink() or not source.is_dir():
        raise ValueError('--notes-from must be a directory')
    changelog = source / layout['changelog']
    if changelog.is_symlink() or not changelog.is_file():
        raise ValueError('--notes-from must contain changelog.txt')
    return collect_notes(source / layout['notes']), released_history(changelog.read_text())


def clear_fragments(root, layout=None):
    for path in fragment_files(notes_dir(root, layout)):
        path.unlink()


def validate_notes(text, expected):
    """Check the documented Factorio changelog grammar, including numbered history."""
    sections = text.split(SEPARATOR)
    if sections.pop(0) or not sections:
        raise ValueError('Changelog needs 99-dash section separators')
    previous = None
    for section in sections:
        lines = section.splitlines()
        if not lines or not lines[0].startswith('Version: '):
            raise ValueError('A version must immediately follow each separator')
        version = version_parts(lines.pop(0)[9:])
        if previous is None and version != version_parts(expected):
            raise ValueError('Changelog top version does not match info.json')
        if previous is not None and version >= previous:
            raise ValueError('Changelog versions must be unique and newest first')
        previous = version
        category, has_entry, has_date, entries = None, False, False, set()
        for line in lines:
            if '\t' in line or line.rstrip() != line:
                raise ValueError('Changelog contains tabs or trailing whitespace')
            if not line:
                continue
            if line.startswith('Date: '):
                if has_date:
                    raise ValueError('Duplicate changelog date')
                has_date = True
            elif re.fullmatch(r'  \S.*:', line):
                category, has_entry = line[2:-1], False
            elif line.startswith('    - ') or line.startswith('      '):
                if category is None or (line.startswith('      ') and not has_entry):
                    raise ValueError('Changelog entry lacks a category or preceding entry')
                key = (category, line[6:])
                if key in entries:
                    raise ValueError('Duplicate changelog entry')
                entries.add(key)
                has_entry = True
            else:
                raise ValueError('Invalid changelog line')


def read_info(root, layout=None):
    layout = layout or LAYOUT
    info = json.loads((root / layout['info']).read_text())
    version_parts(info['version'])
    if not re.fullmatch(r'[A-Za-z0-9_-]+', info['name']):
        raise ValueError('Invalid mod name')
    if 'date' in info:
        if not isinstance(info['date'], str) or date.fromisoformat(info['date']).isoformat() != info['date']:
            raise ValueError('info.json date must be YYYY-MM-DD')
    manifest = json.loads((root / layout['manifest']).read_text())
    recorded = (root / layout['version_file']).read_text().strip()
    if manifest.get('.') != info['version'] or recorded != info['version']:
        raise ValueError('Release version records must match info.json')
    return info


def _replace_text(path, text):
    """Write `text` beside `path`, then replace the file. A failed write leaves the original."""
    descriptor, temporary = tempfile.mkstemp(prefix=f'.{path.name}.', dir=path.parent)
    try:
        with os.fdopen(descriptor, 'w', encoding='utf-8', newline='\n') as handle:
            handle.write(text)
            handle.flush()
            os.fsync(handle.fileno())
        if path.exists():
            mode = path.stat().st_mode & 0o777
        else:
            umask = os.umask(0)
            os.umask(umask)
            mode = 0o666 & ~umask
        os.chmod(temporary, mode)
        os.replace(temporary, path)
    finally:
        if os.path.exists(temporary):
            os.unlink(temporary)


def _render_info(info):
    if not isinstance(info, dict):
        raise ValueError('info.json must be a JSON object')
    return json.dumps(info, indent=2, ensure_ascii=False) + '\n'


def write_info_date(root, day, layout=None):
    """Set info.json's top-level date, keeping every other field. The key sits after version."""
    layout = layout or LAYOUT
    path = root / layout['info']
    info = json.loads(path.read_text())
    if not isinstance(info, dict):
        raise ValueError('info.json must be a JSON object')
    ordered = {}
    for key, value in info.items():
        if key == 'date':
            continue
        ordered[key] = value
        if key == 'version':
            ordered['date'] = day
    if 'date' not in ordered:
        ordered['date'] = day
    rendered = _render_info(ordered)
    if path.read_text() != rendered:
        _replace_text(path, rendered)


def clear_info_date(root, layout=None):
    """Remove info.json's top-level date when a prepared section has none to copy."""
    layout = layout or LAYOUT
    path = root / layout['info']
    info = json.loads(path.read_text())
    if not isinstance(info, dict):
        raise ValueError('info.json must be a JSON object')
    if 'date' not in info:
        return
    rendered = _render_info({key: value for key, value in info.items() if key != 'date'})
    _replace_text(path, rendered)


def package_metadata(root, layout=None):
    layout = layout or LAYOUT
    info = read_info(root, layout)
    text = (root / layout['changelog']).read_text()
    history = released_history(text)
    notes = collect_notes(notes_dir(root, layout))
    validate_notes(history, info['version'])
    # A stable package ships the committed date. It does not invent one.
    # A real YYYY-MM-DD on the newest section must be in info.json and match.
    # Other date text stays in the changelog and must not be paired with an info.json date.
    if notes is None:
        section = history.split(SEPARATOR, 2)[1]
        stamped = next((line[6:] for line in section.splitlines() if line.startswith('Date: ')), None)
        if _copyable_day(stamped):
            if info.get('date') != stamped:
                raise ValueError('info.json date does not match the newest changelog section')
        elif 'date' in info:
            raise ValueError('info.json date does not match the newest changelog section')
    if notes is not None:
        # The snapshot section has no Date line, so it must not keep the previous release's day.
        major, minor, patch = version_parts(info['version'])
        info = {key: value for key, value in info.items() if key != 'date'}
        info['version'] = f'{major}.{minor}.{patch + 1}'
        version_parts(info['version'])
        validate_notes(SEPARATOR + f'Version: {info["version"]}\n' + notes + history, info['version'])
        text = SEPARATOR + f'Version: {info["version"]}\n  Info:\n    - Development snapshot.\n' + notes + history
        validate_notes(text, info['version'])
    return info, text


def finalize(root, day=None, source=None, now=None, layout=None):
    """Write the pending section. `day` wins; otherwise `now` (or the current instant) supplies the configured day."""
    layout = layout or LAYOUT
    info = read_info(root, layout)
    day = pacific_today(now, layout['timezone']) if day is None else date.fromisoformat(day).isoformat()
    path = root / layout['changelog']
    text = path.read_text()
    header = SEPARATOR + f'Version: {info["version"]}\n'
    notes, history = load_pending(root, source, layout)
    fragment_files(notes_dir(root, layout))  # Reject a symlink note directory before writing.
    if source is None and notes is None and text.startswith(header):
        validate_notes(text, info['version'])
        # A retry copies a prepared YYYY-MM-DD into info.json and does not pick a new day.
        # Any other date text stays in the changelog. A stale info.json date is removed so packaging agrees.
        section = text[len(header):].split(SEPARATOR)[0]
        stamped = next((line[6:] for line in section.splitlines() if line.startswith('Date: ')), None)
        if _copyable_day(stamped):
            write_info_date(root, stamped, layout)
        else:
            clear_info_date(root, layout)
        clear_fragments(root, layout)
        return
    # An explicit source is authoritative, including when its last note was withdrawn.
    # `history` is every older section, unchanged. Only this newest section gets `day`.
    body = notes if notes and notes.strip() else '  Info:\n    - No player-facing changes.\n'
    result = header + f'Date: {day}\n' + body + history
    validate_notes(result, info['version'])
    _replace_text(path, result)
    write_info_date(root, day, layout)
    clear_fragments(root, layout)


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--root', type=Path, default=ROOT, help='Mod repository root')
    parser.add_argument('--date', help='Release day YYYY-MM-DD. Default: today in the configured timezone')
    parser.add_argument('--now', help='Timezone-aware ISO-8601 instant used when --date is omitted')
    parser.add_argument('--notes-from', type=Path,
                        help='Directory with the trusted changelog and unreleased note files')
    parser.add_argument('--config', type=Path, help='JSON overrides for paths and timezone')
    args = parser.parse_args()
    layout = load_layout(args.config) if args.config is not None else LAYOUT
    instant = None
    if args.now is not None:
        instant = datetime.fromisoformat(args.now.replace('Z', '+00:00'))
        if instant.tzinfo is None or instant.utcoffset() is None:
            raise SystemExit('--now must include a timezone offset')
    finalize(args.root, args.date, args.notes_from, now=instant, layout=layout)

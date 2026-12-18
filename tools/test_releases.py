#!/usr/bin/env python3
# SPDX-License-Identifier: LGPL-3.0-only
"""Exercise release packaging and portal decisions without publishing anything."""
from datetime import datetime, timezone
import hashlib
import json
import os
import shutil
import subprocess
import sys
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch
import zipfile
import zlib

from package_mod import REPO, build, mod_files
import publish_mod
from release_metadata import SEPARATOR, _git_metadata_present, finalize, package_metadata, split_notes
from validate_package import validate


class Releases(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name)
        self.output = self.root / 'dist'
        # Preserve the actual file layout and metadata; tiny sprite placeholders
        # keep these packaging tests independent of rendering and image packages.
        for original in mod_files(REPO):
            target = self.root / original.relative_to(REPO)
            target.parent.mkdir(parents=True, exist_ok=True)
            target.write_bytes(b'sprite fixture' if original.suffix == '.png' else original.read_bytes())
        # The wrecks' records too, so packaging finds their sheets (assets/*/remnants/).
        for original in list((REPO / 'assets/depots').glob('*/3/asset.json')) + list(
                (REPO / 'assets').glob('*/remnants/*/asset.json')) + [
            REPO / '.github/version.txt', REPO / '.github/release-please-manifest.json',
        ]:
            target = self.root / original.relative_to(REPO)
            target.parent.mkdir(parents=True, exist_ok=True)
            target.write_bytes(original.read_bytes())
        self.version = json.loads((self.root / 'info.json').read_text())['version']
        self.tag = 'v' + self.version
        # The tests add their own pending notes: start from the numbered history alone, without
        # the repository's own Unreleased notes.
        _, self.history = split_notes((self.root / 'changelog.txt').read_text())
        (self.root / 'changelog.txt').write_text(self.history)

    def bump(self):
        parts = [int(part) for part in self.version.split('.')]
        parts[2] += 1
        version = '.'.join(map(str, parts))
        info = json.loads((self.root / 'info.json').read_text())
        info['version'] = version
        (self.root / 'info.json').write_text(json.dumps(info))
        (self.root / '.github/version.txt').write_text(version + '\n')
        (self.root / '.github/release-please-manifest.json').write_text(json.dumps({'.': version}))
        return version

    def test_unfinished_pavement_cannot_ship(self):
        (self.root / 'assets/roads/pavement/.pavement-staging').mkdir()
        with self.assertRaisesRegex(SystemExit, 'Incomplete pavement build'):
            build(self.output, self.root)

    def test_missing_bun_explains_prerequisite(self):
        with patch('shutil.which', return_value=None):
            with self.assertRaisesRegex(SystemExit, 'Install Bun'):
                build(self.output, self.root)

    def test_archive_is_independent_of_host_deflate(self):
        # Model another valid encoder using uncompressed DEFLATE blocks.
        compress = zlib.compressobj

        def alternate(level, *args, **kwargs):
            return compress(0, *args, **kwargs)

        original = build(self.output, self.root)[0].read_bytes()
        with patch.object(zlib, 'compressobj', alternate):
            self.assertEqual(build(self.output, self.root)[0].read_bytes(), original)

    def test_failed_writer_preserves_previous_package(self):
        build(self.output, self.root)
        previous = {file.name: file.read_bytes() for file in self.output.iterdir()}
        writer = self.root / 'tools/write-zip.mjs'
        writer.parent.mkdir(exist_ok=True)
        writer.write_text('await Bun.stdin.json(); console.log("partial"); process.exit(23);')
        with patch('package_mod.REPO', self.root), self.assertRaises(subprocess.CalledProcessError) as failed:
            build(self.output, self.root)
        self.assertEqual(failed.exception.returncode, 23)
        self.assertEqual(previous, {file.name: file.read_bytes() for file in self.output.iterdir()})

    def test_repeat_build_preserves_bytes_and_licences(self):
        archive, count = build(self.output, self.root)
        first = archive.read_bytes()
        for path in mod_files(self.root):
            os.utime(path, (1600000000, 1700000000))
        build(self.output, self.root)
        self.assertEqual(first, archive.read_bytes())
        info, _ = validate(self.output, self.tag, self.root)
        with zipfile.ZipFile(archive) as zipped:
            self.assertGreater(count, 80)
            for entry in zipped.infolist():
                self.assertEqual(entry.date_time, (1980, 1, 1, 0, 0, 0))
                self.assertEqual((entry.external_attr >> 16) & 0o777, 0o644)
            for name in ('COPYING', 'COPYING.LESSER', 'NOTICE', 'assets/roads/yuoki-railways/Licence.txt'):
                self.assertEqual(zipped.read(f'{info["name"]}_{self.version}/{name}'), (self.root / name).read_bytes())
            self.assertFalse(any('/tools/' in name or '/masters/' in name for name in zipped.namelist()))

    def note_source(self, fragment):
        """Main's changelog and note files, as the release workflow copies them."""
        source = self.root / 'main-notes'
        if source.exists():
            for path in source.rglob('*'):
                if path.is_file():
                    path.unlink()
        unreleased = source / 'changelog' / 'unreleased'
        unreleased.mkdir(parents=True)
        (source / 'changelog.txt').write_text(self.history)
        (unreleased / 'cargo.txt').write_text(fragment)
        unreleased = self.root / 'changelog' / 'unreleased'
        unreleased.mkdir(parents=True, exist_ok=True)
        (unreleased / 'cargo.txt').write_text(fragment)
        return source

    def test_separate_note_files_merge_without_editing_changelog(self):
        changelog = (self.root / 'changelog.txt').read_text()
        notes = self.root / 'changelog' / 'unreleased'
        notes.mkdir(parents=True)
        (notes / 'a-bug.txt').write_text('  Bugfixes:\n    - First fix.\n')
        (notes / 'b-feature.txt').write_text('  Features:\n    - New depot.\n  Bugfixes:\n    - Second fix.\n')
        info, text = package_metadata(self.root)
        self.assertEqual((self.root / 'changelog.txt').read_text(), changelog)
        self.assertTrue((notes / 'a-bug.txt').is_file())
        self.assertIn('Version: ' + info['version'], text)
        self.assertLess(text.index('  Features:'), text.index('  Bugfixes:'))
        self.assertLess(text.index('First fix.'), text.index('Second fix.'))
        self.assertIn('Development snapshot.', text)

    def test_shared_changelog_section_is_rejected(self):
        (self.root / 'changelog.txt').write_text(
            SEPARATOR + 'Version: Unreleased\n  Bugfixes:\n    - Old shared section.\n' + self.history)
        with self.assertRaisesRegex(ValueError, 'changelog/unreleased'):
            package_metadata(self.root)

    def test_pending_notes_build_as_numeric_snapshot_then_finalize_and_refresh(self):
        fragment = '  Bugfixes:\n    - Keep delivered cargo.\n'
        source = self.note_source(fragment)
        kept = (self.root / 'changelog.txt').read_text()
        source_info = (self.root / 'info.json').read_bytes()
        build(self.output, self.root)
        info, _ = validate(self.output, root=self.root)
        self.assertNotEqual(info['version'], self.version)
        self.assertEqual((self.root / 'info.json').read_bytes(), source_info)
        self.assertEqual((self.root / 'changelog.txt').read_text(), kept)
        with self.assertRaisesRegex(ValueError, 'Finalize'):
            validate(self.output, 'v' + info['version'], self.root)
        version = self.bump()
        finalize(self.root, '2026-11-04', source)
        first = (self.root / 'changelog.txt').read_text()
        self.assertIn('Version: ' + version, first)
        self.assertNotIn('Unreleased', first)
        self.assertIn('Date: 2026-11-04', first.split(SEPARATOR)[1])
        self.assertFalse((self.root / 'changelog' / 'unreleased' / 'cargo.txt').exists())
        finalize(self.root, '2026-11-05', source)
        refreshed = (self.root / 'changelog.txt').read_text()
        self.assertIn('Date: 2026-11-05', refreshed.split(SEPARATOR)[1])
        self.assertNotIn('Date: 2026-11-04', refreshed.split(SEPARATOR)[1])
        self.assertEqual(refreshed.split(SEPARATOR, 2)[2], first.split(SEPARATOR, 2)[2])
        self.assertEqual(json.loads((self.root / 'info.json').read_text())['date'], '2026-11-05')
        (source / 'changelog' / 'unreleased' / 'cargo.txt').write_text(
            fragment.replace('Keep delivered cargo.', 'Keep all delivered cargo.'))
        finalize(self.root, '2026-11-05', source)
        updated = (self.root / 'changelog.txt').read_text()
        self.assertIn('Date: 2026-11-05', updated.split(SEPARATOR)[1])
        self.assertIn('Keep all delivered cargo.', updated)
        build(self.output, self.root)
        validate(self.output, 'v' + version, self.root)

    def test_withdrawing_the_last_note_replaces_the_prepared_section(self):
        fragment = '  Bugfixes:\n    - Keep delivered cargo.\n'
        source = self.note_source(fragment)
        self.bump()
        finalize(self.root, '2026-11-04', source)
        (source / 'changelog' / 'unreleased' / 'cargo.txt').unlink()
        finalize(self.root, '2026-11-05', source)
        text = (self.root / 'changelog.txt').read_text()
        self.assertIn('Date: 2026-11-05', text.split(SEPARATOR)[1])
        self.assertNotIn('Date: 2026-11-04', text.split(SEPARATOR)[1])
        self.assertIn('No player-facing changes.', text)
        self.assertNotIn('Keep delivered cargo.', text)
        self.assertIn(self.history, text)
        self.assertEqual(json.loads((self.root / 'info.json').read_text())['date'], '2026-11-05')
        finalize(self.root)
        self.assertEqual(text, (self.root / 'changelog.txt').read_text())
        self.assertEqual(json.loads((self.root / 'info.json').read_text())['date'], '2026-11-05')

    def test_release_without_player_changes_and_mismatched_records(self):
        version = self.bump()
        with self.assertRaisesRegex(ValueError, 'top version'):
            package_metadata(self.root)
        finalize(self.root, '2026-11-04')
        self.assertIn('No player-facing changes.', (self.root / 'changelog.txt').read_text())
        build(self.output, self.root)
        validate(self.output, 'v' + version, self.root)
        (self.root / '.github/version.txt').write_text(self.version)
        with self.assertRaisesRegex(ValueError, 'version records'):
            build(self.output, self.root)

    def test_zip_ships_the_latest_committed_refresh_date(self):
        """The zip is the committed changelog and info.json, including a date overwritten on a later refresh."""
        source = self.note_source('  Bugfixes:\n    - Keep delivered cargo.\n')
        version = self.bump()
        finalize(self.root, '2031-01-01', source)
        finalize(self.root, '2031-02-03', source)
        committed_info = (self.root / 'info.json').read_bytes()
        committed_notes = (self.root / 'changelog.txt').read_bytes()
        self.assertEqual(json.loads(committed_info)['date'], '2031-02-03')
        self.assertIn(b'Date: 2031-02-03\n', committed_notes)
        self.assertNotIn(b'Date: 2031-01-01\n', committed_notes)
        # 0.1.11's published day stays in the history the zip ships.
        self.assertIn(b'Date: 2026-12-04\n', committed_notes)
        archive, _ = build(self.output, self.root)
        self.assertEqual((self.root / 'info.json').read_bytes(), committed_info)
        self.assertEqual((self.root / 'changelog.txt').read_bytes(), committed_notes)
        folder = f'jatz-distribution_{version}'
        with zipfile.ZipFile(archive) as zipped:
            self.assertEqual(zipped.read(f'{folder}/info.json'), committed_info)
            self.assertEqual(zipped.read(f'{folder}/changelog.txt'), committed_notes)
        validate(self.output, 'v' + version, self.root)
        info = json.loads(committed_info)
        info['date'] = '1999-01-01'
        (self.root / 'info.json').write_text(json.dumps(info, indent=2) + '\n')
        with self.assertRaisesRegex(ValueError, 'date'):
            package_metadata(self.root)

    def test_snapshot_after_a_dated_release_omits_that_date(self):
        source = self.note_source('  Bugfixes:\n    - Keep delivered cargo.\n')
        released = self.bump()
        finalize(self.root, '2031-02-03', source)
        notes = self.root / 'changelog' / 'unreleased'
        notes.mkdir(parents=True, exist_ok=True)
        (notes / 'next.txt').write_text('  Features:\n    - Next change.\n')
        info, text = package_metadata(self.root)
        self.assertNotIn('date', info)
        self.assertNotEqual(info['version'], released)
        newest = text.split(SEPARATOR)[1]
        self.assertIn('Development snapshot.', newest)
        self.assertNotIn('Date:', newest)
        self.assertIn('Date: 2031-02-03', text.split(SEPARATOR, 2)[2])
        self.assertEqual(json.loads((self.root / 'info.json').read_text())['date'], '2031-02-03')
        archive, _ = build(self.output, self.root)
        folder = f'jatz-distribution_{info["version"]}'
        with zipfile.ZipFile(archive) as zipped:
            zipped_info = json.loads(zipped.read(folder + '/info.json'))
            zipped_notes = zipped.read(folder + '/changelog.txt').decode()
        self.assertNotIn('date', zipped_info)
        self.assertEqual(zipped_info['version'], info['version'])
        self.assertNotIn('Date:', zipped_notes.split(SEPARATOR)[1])
        self.assertIn('Date: 2031-02-03', zipped_notes)

    def test_wrong_tag_corrupt_checksum_and_extra_zip_content_are_rejected(self):
        archive, _ = build(self.output, self.root)
        with self.assertRaisesRegex(ValueError, 'tag'):
            validate(self.output, 'v99.0.0', self.root)
        (self.output / 'SHA256SUMS').write_text('incorrect\n')
        with self.assertRaisesRegex(ValueError, 'checksum'):
            validate(self.output, self.tag, self.root)
        build(self.output, self.root)
        with zipfile.ZipFile(archive, 'a') as zipped:
            zipped.writestr('../unexpected.txt', b'not a mod file')
        with self.assertRaisesRegex(ValueError, 'entries'):
            validate(self.output, self.tag, self.root)

    def test_invalid_player_notes_are_rejected(self):
        notes = self.root / 'changelog' / 'unreleased'
        notes.mkdir(parents=True)
        for body in ('\tBugfixes:\n', '  Bugfixes:\n    - trailing \n', '    - No category.\n'):
            with self.subTest(body=body):
                (notes / 'bad.txt').write_text(body)
                with self.assertRaises(ValueError):
                    build(self.output, self.root)

    def portal_release(self, archive):
        return {'releases': [{'version': self.version, 'file_name': archive.name,
                              'sha1': hashlib.sha1(archive.read_bytes()).hexdigest()}]}

    def test_first_portal_publication_needs_licence_and_never_forwards_key(self):
        archive, _ = build(self.output, self.root)
        with patch.object(publish_mod, 'listing', return_value=None), patch.object(publish_mod, 'request_json') as request:
            for licence in (None, 'default_mit', 'custom_', 'custom_6aee33da 2a59'):
                with self.subTest(licence=licence), self.assertRaisesRegex(ValueError, 'FACTORIO_LICENSE_ID'):
                    publish_mod.publish(self.output, self.tag, 'fixture-key', licence, self.root)
            request.assert_not_called()
        with patch.object(publish_mod, 'listing', side_effect=[None, self.portal_release(archive)]), patch.object(
            publish_mod, 'request_json', side_effect=[{'upload_url': 'https://uploads.example.test/upload'}, {'success': True}]
        ) as request:
            publish_mod.publish(self.output, self.tag, 'fixture-key', 'custom_6aee33da2a59c98152d81dc1', self.root)
            self.assertEqual(request.call_args_list[0].kwargs['token'], 'fixture-key')
            self.assertEqual(request.call_args_list[0].args[0], publish_mod.PORTAL + '/api/v2/mods/init_publish')
            self.assertNotIn('token', request.call_args_list[1].kwargs)
            self.assertEqual(request.call_args_list[1].args[1]['license'], 'custom_6aee33da2a59c98152d81dc1')

    def test_portal_retry_requires_identical_bytes_and_refuses_downgrades(self):
        archive, _ = build(self.output, self.root)
        listing = self.portal_release(archive)
        with patch.object(publish_mod, 'listing', return_value=listing), patch.object(publish_mod, 'request_json') as request:
            publish_mod.publish(self.output, self.tag, 'fixture-key', root=self.root)
            request.assert_not_called()
            listing['releases'][0]['sha1'] = 'wrong'
            with self.assertRaisesRegex(ValueError, 'different package bytes'):
                publish_mod.publish(self.output, self.tag, 'fixture-key', root=self.root)
            listing['releases'][0]['version'] = '99.0.0'
            with self.assertRaisesRegex(ValueError, 'newer version'):
                publish_mod.publish(self.output, self.tag, 'fixture-key', root=self.root)
            request.assert_not_called()

    def test_portal_listing_reads_past_the_cdn_cache(self):
        # The portal's CDN serves /api/mods/<name> from cache for 15 minutes: each read needs a URL it hasn't cached.
        with patch.object(publish_mod, 'request_json', return_value={'releases': []}) as request:
            publish_mod.listing('jatz-distribution')
            publish_mod.listing('jatz-distribution')
        first, second = (call.args[0] for call in request.call_args_list)
        self.assertTrue(first.startswith(publish_mod.PORTAL + '/api/mods/jatz-distribution?'))
        self.assertNotEqual(first, second)

    def test_existing_portal_upload_and_failed_publication_are_checked(self):
        archive, _ = build(self.output, self.root)
        with patch.object(publish_mod, 'listing', side_effect=[{'releases': []}, self.portal_release(archive)]), patch.object(
            publish_mod, 'request_json', side_effect=[{'upload_url': 'https://uploads.example.test/upload'}, {'success': True}]
        ) as request:
            publish_mod.publish(self.output, self.tag, 'fixture-key', root=self.root)
            self.assertEqual(request.call_args_list[0].args[0], publish_mod.PORTAL + '/api/v2/mods/releases/init_upload')
        with patch.object(publish_mod, 'listing', return_value={'releases': []}), patch.object(
            publish_mod, 'request_json', side_effect=[{'upload_url': 'https://uploads.example.test/upload'}, {'success': False}]
        ):
            with self.assertRaisesRegex(ValueError, 'rejected'):
                publish_mod.publish(self.output, self.tag, 'fixture-key', root=self.root)


class ReleaseBranchGuard(unittest.TestCase):
    def test_only_verified_metadata_branch_reaches_checkout(self):
        workflow = (REPO / '.github/workflows/release.yml').read_text()
        start = workflow.index('          branch=release-please--branches--main')
        end = workflow.index('          python3 tools/release_metadata.py', start)
        guard = '\n'.join(line[10:] for line in workflow[start:end].splitlines())
        for scenario in ('valid', 'code change', 'metadata symlink', 'note symlink', 'stale head', 'advanced main'):
            with self.subTest(scenario=scenario), tempfile.TemporaryDirectory() as folder:
                root = Path(folder)
                repo = root / 'repo'
                repo.mkdir()

                def git(*args):
                    return subprocess.check_output(['git', '-C', str(repo), *args], stderr=subprocess.DEVNULL).decode().strip()

                git('init', '-b', 'main')
                git('config', 'user.name', 'Test')
                git('config', 'user.email', 'test@example.invalid')
                (repo / 'info.json').write_text('{"version":"0.1.0"}')
                (repo / 'changelog.txt').write_text('main notes')
                (repo / 'tool.py').write_text('trusted code')
                notes = repo / 'changelog' / 'unreleased'
                notes.mkdir(parents=True)
                (notes / 'README.md').write_text('placeholder\n')
                (notes / '.gitkeep').write_text('')
                if scenario == 'note symlink':
                    (notes / 'bad.txt').symlink_to('tool.py')
                git('add', '.')
                git('commit', '-m', 'base')
                base = git('rev-parse', 'HEAD')
                git('checkout', '-b', 'release-please--branches--main')
                (repo / 'info.json').write_text('{"version":"0.1.1"}')
                if scenario == 'code change':
                    (repo / 'tool.py').write_text('untrusted code')
                if scenario == 'metadata symlink':
                    (repo / 'changelog.txt').unlink()
                    (repo / 'changelog.txt').symlink_to('tool.py')
                git('add', '.')
                git('commit', '-m', 'release metadata')
                head = git('rev-parse', 'HEAD')
                git('checkout', 'main')
                if scenario == 'advanced main':
                    (repo / 'later.txt').write_text('later\n')
                    git('add', 'later.txt')
                    git('commit', '-m', 'later main')
                git('remote', 'add', 'origin', str(repo))
                commands = root / 'bin'
                commands.mkdir()
                (commands / 'gh').write_text('#!/bin/sh\nprintf "%s\\n" "$TEST_RELEASE_HEAD"\n')
                (commands / 'gh').chmod(0o755)
                (commands / 'sleep').write_text('#!/bin/sh\nprintf "%s\\n" "$1" >> "$RUNNER_TEMP/sleep-calls"\n')
                (commands / 'sleep').chmod(0o755)
                env = {**os.environ, 'PATH': str(commands) + os.pathsep + os.environ['PATH'],
                       'TEST_RELEASE_HEAD': base if scenario == 'stale head' else head,
                       'GITHUB_SHA': base, 'RUNNER_TEMP': str(root)}
                result = subprocess.run(['bash', '-e', '-o', 'pipefail', '-c', guard], cwd=repo,
                                        env=env, capture_output=True, text=True)
                if scenario == 'valid':
                    self.assertEqual(result.returncode, 0, result.stderr)
                    self.assertEqual(git('rev-parse', 'HEAD'), head)
                    self.assertEqual((root / 'player-notes' / 'changelog.txt').read_text(), 'main notes')
                    staged = root / 'player-notes' / 'changelog' / 'unreleased'
                    self.assertFalse((staged / 'README.md').exists())
                    self.assertFalse((staged / '.gitkeep').exists())
                elif scenario == 'advanced main':
                    self.assertEqual(result.returncode, 0, result.stderr)
                    self.assertIn('Main advanced', result.stdout)
                    self.assertNotEqual(git('rev-parse', 'HEAD'), head)
                    self.assertFalse((root / 'player-notes').exists())
                else:
                    self.assertNotEqual(result.returncode, 0)
                    self.assertEqual(git('rev-parse', 'HEAD'), base)
                sleep_calls = root / 'sleep-calls'
                if scenario == 'stale head':
                    self.assertEqual(sleep_calls.read_text().splitlines(), ['5'] * 12)
                else:
                    self.assertFalse(sleep_calls.exists())

    def test_consumed_note_deletions_pass_and_rewritten_notes_do_not(self):
        workflow = (REPO / '.github/workflows/release.yml').read_text()
        start = workflow.index('          branch=release-please--branches--main')
        end = workflow.index('          python3 tools/release_metadata.py', start)
        guard = '\n'.join(line[10:] for line in workflow[start:end].splitlines())
        separator = '-' * 99 + '\n'
        history = separator + 'Version: 0.1.0\nDate: 2026-11-04\n  Info:\n    - First release.\n'
        fragment = '  Bugfixes:\n    - Keep delivered cargo.\n'

        def new_repo(folder):
            root = Path(folder)
            repo = root / 'repo'
            repo.mkdir()

            def git(*args):
                return subprocess.check_output(['git', '-C', str(repo), *args], stderr=subprocess.DEVNULL).decode().strip()

            git('init', '-b', 'main')
            git('config', 'user.name', 'Test')
            git('config', 'user.email', 'test@example.invalid')
            (repo / '.github').mkdir()
            (repo / 'info.json').write_text('{"name": "jatz-distribution", "version": "0.1.0"}\n')
            (repo / '.github' / 'version.txt').write_text('0.1.0\n')
            (repo / '.github' / 'release-please-manifest.json').write_text('{ ".": "0.1.0" }\n')
            (repo / 'changelog.txt').write_text(history)
            notes = repo / 'changelog' / 'unreleased'
            notes.mkdir(parents=True)
            (notes / 'fix.txt').write_text(fragment)
            (repo / 'tool.py').write_text('trusted code')
            git('add', '.')
            git('commit', '-m', 'base')
            base = git('rev-parse', 'HEAD')
            source = root / 'main-notes'
            (source / 'changelog' / 'unreleased').mkdir(parents=True)
            (source / 'changelog.txt').write_text(history)
            (source / 'changelog' / 'unreleased' / 'fix.txt').write_text(fragment)
            git('checkout', '-b', 'release-please--branches--main')
            info = json.loads((repo / 'info.json').read_text())
            info['version'] = '0.1.1'
            (repo / 'info.json').write_text(json.dumps(info) + '\n')
            (repo / '.github' / 'version.txt').write_text('0.1.1\n')
            (repo / '.github' / 'release-please-manifest.json').write_text('{ ".": "0.1.1" }\n')
            git('add', '.')
            git('commit', '-m', 'release metadata')
            return root, repo, git, base, source

        def run_guard(root, repo, git, head):
            git('checkout', 'main')
            git('remote', 'add', 'origin', str(repo)) if 'origin' not in git('remote') else None
            commands = root / 'bin'
            commands.mkdir(exist_ok=True)
            (commands / 'gh').write_text('#!/bin/sh\nprintf "%s\\n" "$TEST_RELEASE_HEAD"\n')
            (commands / 'gh').chmod(0o755)
            env = {**os.environ, 'PATH': str(commands) + os.pathsep + os.environ['PATH'],
                   'TEST_RELEASE_HEAD': head, 'GITHUB_SHA': git('rev-parse', 'main'), 'RUNNER_TEMP': str(root)}
            return subprocess.run(['bash', '-e', '-o', 'pipefail', '-c', guard], cwd=repo,
                                  env=env, capture_output=True, text=True)

        with tempfile.TemporaryDirectory() as folder:
            root, repo, git, base, source = new_repo(folder)
            finalize(repo, '2026-11-08', source)
            self.assertFalse((repo / 'changelog' / 'unreleased' / 'fix.txt').exists())
            self.assertIn('Keep delivered cargo.', (repo / 'changelog.txt').read_text())
            git('add', '-A')
            git('commit', '-m', 'chore: finalize player release notes')
            finalized = git('rev-parse', 'HEAD')
            result = run_guard(root, repo, git, finalized)
            self.assertEqual(result.returncode, 0, result.stderr)
            self.assertEqual(git('rev-parse', 'HEAD'), finalized)

        with tempfile.TemporaryDirectory() as folder:
            root, repo, git, base, source = new_repo(folder)
            (repo / 'changelog' / 'unreleased' / 'fix.txt').write_text(
                '  Bugfixes:\n    - Untrusted replacement.\n')
            git('add', '.')
            git('commit', '-m', 'rewrite a note')
            rewritten = git('rev-parse', 'HEAD')
            result = run_guard(root, repo, git, rewritten)
            self.assertNotEqual(result.returncode, 0, result.stdout)
            self.assertEqual(git('rev-parse', 'HEAD'), base)

    def test_note_copy_keeps_a_non_ascii_fragment_name(self):
        workflow = (REPO / '.github/workflows/release.yml').read_text()
        self.assertIn('git ls-tree -r -z "$GITHUB_SHA" -- changelog/unreleased', workflow)
        self.assertNotIn('git ls-tree -r "$GITHUB_SHA" -- changelog/unreleased', workflow)
        self.assertIn("'100644 blob '* | '100755 blob '*)", workflow)
        step = workflow.split('      - name: Finalize player notes on the verified release branch\n', 1)[1]
        step = step.split('\n      - name:', 1)[0]
        start = '          notes="$RUNNER_TEMP/player-notes"\n'
        script = '\n'.join(
            line[10:] for line in (start + step.split(start, 1)[1].split('          git checkout', 1)[0]).splitlines()
        ) + '\n'
        with tempfile.TemporaryDirectory() as folder:
            root = Path(folder)
            repo = root / 'repo'
            notes_dir = repo / 'changelog' / 'unreleased'
            notes_dir.mkdir(parents=True)
            (repo / 'changelog.txt').write_text('main notes\n')
            (notes_dir / 'café.txt').write_text('  Info:\n    - Café note.\n')
            executable = notes_dir / 'run.txt'
            executable.write_text('  Info:\n    - Executable note.\n')
            executable.chmod(0o755)
            (notes_dir / 'README.md').write_text('not a player note\n')
            (notes_dir / '.gitkeep').write_text('\n')

            def git(*args):
                return subprocess.check_output(['git', '-C', str(repo), *args], stderr=subprocess.DEVNULL)

            git('init', '-q', '-b', 'main')
            git('config', 'user.name', 'Release fixture')
            git('config', 'user.email', 'release@example.invalid')
            git('add', '.')
            git('commit', '-qm', 'notes')
            sha = git('rev-parse', 'HEAD').decode().strip()
            quoted = subprocess.check_output(
                ['git', '-c', 'core.quotepath=true', '-C', str(repo), 'ls-tree', '-r', sha, '--', 'changelog/unreleased'],
                text=True)
            self.assertIn('\\303\\251', quoted)
            self.assertIn('100755 blob', quoted)
            runner = root / 'runner-notes'
            runner.mkdir()
            env = {
                **os.environ, 'GITHUB_SHA': sha, 'RUNNER_TEMP': str(runner),
                'GIT_CONFIG_COUNT': '1', 'GIT_CONFIG_KEY_0': 'core.quotePath', 'GIT_CONFIG_VALUE_0': 'true',
            }
            result = subprocess.run(
                ['bash', '-e', '-c', script + 'printf %s "$notes"\n'],
                cwd=repo, env=env, capture_output=True, text=True)
            self.assertEqual(result.returncode, 0, result.stderr)
            copied = Path(result.stdout.strip()) / 'changelog' / 'unreleased'
            self.assertEqual((copied / 'café.txt').read_text(), '  Info:\n    - Café note.\n')
            copied_exec = copied / 'run.txt'
            self.assertEqual(copied_exec.read_text(), '  Info:\n    - Executable note.\n')
            self.assertEqual(copied_exec.stat().st_mode & 0o111, 0)
            self.assertFalse((copied / 'README.md').exists())
            self.assertFalse((copied / '.gitkeep').exists())
            wrapper = root / 'git-wrappers'
            wrapper.mkdir()
            stub = wrapper / 'git'
            stub.write_text(
                '#!/bin/sh\n'
                'if [ "$1" = ls-tree ]; then exit 128; fi\n'
                'PATH="${PATH#*:}"\n'
                'exec git "$@"\n')
            stub.chmod(0o755)
            failed = subprocess.run(
                ['bash', '-e', '-c', script + 'printf %s "$notes"\n'],
                cwd=repo, capture_output=True, text=True,
                env={**env, 'PATH': str(wrapper) + os.pathsep + env['PATH']})
            self.assertNotEqual(failed.returncode, 0, failed.stdout + failed.stderr)
            self.assertIn('git ls-tree failed', failed.stderr)
            self.assertNotIn('player-notes', failed.stdout)


class ReleaseDateStamp(unittest.TestCase):
    """Refresh dates for the pending release. These fail while the first UTC day is kept and info.json is untouched."""

    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name)
        self.history = SEPARATOR + 'Version: 0.1.0\nDate: 2020-01-15\n  Info:\n    - First release.\n'
        self.write_release('0.1.1')
        self.source = self.note_source('  Bugfixes:\n    - Keep delivered cargo.\n')

    def write_release(self, version, info_date=None):
        info = {'name': 'example-mod', 'version': version, 'title': 'Example', 'author': 'tester'}
        if info_date is not None:
            info['date'] = info_date
        (self.root / 'info.json').write_text(json.dumps(info, indent=2) + '\n')
        github = self.root / '.github'
        github.mkdir(exist_ok=True)
        (github / 'version.txt').write_text(version + '\n')
        (github / 'release-please-manifest.json').write_text('{ ".": "' + version + '" }\n')
        (self.root / 'changelog.txt').write_text(self.history)

    def note_source(self, fragment):
        source = self.root / 'main-notes'
        notes = source / 'changelog' / 'unreleased'
        notes.mkdir(parents=True, exist_ok=True)
        (source / 'changelog.txt').write_text(self.history)
        (notes / 'fix.txt').write_text(fragment)
        return source

    def pending_and_history(self):
        text = (self.root / 'changelog.txt').read_text()
        pending, marker, older = text.partition(SEPARATOR + 'Version: 0.1.0\n')
        self.assertEqual(marker, SEPARATOR + 'Version: 0.1.0\n')
        return pending, older

    def _git(self, *args, check=True):
        result = subprocess.run(['git', *args], cwd=self.root, capture_output=True, text=True)
        if check and result.returncode != 0:
            raise AssertionError(result.stderr or result.stdout)
        return result

    def _commit_release(self):
        self._git('init', '-q')
        self._git('config', 'user.email', 'release@example.invalid')
        self._git('config', 'user.name', 'Release test')
        self._git('add', '-A')
        self._git('commit', '-qm', 'fixture')

    def test_later_refresh_overwrites_pending_date_in_changelog_and_info(self):
        finalize(self.root, '2026-11-04', self.source)
        finalize(self.root, '2026-11-20', self.source)
        pending, older = self.pending_and_history()
        self.assertIn('Date: 2026-11-20\n', pending)
        self.assertNotIn('Date: 2026-11-04', pending)
        self.assertEqual(older, 'Date: 2020-01-15\n  Info:\n    - First release.\n')
        info = json.loads((self.root / 'info.json').read_text())
        self.assertEqual(info['date'], '2026-11-20')
        self.assertEqual(info['name'], 'example-mod')
        self.assertEqual(info['version'], '0.1.1')

    def test_older_sections_keep_their_dates_when_the_pending_day_changes(self):
        finalize(self.root, '2026-11-04', self.source)
        before = (self.root / 'changelog.txt').read_text().split(SEPARATOR + 'Version: 0.1.0\n', 1)[1]
        finalize(self.root, '2031-02-03', self.source)
        pending, older = self.pending_and_history()
        self.assertEqual(older, before)
        self.assertIn('Date: 2031-02-03\n', pending)
        self.assertNotIn('2031-02-03', older)
        self.assertIn('Date: 2020-01-15\n', older)

    def test_info_json_gains_date_when_the_key_is_missing(self):
        info = json.loads((self.root / 'info.json').read_text())
        self.assertNotIn('date', info)
        finalize(self.root, '2026-11-04', self.source)
        stamped = json.loads((self.root / 'info.json').read_text())
        self.assertEqual(stamped['date'], '2026-11-04')
        self.assertEqual(stamped['title'], 'Example')
        pending, older = self.pending_and_history()
        self.assertIn('Date: 2026-11-04\n', pending)
        self.assertIn('Date: 2020-01-15\n', older)

    def test_local_retry_copies_the_prepared_date_into_info_json(self):
        finalize(self.root, '2026-11-04', self.source)
        changelog = (self.root / 'changelog.txt').read_text()
        info = json.loads((self.root / 'info.json').read_text())
        del info['date']
        (self.root / 'info.json').write_text(json.dumps(info, indent=2) + '\n')
        finalize(self.root)
        self.assertEqual((self.root / 'changelog.txt').read_text(), changelog)
        self.assertEqual(json.loads((self.root / 'info.json').read_text())['date'], '2026-11-04')
        pending, older = self.pending_and_history()
        self.assertIn('Date: 2026-11-04\n', pending)
        self.assertEqual(older, 'Date: 2020-01-15\n  Info:\n    - First release.\n')

    def test_local_retry_keeps_a_legacy_changelog_date(self):
        for legacy in ('03. 02. 2031', '20310203', '2031-02-31'):
            with self.subTest(legacy=legacy):
                self.write_release('0.1.1')
                text = (SEPARATOR + 'Version: 0.1.1\nDate: ' + legacy
                        + '\n  Info:\n    - No player-facing changes.\n' + self.history)
                (self.root / 'changelog.txt').write_text(text)
                finalize(self.root)
                self.assertEqual((self.root / 'changelog.txt').read_text(), text)
                self.assertNotIn('date', json.loads((self.root / 'info.json').read_text()))
                if legacy == '2031-02-31':
                    with self.assertRaisesRegex(ValueError, 'not a real calendar day'):
                        package_metadata(self.root)
                    continue
                info, notes = package_metadata(self.root)
                self.assertNotIn('date', info)
                self.assertIn('Date: ' + legacy, notes)

    def test_injected_clock_stamps_the_pacific_day(self):
        from release_metadata import pacific_today
        # 07:30 UTC is still the previous evening in Pacific, both in winter (PST) and summer (PDT).
        winter = datetime(2026, 12, 8, 7, 30, tzinfo=timezone.utc)
        summer = datetime(2026, 7, 4, 6, 30, tzinfo=timezone.utc)
        self.assertEqual(pacific_today(winter), '2026-12-07')
        self.assertEqual(pacific_today(summer), '2026-07-03')
        finalize(self.root, source=self.source, now=winter)
        pending, older = self.pending_and_history()
        self.assertIn('Date: 2026-12-07\n', pending)
        self.assertNotIn('2026-12-08', pending)
        self.assertEqual(older, 'Date: 2020-01-15\n  Info:\n    - First release.\n')
        self.assertEqual(json.loads((self.root / 'info.json').read_text())['date'], '2026-12-07')

    def test_metadata_files_are_replaced_atomically(self):
        """An interrupted write must not truncate changelog.txt or info.json."""
        finalize(self.root, '2026-11-04', self.source)
        info_path = self.root / 'info.json'
        changelog_path = self.root / 'changelog.txt'
        replaced = []
        real_replace = os.replace

        def record(src, dst):
            replaced.append(Path(dst).name)
            real_replace(src, dst)

        with patch('release_metadata.os.replace', side_effect=record):
            finalize(self.root, '2026-11-20', self.source)
        self.assertEqual(replaced, ['changelog.txt', 'info.json'])
        self.assertFalse(any(name.startswith('.changelog.txt.') or name.startswith('.info.json.')
                             for name in os.listdir(self.root)))

        before_info = info_path.read_text()
        before_changelog = changelog_path.read_text()
        with patch('release_metadata.os.replace', side_effect=OSError('disk full')):
            with self.assertRaises(OSError):
                finalize(self.root, '2026-12-01', self.source)
        self.assertEqual(info_path.read_text(), before_info)
        self.assertEqual(changelog_path.read_text(), before_changelog)
        self.assertFalse(any(name.startswith('.changelog.txt.') or name.startswith('.info.json.')
                             for name in os.listdir(self.root)))

        # The changelog replace can succeed and the info.json replace still fail.
        calls = {'n': 0}

        def fail_info_replace(src, dst):
            calls['n'] += 1
            if Path(dst).name == 'info.json':
                raise OSError('disk full')
            real_replace(src, dst)

        with patch('release_metadata.os.replace', side_effect=fail_info_replace):
            with self.assertRaises(OSError):
                finalize(self.root, '2026-12-01', self.source)
        self.assertGreaterEqual(calls['n'], 2)
        self.assertEqual(info_path.read_text(), before_info)
        self.assertEqual(changelog_path.read_text(), before_changelog)
        self.assertFalse(any(name.startswith('.changelog.txt.') or name.startswith('.info.json.')
                             for name in os.listdir(self.root)))

        info = json.loads(before_info)
        del info['date']
        info_path.write_text(json.dumps(info, indent=2) + '\n')
        with patch('release_metadata.os.replace', side_effect=OSError('disk full')):
            with self.assertRaises(OSError):
                finalize(self.root, '2030-01-01')
        self.assertNotIn('date', json.loads(info_path.read_text()))
        self.assertEqual(changelog_path.read_text(), before_changelog)

        self.write_release('0.1.1', info_date='2020-01-15')
        legacy = (SEPARATOR + 'Version: 0.1.1\nDate: 03. 02. 2031\n  Info:\n'
                  '    - No player-facing changes.\n' + self.history)
        changelog_path.write_text(legacy)
        with patch('release_metadata.os.replace', side_effect=OSError('disk full')):
            with self.assertRaises(OSError):
                finalize(self.root, '2026-12-01')
        self.assertEqual(json.loads(info_path.read_text())['date'], '2020-01-15')
        self.assertEqual(changelog_path.read_text(), legacy)
        self.assertFalse(any(name.startswith('.changelog.txt.') or name.startswith('.info.json.')
                             for name in os.listdir(self.root)))

    def test_atomic_replace_keeps_existing_permissions(self):
        info_path = self.root / 'info.json'
        changelog_path = self.root / 'changelog.txt'
        os.chmod(info_path, 0o600)
        os.chmod(changelog_path, 0o600)
        finalize(self.root, '2026-11-04', self.source)
        self.assertEqual(info_path.stat().st_mode & 0o777, 0o600)
        self.assertEqual(changelog_path.stat().st_mode & 0o777, 0o600)
        finalize(self.root, '2026-11-20', self.source)
        self.assertEqual(info_path.stat().st_mode & 0o777, 0o600)
        self.assertEqual(changelog_path.stat().st_mode & 0o777, 0o600)

    def test_local_retry_clears_a_stale_info_date_without_a_copyable_day(self):
        cases = (
            ('missing', ''),
            ('dotted', 'Date: 03. 02. 2031\n'),
            ('compact', 'Date: 20310203\n'),
            ('impossible', 'Date: 2031-02-31\n'),
        )
        for name, date_line in cases:
            with self.subTest(name=name):
                self.write_release('0.1.1', info_date='2020-01-15')
                text = (SEPARATOR + 'Version: 0.1.1\n' + date_line
                        + '  Info:\n    - No player-facing changes.\n' + self.history)
                (self.root / 'changelog.txt').write_text(text)
                with self.assertRaisesRegex(ValueError, 'date'):
                    package_metadata(self.root)
                finalize(self.root)
                self.assertEqual((self.root / 'changelog.txt').read_text(), text)
                self.assertNotIn('date', json.loads((self.root / 'info.json').read_text()))
                if name in {'missing', 'impossible'}:
                    with self.assertRaisesRegex(ValueError, 'date'):
                        package_metadata(self.root)
                    continue
                packaged, notes = package_metadata(self.root)
                self.assertNotIn('date', packaged)
                self.assertIn(date_line.strip(), notes)

    def test_stable_package_requires_a_matching_info_date(self):
        text = (SEPARATOR + 'Version: 0.1.1\nDate: 2026-11-04\n  Info:\n'
                '    - No player-facing changes.\n' + self.history)
        (self.root / 'changelog.txt').write_text(text)
        with self.assertRaisesRegex(ValueError, 'date'):
            package_metadata(self.root)
        info = json.loads((self.root / 'info.json').read_text())
        info['date'] = '2026-11-04'
        (self.root / 'info.json').write_text(json.dumps(info, indent=2) + '\n')
        packaged, notes = package_metadata(self.root)
        self.assertEqual(packaged['date'], '2026-11-04')
        self.assertIn('Date: 2026-11-04\n', notes)
        from release_metadata import require_stable_dates
        plain = {'name': 'example-mod', 'version': '0.1.1'}
        with self.assertRaisesRegex(ValueError, 'no date'):
            require_stable_dates(plain, SEPARATOR + 'Version: 0.1.1\n  Info:\n    - No player-facing changes.\n')
        with self.assertRaisesRegex(ValueError, 'not a real calendar day'):
            require_stable_dates(plain, SEPARATOR + 'Version: 0.1.1\nDate: 2026-02-30\n  Info:\n    - Kept.\n')
        with self.assertRaisesRegex(ValueError, 'Duplicate changelog date'):
            require_stable_dates(
                {'name': 'example-mod', 'version': '0.1.1', 'date': '2026-11-04'},
                SEPARATOR + 'Version: 0.1.1\nDate: 2026-11-04\nDate: 2026-02-30\n  Info:\n    - Kept.\n')
        require_stable_dates(plain, SEPARATOR + 'Version: 0.1.1\nDate: 06. 12. 2026\n  Info:\n    - Kept.\n')
        require_stable_dates(
            {**plain, 'date': '2026-12-06'},
            SEPARATOR + 'Version: 0.1.1\nDate: 2026-12-06\n  Info:\n    - Kept.\n')
        info['date'] = '1999-01-01'
        (self.root / 'info.json').write_text(json.dumps(info, indent=2) + '\n')
        with self.assertRaisesRegex(ValueError, 'date'):
            package_metadata(self.root)

    def test_omitted_date_follows_the_configured_timezone(self):
        from release_metadata import DEFAULT_CONFIG
        layout = {**DEFAULT_CONFIG, 'timezone': 'Europe/Berlin'}
        # 07:30 UTC is 08:30 in Berlin and still the previous evening in Los Angeles.
        instant = datetime(2026, 12, 8, 7, 30, tzinfo=timezone.utc)
        finalize(self.root, source=self.source, now=instant, layout=layout)
        pending, older = self.pending_and_history()
        self.assertIn('Date: 2026-12-08\n', pending)
        self.assertNotIn('Date: 2026-12-07', pending)
        self.assertEqual(older, 'Date: 2020-01-15\n  Info:\n    - First release.\n')
        self.assertEqual(json.loads((self.root / 'info.json').read_text())['date'], '2026-12-08')
        finalize(self.root, '2026-01-02', self.source, now=instant, layout=layout)
        pending, older = self.pending_and_history()
        self.assertIn('Date: 2026-01-02\n', pending)
        self.assertEqual(older, 'Date: 2020-01-15\n  Info:\n    - First release.\n')
        self.assertEqual(json.loads((self.root / 'info.json').read_text())['date'], '2026-01-02')

    def test_prepare_job_uses_the_pacific_day_and_commits_info_json(self):
        workflow = (REPO / '.github/workflows/release.yml').read_text()
        prepare = workflow.split('\n  publish:', 1)[0]
        command = None
        for line in prepare.splitlines():
            code = line.split('#', 1)[0].strip()
            if 'release_metadata.py' not in code:
                continue
            self.assertIsNone(command)
            command = code
        self.assertIsNotNone(command)
        self.assertNotIn('--date', command)
        self.assertNotIn('date -u', command)
        self.assertNotIn('TZ=', command)
        docs = (REPO / 'docs/releases.md').read_text()
        self.assertIn('Finalize computes the refresh day from that timezone', docs)
        self.assertIn('The release workflow does not pass a date', docs)
        clock = self.root / 'frozen-clock'
        clock.mkdir()
        (clock / 'sitecustomize.py').write_text(
            'import datetime as _datetime\n'
            '_fixed = _datetime.datetime(2026, 12, 8, 7, 30, tzinfo=_datetime.timezone.utc)\n'
            '_real_datetime = _datetime.datetime\n'
            'class _Frozen(_real_datetime):\n'
            '    @classmethod\n'
            '    def now(cls, tz=None):\n'
            '        if tz is None:\n'
            '            return _fixed.replace(tzinfo=None)\n'
            '        return _fixed.astimezone(tz)\n'
            '_datetime.datetime = _Frozen\n')
        env = os.environ.copy()
        env['notes'] = str(self.source)
        env['root'] = str(self.root)
        env['PYTHONPATH'] = str(clock) + (os.pathsep + env['PYTHONPATH'] if env.get('PYTHONPATH') else '')
        # --root points the extracted command at the fixture. The workflow runs in its checkout.
        result = subprocess.run(['bash', '-c', command + ' --root "$root"'], cwd=REPO, env=env,
                                capture_output=True, text=True)
        self.assertEqual(result.returncode, 0, result.stderr)
        pending, older = self.pending_and_history()
        self.assertIn('Date: 2026-12-07\n', pending)
        self.assertNotIn('2026-12-08', pending)
        self.assertEqual(older, 'Date: 2020-01-15\n  Info:\n    - First release.\n')
        self.assertEqual(json.loads((self.root / 'info.json').read_text())['date'], '2026-12-07')
        self.assertIn('git add -- info.json changelog.txt', prepare.split(command, 1)[1])
        publish = (REPO / '.github/workflows/publish.yml').read_text()
        self.assertNotIn('release_metadata.py', publish)
        self.assertNotIn('date -u', publish)
        self.assertIn('python3 tools/publish_mod.py --tag "$TAG"', publish)

    def test_cli_stamps_an_injected_pacific_instant(self):
        script = REPO / 'tools' / 'release_metadata.py'
        result = subprocess.run(
            [sys.executable, str(script), '--root', str(self.root), '--notes-from', str(self.source),
             '--now', '2026-12-08T07:30:00+00:00'],
            capture_output=True, text=True)
        self.assertEqual(result.returncode, 0, result.stderr)
        pending, older = self.pending_and_history()
        self.assertIn('Date: 2026-12-07\n', pending)
        self.assertEqual(older, 'Date: 2020-01-15\n  Info:\n    - First release.\n')
        self.assertEqual(json.loads((self.root / 'info.json').read_text())['date'], '2026-12-07')

    def test_path_config_lets_another_repo_keep_its_layout(self):
        from release_metadata import DEFAULT_CONFIG
        root = self.root / 'other'
        root.mkdir()
        info = root / 'mod' / 'info.json'
        info.parent.mkdir()
        info.write_text(json.dumps({'name': 'other-mod', 'version': '1.2.0', 'title': 'Other', 'author': 'tester'},
                                   indent=2) + '\n')
        (root / 'release' / 'version.txt').parent.mkdir()
        (root / 'release' / 'version.txt').write_text('1.2.0\n')
        (root / 'release' / 'manifest.json').write_text('{ ".": "1.2.0" }\n')
        history = SEPARATOR + 'Version: 1.1.0\nDate: 2019-05-05\n  Info:\n    - Previous.\n'
        (root / 'player' / 'changelog.txt').parent.mkdir()
        (root / 'player' / 'changelog.txt').write_text(history)
        source = root / 'from-main'
        (source / 'player' / 'unreleased').mkdir(parents=True)
        (source / 'player' / 'changelog.txt').write_text(history)
        (source / 'player' / 'unreleased' / 'fix.txt').write_text('  Bugfixes:\n    - Port the notes.\n')
        layout = {**DEFAULT_CONFIG, 'info': 'mod/info.json', 'changelog': 'player/changelog.txt',
                  'notes': 'player/unreleased', 'version_file': 'release/version.txt',
                  'manifest': 'release/manifest.json'}
        finalize(root, '2026-11-20', source, layout=layout)
        text = (root / 'player' / 'changelog.txt').read_text()
        self.assertIn('Date: 2026-11-20\n', text)
        self.assertIn('Date: 2019-05-05\n', text)
        self.assertEqual(json.loads(info.read_text())['date'], '2026-11-20')
        self.assertFalse((root / 'info.json').exists())

    def test_explicit_date_overrides_a_prepared_section_without_notes(self):
        finalize(self.root, '2026-11-04', self.source)
        kept = (self.root / 'changelog.txt').read_text()
        finalize(self.root)
        self.assertEqual((self.root / 'changelog.txt').read_text(), kept)
        self.assertEqual(json.loads((self.root / 'info.json').read_text())['date'], '2026-11-04')
        finalize(self.root, '2026-12-01')
        pending, older = self.pending_and_history()
        self.assertIn('Date: 2026-12-01\n', pending)
        self.assertNotIn('Date: 2026-11-04', pending)
        self.assertEqual(older, 'Date: 2020-01-15\n  Info:\n    - First release.\n')
        self.assertEqual(json.loads((self.root / 'info.json').read_text())['date'], '2026-12-01')

    def test_local_finalize_leaves_a_published_section_and_its_fragments(self):
        older = self.history
        current = (SEPARATOR + 'Version: 0.1.1\nDate: 2026-10-09\n  Changes:\n'
                   '    - Existing note.\n' + older)
        self.history = current
        self.write_release('0.1.1', info_date='2026-10-09')
        notes = self.root / 'changelog' / 'unreleased'
        notes.mkdir(parents=True)
        fragment = notes / 'fix.txt'
        fragment.write_text('  Bugfixes:\n    - Next release note.\n')
        (notes / 'README.md').write_text('not a player note\n')
        before = (self.root / 'changelog.txt').read_text()
        before_info = (self.root / 'info.json').read_text()
        with self.assertRaisesRegex(ValueError, 'Release version must be newer than the published changelog'):
            finalize(self.root, '2026-12-07')
        self.assertEqual((self.root / 'changelog.txt').read_text(), before)
        self.assertEqual((self.root / 'info.json').read_text(), before_info)
        self.assertEqual(fragment.read_text(), '  Bugfixes:\n    - Next release note.\n')
        self.assertTrue((notes / 'README.md').is_file())
        self.source = self.note_source('  Bugfixes:\n    - Added from a fragment.\n')
        finalize(self.root, '2026-12-07', self.source)
        text = (self.root / 'changelog.txt').read_text()
        self.assertIn('Version: 0.1.1\nDate: 2026-12-07\n', text)
        self.assertIn('    - Existing note.\n', text)
        self.assertIn('    - Added from a fragment.\n', text)
        self.assertNotIn('Next release note.', text)
        self.assertTrue(text.endswith(older))
        self.assertEqual(json.loads((self.root / 'info.json').read_text())['date'], '2026-12-07')

    def test_same_version_refresh_checks_source_info_against_its_section(self):
        older = SEPARATOR + 'Version: 0.1.0\nDate: 2020-01-15\n  Info:\n    - First release.\n'
        current = (SEPARATOR + 'Version: 0.1.1\nDate: 2026-10-09\n  Changes:\n'
                   '    - Existing note.\n' + older)
        self.history = current
        self.write_release('0.1.1', info_date='2026-10-09')
        self.source = self.note_source('  Bugfixes:\n    - Added from a fragment.\n')
        (self.source / 'info.json').write_text(json.dumps({
            'name': 'example-mod', 'version': '0.1.1', 'title': 'Example', 'author': 'tester',
            'date': '2026-10-09',
        }) + '\n')
        finalize(self.root, '2026-12-07', self.source)
        self.assertIn('    - Added from a fragment.\n', (self.root / 'changelog.txt').read_text())
        self.write_release('0.1.1', info_date='2026-10-09')
        (self.source / 'info.json').write_text(json.dumps({
            'name': 'example-mod', 'version': '0.1.2', 'title': 'Example', 'author': 'tester',
        }) + '\n')
        before = (self.root / 'changelog.txt').read_text()
        before_info = (self.root / 'info.json').read_text()
        with self.assertRaisesRegex(ValueError, 'Newest changelog section must match the release version'):
            finalize(self.root, '2026-12-07', self.source)
        self.assertEqual((self.root / 'changelog.txt').read_text(), before)
        self.assertEqual((self.root / 'info.json').read_text(), before_info)
        self.assertTrue((self.source / 'changelog' / 'unreleased' / 'fix.txt').is_file())

    def test_same_version_refresh_drops_the_no_changes_placeholder(self):
        older = (SEPARATOR + 'Version: 0.1.0\nDate: 2020-01-15\n  Info:\n'
                 '    - No player-facing changes.\n')
        current = (SEPARATOR + 'Version: 0.1.1\nDate: 2026-10-09\n  Info:\n'
                   '    - No player-facing changes.\n    - Keep this info.\n' + older)
        self.history = current
        self.write_release('0.1.1', info_date='2026-10-09')
        self.source = self.note_source('  Bugfixes:\n    - Added from a fragment.\n')
        finalize(self.root, '2026-12-07', self.source)
        text = (self.root / 'changelog.txt').read_text()
        pending = text[:-len(older)]
        self.assertNotIn('No player-facing changes.', pending)
        self.assertIn('    - Keep this info.\n', pending)
        self.assertIn('    - Added from a fragment.\n', pending)
        self.assertTrue(text.endswith(older))
        self.assertEqual(json.loads((self.root / 'info.json').read_text())['date'], '2026-12-07')
        self.history = (SEPARATOR + 'Version: 0.1.1\nDate: 2026-10-09\n  Info:\n'
                        '    - No player-facing changes.\n' + older)
        self.write_release('0.1.1', info_date='2026-10-09')
        bare = self.root / 'no-fragments'
        (bare / 'changelog' / 'unreleased').mkdir(parents=True)
        (bare / 'changelog.txt').write_text(self.history)
        (bare / 'changelog' / 'unreleased' / 'README.md').write_text('not a player note\n')
        finalize(self.root, '2026-12-08', bare)
        kept = (self.root / 'changelog.txt').read_text()
        self.assertEqual(kept.count('No player-facing changes.'), 2)
        self.assertTrue(kept.endswith(older))
        self.assertNotIn('Bugfixes:', kept)
        self.assertIn('Date: 2026-12-08\n', kept)

    def test_shared_continuation_finalizes_and_exact_duplicate_does_not(self):
        from release_metadata import validate_notes
        shared = '      in the same building.\n'
        older = self.history
        source = self.root / 'prepend-notes'
        notes = source / 'changelog' / 'unreleased'
        notes.mkdir(parents=True)
        (source / 'changelog.txt').write_text(older)
        (notes / 'one.txt').write_text('  Changes:\n    - First recipe.\n' + shared)
        (notes / 'two.txt').write_text('  Changes:\n    - Second recipe.\n' + shared)
        finalize(self.root, '2026-12-07', source)
        written = (self.root / 'changelog.txt').read_text()
        self.assertEqual(written.count(shared), 2)
        self.assertIn('    - First recipe.\n', written)
        self.assertIn('    - Second recipe.\n', written)
        accepted = (SEPARATOR + 'Version: 0.1.1\nDate: 2026-12-07\n  Changes:\n'
                    '    - First recipe.\n' + shared
                    + '    - Second recipe.\n' + shared + older)
        validate_notes(accepted, '0.1.1')
        duplicated = accepted.replace('    - Second recipe.\n', '    - First recipe.\n')
        with self.assertRaisesRegex(ValueError, 'Duplicate changelog entry'):
            validate_notes(duplicated, '0.1.1')
        empty = SEPARATOR + 'Version: 0.1.1\nDate: 2026-12-07\n  Changes:\n' + older
        with self.assertRaisesRegex(ValueError, 'Changelog category has no entry'):
            validate_notes(empty, '0.1.1')

        (notes / 'one.txt').write_text('  Changes:\n    - Same recipe.\n' + shared)
        (notes / 'two.txt').write_text('  Changes:\n    - Same recipe.\n' + shared)
        before = (self.root / 'changelog.txt').read_text()
        before_info = (self.root / 'info.json').read_text()
        with self.assertRaisesRegex(ValueError, 'Duplicate changelog line'):
            finalize(self.root, '2026-12-08', source)
        self.assertEqual((self.root / 'changelog.txt').read_text(), before)
        self.assertEqual((self.root / 'info.json').read_text(), before_info)
        self.assertTrue((notes / 'one.txt').is_file())
        self.assertTrue((notes / 'two.txt').is_file())

        current = (SEPARATOR + 'Version: 0.1.1\nDate: 2026-10-09\n  Changes:\n'
                   '    - Existing note.\n' + older)
        self.history = current
        self.write_release('0.1.1', info_date='2026-10-09')
        folded = self.root / 'fold-notes'
        folded_notes = folded / 'changelog' / 'unreleased'
        folded_notes.mkdir(parents=True)
        (folded / 'changelog.txt').write_text(current)
        (folded_notes / 'one.txt').write_text('  Changes:\n    - First recipe.\n' + shared)
        (folded_notes / 'two.txt').write_text('  Changes:\n    - Second recipe.\n' + shared)
        finalize(self.root, '2026-12-07', folded)
        folded_text = (self.root / 'changelog.txt').read_text()
        self.assertEqual(folded_text.count(shared), 2)
        self.assertIn('    - Second recipe.\n', folded_text)
        self.assertIn('    - Existing note.\n', folded_text)
        self.assertTrue((folded_notes / 'one.txt').is_file())

    def test_separator_like_entry_is_not_a_section_boundary(self):
        from release_metadata import require_stable_dates, stamp_current_section
        divider = '    - A divider: ' + ('-' * 99) + '\n'
        older = SEPARATOR + 'Version: 0.1.0\nDate: 2020-01-15\n  Info:\n    - First release.\n'
        current = (SEPARATOR + 'Version: 0.1.1\nDate: 2026-10-09\n  Changes:\n'
                   + divider + '    - Keep this entry too.\n' + older)
        stamped = stamp_current_section(current, '  Bugfixes:\n    - Added from a fragment.\n', '2026-12-07')
        self.assertIn(divider, stamped)
        self.assertIn('    - Keep this entry too.\n', stamped)
        self.assertIn('    - Added from a fragment.\n', stamped)
        self.assertTrue(stamped.endswith(older))
        info = {'name': 'example-mod', 'version': '0.1.1', 'date': '2026-12-07'}
        require_stable_dates(info, stamped)

    def test_noncanonical_release_day_is_rejected_before_writing(self):
        from release_metadata import write_info_date
        original_info = (self.root / 'info.json').read_text()
        original_changelog = (self.root / 'changelog.txt').read_text()
        for value in ('2026-W01-1', '20261207', '2026-02-30'):
            with self.subTest(value=value):
                with self.assertRaisesRegex(ValueError, 'YYYY-MM-DD'):
                    finalize(self.root, value, self.source)
                self.assertEqual((self.root / 'info.json').read_text(), original_info)
                self.assertEqual((self.root / 'changelog.txt').read_text(), original_changelog)
                with self.assertRaisesRegex(ValueError, 'YYYY-MM-DD'):
                    write_info_date(self.root, value)
                self.assertEqual((self.root / 'info.json').read_text(), original_info)

    def test_stale_release_branch_skips_finalize_without_failing(self):
        workflow = (REPO / '.github/workflows/release.yml').read_text()
        config = json.loads((REPO / '.github/release-please-config.json').read_text())
        self.assertIs(config.get('always-update'), True)
        step = workflow.split('      - name: Finalize player notes on the verified release branch\n', 1)[1]
        step = step.split('\n      - name:', 1)[0]
        self.assertEqual(step.count('Main advanced. The newer main run will prepare its notes.'), 2)
        self.assertIn('if git merge-base --is-ancestor "$GITHUB_SHA" "$head"; then', step)
        self.assertNotRegex(step, r'(?m)^          git merge-base --is-ancestor')
        docs = (REPO / 'docs/releases.md').read_text()
        self.assertIn('`"always-update": true`', docs)
        self.assertIn('branch onto that main commit', docs)
        self.assertIn('removes the exact `No player-facing changes.` line', docs)
        start = 'if git merge-base --is-ancestor "$GITHUB_SHA" "$head"; then\n'
        guard = start + step.split(start, 1)[1].split('\n          fi\n', 1)[0] + '\nfi\n'
        git_dir = self.root / 'bin'
        git_dir.mkdir()
        git = git_dir / 'git'
        git.write_text('#!/bin/sh\nexit "$GIT_EXIT"\n')
        git.chmod(0o755)
        env = {**os.environ, 'PATH': str(git_dir) + os.pathsep + os.environ['PATH'],
               'GITHUB_SHA': 'a' * 40, 'head': 'b' * 40, 'branch': 'release-please--branches--main',
               'GIT_EXIT': '1'}
        stale = subprocess.run(['bash', '-e', '-c', guard + 'echo continued\n'],
                               capture_output=True, text=True, env=env)
        self.assertEqual(stale.returncode, 0, stale.stderr)
        self.assertIn('not based on this main commit', stale.stdout)
        self.assertNotIn('continued', stale.stdout)
        env['GIT_EXIT'] = '0'
        fresh = subprocess.run(['bash', '-e', '-c', guard + 'echo continued\n'],
                               capture_output=True, text=True, env=env)
        self.assertEqual(fresh.returncode, 0, fresh.stderr)
        self.assertIn('continued', fresh.stdout)
        self.assertNotIn('not based on this main commit', fresh.stdout)
        env['GIT_EXIT'] = '128'
        broken = subprocess.run(['bash', '-e', '-c', guard + 'echo continued\n'],
                                capture_output=True, text=True, env=env)
        self.assertNotEqual(broken.returncode, 0)
        self.assertIn('git merge-base exited 128', broken.stdout)
        self.assertNotIn('continued', broken.stdout)
        self.assertNotIn('not based on this main commit', broken.stdout)
        self.assertEqual(step.count('main="$(read_main_tip)"'), 2)
        self.assertNotIn('ls-remote --exit-code origin refs/heads/main | cut', step)

        def workflow_comparisons(block):
            function_at = block.index('          read_main_tip() {')
            function_tail = block[function_at:]
            function_end = function_tail.find('\n          }\n')
            self.assertGreaterEqual(function_end, 0)
            function = '\n'.join(
                line[10:] for line in function_tail[:function_end + len('\n          }\n')].splitlines()) + '\n'
            checks = []
            marker = '          main="$(read_main_tip)"\n'
            start = 0
            while True:
                index = block.find(marker, start)
                if index < 0:
                    break
                tail = block[index:]
                end = tail.find('\n          fi\n')
                self.assertGreaterEqual(end, 0)
                chunk = tail[:end + len('\n          fi\n')]
                checks.append('\n'.join(line[10:] for line in chunk.splitlines()) + '\n')
                start = index + len(marker)
            self.assertGreaterEqual(len(checks), 1)
            return [function + check for check in checks]

        git.write_text(
            '#!/bin/sh\n'
            'if [ "$1" = ls-remote ]; then\n'
            '  if [ -n "$LS_REMOTE_STATUS" ]; then exit "$LS_REMOTE_STATUS"; fi\n'
            '  printf "%s\\trefs/heads/main\\n" "$LS_REMOTE_SHA"\n'
            '  exit 0\n'
            'fi\n'
            'exit 0\n')
        env['GITHUB_SHA'] = 'a' * 40
        for script in workflow_comparisons(step):
            failed = subprocess.run(
                ['bash', '-e', '-c', script], capture_output=True, text=True,
                env={**env, 'LS_REMOTE_STATUS': '2'})
            self.assertNotEqual(failed.returncode, 0, failed.stdout + failed.stderr)
            self.assertNotIn('Main advanced', failed.stdout)
            self.assertIn('git ls-remote failed', failed.stderr)
            moved = subprocess.run(
                ['bash', '-e', '-c', script + 'echo continued\n'],
                capture_output=True, text=True,
                env={**env, 'LS_REMOTE_STATUS': '', 'LS_REMOTE_SHA': 'b' * 40})
            self.assertEqual(moved.returncode, 0, moved.stderr)
            self.assertIn('Main advanced', moved.stdout)
            self.assertNotIn('continued', moved.stdout)
            current = subprocess.run(
                ['bash', '-e', '-c', script + 'echo continued\n'],
                capture_output=True, text=True,
                env={**env, 'LS_REMOTE_STATUS': '', 'LS_REMOTE_SHA': 'a' * 40})
            self.assertEqual(current.returncode, 0, current.stderr)
            self.assertIn('continued', current.stdout)
            self.assertNotIn('Main advanced', current.stdout)

    def test_committed_changelog_date_stamp_keeps_older_bytes(self):
        import re
        from release_metadata import _section_slice, require_stable_dates, stamp_current_section
        original = (REPO / 'changelog.txt').read_text()
        head, older = _section_slice(original)
        match = re.search(r'(?m)^Date:[^\r\n]*', head)
        self.assertIsNotNone(match)
        day = '2031-02-03'
        # A committed date on the sentinel day must still prove the stamp moved.
        if match.group(0) == f'Date: {day}':
            day = '2031-02-04'
        stamped = stamp_current_section(original, None, day)
        self.assertTrue(stamped.endswith(older))
        pending = stamped[:-len(older)] if older else stamped
        self.assertNotEqual(match.group(0), f'Date: {day}')
        self.assertEqual(pending, head[:match.start()] + f'Date: {day}' + head[match.end():])
        info = json.loads((REPO / 'info.json').read_text())
        require_stable_dates(info, original)

    def test_local_retry_strips_blank_date_preserves_crlf_history(self):
        self.write_release('0.1.1', info_date='2026-11-04')
        crlf_older = (SEPARATOR + 'Version: 0.1.0\r\nDate: 2020-01-15\r\n  Info:\r\n'
                      '    - First release.\r\n')
        text = (SEPARATOR + 'Version: 0.1.1\nDate:\n  Info:\n    - Pending.\n' + crlf_older)
        expected = (SEPARATOR + 'Version: 0.1.1\n  Info:\n    - Pending.\n' + crlf_older)
        (self.root / 'changelog.txt').write_bytes(text.encode('utf-8'))
        finalize(self.root)
        self.assertEqual((self.root / 'changelog.txt').read_bytes(), expected.encode('utf-8'))
        self.assertNotIn('date', json.loads((self.root / 'info.json').read_text()))

    def test_local_retry_restores_changelog_when_info_clear_fails(self):
        self.write_release('0.1.1', info_date='2026-11-04')
        text = (SEPARATOR + 'Version: 0.1.1\nDate:   \n  Info:\n'
                '    - Pending.\n' + self.history)
        changelog = self.root / 'changelog.txt'
        info_path = self.root / 'info.json'
        changelog.write_bytes(text.encode('utf-8'))
        before_changelog = changelog.read_bytes()
        before_info = info_path.read_bytes()
        real_replace = os.replace

        def fail_info_replace(src, dst):
            if Path(dst).name == 'info.json':
                raise OSError('disk full')
            return real_replace(src, dst)

        with patch('release_metadata.os.replace', side_effect=fail_info_replace):
            with self.assertRaises(OSError):
                finalize(self.root)
        self.assertEqual(changelog.read_bytes(), before_changelog)
        self.assertEqual(info_path.read_bytes(), before_info)

    def test_local_retry_rejects_unspaced_date_header(self):
        self.write_release('0.1.1')
        text = (SEPARATOR + 'Version: 0.1.1\nDate:2026-11-04\n  Info:\n'
                '    - Kept.\n' + self.history)
        (self.root / 'changelog.txt').write_text(text)
        with self.assertRaisesRegex(ValueError, 'Stable release date header must use'):
            finalize(self.root)

    def test_local_retry_rejects_tab_only_blank_date_header(self):
        self.write_release('0.1.1')
        text = (SEPARATOR + 'Version: 0.1.1\nDate:\t\n  Info:\n'
                '    - Kept.\n' + self.history)
        (self.root / 'changelog.txt').write_text(text)
        with self.assertRaisesRegex(ValueError, 'tabs or trailing whitespace'):
            finalize(self.root)

    def test_local_retry_rejects_padded_populated_date_header(self):
        self.write_release('0.1.1', info_date='2026-11-04')
        text = (SEPARATOR + 'Version: 0.1.1\nDate: 2026-11-04 \n  Info:\n'
                '    - Kept.\n' + self.history)
        (self.root / 'changelog.txt').write_text(text)
        with self.assertRaisesRegex(ValueError, 'tabs or trailing whitespace'):
            finalize(self.root)

    def test_local_retry_rejects_invalid_notes_before_updating_info(self):
        self.write_release('0.1.1', info_date='2020-01-15')
        text = (SEPARATOR + 'Version: 0.1.1\nDate: 2026-11-04\n  Info:\n'
                '    - Kept. \n' + self.history)
        (self.root / 'changelog.txt').write_text(text)
        before_info = (self.root / 'info.json').read_text()
        with self.assertRaisesRegex(ValueError, 'whitespace'):
            finalize(self.root)
        self.assertEqual((self.root / 'changelog.txt').read_text(), text)
        self.assertEqual((self.root / 'info.json').read_text(), before_info)

    def test_date_restamp_refuses_a_released_tag(self):
        self.write_release('0.1.1', info_date='2026-11-04')
        text = (SEPARATOR + 'Version: 0.1.1\nDate: 2026-11-04\n  Info:\n'
                '    - Pending.\n' + self.history)
        (self.root / 'changelog.txt').write_text(text)
        self._commit_release()
        before_info = (self.root / 'info.json').read_text()
        finalize(self.root, '2026-12-01')
        self.assertIn('Date: 2026-12-01\n', (self.root / 'changelog.txt').read_text())
        (self.root / 'changelog.txt').write_text(text)
        (self.root / 'info.json').write_text(before_info)
        self._git('tag', 'v0.1.1')
        with self.assertRaisesRegex(ValueError, 'Release tag v0.1.1 already exists'):
            finalize(self.root, '2031-04-05')
        self.assertEqual((self.root / 'changelog.txt').read_text(), text)
        self.assertEqual((self.root / 'info.json').read_text(), before_info)
        finalize(self.root)
        self.assertEqual((self.root / 'changelog.txt').read_text(), text)
        self._git('tag', 'v0.1.10')
        self._git('tag', '-d', 'v0.1.1')
        finalize(self.root, '2026-12-08')
        self.assertIn('Date: 2026-12-08\n', (self.root / 'changelog.txt').read_text())

    def test_date_restamp_refuses_a_tag_on_origin(self):
        self.write_release('0.1.1', info_date='2026-11-04')
        text = (SEPARATOR + 'Version: 0.1.1\nDate: 2026-11-04\n  Info:\n'
                '    - Pending.\n' + self.history)
        (self.root / 'changelog.txt').write_text(text)
        self._commit_release()
        remote = self.root / 'origin.git'
        subprocess.run(['git', 'init', '-q', '--bare', str(remote)], check=True)
        self._git('remote', 'add', 'origin', str(remote))
        self._git('tag', 'v0.1.1')
        self._git('push', '-q', 'origin', 'v0.1.1')
        self._git('tag', '-d', 'v0.1.1')
        before_info = (self.root / 'info.json').read_text()
        with self.assertRaisesRegex(ValueError, 'exists on origin'):
            finalize(self.root, '2026-12-01')
        self.assertEqual((self.root / 'changelog.txt').read_text(), text)
        self.assertEqual((self.root / 'info.json').read_text(), before_info)
        self._git('remote', 'set-url', 'origin', str(self.root / 'missing.git'))
        with self.assertRaisesRegex(ValueError, 'Could not check origin for release tag v0.1.1'):
            finalize(self.root, '2026-12-01')
        self.assertEqual((self.root / 'changelog.txt').read_text(), text)
        self.assertEqual((self.root / 'info.json').read_text(), before_info)

    def test_explicit_date_restamp_without_git_or_metadata(self):
        self.write_release('0.1.1', info_date='2026-11-04')
        text = (SEPARATOR + 'Version: 0.1.1\nDate: 2026-11-04\n  Info:\n'
                '    - Pending.\n' + self.history)
        (self.root / 'changelog.txt').write_text(text)
        with patch.dict(os.environ, {'PATH': '/usr/bin:/bin'}, clear=False):
            with patch('release_metadata.shutil.which', return_value=None):
                finalize(self.root, '2026-12-08')
        self.assertIn('Date: 2026-12-08\n', (self.root / 'changelog.txt').read_text())

    def test_git_metadata_present_treats_whitespace_git_dir_as_configured(self):
        lonely = Path('/no/such/release/root')
        with patch.dict(os.environ, {'GIT_DIR': ' '}, clear=False):
            self.assertTrue(_git_metadata_present(lonely))
        with patch.dict(os.environ, {}, clear=True):
            self.assertFalse(_git_metadata_present(lonely))

    def test_explicit_date_restamp_requires_git_when_git_dir_is_set(self):
        self.write_release('0.1.1', info_date='2026-11-04')
        text = (SEPARATOR + 'Version: 0.1.1\nDate: 2026-11-04\n  Info:\n'
                '    - Pending.\n' + self.history)
        (self.root / 'changelog.txt').write_text(text)
        self._commit_release()
        self._git('tag', 'v0.1.1')
        git_dir = self.root / '.git'
        work = Path(tempfile.mkdtemp())
        self.addCleanup(shutil.rmtree, work)
        for name in ('info.json', 'changelog.txt', '.github'):
            source = self.root / name
            if source.is_dir():
                shutil.copytree(source, work / name)
            else:
                shutil.copy2(source, work)
        before = (work / 'changelog.txt').read_text()
        env = {'PATH': '/usr/bin:/bin', 'GIT_DIR': str(git_dir), 'GIT_WORK_TREE': str(work)}
        with patch.dict(os.environ, env, clear=False):
            with patch('release_metadata.shutil.which', return_value=None):
                with self.assertRaisesRegex(ValueError, 'git is required'):
                    finalize(work, '2026-12-08')
        self.assertEqual((work / 'changelog.txt').read_text(), before)

    def test_date_restamp_refuses_a_broken_worktree(self):
        self.write_release('0.1.1', info_date='2026-11-04')
        text = (SEPARATOR + 'Version: 0.1.1\nDate: 2026-11-04\n  Info:\n'
                '    - Pending.\n' + self.history)
        (self.root / 'changelog.txt').write_text(text)
        (self.root / '.git').write_text('gitdir: /no/such/worktree\n')
        before_info = (self.root / 'info.json').read_text()
        with self.assertRaisesRegex(ValueError, 'git work tree'):
            finalize(self.root, '2031-04-05')
        self.assertEqual((self.root / 'changelog.txt').read_text(), text)
        self.assertEqual((self.root / 'info.json').read_text(), before_info)
        (self.root / '.git').unlink()
        finalize(self.root, '2026-12-08')
        self.assertIn('Date: 2026-12-08\n', (self.root / 'changelog.txt').read_text())

    def test_date_restamp_uses_the_release_please_tag_format(self):
        self.write_release('0.1.1', info_date='2026-11-04')
        text = (SEPARATOR + 'Version: 0.1.1\nDate: 2026-11-04\n  Info:\n'
                '    - Pending.\n' + self.history)
        (self.root / 'changelog.txt').write_text(text)
        config = {
            'packages': {
                '.': {'include-component-in-tag': True, 'component': 'jatz-distribution'},
            },
        }
        (self.root / '.github' / 'release-please-config.json').write_text(json.dumps(config) + '\n')
        self._commit_release()
        self._git('tag', 'v0.1.1')
        finalize(self.root, '2026-12-01')
        self.assertIn('Date: 2026-12-01\n', (self.root / 'changelog.txt').read_text())
        (self.root / 'changelog.txt').write_text(text)
        self._git('tag', 'jatz-distribution-v0.1.1')
        with self.assertRaisesRegex(ValueError, 'Release tag jatz-distribution-v0.1.1 already exists'):
            finalize(self.root, '2031-04-05')
        self.assertIn('Date: 2026-11-04\n', (self.root / 'changelog.txt').read_text())

    def test_blank_date_line_counts_as_missing_for_stable_packages(self):
        from release_metadata import require_stable_dates
        text = (SEPARATOR + 'Version: 0.1.1\nDate:   \n  Info:\n'
                '    - Kept.\n' + self.history)
        with self.assertRaisesRegex(ValueError, 'no date'):
            require_stable_dates({'name': 'example-mod', 'version': '0.1.1'}, text)

    def test_date_restamp_accepts_slash_separated_release_tag(self):
        self.write_release('0.1.1', info_date='2026-11-04')
        text = (SEPARATOR + 'Version: 0.1.1\nDate: 2026-11-04\n  Info:\n'
                '    - Pending.\n' + self.history)
        (self.root / 'changelog.txt').write_text(text)
        config = {
            'include-component-in-tag': True,
            'tag-separator': '/',
            'packages': {'.': {'component': 'jatz-distribution', 'tag-separator': None}},
        }
        (self.root / '.github' / 'release-please-config.json').write_text(json.dumps(config) + '\n')
        self._commit_release()
        finalize(self.root, '2026-12-01')
        self.assertIn('Date: 2026-12-01\n', (self.root / 'changelog.txt').read_text())

    def test_release_tag_null_package_separator_inherits_top_level(self):
        config = {
            'include-component-in-tag': True,
            'tag-separator': '/',
            'packages': {'.': {'component': 'jatz-distribution', 'tag-separator': None}},
        }
        (self.root / '.github' / 'release-please-config.json').write_text(json.dumps(config) + '\n')
        from release_metadata import _release_tag_name
        self.assertEqual(_release_tag_name(self.root, '1.2.3'), 'jatz-distribution/v1.2.3')

    def test_release_tag_honors_omitted_include_with_component(self):
        config = {
            'packages': {'.': {'component': 'jatz-distribution'}},
        }
        (self.root / '.github' / 'release-please-config.json').write_text(json.dumps(config) + '\n')
        from release_metadata import _release_tag_name
        self.assertEqual(_release_tag_name(self.root, '1.2.3'), 'jatz-distribution-v1.2.3')

    def test_trailing_empty_category_is_rejected(self):
        from release_metadata import entries
        with self.assertRaisesRegex(ValueError, 'empty category Changes'):
            list(entries('  Info:\n    - Kept.\n  Changes:\n', 'trailing.txt'))


if __name__ == '__main__':
    unittest.main()

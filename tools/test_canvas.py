"""Run with python -B tools/test_canvas.py. No SDK or game assets required."""

import contextlib
import io
import json
from pathlib import Path
import shutil
import subprocess
import tempfile
import unittest
from unittest.mock import patch
import zipfile

import canvas


POWERSHELL = shutil.which("powershell.exe") or shutil.which("pwsh")


class DistributionTest(unittest.TestCase):
    def test_manifest_covers_canvas_classes_and_hooks(self):
        required = {p.relative_to(canvas.ROOT).as_posix()
                    for p in (canvas.ROOT / "Development/Src").rglob("*.uc")}
        required.add("UDKGame/Config/DefaultRenegadeX.ini")
        for name in ("Rx_HUD_CanvasMain", "Rx_HUD_CanvasFrontEnd", "Rx_HUD_CanvasPauseMenu",
                     "Rx_HUD_Config", "Rx_HUD", "Rx_Controller", "Rx_PlayerInput",
                     "Rx_Game_MainMenu", "Rx_GameViewportClient"):
            self.assertIn(f"Development/Src/RenX_Game/Classes/{name}.uc", required)
        self.assertIn("Development/Src/RenX_Coop/classes/Rx_HUD_Survival.uc", required)
        self.assertIn("Development/Src/RenX_Coop/classes/Rx_HUD_CanvasMain_Survival.uc", required)
        names = set()
        for name, base, data in canvas.sources():
            with self.subTest(source=name):
                self.assertNotIn(name.casefold(), names)
                names.add(name.casefold())
                if base is not None:
                    self.assertRegex(base, r"^[a-f0-9]{64}$")
                    self.assertNotEqual(canvas.digest(data), base)
                self.assertNotIn(b"Rx_CanvasProbe", data)
        self.assertEqual({name.casefold() for name in required}, names)

    def test_shipped_zip_round_trip(self):
        with tempfile.TemporaryDirectory() as temp:
            path = Path(temp) / "canvas.zip"
            with contextlib.redirect_stdout(io.StringIO()):
                canvas.bundle(path)
            with zipfile.ZipFile(path) as archive:
                self.assertIsNone(archive.testzip())
                self.assertEqual(archive.namelist(), [name for name, _, _ in canvas.sources()])
                for name, _, data in canvas.sources():
                    self.assertEqual(archive.read(name), data.replace(b"\n", b"\r\n"))


class OverlayTest(unittest.TestCase):
    existing = "Development/Src/Example/Classes/Example.uc"
    added = "Development/Src/Example/Classes/Panel.uc"
    config = "UDKGame/Config/DefaultRenegadeX.ini"

    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.root = Path(tmp.name)
        self.repo, self.sdk = self.root / "source", self.root / "sdk"
        self.manifest = self.root / "canvas-files.json"
        self.originals = {
            self.existing: b"class Example extends HUD;\r\n// original\r\n",
            self.config: b"[Example]\nEnabled=False",
        }
        self.overlay = {
            self.existing: b"class Example extends HUD;\n// updated\n",
            self.added: b"class Panel extends Object;\n",
            self.config: b"[Example]\nEnabled=True",
        }
        for root, files in ((self.repo, self.overlay), (self.sdk, self.originals)):
            for name, data in files.items():
                (root / name).parent.mkdir(exist_ok=True, parents=True)
                (root / name).write_bytes(data)
        hashes = {name: canvas.digest(data) for name, data in self.originals.items()}
        hashes[self.added] = None
        self.manifest.write_text(json.dumps(hashes), encoding="utf-8")
        redirect = contextlib.redirect_stdout(io.StringIO())
        redirect.__enter__()
        self.addCleanup(redirect.__exit__, None, None, None)
        mock = patch.multiple(canvas, ROOT=self.repo, MANIFEST=self.manifest)
        mock.start()
        self.addCleanup(mock.stop)

    def snapshot(self):
        return {p.relative_to(self.sdk).as_posix(): p.read_bytes()
                for p in self.sdk.rglob("*") if p.is_file()}

    def powershell_fixture(self):
        (self.sdk / "Binaries").mkdir()
        (self.repo / "tools").mkdir()
        shutil.copyfile(self.manifest, self.repo / "tools/canvas-files.json")
        script = Path(__file__).resolve().parents[1] / "Install-CanvasHUD.ps1"
        shutil.copyfile(script, self.repo / script.name)

    def run_installer(self, *args, fail=False):
        command = [POWERSHELL, "-NoProfile", "-NonInteractive", "-NoLogo"]
        if args and args[0] == "-Command":
            command.extend(args)
        else:
            command.extend(["-File", "./Install-CanvasHUD.ps1", str(self.sdk), *args])
        result = subprocess.run(command, cwd=self.repo, stdout=subprocess.PIPE,
                                stderr=subprocess.STDOUT, timeout=60)
        self.assertEqual(result.returncode != 0, fail, result.stdout)
        return result.stdout

    @unittest.skipUnless(POWERSHELL, "PowerShell unavailable")
    def test_powershell_preview_install_and_repeat(self):
        self.powershell_fixture()
        (self.repo / self.existing).write_bytes(b"// \xa9\xe9\n")
        before = self.snapshot()
        self.assertIn(b"3 files to apply", self.run_installer("-WhatIf"))
        self.assertEqual(self.snapshot(), before)
        self.run_installer()
        self.assertEqual((self.sdk / self.existing).read_bytes(), b"// \xa9\xe9\r\n")
        self.assertEqual((self.sdk / self.config).read_bytes(), self.overlay[self.config])
        self.assertEqual(canvas.plan(self.sdk), [])
        installed = self.snapshot()
        self.assertIn(b"0 files to apply", self.run_installer())
        self.assertEqual(self.snapshot(), installed)

    @unittest.skipUnless(POWERSHELL, "PowerShell unavailable")
    def test_powershell_conflict_blocks_every_change(self):
        self.powershell_fixture()
        (self.sdk / self.added).write_bytes(b"local changes")
        before = self.snapshot()
        self.assertIn(b"No files changed", self.run_installer(fail=True))
        self.assertEqual(self.snapshot(), before)

    @unittest.skipUnless(POWERSHELL, "PowerShell unavailable")
    def test_powershell_build_requires_compiler_before_install(self):
        self.powershell_fixture()
        before = self.snapshot()
        self.assertIn(b"Missing Win64 compiler", self.run_installer("-Build", fail=True))
        self.assertEqual(self.snapshot(), before)

    @unittest.skipUnless(POWERSHELL, "PowerShell unavailable")
    def test_powershell_rejects_escape_from_sdk(self):
        self.powershell_fixture()
        bad = "Development/Src/Example/Classes/../../../../../Outside.uc"
        manifest = self.repo / "tools/canvas-files.json"
        entries = json.loads(manifest.read_text(encoding="utf-8"))
        entries[bad] = None
        manifest.write_text(json.dumps(entries), encoding="utf-8")
        before = self.snapshot()
        self.assertIn(b"Unexpected overlay path", self.run_installer(fail=True))
        self.assertEqual(self.snapshot(), before)
        self.assertFalse((self.root / "Outside.uc").exists())

    @unittest.skipUnless(shutil.which("powershell.exe"), "Requires Windows file sharing")
    def test_powershell_locked_last_file_rolls_back_earlier_files(self):
        self.powershell_fixture()
        # Allow the config to be read during preflight but block its replacement.
        names = [self.existing, self.added, self.config]
        hashes = json.loads(self.manifest.read_text(encoding="utf-8"))
        (self.repo / "tools/canvas-files.json").write_text(
            json.dumps({name: hashes[name] for name in names}), encoding="utf-8")
        before = self.snapshot()
        result = self.run_installer(
            "-Command",
            "$root = (Get-Item -LiteralPath '../sdk').FullName\n"
            f"$file = [IO.File]::Open((Join-Path $root '{self.config}'), 'Open', 'Read', 'Read')\n"
            "try { & ./Install-CanvasHUD.ps1 $root } finally { $file.Dispose() }",
            fail=True)
        self.assertIn(b"3 files to apply", result)
        self.assertEqual(self.snapshot(), before)

    def test_install_twice(self):
        (self.sdk / "unrelated").write_bytes(b"leave alone")
        canvas.install(canvas.plan(self.sdk))
        self.assertEqual(canvas.plan(self.sdk), [])
        files = self.snapshot()
        self.assertEqual(files.pop("unrelated"), b"leave alone")
        self.assertEqual(files[self.config], self.overlay[self.config])
        self.assertIn(b"\r\n", files[self.existing])
        self.assertIn(b"\r\n", files[self.added])
        self.assertEqual({p: canvas.normalized(b) for p, b in files.items()}, self.overlay)

    def test_sync_tracks_local_iterations_without_touching_another_sdk(self):
        canvas.install(canvas.plan(self.sdk))
        other = self.root / "other"
        shutil.copytree(self.sdk, other)
        before = self.snapshot()
        canvas.sync(self.sdk)
        self.assertEqual(before, self.snapshot())
        for content in (b"// version two", b"// version three"):
            (self.repo / self.existing).write_bytes(content)
            (self.repo / self.added).write_bytes(content)
            canvas.sync(self.sdk)
            self.assertEqual((self.sdk / self.existing).read_bytes(), content)
            self.assertEqual((self.sdk / self.added).read_bytes(), content)
            self.assertEqual(canvas.plan(self.sdk), [])
        with self.assertRaises(ValueError):
            canvas.sync(other)
        self.assertEqual((other / self.existing).read_bytes(), before[self.existing])

    def test_recording_first_sync_reports_zero_sdk_changes(self):
        canvas.install(canvas.plan(self.sdk))
        with contextlib.redirect_stdout(io.StringIO()) as captured:
            canvas.sync(self.sdk)
        self.assertIn("Installed 0 SDK files", captured.getvalue())

    def test_sync_preserves_local_deletions_and_reverts(self):
        canvas.sync(self.sdk)
        (self.sdk / self.added).unlink()
        (self.sdk / self.config).write_bytes(self.originals[self.config])
        before = self.snapshot()
        with self.assertRaisesRegex(ValueError, "last sync") as raised:
            canvas.sync(self.sdk)
        self.assertIn(self.added, str(raised.exception))
        self.assertIn(self.config, str(raised.exception))
        self.assertEqual(self.snapshot(), before)

    def test_sync_dry_run_writes_nothing(self):
        before = self.snapshot()
        canvas.sync(self.sdk, dry_run=True)
        self.assertFalse((self.repo / ".local").exists())
        self.assertEqual(self.snapshot(), before)

    def test_sync_refuses_independent_edits_and_missing_originals(self):
        canvas.sync(self.sdk)
        (self.repo / self.existing).write_bytes(b"updated source")
        (self.sdk / self.config).write_bytes(b"local config edit")
        before = self.snapshot()
        with self.assertRaises(ValueError):
            canvas.sync(self.sdk)
        self.assertEqual(self.snapshot(), before)
        (self.sdk / self.config).unlink()
        with self.assertRaises(ValueError):
            canvas.sync(self.sdk)

    def test_sync_rolls_back_if_receipt_cannot_be_saved(self):
        before = self.snapshot()
        replace = canvas.replace_file

        def fail_receipt(path, data):
            if path.parent == self.repo / ".local":
                raise OSError("receipt failed")
            replace(path, data)

        with patch.object(canvas, "replace_file", fail_receipt):
            with self.assertRaisesRegex(OSError, "receipt failed"):
                canvas.sync(self.sdk)
        self.assertEqual(self.snapshot(), before)
        self.assertFalse(list((self.repo / ".local").glob("*.json")))

    def test_sync_rejects_checkout_as_target(self):
        with self.assertRaises(ValueError):
            canvas.sync(self.repo)

    def test_existing_local_file_blocks_every_change(self):
        (self.sdk / self.added).write_bytes(b"personal changes")
        before = self.snapshot()
        with self.assertRaisesRegex(ValueError, "conflicts"):
            canvas.install(canvas.plan(self.sdk))
        self.assertEqual(self.snapshot(), before)

    def test_missing_source(self):
        (self.sdk / self.config).unlink()
        with self.assertRaisesRegex(ValueError, "Missing"):
            canvas.plan(self.sdk)

    def test_change_during_install_rolls_back(self):
        plan = canvas.plan(self.sdk)
        (self.sdk / self.added).write_bytes(b"concurrent edit")
        before = self.snapshot()
        with self.assertRaisesRegex(ValueError, "Changed after check"):
            canvas.install(plan)
        self.assertEqual(self.snapshot(), before)

    def test_path_escape_rejected(self):
        for name in ("Development/Src/../../outside.uc", "Binaries/Win64/UDK.exe",
                     "C:/sandbox/x.uc", "Development/Src/Class.uc:stream.uc"):
            self.manifest.write_text(json.dumps({name: None}), encoding="utf-8")
            with self.assertRaisesRegex(ValueError, "Unexpected"):
                canvas.plan(self.sdk)

    def test_reproducible_zip(self):
        (self.repo / "unrelated").write_bytes(b"unexpected")
        first, second = self.root / "first.zip", self.root / "second.zip"
        canvas.bundle(first)
        canvas.bundle(second)
        self.assertEqual(first.read_bytes(), second.read_bytes())
        with self.assertRaises(FileExistsError):
            canvas.bundle(first)
        with zipfile.ZipFile(first) as archive:
            self.assertEqual({p: canvas.normalized(archive.read(p))
                              for p in archive.namelist()}, self.overlay)

    @unittest.skipUnless(shutil.which("git"), "Git unavailable")
    def test_apply_patch_with_mixed_endings_and_missing_final_newline(self):
        diff = self.root / "delta.patch"
        canvas.patch(diff, canvas.plan(self.sdk, pristine=True))
        subprocess.run(["git", "apply", "--whitespace=nowarn", str(diff)],
                       cwd=self.sdk, check=True)
        self.assertEqual(canvas.plan(self.sdk), [])
        with self.assertRaises(ValueError):
            canvas.plan(self.sdk, pristine=True)


if __name__ == "__main__":
    unittest.main()

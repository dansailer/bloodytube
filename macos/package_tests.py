import contextlib
import io
import json
import pathlib
import plistlib
import shutil
import subprocess
import tempfile
import unittest
from unittest import mock

import bundle_libs
import disk_image
import ffmpeg_build

ROOT = pathlib.Path(__file__).resolve().parent.parent


class PackagingTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.root = pathlib.Path(self.temp.name)
        (self.root / "out").mkdir()
        (self.root / "packages" / "audio").mkdir(parents=True)
        shutil.copyfile(str(ROOT / "packages/audio/package.blood"), str(self.root / "packages/audio/package.blood"))
        self.ffmpeg = self.root / "out" / "ffmpeg"
        (self.ffmpeg / "include" / "libavutil").mkdir(parents=True)
        (self.ffmpeg / "include" / "libavutil" / "avutil.h").write_text("bundled")
        (self.ffmpeg / "lib").mkdir()
        for name in ["avformat", "avcodec", "avutil", "swresample"]:
            lib = self.ffmpeg / "lib" / f"lib{name}.1.dylib"
            lib.write_bytes(b"library")
            (self.ffmpeg / "lib" / f"lib{name}.dylib").symlink_to(lib.name)

    def check_build(self, status):
        manifest = self.root / "packages/audio/package.blood"
        original = manifest.read_bytes()
        target = manifest.parent / "packaged_ffmpeg"

        def compile_app(*args, **kwargs):
            text = manifest.read_text()
            self.assertNotIn("/opt/homebrew", text)
            self.assertIn("-Lpackaged_ffmpeg/lib", text)
            self.assertIn("packaged_ffmpeg/include", text)
            self.assertEqual((target / "include/libavutil/avutil.h").read_text(), "bundled")
            self.assertFalse(any(p.is_symlink() for p in target.rglob("*")))
            self.assertTrue((target / "lib/libavcodec.dylib").is_file())
            return subprocess.CompletedProcess(args, status)

        with mock.patch.object(ffmpeg_build.subprocess, "run", side_effect=compile_app):
            self.assertEqual(ffmpeg_build.build(self.root, self.ffmpeg, "app"), status)
        self.assertEqual(manifest.read_bytes(), original)
        self.assertFalse(target.exists())
        self.assertFalse((self.root / "out/audio-package.blood.backup").exists())

    def test_bundled_build_restores_development_manifest(self):
        self.check_build(0)

    def test_failed_build_restores_development_manifest(self):
        self.check_build(1)

    def attach(self, prefix):
        state = self.root / "out/state.json"
        mount = self.root / "BloodyTube 1"
        mount.mkdir(exist_ok=True)
        data = {"system-entities": [
            {"dev-entry": "/dev/disk8"},
            {"dev-entry": "/dev/disk8s1", "mount-point": str(mount)},
        ]}
        with mock.patch.object(disk_image, "diskutil_prefix", return_value=prefix), \
             mock.patch.object(disk_image, "run", return_value=plistlib.dumps(data)) as run, \
             contextlib.redirect_stdout(io.StringIO()) as out:
            disk_image.attach("out/draft.dmg", str(state))
        self.assertEqual(out.getvalue().strip(), str(mount))
        return run.call_args[0], json.loads(state.read_text())

    def test_diskutil_mounts_and_preserves_spaces(self):
        command, state = self.attach("--")
        self.assertEqual(list(command[:4]), ["diskutil", "image", "attach", "--plist"])
        self.assertEqual(state["device"], "/dev/disk8")

    def test_hdiutil_is_fallback(self):
        command, state = self.attach(None)
        self.assertEqual(list(command[:2]), ["hdiutil", "attach"])
        self.assertFalse(state["diskutil"])

    def test_failed_disk_attachment_does_not_retry_with_another_tool(self):
        error = subprocess.CalledProcessError(1, ["diskutil"])
        with mock.patch.object(disk_image, "diskutil_prefix", return_value="--"), \
             mock.patch.object(disk_image, "run", side_effect=error) as run:
            with self.assertRaises(subprocess.CalledProcessError):
                disk_image.attach("out/draft.dmg", str(self.root / "state"))
        self.assertEqual(run.call_count, 1)

    def test_busy_image_is_force_ejected(self):
        state = {"diskutil": True, "device": "/dev/disk8", "mount": "/Volumes/BloodyTube"}
        results = [subprocess.CompletedProcess([], 1), subprocess.CompletedProcess([], 0)]
        with mock.patch.object(disk_image.subprocess, "run", side_effect=results) as run, \
             mock.patch.object(disk_image.time, "sleep"):
            disk_image.eject(state)
        self.assertEqual(run.call_args[0][0], ["diskutil", "eject", "force", "/dev/disk8"])

    def app(self):
        app = self.root / "BloodyTube.app"
        (app / "Contents/MacOS").mkdir(parents=True)
        (app / "Contents/Frameworks").mkdir()
        return app

    def verify(self, app, entries):
        with mock.patch.object(bundle_libs, "load_paths", return_value=entries), \
             mock.patch.object(bundle_libs, "min_macos", return_value=(15, 0)):
            bundle_libs.verify(app, "bundled")

    def test_bundle_accepts_bundled_and_system_libraries(self):
        app = self.app()
        (app / "Contents/Frameworks/libavutil.61.dylib").write_bytes(b"")
        self.verify(app, [
            ("library", "/usr/lib/libSystem.B.dylib"),
            ("library", "/System/Library/Frameworks/Cocoa.framework/Cocoa"),
            ("library", "@executable_path/../Frameworks/libavutil.61.dylib"),
        ])

    def test_bundle_rejects_external_libraries_and_rpaths(self):
        app = self.app()
        for entry in [
            ("library", "/opt/homebrew/lib/libavutil.61.dylib"),
            ("library", "/usr/local/lib/libavutil.61.dylib"),
            ("rpath", "/opt/homebrew/lib"),
            ("library", "@executable_path/../Frameworks/missing.dylib"),
        ]:
            with self.subTest(entry=entry), contextlib.redirect_stderr(io.StringIO()):
                with self.assertRaises(SystemExit):
                    self.verify(app, [entry])


if __name__ == "__main__":
    unittest.main()

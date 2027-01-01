import pathlib
import shutil
import signal
import subprocess
import sys


def bundled_manifest(original, folder):
    replacements = [
        ('c_flags: ["-I/opt/homebrew/include"]',
         f'include_dirs: ["{folder}/include"]\n            c_flags: []'),
        ('ld_flags: ["-pthread", "-L/opt/homebrew/lib", "-Wl,-rpath,/opt/homebrew/lib"]',
         f'ld_flags: ["-pthread", "-L{folder}/lib"]'),
    ]
    result = original
    for old, new in replacements:
        if result.count(old) != 1:
            sys.exit(f"package-macos: cannot replace {old} in packages/audio/package.blood")
        result = result.replace(old, new)
    return result


def stage(ffmpeg, target):
    target.mkdir()
    shutil.copytree(str(ffmpeg / "include"), str(target / "include"))
    libs = target / "lib"
    libs.mkdir()
    for name in ["avformat", "avcodec", "avutil", "swresample"]:
        found = sorted((ffmpeg / "lib").glob(f"lib{name}*.dylib"))
        if not found:
            sys.exit(f"package-macos: lib{name} is missing from {ffmpeg / 'lib'}")
        for lib in found:
            shutil.copyfile(str(lib), str(libs / lib.name))


def interrupted(signum, frame):
    raise SystemExit(128 + signum)


def build(root, ffmpeg, output):
    package = root / "packages" / "audio"
    manifest = package / "package.blood"
    target = package / "packaged_ffmpeg"
    if target.exists() or target.is_symlink():
        sys.exit(f"package-macos: {target} already exists")
    original = manifest.read_bytes()
    changed = bundled_manifest(original.decode("utf-8"), target.name)
    backup = root / "out" / "audio-package.blood.backup"
    backup.write_bytes(original)
    try:
        stage(ffmpeg, target)
        manifest.write_text(changed, encoding="utf-8")
        return subprocess.run(["blood", "build", "gui.main", "--opt", "3", "-o", output], cwd=str(root)).returncode
    finally:
        manifest.write_bytes(original)
        if target.exists():
            shutil.rmtree(str(target))
        backup.unlink()


def main():
    for sig in (signal.SIGINT, signal.SIGTERM, signal.SIGHUP):
        signal.signal(sig, interrupted)
    root = pathlib.Path(__file__).resolve().parent.parent
    return build(root, pathlib.Path(sys.argv[1]), sys.argv[2])


if __name__ == "__main__":
    sys.exit(main())

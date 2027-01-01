import pathlib
import shutil
import sys

from bundle_libs import links, run


def remove(path):
    if path.is_symlink() or path.is_file():
        path.unlink()
    elif path.is_dir():
        shutil.rmtree(str(path))


def copy_library(lib, target):
    if lib.is_symlink():
        target.symlink_to(lib.readlink())
    else:
        shutil.copyfile(str(lib), str(target))
        target.chmod(0o755)


def rewrite(lib, home):
    identity = run("otool", "-D", str(lib)).splitlines()[1].strip()
    for link in links(lib):
        name = link.split("/")[-1]
        if not name.startswith(("libavformat", "libavcodec", "libavutil", "libswresample")):
            continue
        new = str(home / "lib" / name)
        if link == identity:
            run("install_name_tool", "-id", new, str(lib))
        else:
            run("install_name_tool", "-change", link, new, str(lib))


def install(source, name, folder, home):
    target = home / folder / name
    remove(target)
    target.symlink_to(source)


def setup(root, home):
    original = root / "out" / "ffmpeg"
    fake = root / "out" / "ci-homebrew"
    (fake / "lib").mkdir(parents=True, exist_ok=True)
    shutil.copytree(str(original / "include"), str(fake / "include"))
    for lib in sorted((original / "lib").glob("lib*.dylib")):
        copy_library(lib, fake / "lib" / lib.name)
    for lib in sorted((fake / "lib").glob("lib*.dylib")):
        if not lib.is_symlink():
            rewrite(lib, home)
    for folder, pattern in [("include", "*"), ("lib", "lib*")]:
        for source in sorted((fake / folder).glob(pattern)):
            install(source, source.name, folder, home)
    headers(fake, False)


HEADERS = ["libavcodec/avcodec.h", "libavformat/avformat.h", "libavutil/avutil.h", "libswresample/swresample.h"]
POISON = '#error "packaging compiled against Homebrew FFmpeg headers"\n'


def headers(fake, restore):
    for name in HEADERS:
        path = fake / "include" / name
        text = path.read_text()
        if restore:
            path.write_text(text.replace(POISON, "", 1))
        else:
            path.write_text(POISON + text)


def main():
    root = pathlib.Path(__file__).resolve().parent.parent
    if sys.argv[1:] == ["restore-headers"]:
        headers(root / "out" / "ci-homebrew", True)
    else:
        setup(root, pathlib.Path("/opt/homebrew"))


if __name__ == "__main__":
    main()

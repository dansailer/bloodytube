import pathlib
import re
import shutil
import subprocess
import sys

FRAMEWORKS = "@executable_path/../Frameworks/"
DYLIB_COMMANDS = {
    "LC_ID_DYLIB", "LC_LOAD_DYLIB", "LC_LOAD_WEAK_DYLIB",
    "LC_REEXPORT_DYLIB", "LC_LOAD_UPWARD_DYLIB", "LC_LAZY_LOAD_DYLIB",
}


def run(*args):
    return subprocess.run(args, check=True, capture_output=True, text=True).stdout


def links(path):
    result = []
    for line in run("otool", "-L", str(path)).splitlines()[1:]:
        match = re.match(r"\s*(.+)\s+\(compatibility version .*\)$", line)
        result.append(match.group(1) if match else line.strip())
    return result


def system(link):
    return link.startswith(("/usr/lib/", "/System/"))


def locate(link, source, ours, strict=False):
    if system(link):
        return None
    lib = ours / link.split("/")[-1]
    candidates = (lib,) if strict else (lib, pathlib.Path(link))
    for found in candidates:
        if found.is_absolute() and found.exists():
            return found.resolve()
    sys.exit(f"{source.name} needs {link}, which is not in {ours}")


def min_macos(path):
    found = re.search(r"minos (\d+)\.(\d+)", run("otool", "-l", str(path)))
    return (int(found[1]), int(found[2])) if found else (0, 0)


def drop_rpaths(path):
    for rpath in re.findall(r"cmd LC_RPATH\n.*\n\s+path (.+) \(offset", run("otool", "-l", str(path))):
        run("install_name_tool", "-delete_rpath", rpath, str(path))


def load_paths(path):
    result = []
    command = ""
    for line in run("otool", "-l", str(path)).splitlines():
        line = line.strip()
        if line.startswith("cmd "):
            command = line[4:]
        elif command in DYLIB_COMMANDS and line.startswith("name "):
            result.append(("library", re.sub(r" \(offset \d+\)$", "", line[5:])))
        elif command == "LC_RPATH" and line.startswith("path "):
            result.append(("rpath", re.sub(r" \(offset \d+\)$", "", line[5:])))
    return result


def bundled_path(link, frameworks):
    if not link.startswith(FRAMEWORKS):
        return False
    name = link[len(FRAMEWORKS):]
    return bool(name) and "/" not in name and name not in (".", "..") and (frameworks / name).is_file()


def source_path(link, libs):
    path = pathlib.Path(link)
    if not path.is_absolute() or not path.exists():
        return False
    return path.parent.resolve() == libs.resolve() or link.startswith(str(libs) + "/")


def verify(app, mode, libs=None):
    binary_dir = app / "Contents" / "MacOS"
    frameworks = app / "Contents" / "Frameworks"
    files = [binary_dir / "bloodytube-gui"]
    if mode == "bundled":
        files += [p for p in sorted(binary_dir.iterdir()) if p.name in
                  ("bloodytube-signin", "bloodytube-unlock", "bloodytube-update")]
        files += sorted(frameworks.glob("*.dylib"))
    errors = []
    for path in files:
        for kind, link in load_paths(path):
            if mode == "build" and kind == "rpath":
                continue
            allowed = kind == "library" and (system(link) or (
                bundled_path(link, frameworks) if mode == "bundled" else source_path(link, libs)))
            if not allowed:
                errors.append(f"{path.name}: unexpected {kind} {link}")
        if min_macos(path) > (15, 0):
            errors.append(f"{path.name}: requires a newer macOS than 15.0")
    if errors:
        sys.exit("package-macos: " + "\npackage-macos: ".join(errors))


def main():
    if sys.argv[1] == "--verify":
        verify(pathlib.Path(sys.argv[2]), "bundled")
        return
    if sys.argv[1] == "--verify-build":
        verify(pathlib.Path(sys.argv[2]), "build", pathlib.Path(sys.argv[3]))
        return
    binary, libs, ours = map(pathlib.Path, sys.argv[1:4])
    strict = sys.argv[4:] == ["--strict"]
    libs.mkdir(parents=True, exist_ok=True)
    todo, done, newest = [(binary, binary)], set(), min_macos(binary)
    while todo:
        source, copy = todo.pop()
        for link in links(source):
            lib = locate(link, source, ours, strict)
            if lib is None or lib == source:
                continue
            name = link.split("/")[-1]
            run("install_name_tool", "-change", link, f"{FRAMEWORKS}{name}", str(copy))
            if name in done:
                continue
            done.add(name)
            target = libs / name
            shutil.copy(lib, target)
            target.chmod(0o755)
            run("install_name_tool", "-id", f"{FRAMEWORKS}{name}", str(target))
            newest = max(newest, min_macos(lib))
            todo.append((lib, target))
        drop_rpaths(copy)
    print(f"{newest[0]}.{newest[1]}")


if __name__ == "__main__":
    main()

import json
import pathlib
import plistlib
import re
import subprocess
import sys
import time


def run(*args):
    return subprocess.run(args, check=True, stdout=subprocess.PIPE, stdin=subprocess.DEVNULL).stdout


def diskutil_prefix():
    try:
        p = subprocess.run(["diskutil", "image", "attach", "-help"], stdin=subprocess.DEVNULL,
                           stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)
    except FileNotFoundError:
        return None
    if "diskutil image attach" not in p.stdout or "mountPoint" not in p.stdout:
        return None
    return "--" if "--mountPoint" in p.stdout else "-"


def parse(data):
    try:
        return plistlib.loads(data)
    except Exception:
        return data.decode("utf-8", errors="replace")


def walk(value):
    stack = [value]
    while stack:
        item = stack.pop()
        yield item
        if isinstance(item, dict):
            stack.extend(reversed(list(item.values())))
        elif isinstance(item, list):
            stack.extend(reversed(item))


def unique(values):
    result = []
    for value in values:
        if value not in result:
            result.append(value)
    return result


def mount_points(data):
    keys = {"mount-point", "MountPoint", "mountPoint", "mount_point"}
    return unique(v for item in walk(data) if isinstance(item, dict)
                  for k, v in item.items() if k in keys and isinstance(v, str) and v)


def devices(data):
    found = []
    for item in walk(data):
        if isinstance(item, str):
            found.extend(re.findall(r"(?:/dev/)?\b(disk[0-9]+(?:s[0-9]+)*)\b", item)
                         if re.fullmatch(r"(?:/dev/)?disk[0-9]+(?:s[0-9]+)*", item.strip())
                         or item.startswith("/dev/disk") else [])
    return unique(found)


def optional_plist(*args):
    p = subprocess.run(args, stdin=subprocess.DEVNULL, stdout=subprocess.PIPE, stderr=subprocess.DEVNULL)
    return parse(p.stdout) if p.returncode == 0 else {}


def find_mounts(data, diskutil):
    mounts = mount_points(data)
    if mounts or not diskutil:
        return mounts
    for device in devices(data):
        mounts.extend(mount_points(optional_plist("diskutil", "info", "-plist", device)))
        mounts.extend(mount_points(optional_plist("diskutil", "list", "-plist", device)))
    return unique(mounts)


def whole_disk(data):
    found = devices(data)
    if not found:
        return None
    return "/dev/" + re.match(r"disk[0-9]+", found[0]).group(0)


def eject(state):
    target = state["device"] or state["mount"]
    if state["diskutil"]:
        normal = ["diskutil", "eject", target]
        forced = ["diskutil", "eject", "force", target]
    else:
        normal = ["hdiutil", "detach", "-quiet", target]
        forced = ["hdiutil", "detach", "-quiet", "-force", target]
    if subprocess.run(normal, stdout=subprocess.DEVNULL).returncode == 0:
        return
    time.sleep(3)
    subprocess.run(forced, check=True, stdout=subprocess.DEVNULL)


def attach_command(image, prefix):
    if prefix is None:
        return ["hdiutil", "attach", "-plist", "-readwrite", "-noautoopen", image]
    return ["diskutil", "image", "attach", prefix + "plist", str(pathlib.Path(image).resolve())]


def attach(image, state_file):
    prefix = diskutil_prefix()
    raw = run(*attach_command(image, prefix))
    data = parse(raw)
    mounts = find_mounts(data, prefix is not None)
    device = whole_disk(data) if prefix is not None else None
    state = {"diskutil": prefix is not None, "device": device, "mount": mounts[0] if mounts else None}
    if len(mounts) != 1 or not pathlib.Path(mounts[0]).is_absolute() or not pathlib.Path(mounts[0]).is_dir():
        if state["device"] or state["mount"]:
            eject(state)
        sys.exit("package-macos: could not determine the disk image mount point: " + raw.decode("utf-8", errors="replace"))
    pathlib.Path(state_file).write_text(json.dumps(state))
    print(mounts[0])


def main():
    command, value = sys.argv[1], sys.argv[2]
    if command == "attach":
        attach(value, sys.argv[3])
    elif command == "detach":
        path = pathlib.Path(value)
        eject(json.loads(path.read_text()))
        path.unlink()
    else:
        sys.exit("usage: disk_image.py attach IMAGE STATE | detach STATE")


if __name__ == "__main__":
    main()

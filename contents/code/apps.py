#!/usr/bin/env python3
"""Watt Meter per-app activity collector: prints one JSON snapshot of cumulative
CPU and GPU counters per app. The widget compares two snapshots to see how busy
each app was in between. Run every 15 s, or every 5 s while the popup is open.

CPU time comes from the cgroup systemd puts each app in, so helper processes are
included. GPU time comes from the DRM fdinfo of this user's own processes.
"""
import glob
import json
import os
import re
import time

CG = "/sys/fs/cgroup"
CLK = re.compile(r"^drm-(engine|cycles|total-cycles|engine-capacity)-([\w-]+):\s*(\d+)")


def read(path):
    try:
        with open(path, errors="replace") as f:
            return f.read()
    except OSError:
        return ""


def unescape(s):
    return re.sub(r"\\x([0-9a-fA-F]{2})", lambda m: chr(int(m[1], 16)), s)


def desktop_entry(app_id):
    """(name, icon) from an installed .desktop file, or None."""
    dirs = [os.environ.get("XDG_DATA_HOME") or os.path.expanduser("~/.local/share")]
    dirs += (os.environ.get("XDG_DATA_DIRS") or "/usr/local/share:/usr/share").split(":")
    dirs += [os.path.expanduser("~/.local/share/flatpak/exports/share"), "/var/lib/flatpak/exports/share"]
    for d in dirs:
        text = read(f"{d}/applications/{app_id}.desktop")
        if not text:
            continue
        entry = {}
        section = ""
        for line in text.splitlines():
            if line.startswith("["):
                section = line.strip()
            elif section == "[Desktop Entry]" and "=" in line:
                k, v = line.split("=", 1)
                entry.setdefault(k.strip(), v.strip())
        if entry.get("Name"):
            return entry["Name"], entry.get("Icon", "")
    return None


def app_id(unit):
    """App ID from a systemd unit name: app[-launcher]-ID[@RANDOM].service or -RANDOM.scope."""
    base, _, kind = unit.rpartition(".")
    base = base.split("@", 1)[0] if kind == "service" else re.sub(r"-[0-9a-f]+$", "", base)
    return unescape(base[4:])


def identify(path):
    """(key, name, icon) for a cgroup path. Units of the same app share a key."""
    unit = path.rsplit("/", 1)[-1]
    if "ghostty-surface" in unit:                       # one scope per terminal tab
        unit = "app-com.mitchellh.ghostty.service"
    if "plasmashell" in unit:                           # also when restarted by hand
        return "plasma", "Plasma desktop", "plasma"
    if unit.startswith("app-"):
        full = app_id(unit)
        # The launcher prefix ("gnome-", "flatpak-") is optional, so try with and without.
        for cand in (full, full.split("-", 1)[-1]):
            found = desktop_entry(cand)
            if found:
                return cand, found[0], found[1]
        return full, full.rsplit(".", 1)[-1], ""
    if "/session.slice/plasma-" in path or "/background.slice/plasma-" in path:
        return "plasma", "Plasma desktop", "plasma"
    if "baloo" in unit:
        return "baloo", "File indexing", "baloo"
    name = unescape(re.sub(r"\.(service|scope)$", "", unit)).split("@", 1)[0]
    name = re.sub(r"^dbus-:[\d.]+-", "", name)
    if name.startswith("session-"):
        return "session", "Login session", ""
    return name, name, ""


def unit_path(path):
    """Trim a cgroup path to its innermost .service/.scope, skipping the user manager."""
    parts = path.strip().strip("/").split("/")
    while parts and not parts[-1].endswith((".service", ".scope")):
        parts.pop()
    if not parts or parts[-1].startswith("user@"):
        return None
    return "/" + "/".join(parts)


units = {}


def unit(path):
    return units.setdefault(path, {"cpu": 0, "gpu": {}, "gpuNs": 0})


def cpu_usage(directory):
    m = re.search(r"^usage_usec (\d+)", read(directory + "/cpu.stat"), re.M)
    return int(m[1]) if m else 0


for d, subdirs, _ in os.walk(CG):
    if d.endswith((".service", ".scope")) and not d.rsplit("/", 1)[-1].startswith("user@"):
        unit(d[len(CG):])["cpu"] = cpu_usage(d)
        subdirs.clear()                                 # the unit's counter covers its children

# GPU: one entry per DRM client. A client can be open through several descriptors.
seen = set()
total = {}
uid = os.getuid()
for proc in glob.glob("/proc/[0-9]*"):
    try:
        if os.stat(proc).st_uid != uid:
            continue
        fds = os.listdir(proc + "/fd")
    except OSError:
        continue
    for fd in fds:
        try:
            if not os.readlink(f"{proc}/fd/{fd}").startswith("/dev/dri/"):
                continue
        except OSError:
            continue
        info = read(f"{proc}/fdinfo/{fd}")
        client = re.search(r"^drm-client-id:\s*(\d+)", info, re.M)
        pdev = re.search(r"^drm-pdev:\s*(\S+)", info, re.M)
        ident = (pdev[1] if pdev else "", client[1] if client else (proc, fd))
        if ident in seen:
            continue
        seen.add(ident)
        path = unit_path(read(proc + "/cgroup").partition("::")[2])
        if not path:
            continue
        u = unit(path)
        for line in info.splitlines():
            m = CLK.match(line)
            if not m:
                continue
            kind, value = m[1], int(m[3])
            engine = ident[0] + "/" + m[2]
            if kind == "engine":                        # i915, amdgpu: busy nanoseconds
                u["gpuNs"] += value
            elif kind == "cycles":                      # xe: busy cycles...
                u["gpu"][engine] = u["gpu"].get(engine, 0) + value
            elif kind == "total-cycles":                # ...out of this many elapsed
                total[engine] = max(total.get(engine, 0), value)

apps = {}
for path, u in units.items():
    if not u["cpu"] and not u["gpu"] and not u["gpuNs"]:
        continue
    key, name, icon = identify(path)
    apps.setdefault(key, {"name": name, "icon": icon, "units": {}})["units"][path] = \
        [u["cpu"], u["gpuNs"], {k: v for k, v in u["gpu"].items() if v}]

psys = psys_max = None
for r in glob.glob("/sys/class/powercap/intel-rapl:*"):
    if read(r + "/name").strip() == "psys":
        e = read(r + "/energy_uj").strip()
        if e:
            psys, psys_max = int(e), int(read(r + "/max_energy_range_uj") or 0)
        break

print(json.dumps({"t": time.monotonic() * 1000, "cpu": cpu_usage(CG), "gpuTotal": total,
                  "psys": psys, "psysMax": psys_max, "apps": apps}, separators=(",", ":")))

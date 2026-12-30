"""Local Chrome native-messaging endpoint. Registered only by explicit user action."""
import json
import os
from pathlib import Path
import struct
import sys
import tempfile
import time
import uuid

ORIGIN = "chrome-extension://acbacdcikfggkcclklkpefejmjibagjg/"
ROOT = Path(tempfile.gettempdir()) / "LyricCanvasBrowser"
LEASE = ROOT / "active"


def register():
    import winreg
    name = "app.lyriccanvas.player"
    directory = Path(os.environ["LOCALAPPDATA"]) / "LyricCanvas"
    directory.mkdir(parents=True, exist_ok=True)
    manifest = directory / (name + ".json")
    host = Path(sys.prefix) / "Scripts" / "lyriccanvas-host.exe"
    # The portable runtime can move. Resolve its final path when the user connects Chrome.
    if (Path(sys.prefix)/"lyriccanvas-portable").is_file():
        from pip._vendor.distlib.scripts import ScriptMaker, enquote_executable
        host=directory/"lyriccanvas-host.exe"
        maker=ScriptMaker(None,str(directory))
        maker.variants={""}
        maker.clobber=True
        maker.executable=enquote_executable(str(Path(sys.prefix)/"python.exe"))
        maker.make("lyriccanvas-host = bridge:host")
    if not host.is_file():
        raise FileNotFoundError("请先运行 Start.cmd")
    manifest.write_text(json.dumps(dict(name=name, description="Lyric Canvas",
        type="stdio", path=str(host), allowed_origins=[ORIGIN])), encoding="utf-8")
    with winreg.CreateKey(winreg.HKEY_CURRENT_USER,
            "Software\\Google\\Chrome\\NativeMessagingHosts\\" + name) as key:
        winreg.SetValueEx(key, "", 0, winreg.REG_SZ, str(manifest))


def fresh(path, seconds=4):
    try:
        return abs(time.time()-path.stat().st_mtime) < seconds
    except OSError:
        return False


def valid(s):
    return (isinstance(s, dict) and s.get("site") in ("youtube", "cloud")
            and all(isinstance(s.get(k), str) and len(s[k]) <= 512 for k in ("title","artist","album"))
            and bool(s["title"] and s["artist"]) and isinstance(s.get("cover"), str)
            and isinstance(s.get("playing"), bool)
            and all(type(s.get(k)) in (int, float) for k in ("position","duration"))
            and type(s.get("rate",1)) in (int,float) and 0 <= s.get("rate",1) <= 16
            and 0 < s["duration"] < 86400 and 0 <= s["position"] <= s["duration"]+1)


def atomic(path, data):
    temp = path.with_name(path.name+".writing")
    temp.write_bytes(data)
    temp.replace(path)


def host():
    if sys.argv[1:2] != [ORIGIN]:
        return
    path = ROOT / (uuid.uuid4().hex+".json")
    cmd = path.with_suffix(".cmd.jsonmsg")
    try:
        while header := sys.stdin.buffer.read(4):
            size, = struct.unpack("<I", header)
            if not 0 < size <= 16384:
                break
            data = sys.stdin.buffer.read(size)
            if not valid(json.loads(data)):
                break
            if not fresh(LEASE,6):
                continue
            atomic(path,data)
            if fresh(cmd):
                payload = cmd.read_bytes()
                cmd.unlink(missing_ok=True)
                if len(payload) < 8192:
                    sys.stdout.buffer.write(struct.pack("<I",len(payload))+payload)
                    sys.stdout.buffer.flush()
    finally:
        path.unlink(missing_ok=True)
        cmd.unlink(missing_ok=True)


def browser_states():
    ROOT.mkdir(exist_ok=True)
    LEASE.touch()
    for path in ROOT.glob("*.json"):
        try:
            if not fresh(path):
                path.unlink(missing_ok=True)
                continue
            s = json.loads(path.read_bytes())
            if valid(s):
                if s["playing"]:
                    lag = min(1.5, max(0, time.time()-path.stat().st_mtime))
                    s["position"] = min(s["duration"], s["position"]+lag*s.get("rate",1))
                yield dict(s, path=path)
        except (OSError, ValueError):
            continue


def send(s, action, value):
    path = s["path"]
    if not fresh(path):
        return False
    packet = dict(action=action, value=value, at=time.time()*1000, title=s["title"], artist=s["artist"], album=s["album"])
    atomic(path.with_suffix(".cmd.jsonmsg"), json.dumps(packet).encode())
    return True

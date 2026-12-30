"""Build the portable Windows x64 preview on any host running Python 3.12+."""
import hashlib
import json
from pathlib import Path
import shutil
import subprocess
import sys
import tarfile
import tempfile
from urllib.request import urlretrieve
import zipfile

BASE=Path(__file__).resolve().parent.parent
WORK=BASE/"work"
CACHE=WORK/"winpack"
WHEELS=WORK/"winwheels"
OUTPUT=WORK/"releases"/"LyricCanvas-2.0-preview-windows-x64.zip"
RUNTIME="https://github.com/astral-sh/python-build-standalone/releases/download/20261215/cpython-3.12.16%2B20261215-x86_64-pc-windows-msvc-install_only_stripped.tar.gz"
SHA="51ce1061f62891598a63d3adefd55d4e6381ac82f2d2dbc7fe352511789831da"


def verify(path,digest):
    if hashlib.sha256(path.read_bytes()).hexdigest()!=digest:
        raise ValueError(f"Unexpected SHA-256 for {path}")


def package(root):
    CACHE.mkdir(parents=True,exist_ok=True)
    runtime=CACHE/"runtime.tar.gz"
    if not runtime.exists():
        urlretrieve(RUNTIME,runtime)
    verify(runtime,SHA)
    with tarfile.open(runtime) as archive:
        archive.extractall(root,filter="data")
    py=root/"python"
    (py/"lyriccanvas-portable").touch()
    site=py/"Lib/site-packages"
    wheels=json.loads((BASE/"Windows/wheels.json").read_text())
    for name,digest in wheels.items():
        path=WHEELS/name
        if not path.exists():
            project,version,*_=name.split("-")
            subprocess.run([sys.executable,"-m","pip","download","--no-deps","--only-binary=:all:",
                "--python-version","312","--platform","win_amd64","--implementation","cp","--abi","cp312",
                "-d",str(WHEELS),project+"=="+version],check=True)
        verify(path,digest)
        with zipfile.ZipFile(path) as wheel:
            wheel.extractall(site)
    shutil.copy2(BASE/"Windows/bridge.py",site)
    for name in ("app.py","bridge.py","playback.py","styles.json"):
        (root/"Windows").mkdir(exist_ok=True)
        shutil.copy2(BASE/"Windows"/name,root/"Windows")
    for name in ("Browser","Resources/Fonts"):
        shutil.copytree(BASE/name,root/name,ignore=shutil.ignore_patterns(".DS_Store","__pycache__"))
    for name in ["LICENSE","Windows/INSTALL.txt"]:
        shutil.copy2(BASE/name,root)
    (root/"Start.cmd").write_text(r'''@echo off
setlocal
cd /d "%~dp0"
set "TCL_LIBRARY=%CD%\python\tcl\tcl8.6"
set "TK_LIBRARY=%CD%\python\tcl\tk8.6"
set "PYTHONNOUSERSITE=1"
set "PYTHONHOME="
set "PYTHONPATH="
"python\python.exe" -E -s "Windows\app.py"
if errorlevel 1 pause
''',encoding="ascii",newline="\r\n")
    OUTPUT.parent.mkdir(exist_ok=True)
    with zipfile.ZipFile(OUTPUT,"w",zipfile.ZIP_DEFLATED) as archive:
        for path in sorted(root.rglob("*")):
            if path.is_file() and "__pycache__" not in path.parts:
                archive.write(path,"LyricCanvas/"+path.relative_to(root).as_posix())
    with zipfile.ZipFile(OUTPUT) as archive:
        bad=archive.testzip()
        if bad: raise ValueError(bad)
    OUTPUT.with_suffix(".zip.sha256").write_text(hashlib.sha256(OUTPUT.read_bytes()).hexdigest()+"  "+OUTPUT.name+"\n")
    print(OUTPUT)


if __name__=="__main__":
    WORK.mkdir(exist_ok=True)
    with tempfile.TemporaryDirectory(dir=WORK) as tmp:
        package(Path(tmp))

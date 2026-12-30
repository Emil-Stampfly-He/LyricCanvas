import asyncio
import io
from types import SimpleNamespace
from datetime import timedelta, datetime, timezone
import json
from pathlib import Path
import os
import struct
import subprocess
import sys
import tempfile
import time
from unittest import mock
import unittest
sys.path.insert(0,str(Path(__file__).resolve().parents[1]/"Windows"))
import playback as pb
import bridge

STATE=dict(site="youtube",title="Test",artist="The Weeknd",album="Starboy",duration=200,position=45,playing=True,cover="")

def frame(state):
    payload=json.dumps(state).encode()
    return struct.pack("<I",len(payload))+payload

class Tests(unittest.TestCase):
    def test_select(self):
        other=dict(STATE,site="cloud",playing=False)
        self.assertEqual(pb.choose([other,STATE],"auto",pb.key(other)),STATE)
        self.assertEqual(pb.choose([other,STATE],"cloud",None),other)
        self.assertEqual(pb.choose([dict(other,playing=True),STATE],"auto",pb.key(other))["site"],"cloud")
        self.assertIsNone(pb.choose([STATE],"music",None))
        self.assertEqual(pb.site_name("cloudmusic.exe"),"netease")
        self.assertIsNone(pb.site_name("chrome.exe"))

    def test_lrc(self):
        lines=pb.parse("[offset:+100]\n[00:02][00:04.05]Test\n[00:02]示例")
        self.assertEqual(lines,[(2.1,"Test  /  示例"),(4.15,"Test")])
        self.assertEqual([pb.index(lines,t) for t in (1,2.1,4.15) ],[-1,0,1])

    def test_styles(self):
        self.assertEqual(len(pb.STYLES),41)
        self.assertEqual(pb.style(STATE)["family"],"Canvas Solar")
        for row in pb.STYLES:
            self.assertEqual(pb.style(row),row)

    def test_frames(self):
        self.assertFalse(bridge.valid(dict(STATE,site="spotify")))
        self.assertFalse(bridge.valid(dict(STATE,position=-1)))
        self.assertTrue(bridge.valid(STATE))
        with tempfile.TemporaryDirectory() as tmp:
            root=Path(tmp)
            with mock.patch.multiple(bridge,ROOT=root,LEASE=root/"active"):
                self.assertFalse(list(bridge.browser_states()))
                path=root/"tab.json"
                bridge.atomic(path,json.dumps(STATE).encode())
                s=next(bridge.browser_states())
                self.assertTrue(bridge.send(s,"seek",40))
                self.assertEqual(json.loads(path.with_suffix(".cmd.jsonmsg").read_bytes())["value"],40)
                os.utime(path,(1,1))
                self.assertFalse(list(bridge.browser_states()))

    def test_windows_host(self):
        with tempfile.TemporaryDirectory() as tmp:
            root=Path(tmp)
            token="abc"
            cmd=dict(action="toggle",at=time.time()*1000,title="Test",artist=STATE["artist"],album=STATE["album"])
            (root/"abc.cmd.jsonmsg").write_bytes(json.dumps(cmd).encode())
            (root/"active").touch()
            out=io.BytesIO()
            with mock.patch.multiple(bridge,ROOT=root,LEASE=root/"active"), mock.patch.object(
                    bridge.uuid,"uuid4",return_value=SimpleNamespace(hex=token)), mock.patch.multiple(
                    sys,argv=["host",bridge.ORIGIN],stdin=SimpleNamespace(buffer=io.BytesIO(frame(STATE))),
                    stdout=SimpleNamespace(buffer=out)):
                bridge.host()
            self.assertEqual(out.getvalue(),frame(cmd))
            self.assertFalse(list(root.glob("*.json")))

    def test_windows_timeline(self):
        timeline=SimpleNamespace(position=timedelta(seconds=10),
            last_updated_time=datetime.fromtimestamp(100,timezone.utc))
        with mock.patch.object(pb.time,"time",return_value=103):
            info=SimpleNamespace(playback_rate=1.5)
            self.assertEqual(pb.position(timeline,info,True,60),14.5)
            self.assertEqual(pb.position(timeline,info,False,60),10)
        session=SimpleNamespace(try_change_playback_position_async=mock.AsyncMock(return_value=True))
        self.assertTrue(asyncio.run(pb.command(dict(session=session),"seek",2.5)))
        session.try_change_playback_position_async.assert_awaited_once_with(25000000)

    @unittest.skipUnless(sys.platform=="darwin","Swift binary required")
    def test_swift_host(self):
        folder=Path(subprocess.check_output(["getconf","DARWIN_USER_TEMP_DIR"],text=True).strip())/"LyricCanvasBrowser"
        folder.mkdir(exist_ok=True,mode=0o700)
        if not (folder/"active").exists(): self.addCleanup((folder/"active").unlink,missing_ok=True)
        (folder/"active").touch()
        before=set(folder.glob("*.json"))
        binpath="work/Lyric Canvas.app/Contents/MacOS/LyricCanvas"
        with subprocess.Popen([binpath,bridge.ORIGIN],
                              stdin=subprocess.PIPE,stdout=subprocess.PIPE) as proc:
            try:
                proc.stdin.write(frame(STATE));proc.stdin.flush()
                for _ in range(80):
                    files=[p for p in set(folder.glob("*.json"))-before if p.read_bytes()==frame(STATE)[4:]]
                    if files: break
                    time.sleep(.04)
                self.assertTrue(files)
                self.assertEqual(json.loads(files[0].read_bytes()),STATE)
                cmd=dict(action="seek",value=10)
                files[0].with_suffix(".json.cmd").write_text(json.dumps(cmd))
                out,_=proc.communicate(frame(STATE),timeout=5)
                self.assertEqual(out,frame(cmd))
                self.assertFalse(files[0].exists())
            finally:
                if proc.poll() is None: proc.kill()

if __name__=="__main__":
    unittest.main()

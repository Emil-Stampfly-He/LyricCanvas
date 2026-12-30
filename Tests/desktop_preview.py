"""Exercise the Windows client's portable UI code without live players or network."""
from pathlib import Path
import tempfile
import sys
import tkinter as tk
from unittest.mock import patch

sys.path.insert(0,str(Path(__file__).resolve().parents[1]/"Windows"))
import app

with tempfile.TemporaryDirectory() as home, patch.object(app,"task",lambda *_:None):
    app.HOME=Path(home)
    root=tk.Tk()
    ui=app.Canvas(root)
    ui.select("demo")
    root.update()
    ui.command("seek", 10)
    ui.tick()
    root.update()
    assert ui.list.curselection()==(2,)
    height=ui.overlay.winfo_height()
    ui.scale.set(95)
    ui.opacity.set(40)
    ui.update_bar()
    ui.tick()
    root.update()
    assert ui.overlay.winfo_height()>height
    assert abs(ui.overlay.attributes("-alpha")-.4)<.02
    ui.select("auto")
    s=dict(site="youtube",title="Test",artist="The Weeknd",album="Starboy",playing=False,
           position=3,duration=180,cover="")
    (app.HOME/(app.pb.key(s)+".lrc")).write_text("[00:01]Test\n[00:02]Line two")
    ui.state(s,"")
    ui.tick()
    assert ui.list.curselection()==(1,)
    assert ui.look["family"]=="Canvas Solar"
    past=ui.token
    ui.state(dict(s,site="cloud",title="Other"),"")
    ui.events.put(("lines",(past,[(0,"stale")])))
    ui.tick()
    assert ui.lines==[]
    ui.state(None,"")
    assert ui.overlay.state()=="withdrawn"
    ui.close()
    print("Desktop demo, seek, size, opacity, LRC, album preset and stale response checks passed")

import asyncio
import ctypes
import io
import json
import os
from pathlib import Path
import queue
import sys
import threading
import time
import tkinter as tk
from tkinter import filedialog, messagebox, ttk
from urllib.parse import urlsplit
from urllib.request import urlopen

import bridge
import playback as pb

BASE=Path(__file__).resolve().parent.parent
HOME=Path(os.getenv("LOCALAPPDATA",str(BASE/"work"))) / "LyricCanvas"
BG="#17151d"
MUTED="#c1bbc9"
WHITE="#fff9f1"
ACCENT="#f7c48c"
FONT="Microsoft YaHei UI"
DEMO=dict(site="demo",title="Canvas",artist="Lyric Canvas",album="Preview",playing=True,
          duration=18,position=0,cover="")
SAMPLE=[(0,"让歌词停在桌面上"),(4,"Drag the line to move it"),(9,"试试调整大小与透明度"),(14,"Lyric Canvas")]


def task(fn,*args):
    threading.Thread(target=fn,args=args,daemon=True).start()


def image_from_web(url,events,identity):
    try:
        u=urlsplit(url)
        if u.scheme!="https" or not (u.hostname or "").endswith((".ytimg.com",".googleusercontent.com",".ggpht.com",".music.126.net")):
            return
        with urlopen(url,timeout=5) as r:
            data=r.read(8000001)
        if len(data)<=8000000: events.put(("art",(identity,data)))
    except (OSError,ValueError):
        pass


class Canvas:
    def __init__(self,root):
        self.root=root
        HOME.mkdir(parents=True,exist_ok=True)
        try:
            self.prefs=json.loads((HOME/"settings.json").read_text(encoding="utf-8"))
        except (ValueError,OSError):
            self.prefs={}
        self.events=queue.Queue()
        self.actions=queue.Queue()
        self.track=None
        self.lines=[]
        self.identity=None
        self.token=0
        self.paint_key=None
        self.anchor=0
        self.stamp=time.monotonic()
        self.selected=self.prefs.get("source","auto")
        self.online=tk.BooleanVar(value=self.prefs.get("online",False))
        self.show=tk.BooleanVar(value=self.prefs.get("show",True))
        self.lock=tk.BooleanVar(value=self.prefs.get("lock",False))
        self.scale=tk.IntVar(value=self.prefs.get("scale",55))
        self.opacity=tk.IntVar(value=self.prefs.get("opacity",62))
        root.title("Lyric Canvas  ·  Windows Preview")
        root.geometry("790x510")
        root.minsize(740,480)
        root.configure(bg=BG)
        root.option_add("*Font",(FONT,10))
        def row():
            f=tk.Frame(root,bg=BG)
            f.pack(fill="x",padx=24,pady=8)
            return f
        def label(p,value="",size=10,color=MUTED,**options):
            w=tk.Label(p,text=value,bg=BG,fg=color,font=(FONT,size),**options)
            w.pack(side="left",padx=5)
            return w
        def button(p,value,fn):
            b=tk.Button(p,text=value,command=fn,relief="flat",bg="#352f40",fg=WHITE,
                        activebackground="#4c4359",activeforeground=WHITE,padx=12,pady=4)
            b.pack(side="left",padx=4)
            return b
        def check(p,value,var,fn):
            b=tk.Checkbutton(p,text=value,variable=var,command=fn,fg=WHITE,bg=BG,
                             activebackground=BG,activeforeground=WHITE,selectcolor="#352f40")
            b.pack(side="left",padx=5)
        top=row()
        label(top,"Lyric Canvas",16,WHITE)
        self.source=ttk.Combobox(top,state="readonly",values=list(pb.SITES.values()),width=22)
        self.source.current(list(pb.SITES).index(self.selected))
        self.source.pack(side="left",padx=12)
        self.source.bind("<<ComboboxSelected>>",lambda e:self.select(list(pb.SITES)[self.source.current()]))
        button(top,"连接 Chrome",self.install)
        button(top,"导入 LRC",self.load_file)
        check(top,"联网找词",self.online,self.lyrics)
        self.status=label(row(),"等待播放器",10,ACCENT,anchor="w")
        mid=tk.Frame(root,bg="#241f2c")
        mid.pack(fill="both",expand=True,padx=24,pady=6)
        left=tk.Frame(mid,bg="#241f2c",width=214)
        left.pack(side="left",fill="y")
        left.pack_propagate(False)
        self.art=tk.Label(left,text="♫",font=("Segoe UI",45),bg="#241f2c",fg=ACCENT)
        self.art.pack(pady=(16,5))
        self.info=tk.Label(left,text="",wraplength=195,bg="#241f2c",fg=WHITE)
        self.info.pack()
        self.list=tk.Listbox(mid,selectmode="single",bg=BG,fg=MUTED,relief="flat",
            selectbackground="#352f40",selectforeground=WHITE,highlightthickness=0,activestyle="none",font=(FONT,13))
        self.list.pack(side="left",fill="both",expand=True,padx=2,pady=2)
        self.list.bind("<ButtonRelease-1>",self.seek_line)
        transport=row()
        button(transport,"上一首",lambda:self.command("prev"))
        self.play=button(transport,"播放",lambda:self.command("toggle"))
        button(transport,"下一首",lambda:self.command("next"))
        self.progress=ttk.Progressbar(transport)
        self.progress.pack(side="left",fill="x",expand=True,padx=10)
        self.progress.bind("<Button-1>",lambda e:self.command("seek",self.track["duration"]*e.x/self.progress.winfo_width()) if self.track else None)
        self.time=label(transport,"0:00 / 0:00")
        bar=row()
        check(bar,"悬浮歌词",self.show,self.update_bar)
        check(bar,"锁定穿透",self.lock,self.update_bar)
        for name,v,minimum in (("整体大小",self.scale,30),("不透明度",self.opacity,15)):
            label(bar,name)
            tk.Scale(bar,from_=minimum,to=100,variable=v,length=139,bg=BG,fg=WHITE,troughcolor="#51475d",
                     highlightthickness=0,orient="horizontal",command=lambda _:self.update_bar()).pack(side="left")
        self.overlay=tk.Toplevel(root)
        self.overlay.withdraw()
        self.overlay.overrideredirect(True)
        self.overlay.attributes("-topmost",True)
        self.overlay.configure(bg="#161320")
        self.strip=tk.Canvas(self.overlay,bg="#161320",highlightthickness=0)
        self.strip.pack(fill="both",expand=True)
        self.strip.bind("<ButtonPress-1>",lambda e:setattr(self,"drag",(e.x,e.y)))
        self.strip.bind("<B1-Motion>",self.move)
        self.xy=self.prefs.get("xy",[50,60])
        if not (0<=self.xy[0]<root.winfo_screenwidth()-80 and 0<=self.xy[1]<root.winfo_screenheight()-50):
            self.xy=[50,60]
        self.photo=None
        root.protocol("WM_DELETE_WINDOW",self.close)
        root.bind("<space>",lambda e:self.command("toggle"))
        self.select(self.selected)
        if sys.platform=="win32":
            task(self.run_monitor)
        self.tick()

    def run_monitor(self):
        try:
            from winrt.runtime import init_apartment, ApartmentType
            init_apartment(ApartmentType.MULTI_THREADED)
        except (ImportError,OSError,RuntimeError):
            pass
        try:
            asyncio.run(pb.monitor(self.actions,self.events))
        except Exception as error:
            self.events.put(("warning","播放服务异常 · "+str(error)))

    def install(self):
        try:
            bridge.register()
            os.startfile(BASE/"Browser")
            messagebox.showinfo("Chrome","请在 chrome://extensions 开启开发者模式，加载已解压的 Browser 文件夹，并刷新音乐网页。")
        except Exception as e:
            messagebox.showerror("Chrome",str(e))

    def close(self):
        prefs=dict(source=self.selected,scale=self.scale.get(),opacity=self.opacity.get(),
                   lock=self.lock.get(),show=self.show.get(),online=self.online.get(),xy=self.xy)
        (HOME/"settings.json").write_text(json.dumps(prefs),encoding="utf-8")
        self.root.destroy()

    def select(self,site):
        self.selected=site
        self.actions.put(("select",site,None))
        self.state(DEMO.copy() if site=="demo" else None,"")

    def state(self,s,issue):
        self.track=s
        self.stamp=time.monotonic()
        self.anchor=s["position"] if s else 0
        self.play.configure(text="暂停" if s and s["playing"] else "播放")
        ident=pb.key(s) if s else ""
        if ident==self.identity:
            if not s and issue: self.status.configure(text=issue)
            return
        self.identity=ident
        self.photo=None
        self.art.configure(text="♫",image="")
        self.info.configure(text=(s["title"]+"\n"+s["artist"]+"\n"+s["album"]) if s else "尚未连接")
        self.look=pb.style(s) if s else {}
        self.lyrics()
        if not s:
            self.status.configure(text=issue or "等待播放  ·  在播放器中开始一首歌，或选择无声演示")
        elif s["cover"]:
            task(image_from_web,s["cover"],self.events,ident)
        self.update_bar()

    def set_lines(self,lines,notice):
        self.lines=lines
        self.list.delete(0,"end")
        if self.track:
            face=self.look["family"]
            self.list.configure(font=(pb.FACES.get(face,face),15), selectforeground=self.look["color"])
        for _,text in lines: self.list.insert("end","   "+text)
        self.status.configure(text=(pb.SITES[self.track["site"]]+"    /    " if self.track else "")+notice)
        self.paint_key=None

    def lyrics(self):
        self.token+=1
        if not self.track: return self.set_lines([],"等待播放")
        if self.selected=="demo": return self.set_lines(SAMPLE,"调整大小与透明度，拖动歌词条改变位置")
        path=HOME/(self.identity+".lrc")
        if path.exists(): return self.set_lines(pb.parse(path.read_text(encoding="utf-8")),"本地 LRC")
        if not self.online.get(): return self.set_lines([],"请导入 LRC，或开启联网找词")
        self.set_lines([],"正在查询 LRCLIB…")
        def lookup(token,s):
            try: lines=pb.lookup(s)
            except Exception: lines=[]
            self.events.put(("lines",(token,lines)))
        task(lookup,self.token,self.track)

    def load_file(self):
        if not self.track or self.selected=="demo":
            return messagebox.showinfo("导入","请先连接播放器并播放歌曲。")
        ident=self.identity
        path=filedialog.askopenfilename(filetypes=[("LRC","*.lrc"),("Text","*.txt")])
        if not path or ident!=self.identity: return
        try:
            data=Path(path).read_bytes()
            raw=data.decode("utf-16" if data.startswith((b"\xff\xfe",b"\xfe\xff")) else "utf-8-sig")
            if not pb.parse(raw): raise ValueError("文件没有可识别的时间戳")
            (HOME/(ident+".lrc")).write_text(raw,encoding="utf-8")
            self.lyrics()
        except (ValueError,OSError) as e:
            messagebox.showerror("无法导入",str(e))

    def seek_line(self,event):
        if self.lines: self.command("seek",self.lines[self.list.nearest(event.y)][0])

    def command(self,action,value=0):
        if not self.track: return
        if self.selected!="demo":
            self.actions.put((action,max(0,value),self.identity))
            return
        self.anchor=self.elapsed() if action=="toggle" else value
        self.stamp=time.monotonic()
        if action=="toggle": self.track["playing"]=not self.track["playing"]
        self.play.configure(text="暂停" if self.track["playing"] else "播放")

    def elapsed(self):
        pos=self.anchor+((time.monotonic()-self.stamp)*self.track.get("rate",1) if self.track["playing"] else 0)
        return pos%18 if self.selected=="demo" else min(pos,self.track["duration"])

    def move(self,e):
        if not self.lock.get():
            self.xy=[max(0,e.x_root-self.drag[0]),max(0,e.y_root-self.drag[1])]
            self.overlay.geometry("+%d+%d"%tuple(self.xy))

    def update_bar(self):
        self.paint_key=None
        if not self.track or not self.show.get():
            self.overlay.withdraw()
            return
        self.overlay.attributes("-alpha",self.opacity.get()/100)
        self.overlay.deiconify()
        self.overlay.update_idletasks()
        if sys.platform=="win32":
            u=ctypes.windll.user32
            hwnd=ctypes.c_void_p(int(self.overlay.wm_frame(),16))
            style=u.GetWindowLongW(hwnd,-20) | 0x80000
            u.SetWindowLongW(hwnd,-20,(style|0x20) if self.lock.get() else (style & ~0x20))

    def draw(self,i):
        if self.paint_key==i: return
        self.paint_key=i
        self.list.selection_clear(0,"end")
        if i>=0:
            self.list.selection_set(i)
            self.list.see(i)
        s=self.track
        line=(self.lines[i][1] if i>=0 else "") or s["title"]
        face=self.look
        if face["case"]=="大写": line=line.upper()
        if face["case"]=="小写": line=line.lower()
        family=pb.FACES.get(face["family"],face["family"])
        scale=self.scale.get()/100
        h=int(128*scale)
        limit=int(self.root.winfo_screenwidth()*.95)
        canvas=self.strip
        canvas.delete("all")
        offset=h if self.photo else int(20*scale)
        if self.photo:
            from PIL import ImageTk
            self.thumb=ImageTk.PhotoImage(self.original.resize((int(.8*h),int(.8*h))))
            canvas.create_image(h/2,h/2,image=self.thumb)
        small=(FONT,-max(10,int(17*scale)))
        meta=canvas.create_text(offset,h*.19,text=(s["artist"]+"   ·   "+s["title"])[:55],anchor="w",font=small,fill=MUTED)
        item=canvas.create_text(offset,h*.61,text=line,anchor="w",fill=face["color"])
        size=int(58*scale)
        weight="bold" if "Bold" in face["font"] else "normal"
        while True:
            canvas.itemconfigure(item,font=(family,-size,weight))
            if canvas.bbox(item)[2]<limit-18 or size<=12: break
            size-=2
        w=min(limit,max(canvas.bbox(item)[2],canvas.bbox(meta)[2])+int(26*scale))
        x,y=self.xy
        self.overlay.geometry(f"{w}x{h}+{min(x,self.root.winfo_screenwidth()-w)}+{min(y,self.root.winfo_screenheight()-h)}")

    def tick(self):
        while not self.events.empty():
            kind,value=self.events.get()
            if kind=="state" and value[0]==self.selected: self.state(*value[1:])
            elif kind=="warning": self.status.configure(text=value)
            elif kind=="lines" and value[0]==self.token:
                self.set_lines(value[1],"LRCLIB" if value[1] else "没有匹配的同步歌词，请导入 LRC")
            elif kind=="art" and value[0]==self.identity:
                try:
                    from PIL import Image,ImageOps,ImageTk
                    im=Image.open(io.BytesIO(value[1]))
                    if im.width*im.height>20_000_000: continue
                    self.original=ImageOps.fit(im.convert("RGB"),(160,160))
                    self.photo=ImageTk.PhotoImage(self.original.resize((122,122)))
                    self.art.configure(image=self.photo,text="")
                    self.paint_key=None
                except (ValueError,OSError,ImportError,tk.TclError):
                    pass
        if self.track:
            pos=self.elapsed()
            duration=self.track["duration"]
            self.progress.configure(value=100*pos/duration)
            def fmt(x): return "%d:%02d"%divmod(int(x),60)
            self.time.configure(text=fmt(pos)+" / "+fmt(duration))
            self.draw(pb.index(self.lines,pos))
        self.root.after(90,self.tick)


if __name__=="__main__":
    if sys.platform=="win32":
        ctypes.windll.user32.SetProcessDPIAware()
        for path in (BASE/"Resources"/"Fonts").glob("*.ttf"):
            ctypes.windll.gdi32.AddFontResourceExW(str(path),16,None)
    root=tk.Tk()
    Canvas(root)
    root.mainloop()

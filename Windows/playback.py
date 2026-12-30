import asyncio
import bisect
import hashlib
import json
import re
import time
import unicodedata
from pathlib import Path
from urllib.parse import urlencode
from urllib.request import Request, urlopen
import bridge

SITES = {"auto":"自动识别", "spotify":"Spotify", "music":"Apple Music", "youtube":"YouTube Music",
         "netease":"网易云音乐 · 客户端", "cloud":"网易云音乐 · 网页", "demo":"无声演示"}
STYLES = json.loads(Path(__file__).with_name("styles.json").read_text(encoding="utf-8"))
FACES = {"Avenir Next":"Segoe UI", "Palatino":"Palatino Linotype", "American Typewriter":"Courier New",
         "Baskerville":"Georgia", "Helvetica Neue":"Arial", "Didot":"Times New Roman",
         "Bodoni 72":"Georgia", "Snell Roundhand":"MonteCarlo", "Futura":"Century Gothic"}


def normalized(s):
    return ''.join(c for c in unicodedata.normalize("NFKD",s.casefold()) if c.isalnum())


def style(s):
    album, artist = normalized(s["album"]), normalized(s["artist"])
    matches = [row for row in STYLES if normalized(row["artist"]) in artist and
               album.startswith(normalized(row["album"]))]
    return max(matches,key=lambda m:len(m["album"]),default={
        "family":"Segoe UI","font":"Segoe UI","case":"原样","color":"#ffdbb6"})


def key(s):
    return hashlib.sha256(json.dumps([s[k] for k in ("site","title","artist","album")]).encode()).hexdigest()


def parse(raw):
    offset = re.search(r"\[offset:\s*([+-]?\d+)\]",raw,re.I)
    shift = int(offset[1])/1000 if offset else 0
    stamps = re.compile(r"\[(\d+):(\d{1,2}(?:[.:]\d+)?)\]")
    rows = {}
    for line in raw.splitlines():
        words = re.sub(r"<\d+:\d+(?:\.\d+)?>","",stamps.sub("",line)).strip()
        for minute,second in stamps.findall(line):
            at = round(int(minute)*60 + float(second.replace(':','.')) + shift,3)
            group = rows.setdefault(at,[])
            if words and words not in group:
                group.append(words)
    return sorted((at,'  /  '.join(group)) for at,group in rows.items())


def index(lines,t):
    return bisect.bisect_right(lines,t,key=lambda row: row[0])-1


def lookup(s):
    params = dict(track_name=s["title"],artist_name=s["artist"],duration=round(s["duration"]))
    if s["album"]:
        params["album_name"]=s["album"]
    for action in ("get","search"):
        query = params if action=="get" else dict(track_name=s["title"],artist_name=s["artist"])
        req=Request("https://lrclib.net/api/"+action+"?"+urlencode(query),
                    headers={"User-Agent":"LyricCanvas/2.0 (github.com/Emil-Stampfly-He/LyricCanvas)"})
        try:
            with urlopen(req,timeout=7) as response:
                results=json.loads(response.read(2_000_000))
        except (OSError,ValueError):
            continue
        for item in results if isinstance(results,list) else [results]:
            if (item.get("syncedLyrics") and normalized(item["trackName"])==normalized(s["title"])
                and normalized(item["artistName"])==normalized(s["artist"])
                and abs(item["duration"]-s["duration"])<=4):
                return parse(item["syncedLyrics"])
    return []


def choose(states,selected,current):
    items=[s for s in states if selected in ("auto",s["site"])]
    return max(items,key=lambda s:(s["playing"],key(s)==current),default=None)


def site_name(app):
    app=app.casefold()
    if "spotify" in app: return "spotify"
    if "applemusic" in app or "itunes" in app: return "music"
    if any(x in app for x in ("netease","cloudmusic","163music")): return "netease"


def position(timeline,info,playing,duration):
    pos=timeline.position.total_seconds()
    if playing:
        elapsed=time.time()-timeline.last_updated_time.timestamp()
        if 0<elapsed<duration:
            pos+=elapsed*(info.playback_rate or 1)
    return min(duration,max(0,pos))


async def native(session,site):
    from winrt.windows.media.control import GlobalSystemMediaTransportControlsSessionPlaybackStatus as Status
    info=session.get_playback_info()
    timeline=session.get_timeline_properties()
    if not info or not timeline or info.playback_status not in (Status.PLAYING,Status.PAUSED):
        return
    data=await session.try_get_media_properties_async()
    if not data or not data.title: return
    playing=info.playback_status==Status.PLAYING
    duration=timeline.end_time.total_seconds()
    if not 0<duration<86400: return
    return dict(site=site,playing=playing,title=data.title,artist=data.artist or data.album_artist or "",
                album=data.album_title or "",duration=duration,position=position(timeline,info,playing,duration),
                session=session,thumb=data.thumbnail,cover="",rate=info.playback_rate or 1)


async def artwork(thumb):
    from winrt.windows.storage.streams import DataReader
    stream=await thumb.open_read_async()
    if not 0<stream.size<=8000000: return
    reader=DataReader(stream.get_input_stream_at(0))
    data=bytearray(await reader.load_async(stream.size))
    reader.read_bytes(data)
    return data


async def command(s,action,value):
    if "path" in s:
        return bridge.send(s,action,value)
    session=s["session"]
    if action=="seek":
        return await session.try_change_playback_position_async(int(value*10_000_000))
    fn={"toggle":session.try_toggle_play_pause_async,"prev":session.try_skip_previous_async,
        "next":session.try_skip_next_async}[action]
    return await fn()


async def monitor(inbox,events):
    manager=None
    selected="auto"
    current=None
    while True:
        while not inbox.empty():
            action,value,target=inbox.get()
            if action=="select":
                selected=value
                current=None
            elif current and target==key(current):
                try:
                    if not await asyncio.wait_for(command(current,action,value),2):
                        events.put(("warning","播放器未接受此操作"))
                except Exception:
                    events.put(("warning","当前播放器不支持此操作"))
        if selected=="demo":
            await asyncio.sleep(.15)
            continue
        states=[]
        issue=""
        if selected in ("auto","youtube","cloud"):
            states.extend(bridge.browser_states())
        if selected not in ("youtube","cloud"):
            try:
                if manager is None:
                    from winrt.windows.media.control import GlobalSystemMediaTransportControlsSessionManager as Manager
                    manager=await Manager.request_async()
                for session in manager.get_sessions():
                    site=site_name(session.source_app_user_model_id)
                    if site and selected in ("auto",site):
                        try:
                            state=await asyncio.wait_for(native(session,site),2)
                            if state: states.append(state)
                        except Exception as e:
                            issue="无法读取播放进度 · "+type(e).__name__
            except Exception as e:
                manager=None
                issue="Windows 媒体会话不可用 · "+type(e).__name__
        old=key(current) if current else None
        current=choose(states,selected,old)
        public={k:v for k,v in current.items() if k not in ("session","thumb","path")} if current else None
        events.put(("state",(selected,public,issue)))
        if current and old!=key(current) and current.get("thumb"):
            try:
                image=await asyncio.wait_for(artwork(current["thumb"]),3)
                if image: events.put(("art",(key(current),image)))
            except Exception:
                pass
        await asyncio.sleep(.45)

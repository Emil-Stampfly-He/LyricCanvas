import SwiftUI
import UniformTypeIdentifiers

@MainActor
final class Player: ObservableObject {
    @Published var prefs: Preferences
    let assistant=AssistantLink()
    @Published var track: Track? {
        didSet {
            if let track,let job=assistant.request,job.albumKey != track.albumKey {assistant.reset()}
        }
    }
    @Published var art: NSImage?
    @Published var match = Match.fallback
    @Published var lines = [Line]()
    @Published var position = 0.0
    @Published var playing = false
    @Published var source = ""
    @Published var notice = ""
    @Published var problem = ""
    @Published var moving = false
    @Published var floating = false
    @Published var desktop = false
    @Published var message = ""
    let folder: Library
    private var request: Task<Void,Never>?
    private var painting: Task<Void,Never>?
    private var matches: [String:Match] = [:]
    private let spotify=MediaBridge(.spotify)
    private let music=MediaBridge(.music)
    var service:PlaybackSource {prefs.playbackSource ?? .spotify}
    private let cloudClient=CloudClient()
    @Published private(set) var active:PlaybackSource?
    private var webFile:URL?
    var displaySource:PlaybackSource {active ?? service}
    private var pending=Set<PlaybackSource>()
    private var recent=[PlaybackSource:(Result<Reading,PlayerFailure>,Double)]()
    private func collect(_ done:@escaping(Result<Reading,PlayerFailure>)->Void) {
        let selected=service
        if selected == .spotify || selected == .music {
            (selected == .music ? music:spotify).read(done)
            return
        }
        if selected == .netease {cloudClient.read(done);return}
        let web=BrowserHost.snapshots(prefer:webFile)
        if selected.web {
            webFile=web[selected]?.1
            if let item=web[selected] {done(.success(item.0))}
            else {done(.failure(.script("请在 Chrome 播放歌曲，并检查 Lyric Canvas 扩展")))}
            return
        }
        // Poll independent sources without waiting for another app's permission dialog.
        for src in [PlaybackSource.spotify,.music,.netease] where !pending.contains(src) {
            pending.insert(src)
            let received:(Result<Reading,PlayerFailure>)->Void = { [weak self] result in
                guard let self else {return}
                self.pending.remove(src)
                self.recent[src]=(result,self.now)
            }
            if src == .netease {cloudClient.read(received)}
            else {(src == .music ? music:spotify).read(received)}
        }
        var choices=web.mapValues{$0.0}
        for (key,(result,stamp)) in recent where now-stamp<2.5 {
            if case .success(let r)=result {
                choices[key]=Reading(track:r.track,playing:r.playing,position:min(r.track.duration,r.position+(r.playing ? now-stamp:0)))
            }
        }
        guard let chosen=PlaybackSource.choose(choices.mapValues{$0.playing},current:active),let item=choices[chosen] else {
            active=nil;webFile=nil
            done(.failure(.script("等待播放 · 可在右上角选择来源并检查权限")))
            return
        }
        active=chosen;webFile=web[chosen]?.1
        done(.success(item))
    }
    private let finder = FinderService()
    private var preview = 0
    private var anchor = 0.0, reference = 0.0, nextPoll = 0.0
    private var timer: Timer?
    private var readingRevision:Int?
    private var revision = 0
    private var now: Double { ProcessInfo.processInfo.systemUptime }
    var style: Appearance {
        get { prefs.styles[track?.albumKey ?? ""] ?? Appearance() }
        set {
            guard let t = track else { return }
            prefs.styles[t.albumKey] = newValue == Appearance() ? nil : newValue
            persist()
        }
    }
    var palette: Palette {
        Palette.choices.indices.contains(style.theme-1) ? Palette.choices[style.theme-1] : match.palette
    }
    var effective:Match {
        if let custom=style.reference {return custom.match(match.palette)}
        if match.source==nil,!match.coverTitle,match.score<0.30,style.font.isEmpty,style.ribbon==nil,
           prefs.localAI != false,let ai=automaticDesign {return ai.match(match.palette)}
        return match
    }

    @Published private(set) var automaticDesign:SavedDesign?
    @Published private(set) var suggestion:SavedDesign?
    @Published private(set) var aiBusy=false
    @Published private(set) var aiStatus=""
    private var aiTask:Task<Void,Never>?
    private var aiCache=[String:SavedDesign]()
    private var aiFile:URL {folder.root.appendingPathComponent("AutoType.json")}
    private func stopAI() {
        aiTask?.cancel(); aiTask=nil;aiBusy=false;aiStatus=""
        automaticDesign=nil;suggestion=nil
    }
    func toggleAI(_ enabled:Bool) {
        prefs.localAI=enabled;persist()
        stopAI()
        if enabled {runAI()}
    }
    func runAI(preview:Bool=false) {
        guard let t=track else {return}
        let key=t.keyForArt
        if !preview {
            guard prefs.localAI != false,t.canMatchArt,style.font.isEmpty,style.reference==nil,
                  style.ribbon==nil,!t.isOliviaSketch,Match.preset(t)==nil,
                  match.source==nil,!match.coverTitle,match.score<0.30,!aiBusy,suggestion==nil else {return}
            if let saved=aiCache[key],NSFont(name:saved.font,size:20) != nil {
                automaticDesign=saved;return
            }
        }
        guard AutoType.available else {aiStatus="本机模型不可用，已保留当前样式";return}
        aiTask?.cancel()
        let avoid=preview ? (suggestion?.font ?? face) : nil
        suggestion=nil;aiBusy=true
        aiStatus=preview ? "正在试排…" : "正在为这张专辑配字…"
        let base=match
        let image=art?.cgImage(forProposedRect:nil,context:nil,hints:nil)
        aiTask=Task {
            defer {if !Task.isCancelled {aiBusy=false}}
            do {
                if !preview {try await Task.sleep(nanoseconds:1_500_000_000)}
                guard !Task.isCancelled,track?.albumKey==t.albumKey else {return}
                if !preview && (match.source != nil || style.reference != nil || !style.font.isEmpty) {
                    aiStatus="";return
                }
                let draft=try await AutoType.generate(t,image:image,base:base,avoid:avoid)
                guard !Task.isCancelled,track?.albumKey==t.albumKey else {return}
                aiStatus=""
                if preview {suggestion=draft;return}
                guard style.reference==nil,style.font.isEmpty,style.ribbon==nil else {return}
                automaticDesign=draft
                aiCache[key]=draft
                try JSONEncoder().encode(aiCache).write(to:aiFile,options:.atomic)
            } catch {
                if !Task.isCancelled {aiStatus=automaticDesign==nil ? "配字未完成，已保留当前样式。可以重试。" : "配字已生效，缓存写入失败。"}
            }
        }
    }
    func applyAssistant() {
        guard let track,assistant.request?.albumKey==track.albumKey,let draft=assistant.draft else {return}
        stopAI()
        suggestion=draft
        useSuggestion()
        assistant.reset()
        assistant.status="已应用并保存到这张专辑。"
    }
    func useSuggestion() {
        guard let draft=suggestion else {return}
        visualTask?.cancel();campaignStatus=""
        var value=style
        value.reference=draft;value.font="";value.ribbon=RibbonStyle.album.rawValue
        value.lettering=nil;value.ink=nil
        style=value;suggestion=nil;aiStatus="已为这张专辑保存。点「恢复自动」可撤销指定。"
    }
    var face: String {
        let selected=style.font.isEmpty ? effective.font : style.font
        if NSFont(name:selected,size:24) != nil {return selected}
        if NSFont(name:match.font,size:24) != nil {return match.font}
        return track.map(Matcher.provisional)?.font ?? Match.fallback.font
    }
    var mainInk:Color {
        let lookup=design.color
        if style.ink != nil {return Color(hex:lookup)}
        if lookup == 0xfff8ef || (Treatment.contrast(lookup)==0xf8f3e9) != palette.light && design.glow==0 {return palette.ink}
        return Color(hex:lookup)
    }
    var design: Treatment {
        var look=effective.treatment
        if let ink=style.ink {look.color=ink; look.edge=Treatment.contrast(ink)}
        if let c=style.lettering {look.casing=c;look.mixedTitle=nil}
        else if let t=track,style.font.isEmpty,style.reference==nil,!t.isDemo {
            look.mixedTitle=Treatment.pattern(t.releaseTitle)
        }
        if !style.font.isEmpty {look.swash=false;look.width=1;look.kern=0}
        return look
    }
    @Published var campaignStatus=""
    @Published var importing=false
    @Published var fontRevision=0
    private var visualTask:Task<Void,Never>?
    private var artCache=[String:ArtCache]()
    private var cacheFile:URL { folder.root.appendingPathComponent("ArtworkMatches.json") }
    private func refreshArt(_ t:Track,recheck:Bool=false) {
        stopAI()
        visualTask?.cancel()
        painting?.cancel()
        campaignStatus=""
        let builtIn=Match.preset(t)
        match=builtIn ?? matches[t.albumKey] ?? Matcher.provisional(t)
        if t.isDemo {return}
        if recheck {artCache[t.keyForArt]=nil;matches[t.albumKey]=nil;match=builtIn ?? Matcher.provisional(t)}
        let enabled=prefs.onlineArt ?? true
        let cache=enabled ? artCache[t.keyForArt] : nil
        let skip=match.coverTitle || style.ribbon != nil || builtIn != nil || t.isOliviaSketch || style.reference != nil || !style.font.isEmpty || !t.canMatchArt
        if !skip,style.ribbon==nil,prefs.localAI != false,let saved=aiCache[t.keyForArt],NSFont(name:saved.font,size:20) != nil {
            automaticDesign=saved
        }
        if !skip,cache?.active == true {
            if let saved=cache?.result {
                match=saved.match(match.palette)
                campaignStatus="已加载缓存 · \(saved.why)"
            } else {campaignStatus="未找到可信宣发标题，使用封面分析"}
        }
        if !skip, enabled, cache?.active != true {
            campaignStatus="正在查找 Logo、海报、巡演和包装…"
            visualTask=Task {
                do {try await Task.sleep(nanoseconds:1_400_000_000)} catch {return}
                guard matches[t.albumKey]?.coverTitle != true else {return}
                let (result,reached)=await Campaign.lookup(t)
                guard !Task.isCancelled,track?.id==t.id else {return}
                let selected=result.flatMap{ matches[t.albumKey]?.permitsCampaign($0) != false ? $0 : nil }
                if var hit=selected {
                    if let palette=matches[t.albumKey]?.palette {hit.palette=palette}
                    match=hit
                    campaignStatus="已匹配 · \(hit.why)"
                } else {
                    campaignStatus=reached ? "未找到更匹配的宣发标题，使用封面分析" : "宣发图库暂不可用，使用封面分析"
                }
                if reached {
                    artCache=artCache.filter{$0.value.active}
                    artCache[t.keyForArt]=ArtCache(date:Date(),result:selected.map(SavedDesign.init))
                    if let data=try? JSONEncoder().encode(artCache) {try? data.write(to:cacheFile,options:.atomic)}
                }
            }
        }
        painting = Task {
            defer {if !Task.isCancelled,track?.id==t.id {runAI()}}
            let bytes:Data?
            if t.id.hasPrefix("music:track:") {
                bytes=await music.artwork(for:t)
            } else {
                guard let url=URL(string:t.cover),url.scheme=="https",let host=url.host,
                      host.hasSuffix(".scdn.co") || host.hasSuffix(".spotifycdn.com") || host.hasSuffix(".spotifycdn.net") ||
                      (t.id.hasPrefix("youtube:") && (host.hasSuffix(".googleusercontent.com") || host.hasSuffix(".ytimg.com") || host.hasSuffix(".ggpht.com"))) ||
                      (t.id.hasPrefix("cloud:") && host.hasSuffix(".music.126.net")) else {return}
                bytes=try? await session.data(from:url).0
            }
            guard !Task.isCancelled,track?.id==t.id,let data=bytes,data.count<12_000_000,
                  let image=Matcher.decode(data) else {return}
            art = NSImage(cgImage:image,size:.zero)
            guard builtIn==nil,matches[t.albumKey]==nil else {return}
            let value = await Task.detached(priority:.utility) { Matcher.analyze(image,t) }.value
            guard !Task.isCancelled, track?.id == t.id else { return }
            if matches.count >= 120 { matches.removeAll() }
            matches[t.albumKey] = value
            if value.coverTitle {
                visualTask?.cancel()
                match=value
                campaignStatus="已优先使用封面专辑标题"
            } else if match.source == nil {match=value}
            else {match.palette=value.palette}
        }
    }
    func setTypeface(_ face:String) {
        stopAI()
        var value=style
        value.font=face
        if !face.isEmpty {
            value.ribbon=RibbonStyle.album.rawValue
            visualTask?.cancel()
            campaignStatus=""
        } else {
            value.ribbon=nil
        }
        style=value
        if face.isEmpty,let t=track {refreshArt(t)}
    }
    func toggleArt(_ on:Bool) {
        prefs.onlineArt=on
        persist()
        if let t=track {refreshArt(t)}
    }
    func resetType() {
        style=Appearance()
        if let t=track {refreshArt(t,recheck:true)}
    }
    func importType(image:Bool) {
        guard let t=track else {return}
        let panel=NSOpenPanel()
        panel.title=image ? "为《\(t.album)》选择宣发标题图" : "为《\(t.album)》导入可用的字体"
        panel.message=image ? "建议选择以标题为主的海报或局部截图。仅在本机分析，保留匹配结果。" : "支持 OTF、TTF 和 TTC。字体仅供此应用使用。"
        panel.allowedContentTypes=image ? [.image] : TypefaceLibrary.extensions.compactMap{UTType(filenameExtension:$0)}
        guard panel.runModal() == .OK, let url=panel.url,track?.id==t.id else {return}
        do {
            if image {
                guard let cg=Matcher.decode(try Data(contentsOf:url)) else {throw CocoaError(.fileReadCorruptFile)}
                importing=true
                Task {
                    let result=await Task.detached(priority:.utility){Matcher.analyze(cg,t,userImage:true)}.value
                    importing=false
                    guard track?.id==t.id else {return}
                    guard result.score>0.11 else {message="没有识别到清晰的文字，请试试只保留标题的图片。原样式已保留。";return}
                    visualTask?.cancel()
                    var updated=style
                    updated.reference=SavedDesign(result)
                    updated.ink=nil;updated.lettering=nil;updated.font="";updated.ribbon=RibbonStyle.album.rawValue
                    style=updated;campaignStatus="已保存图片匹配结果"
                }
            } else {
                let name=try TypefaceLibrary.saveFont(url)
                if let builtIn=Match.preset(t) {match=builtIn}
                var updated=style
                updated.font=name; updated.ribbon=RibbonStyle.album.rawValue
                visualTask?.cancel()
                style=updated; fontRevision += 1;campaignStatus="已导入本地字体"
            }
        } catch {message="导入失败，原样式已保留。"+error.localizedDescription}
    }
    var correction: Double {
        get { prefs.corrections[track?.key ?? ""] ?? 0 }
        set {
            guard let key = track?.key else { return }
            prefs.corrections[key] = min(30,max(-30,newValue))
            persist()
        }
    }
    var index: Int { Lyrics.index(at:position+correction,in:lines) }
    var current: String {
        guard let track else { return notice }
        if lines.isEmpty { return track.title }
        if index < 0 || lines[index].text.isEmpty { return "♪" }
        return lines[index].text
    }
    init(library:Library?=nil) {
        folder = library ?? Library(root:Library.appRoot)
        prefs = folder.load()
        if let data=try? Data(contentsOf:aiFile),let cache=try? JSONDecoder().decode([String:SavedDesign].self,from:data) {aiCache=cache}
        if let data=try? Data(contentsOf:cacheFile),let cache=try? JSONDecoder().decode([String:ArtCache].self,from:data) {artCache=cache}
    }
    func start(connectNow:Bool = false) {
        if prefs.live || connectNow { connect() } else { demo(0) }
        let clock = Timer(timeInterval:0.1,repeats:true) { [weak self] _ in
            MainActor.assumeIsolated { self?.tick() }
        }
        clock.tolerance = 0.025
        RunLoop.main.add(clock,forMode:.common)
        timer = clock
    }
    func persist() {
        do { try folder.save(prefs) }
        catch { message = "无法保存。请确保应用旁边的 Library 文件夹可写。" }
    }
    func tick() {
        if prefs.live, now >= nextPoll { poll() }
        guard let t = track, playing else { return }
        let time = anchor + now - reference
        if !prefs.live && time >= t.duration { clock(0,true) }
        else {
            let next = min(time,t.duration)
            if abs(next-position) >= 0.235 || Int(next) != Int(position) ||
                Lyrics.index(at:next+correction,in:lines) != index || (next == t.duration && position != next) {
                position = next
            }
        }
    }
    private func clock(_ value:Double,_ active:Bool) {
        reference = now
        anchor = max(0,value)
        position = anchor
        playing = active
    }
    private func clear() {
        stopAI()
        request?.cancel(); painting?.cancel();visualTask?.cancel();campaignStatus=""
        track = nil; art = nil; match = .fallback
        lines = []; source = ""; notice = ""; problem = ""
        clock(0,false)
    }
    func demo(_ i:Int = 0, save:Bool = false) {
        revision += 1
        clear()
        active=nil;webFile=nil
        prefs.live = false
        if save { persist() }
        preview = (i+3)%3
        let t = Track.previews[preview]
        track = t; art = NSImage(named:"Scene\(preview)")
        match = Match.preset(t) ?? .fallback
        source = "无声演示"
        lines = Lyrics.preview(preview)
        clock(12,true)
    }
    func connect(_ selected:PlaybackSource?=nil) {
        if let selected {prefs.playbackSource=selected}
        active=nil;webFile=nil;recent.removeAll()
        revision += 1
        clear()
        prefs.live = true; persist()
        notice = "正在连接 \(service.name)…"
        nextPoll = 0
        poll()
    }
    private func poll() {
        guard readingRevision != revision else { return }
        let generation = revision
        nextPoll = now+1.0
        readingRevision = generation
        collect { [weak self] result in
            guard let self else { return }
            if self.readingRevision == generation { self.readingRevision=nil }
            guard self.prefs.live, generation == self.revision else { return }
            switch result {
            case .success(let r):
                if self.track?.id != r.track.id {
                    self.clear()
                    self.track = r.track
                    self.clock(r.position,r.playing)
                    self.loadLyrics()
                    self.refreshArt(r.track)
                }
                if self.playing != r.playing || abs(self.anchor + self.now - self.reference - r.position) > 0.16 || !r.playing {
                    if self.position != r.position || self.playing != r.playing { self.clock(r.position,r.playing) }
                }
                if !r.playing { self.nextPoll = self.now + 1.3 }
            case .failure(let failure):
                if self.track != nil { self.clear() }
                self.nextPoll = self.now + (self.service == .automatic || self.service.web ? 0.75:2)
                switch failure {
                case .closed: self.notice = "打开 \(self.service.name) 开始播放"
                case .idle: self.notice = "请在 \(self.service.name) 播放一首歌"
                case .permission:
                    if self.service == .netease {
                        self.notice="需要辅助功能权限才能读取网易云播放栏"
                        self.nextPoll = .infinity
                        return
                    }
                    self.notice = "请允许 Lyric Canvas 访问 \(self.service.name)"
                    self.nextPoll = .infinity
                case .script(let info): self.notice = info
                }
            }
        }
    }
    func toggle() {
        if prefs.live { command("playpause") }
        else { clock(position,!playing) }
    }
    func skip(_ n:Int) {
        if prefs.live { command(n > 0 ? "next track" : "previous track") }
        else { demo(preview+n) }
    }
    private func command(_ str:String) {
        revision += 1
        let token=revision
        let done:(Bool)->Void = { [weak self] ok in
            guard let self,token==self.revision else {return}
            self.nextPoll=0
            if !ok {self.message="\(self.displaySource.name) 未能执行播放操作，请检查自动化权限或当前曲目。"}
        }
        switch displaySource {
        case .youtube,.cloud:
            guard let url=webFile,let t=track else {done(false);return}
            done(BrowserHost.send(str,to:url,track:t))
        case .netease:cloudClient.send(str,done:done)
        case .spotify:spotify.send(str,done:done)
        case .music:music.send(str,done:done)
        case .automatic:done(false)
        }
    }
    func seek(_ seconds:Double) {
        let target = max(0,min(seconds,track?.duration ?? 0))
        clock(target,playing)
        if prefs.live { command("set player position to \(target)") }
    }
    func openPlayer() {
        if service == .automatic {connect();return}
        if let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier:service.bundleID) {
            if service.web {
                let page=URL(string:service == .youtube ? "https://music.youtube.com/":"https://music.163.com/")!
                NSWorkspace.shared.open([page],withApplicationAt:url,configuration:NSWorkspace.OpenConfiguration())
                return
            }
            NSWorkspace.shared.open(url)
        }
    }
    func online(_ enabled:Bool) {
        prefs.online = enabled; persist()
        if prefs.live { loadLyrics() }
    }
    func loadLyrics() {
        guard let t = track, !t.isDemo else { return }
        request?.cancel(); lines = []; source = ""; problem = ""
        if let raw = try? String(contentsOf:folder.file(t),encoding:.utf8) {
            let local = Lyrics.parse(raw)
            if !local.isEmpty { lines = local; source = "本地 LRC"; return }
        }
        guard prefs.online else { problem = "为这首歌添加同步歌词"; return }
        problem = "正在查找同步歌词…"
        request = Task {
            do {
                try await Task.sleep(nanoseconds:350_000_000)
                let result = try await finder.find(t)
                guard !Task.isCancelled else { return }
                lines = result; problem = ""; source = "LRCLIB"
            } catch {
                guard !Task.isCancelled else { return }
                problem = (error as? SourceError ?? SourceError.offline).localizedDescription
            }
        }
    }
    func chooseFile() {
        guard let t = track, !t.isDemo else { return }
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [UTType(filenameExtension:"lrc") ?? .data,.plainText]
        panel.title = "为《\(t.title)》导入歌词"
        panel.message = "新文件将替换这首歌在 Lyric Canvas 中的本地歌词，原文件不受影响。"
        if panel.runModal() == .OK, let url = panel.url {
            do {
                let data = try Data(contentsOf:url)
                let local = try folder.store(data,for:t)
                if track?.id == t.id {
                    request?.cancel(); lines = local; source = "本地 LRC"; problem = ""
                }
            } catch { message = error.localizedDescription }
        }
    }
}

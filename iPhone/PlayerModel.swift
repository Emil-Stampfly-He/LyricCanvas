import SwiftUI
import AVFoundation
import CoreText
#if os(iOS)
import MediaPlayer
typealias CoverImage = UIImage
#else
typealias CoverImage = NSImage
#endif

struct AlbumFace: Decodable {
    let album, artist, font, color: String
    let casing: String
    enum CodingKeys: String, CodingKey { case album, artist, font, color, casing = "case" }
    static let presets: [AlbumFace] = {
        guard let path = Bundle.main.url(forResource: "styles", withExtension: "json"),
              let data = try? Data(contentsOf: path),
              let list = try? JSONDecoder().decode([AlbumFace].self, from: data) else {return []}
        return list.sorted { $0.album.count > $1.album.count }
    }()
    static func register() {
        for url in Bundle.main.urls(forResourcesWithExtension: "ttf", subdirectory: "Fonts") ?? [] {
            CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
        }
    }
}

enum PhoneSource: String, CaseIterable {
    case demo = "无声演示", local = "本机音频", music = "Apple Music", mac = "连接 Mac"
    var symbol: String {
        switch self {
        case .demo: return "sparkles"
        case .music: return "music.note"
        case .local: return "folder"
        case .mac: return "desktopcomputer"
        }
    }
}

@MainActor final class PlayerModel: ObservableObject {
    @Published private(set) var mode: PhoneSource = .demo
    @Published private(set) var track = Track.previews[0]
    @Published private(set) var art: CoverImage?
    @Published private(set) var playing = false
    @Published private(set) var position = 0.0
    @Published private(set) var lines: [Line] = []
    @Published private(set) var remote: MacState?
    @Published private(set) var face = "Baskerville-Italic"
    @Published private(set) var tint = "FFDBB0"
    @Published var status = ""
    @Published var error = ""
    @Published var offset = 0.0
    private var casing = ""
    private var demoIndex = 0
    private var anchor = 0.0
    private var clock: Double { ProcessInfo.processInfo.systemUptime }
    private var audio: AVAudioPlayer?
    private var audioURL: URL?
    private var link: MacConnection?
    private var polling: Task<Void,Never>?
    private var search: Task<Void,Never>?
    private var metadata: Task<Void,Never>?
    private var finder = FinderService()
    private var epoch = 0
    private var artKey = ""
    private var active = true
    private let directory: URL
    #if os(iOS)
    private var music: MPMusicPlayerController?
    #endif

    init(directory: URL? = nil) {
        self.directory = directory ?? FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0].appendingPathComponent("Lyrics")
        AlbumFace.register()
        demo(0)
    }

    var index: Int { Lyrics.index(at: position + offset, in: lines) }
    var canImport: Bool { (mode == .music || mode == .local) && !track.id.isEmpty }
    var ready: Bool { mode == .mac ? remote != nil : !track.id.isEmpty }
    func text(_ delta: Int) -> String {
        if let remote {return delta < 0 ? remote.before : (delta == 0 ? remote.line : remote.after)}
        let i = index + delta
        guard lines.indices.contains(i), !lines[i].text.isEmpty else {
            return delta == 0 ? (lines.isEmpty ? track.title : "♪") : ""
        }
        let s = lines[i].text
        if delta != 0 {return s}
        switch casing {
        case "大写": return s.uppercased()
        case "小写": return s.lowercased()
        default: return s
        }
    }
    private func reset(_ source: PhoneSource) {
        epoch += 1
        polling?.cancel(); search?.cancel(); metadata?.cancel()
        audio?.stop(); audio = nil
        if let audioURL {audioURL.stopAccessingSecurityScopedResource()}
        audioURL = nil
        #if os(iOS)
        music = nil
        #endif
        mode = source; playing = false; art = nil; link = nil; remote = nil
        artKey = ""; position = 0; lines = []; offset = 0; status = ""; casing = ""
        track = Track(id:"",title:source.rawValue,artist:"",album:"",owner:"",duration:0)
        face = "Baskerville-Italic"; tint = "FFDBB0"
    }
    func demo(_ n: Int) {
        reset(.demo)
        demoIndex = (n + 3) % 3
        track = Track.previews[demoIndex]
        lines = Lyrics.preview(demoIndex)
        face = ["Baskerville-Italic","Orbitron-Regular","SongtiSC-Bold"][demoIndex]
        tint = ["FFD6AE","C1FDE9","D4EAFF"][demoIndex]
        position = 12; anchor = clock - position; playing = true
        status = "左右切歌，体验三种字样"
    }
    func disconnect() { demo(demoIndex) }
    func scene(active: Bool) {
        self.active = active
        if active {tick()}
    }
    func tick() {
        guard active else {return}
        switch mode {
        case .demo:
            if playing {position = (clock-anchor).truncatingRemainder(dividingBy:track.duration)}
        case .local:
            if let audio {
                if playing && !audio.isPlaying {playing = false}
                position = audio.currentTime
            }
        case .music:
            #if os(iOS)
            refreshMusic()
            #endif
        case .mac: break
        }
    }

    func connect(_ value: String) -> Bool {
        guard let connection = MacConnection(value) else {
            error = "请使用 Mac「手机歌词屏」窗口里的二维码或本次连接地址。"
            return false
        }
        start(connection)
        return true
    }
    func start(_ connection: MacConnection) {
        reset(.mac)
        link = connection
        status = "正在连接 Mac…"
        let ticket = epoch
        polling = Task { [weak self] in
            var failures = 0
            while !Task.isCancelled {
                guard let self, self.epoch == ticket else {return}
                if self.active {
                    do {
                        let s = try await connection.state()
                        guard self.epoch == ticket else {return}
                        self.remote = s; self.playing = s.playing
                        self.track = Track(id:"remote",title:s.title,artist:s.artist,album:s.album,owner:"",duration:s.duration)
                        self.position = s.position; self.face = s.font; self.tint = s.color
                        self.status = "已连接 Mac · 声音由电脑播放"; failures = 0
                        if self.artKey != s.cover {
                            self.art = nil; self.artKey = s.cover
                            if !s.cover.isEmpty {
                                let data = try? await connection.cover(s.cover)
                                guard self.epoch == ticket else {return}
                                if let data {self.art = CoverImage(data:data)} else {self.artKey = ""}
                            }
                        }
                    } catch {
                        guard self.epoch == ticket else {return}
                        failures += 1
                        let expired = (error as? MacConnection.Failure) == .expired
                        self.status = "网络中断，正在重连…"
                        if expired || failures >= 5 {
                            self.reset(.mac)
                            self.status = "连接已断开，请检查 Wi-Fi 和本地网络权限后重新扫码"
                            return
                        }
                    }
                }
                try? await Task.sleep(nanoseconds: failures == 0 ? 400_000_000 : 1_000_000_000)
            }
        }
    }
    func control(_ action: MacConnection.Command) {
        let step = action == .previous ? -1 : 1
        switch mode {
        case .mac:
            guard let link, remote != nil else {return}
            let ticket = epoch
            Task {
                do {try await link.send(action)}
                catch {if ticket == epoch {status = "控制失败，请检查 Mac 是否仍在连接"}}
            }
        case .demo:
            if action == .toggle {anchor = clock-position; playing.toggle()}
            else {demo(demoIndex+step)}
        case .local:
            guard let audio else {return}
            if action == .toggle {
                if audio.isPlaying {audio.pause()} else if !audio.play() {error = "无法播放此音频"}
                playing = audio.isPlaying
            } else {seek(position + Double(step*10))}
        case .music:
            #if os(iOS)
            switch action {
            case .previous: music?.skipToPreviousItem()
            case .next: music?.skipToNextItem()
            case .toggle: if playing {music?.pause()} else {music?.play()}
            }
            #endif
        }
    }
    func seek(_ seconds: Double) {
        guard mode != .mac else {return}
        position = min(track.duration,max(0,seconds))
        anchor = clock-position
        audio?.currentTime = position
        #if os(iOS)
        music?.currentPlaybackTime = position
        #endif
    }
    private func match() {
        let artist = LyricCredits.key(track.artist + track.owner)
        let album = LyricCredits.key(track.album)
        let pick = AlbumFace.presets.first {
            artist.contains(LyricCredits.key($0.artist)) && album.hasPrefix(LyricCredits.key($0.album))
        }
        face = pick?.font ?? "Baskerville-Italic"
        tint = pick?.color ?? "FFDBB0"; casing = pick?.casing ?? ""
    }
    private var lyricFile: URL {directory.appendingPathComponent(track.key+".lrc")}
    private func restore() {
        search?.cancel(); offset = 0
        lines = (try? String(contentsOf:lyricFile,encoding:.utf8)).map(Lyrics.parse) ?? []
        status = lines.isEmpty ? "导入 LRC 或联网找词" : "本地 LRC"
        match()
    }
    func openAudio(_ url: URL) throws {
        let scoped = url.startAccessingSecurityScopedResource()
        do {
            let player = try AVAudioPlayer(contentsOf:url)
            guard player.prepareToPlay(),player.duration > 0 else {throw CocoaError(.fileReadCorruptFile)}
            #if os(iOS)
            try AVAudioSession.sharedInstance().setCategory(.playback,mode:.default)
            #endif
            reset(.local)
            if scoped {audioURL = url}
            audio = player
            let name = url.deletingPathExtension().lastPathComponent
            track = Track(id:"file:\(name):\(Int(player.duration*1000))",title:name,artist:"",album:"",owner:"",duration:player.duration)
            restore()
            playing = player.play()
            let ticket = epoch
            metadata = Task {
                let asset = AVURLAsset(url:url)
                guard let items = try? await asset.load(.commonMetadata) else {return}
                for item in items {
                    let key = item.commonKey
                    if key == .commonKeyArtwork {
                        let bytes = try? await item.load(.dataValue)
                        guard epoch == ticket else {return}
                        if let bytes,bytes.count<8_000_000 {art = CoverImage(data:bytes)}
                    } else {
                        let value = try? await item.load(.stringValue)
                        guard epoch == ticket else {return}
                        guard let value,!value.isEmpty else {continue}
                        switch key {
                        case .commonKeyTitle: track.title = value
                        case .commonKeyArtist: track.artist = value
                        case .commonKeyAlbumName: track.album = value
                        default: break
                        }
                    }
                }
                match()
            }
        } catch {
            if scoped {url.stopAccessingSecurityScopedResource()}
            throw error
        }
    }
    func importLyrics(_ url: URL, for id:String) throws {
        guard canImport, track.id == id else {throw SourceError.invalid}
        let scoped = url.startAccessingSecurityScopedResource()
        defer {if scoped {url.stopAccessingSecurityScopedResource()}}
        let data = try Data(contentsOf:url,options:.mappedIfSafe)
        guard data.count <= 2_000_000,let raw = String(data:data,encoding:.utf8) ?? String(data:data,encoding:.utf16),
              !Lyrics.parse(raw).isEmpty else {throw SourceError.invalid}
        try FileManager.default.createDirectory(at:directory,withIntermediateDirectories:true)
        try raw.write(to:lyricFile,atomically:true,encoding:.utf8)
        restore()
    }
    func lookup() {
        guard canImport else {return}
        let current = track
        status = "正在查找歌词…"; search?.cancel()
        search = Task {
            do {
                let result = try await finder.find(current)
                guard !Task.isCancelled,track.id == current.id else {return}
                lines = result; status = "LRCLIB"
            } catch {
                if !Task.isCancelled {status = "未找到同步歌词，请导入 LRC"}
            }
        }
    }

    #if os(iOS)
    func useMusic() {
        reset(.music)
        status = "请允许读取媒体资料库"
        let ticket = epoch
        MPMediaLibrary.requestAuthorization { [weak self] result in
            Task { @MainActor in
                guard let self,self.epoch == ticket else {return}
                guard result == .authorized else {
                    self.status = "请在设置中允许访问媒体与 Apple Music"
                    return
                }
                self.music = .systemMusicPlayer
                self.refreshMusic()
            }
        }
    }
    private func refreshMusic() {
        guard let music else {return}
        guard let item = music.nowPlayingItem,let title = item.title else {
            if !track.id.isEmpty {
                search?.cancel(); lines = []; art = nil; playing = false; position = 0
                track = Track(id:"",title:"Apple Music",artist:"",album:"",owner:"",duration:0)
            }
            status = "请先在「音乐」里播放歌曲"; return
        }
        let artist = item.artist ?? "", album = item.albumTitle ?? ""
        let id = "music:track:\(item.persistentID):\(artist):\(title):\(album)"
        if track.id != id {
            track = Track(id:id,title:title,artist:artist,album:album,owner:item.albumArtist ?? "",duration:item.playbackDuration)
            art = item.artwork?.image(at:CGSize(width:480,height:480))
            restore()
        }
        position = max(0,music.currentPlaybackTime)
        playing = music.playbackState == .playing
    }
    #endif
}

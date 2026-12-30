import Foundation
import CryptoKit

enum PlaybackSource:String,Codable,CaseIterable {
    case automatic, spotify, music, youtube, netease, cloud
    var web:Bool { self == .youtube || self == .cloud }
    var name:String {
        switch self {
        case .automatic:return "自动识别"
        case .spotify:return "Spotify"
        case .music:return "Apple Music"
        case .youtube:return "YouTube Music"
        case .netease:return "网易云音乐 · 客户端"
        case .cloud:return "网易云音乐 · 网页"
        }
    }
    var bundleID:String {
        switch self {
        case .spotify:return "com.spotify.client"
        case .music:return "com.apple.Music"
        case .netease:return "com.netease.163music"
        default:return "com.google.Chrome"
        }
    }
    static func choose(_ states:[Self:Bool],current:Self?)->Self? {
        if let current,states[current]==true {return current}
        if let active=allCases.first(where:{states[$0]==true}) {return active}
        if let current,states[current] != nil {return current}
        return allCases.first{states[$0] != nil}
    }
}

struct Track: Equatable {
    var canMatchArt:Bool { id.hasPrefix("spotify:track:") || id.hasPrefix("music:track:") || id.hasPrefix("youtube:track:") || id.hasPrefix("cloud:track:") }
    var id: String
    var title: String
    var artist: String
    var album: String
    var owner: String
    var duration: Double
    var cover = ""
    var albumKey: String { (owner.isEmpty ? artist : owner) + " • " + (album.isEmpty ? title : album) }
    var keyForArt:String {
        SHA256.hash(data:Data(albumKey.utf8)).prefix(12).map{String(format:"%02x",$0)}.joined()
    }
    var key: String {
        SHA256.hash(data: Data(id.utf8)).prefix(12).map { String(format:"%02x",$0) }.joined()
    }
    var isDemo: Bool { id.hasPrefix("demo:") }
    static let previews = [
        Track(id:"demo:0", title:"Letters at Dusk", artist:"Mara Vale", album:"Low Tide", owner:"", duration:48),
        Track(id:"demo:1", title:"NEON HOURS", artist:"Phase", album:"Signal", owner:"", duration:48),
        Track(id:"demo:2", title:"远山来信", artist:"云岫", album:"山月", owner:"", duration:48)
    ]
}

struct Line: Identifiable, Equatable {
    let time: Double
    var text: String
    var id: Double { time }
}

enum Lyrics {
    static let stamp = try! NSRegularExpression(pattern:#"\[(\d{1,4}):([0-5]?\d)(?:[.:](\d{1,3}))?\]"#)
    static let shift = try! NSRegularExpression(pattern:#"(?i)\[offset:\s*([+-]?\d+)\]"#)
    static func parse(_ raw: String) -> [Line] {
        let all = raw as NSString
        var delta = 0.0
        if let m = shift.firstMatch(in:raw,range:NSRange(location:0,length:all.length)) {
            delta = (Double(all.substring(with:m.range(at:1))) ?? 0)/1000
        }
        var result: [Double:String] = [:]
        for string in raw.components(separatedBy:.newlines) {
            let row = string as NSString
            let times = stamp.matches(in:string,range:NSRange(location:0,length:row.length))
            guard let last = times.last else { continue }
            let text = row.substring(from:NSMaxRange(last.range))
                .replacingOccurrences(of:#"<\d+:\d+(?:\.\d+)?>"#,with:"",options:.regularExpression)
                .trimmingCharacters(in:.whitespacesAndNewlines)
            for match in times {
                func field(_ i:Int) -> String {
                    match.range(at:i).location == NSNotFound ? "0" : row.substring(with:match.range(at:i))
                }
                let seconds = (Double(field(1)) ?? 0)*60 + (Double(field(2)) ?? 0) + (Double("0."+field(3)) ?? 0)
                let t = (seconds*1000).rounded()/1000 - delta
                if let before = result[t], !before.isEmpty {
                    if !text.isEmpty && text != before { result[t] = before + "\n" + text }
                } else { result[t] = text }
            }
        }
        guard result.values.contains(where:{ !$0.isEmpty }) else { return [] }
        return result.map{ Line(time:$0.key,text:$0.value) }.sorted{ $0.time < $1.time }
    }

    static func index(at time:Double, in lines:[Line]) -> Int {
        var lo = 0, hi = lines.count
        while lo < hi {
            let mid = (lo+hi)/2
            if lines[mid].time <= time { lo = mid+1 } else { hi = mid }
        }
        return lo-1
    }
    static func preview(_ i:Int) -> [Line] {
        let verses = [
            ["I left a note in the sand","The tide took it slowly","You kept the last light","In the palm of your hand","Evening fell in ribbons","Across the quiet bay","I wrote your name in blue","The sea gave it away","A lantern on the water","A window on the shore","The tide brings back a letter","I haven’t read before"],
            ["AFTER MIDNIGHT","A FLICKER IN THE STATIC","WE RUN IN COLOR","THROUGH THE UNDERPASS","GREEN LIGHT ON GLASS","COUNT THE EMPTY TRAINS","A SIGNAL IN THE DARK","YOU TRACE IT IN THE AIR","WE MOVE IN CIRCLES","THE CITY TURNS WITH US","ONE MORE ELECTRIC HOUR","BEFORE THE SKY GOES PALE"],
            ["晚风翻过山脊","月光落在衣袖","我在云深的地方","听见河流回头","远山寄来一封信","只写了半行秋","余下的空白","留给晚归的小舟","你若经过渡口","记得把灯点亮","我会循着这微光","慢慢走回故乡"]
        ]
        return verses[i].enumerated().map { Line(time:Double($0.offset*4),text:$0.element) }
    }
}

#if !os(iOS) && !PHONE_CORE
struct Appearance: Codable, Equatable {
    var font = ""
    var ribbon: String?
    var reference:SavedDesign?
    var ink:Int?
    var lettering:LetterCase?
    var theme = 0
    var size = 1.0
}
struct Preferences: Codable {
    var playbackSource:PlaybackSource?
    var live = false
    var online = false
    var styles: [String:Appearance] = [:]
    var corrections: [String:Double] = [:]
    var floatSize = 30.0
    var showRibbon: Bool?
    var onlineArt:Bool?
    var localAI:Bool?
    var barY: Double?
    var barX: Double?
    var barScale: Double?
    var barOpacity: Double?
    var scale: Double { min(1,max(0.30,barScale ?? 0.55)) }
    var opacity: Double { min(1,max(0.15,barOpacity ?? 0.62)) }
}
struct Library {
    static func dataRoot(bundle:URL,support:URL)->URL {
        let parent=bundle.deletingLastPathComponent()
        // The development checkout stays portable. A standalone app stores data per user.
        if bundle.pathExtension != "app" || FileManager.default.fileExists(atPath:parent.appendingPathComponent("build.command").path) {
            return parent.appendingPathComponent("Library",isDirectory:true)
        }
        return support.appendingPathComponent("LyricCanvas",isDirectory:true)
    }
    static let appRoot:URL = {
        let fm=FileManager.default
        let url=dataRoot(bundle:Bundle.main.bundleURL,support:fm.urls(for:.applicationSupportDirectory,in:.userDomainMask)[0])
        if Bundle.main.bundleURL.pathExtension=="app" {
            try? fm.createDirectory(at:url,withIntermediateDirectories:true,attributes:[.posixPermissions:0o700])
        }
        return url
    }()
    let root: URL
    var settings: URL { root.appendingPathComponent("Settings.json") }
    var lyrics: URL { root.appendingPathComponent("Lyrics") }
    func file(_ t:Track) -> URL { lyrics.appendingPathComponent(t.key+".lrc") }
    func load() -> Preferences {
        (try? JSONDecoder().decode(Preferences.self,from:Data(contentsOf:settings))) ?? Preferences()
    }
    func save(_ prefs:Preferences) throws {
        let e = JSONEncoder()
        e.outputFormatting = [.prettyPrinted,.sortedKeys]
        try e.encode(prefs).write(to:settings, options:.atomic)
    }
    func store(_ data:Data, for track:Track) throws -> [Line] {
        guard data.count <= 2_000_000,
              let raw = String(data:data,encoding:.utf8) ?? String(data:data,encoding:.utf16) else { throw SourceError.invalid }
        let lines = Lyrics.parse(raw)
        guard !lines.isEmpty else { throw SourceError.invalid }
        try FileManager.default.createDirectory(at:lyrics,withIntermediateDirectories:true)
        try raw.write(to:file(track),atomically:true,encoding:.utf8)
        return lines
    }
}

#endif

enum SourceError: LocalizedError {
    case invalid, missing, instrumental, busy, offline
    var errorDescription: String? {
        switch self {
        case .invalid: return "请选择带 [分:秒] 时间戳的 UTF-8 或 UTF-16 LRC 文件"
        case .missing: return "没有匹配的同步歌词"
        case .instrumental: return "纯音乐"
        case .busy: return "歌词服务繁忙，请稍后重试"
        case .offline: return "暂时无法连接歌词服务"
        }
    }
}

// Only combine verified bilingual credits. Never use duration alone to identify a recording.
enum LyricCredits {
    static func key(_ s:String)->String {
        s.folding(options:[.widthInsensitive,.caseInsensitive],locale:Locale(identifier:"en_US_POSIX"))
            .lowercased().filter{$0.isLetter || $0.isNumber}
    }
    static func artist(_ value:String)->String {
        switch key(value) {
        case "kocchinokento","こっちのけんと","こっちのけんとkocchinokento","kocchinokentoこっちのけんと": return "こっちのけんと"
        default: return value
        }
    }
    static func original(_ track:Track)->Track {
        var result=track
        result.artist=artist(track.artist)
        if result.artist=="こっちのけんと" && ["haiyorokonde","はいよろこんで"].contains(key(track.title)) {
            result.title="はいよろこんで"
        }
        return result
    }
    static func searches(_ t:Track)->[Track] {
        let alternate=original(t)
        return alternate==t ? [t] : [t,alternate]
    }
}

struct Record: Decodable {
    let albumName:String?
    let syncedLyrics: String?
    let instrumental: Bool
    let duration: Double?
    let trackName: String
    let artistName: String
    func matches(_ t:Track) -> Bool {
        let target=LyricCredits.original(t)
        var candidate=t
        candidate.title=trackName
        candidate.artist=artistName
        candidate=LyricCredits.original(candidate)
        guard LyricCredits.key(candidate.artist)==LyricCredits.key(target.artist),
              LyricCredits.key(candidate.title)==LyricCredits.key(target.title),
              let seconds=duration, abs(seconds-t.duration)<=2.5 else {return false}
        if target.artist=="こっちのけんと", target.title=="はいよろこんで" {
            let version=LyricCredits.key(albumName ?? "")
            if ["english","remix","instrumental","liveversion","karaoke","英語","カラオケ"].contains(where:{version.contains($0)}) {return false}
        }
        return true
    }
}

let session: URLSession = {
    let c = URLSessionConfiguration.ephemeral
    c.urlCache = nil
    c.httpCookieStorage = nil
    c.timeoutIntervalForRequest = 12
    c.timeoutIntervalForResource = 20
    return URLSession(configuration:c)
}()

actor FinderService {
    private var nextRequest = Date.distantPast
    private var cache: [String:[Line]] = [:]
    static func request(_ t:Track, search:Bool) -> URLRequest {
        var c = URLComponents(string:"https://lrclib.net/api/" + (search ? "search" : "get"))!
        var params = [URLQueryItem(name:"track_name",value:t.title), URLQueryItem(name:"artist_name",value:t.artist)]
        if !search {
            if !t.album.isEmpty { params.append(.init(name:"album_name",value:t.album)) }
            if (1...3600).contains(t.duration) { params.append(.init(name:"duration",value:String(Int(t.duration.rounded())))) }
        }
        c.queryItems = params
        c.percentEncodedQuery = c.percentEncodedQuery?.replacingOccurrences(of:"+",with:"%2B")
        var request = URLRequest(url:c.url!)
        request.setValue("LyricCanvas v1.5.1 (file://localhost/~/Develop/LyricCanvas/README.md)",forHTTPHeaderField:"User-Agent")
        return request
    }
    private func fetch(_ t:Track, search:Bool) async throws -> Data? {
        try Task.checkCancellation()
        guard nextRequest <= Date() else { throw SourceError.busy }
        nextRequest = Date().addingTimeInterval(0.25)
        let (data,response) = try await session.data(for:Self.request(t,search:search))
        guard let r = response as? HTTPURLResponse else { throw SourceError.offline }
        if r.statusCode == 429 || r.statusCode == 503 {
            let delay = max(1,Double(r.value(forHTTPHeaderField:"Retry-After") ?? "") ?? 60)
            nextRequest = Date().addingTimeInterval(delay * Double.random(in:1.01...1.25))
            throw SourceError.busy
        }
        if r.statusCode == 404 { return nil }
        guard r.statusCode == 200, data.count < 8_000_000 else { throw SourceError.offline }
        return data
    }

    func find(_ t:Track) async throws -> [Line] {
        if let hit = cache[t.id] { return hit }
        var lines: [Line] = []
        if let data = try await fetch(t,search:false) {
            let record = try JSONDecoder().decode(Record.self,from:data)
            if LyricCredits.artist(t.artist) != "こっちのけんと" || record.matches(t) {
                if record.instrumental { throw SourceError.instrumental }
                lines = Lyrics.parse(record.syncedLyrics ?? "")
            }
        }
        for query in LyricCredits.searches(t) where lines.isEmpty {
            try await Task.sleep(nanoseconds:400_000_000)
            if let data = try await fetch(query,search:true) {
                let records = try JSONDecoder().decode([Record].self,from:data)
                for r in records where r.matches(t) {
                    lines = Lyrics.parse(r.syncedLyrics ?? "")
                    if !lines.isEmpty { break }
                }
            }
        }
        guard !lines.isEmpty else { throw SourceError.missing }
        if cache.count >= 32 { cache.removeAll() }
        cache[t.id] = lines
        return lines
    }
}

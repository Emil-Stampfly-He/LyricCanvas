import AppKit

// Chrome starts a separate copy of this executable with the extension origin as argv[1].
// Only fixed playback fields cross the boundary. No shell commands or network listener.
enum BrowserHost {
    static let origin="chrome-extension://acbacdcikfggkcclklkpefejmjibagjg/"
    static let directory=FileManager.default.temporaryDirectory.appendingPathComponent("LyricCanvasBrowser",isDirectory:true)
    static let lease=directory.appendingPathComponent("active")
    static func prepare() throws {
        try FileManager.default.createDirectory(at:directory,withIntermediateDirectories:true,attributes:[.posixPermissions:0o700])
    }
    static func install() throws -> URL {
        let folder=Library.appRoot.appendingPathComponent("Browser",isDirectory:true)
        try FileManager.default.createDirectory(at:folder,withIntermediateDirectories:true)
        for name in ["manifest.json","worker.js","player.js"] {
            guard let input=Bundle.main.resourceURL?.appendingPathComponent("Browser/"+name) else {throw CocoaError(.fileNoSuchFile)}
            try Data(contentsOf:input).write(to:folder.appendingPathComponent(name),options:.atomic)
        }
        let base=FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Application Support/Google/Chrome/NativeMessagingHosts")
        try FileManager.default.createDirectory(at:base,withIntermediateDirectories:true)
        let config:[String:Any]=["name":"app.lyriccanvas.player","description":"Lyric Canvas",
            "path":Bundle.main.executableURL!.path,"type":"stdio","allowed_origins":[origin]]
        try JSONSerialization.data(withJSONObject:config).write(to:base.appendingPathComponent("app.lyriccanvas.player.json"),options:.atomic)
        return folder
    }
    static func fresh(_ file:URL, window:Double=4)->Bool {
        guard let date=try? file.resourceValues(forKeys:[.contentModificationDateKey]).contentModificationDate else {return false}
        return abs(date.timeIntervalSinceNow)<window
    }
    static func receive(_ n:Int)->Data? {
        var data=Data()
        while data.count<n {
            let more=FileHandle.standardInput.readData(ofLength:n-data.count)
            if more.isEmpty {return nil}
            data.append(more)
        }
        return data
    }
    static func run() {
        let file=directory.appendingPathComponent(UUID().uuidString+".json")
        let command=file.appendingPathExtension("cmd")
        defer {try? FileManager.default.removeItem(at:file); try? FileManager.default.removeItem(at:command)}
        while let header=receive(4) {
            let size=Int(header.withUnsafeBytes{$0.loadUnaligned(as:UInt32.self)})
            guard size>0,size<=16384,let bytes=receive(size),
                  let state=try? JSONDecoder().decode(WebState.self,from:bytes),state.valid else {return}
            guard fresh(lease,window:6) else {continue}
            try? bytes.write(to:file,options:.atomic)
            if fresh(command),let payload=try? Data(contentsOf:command),payload.count<8192 {
                try? FileManager.default.removeItem(at:command)
                var n=UInt32(payload.count)
                FileHandle.standardOutput.write(withUnsafeBytes(of:&n){Data($0)}+payload)
            }
        }
    }
    static func snapshots(prefer:URL?=nil)->[PlaybackSource:(Reading,URL)] {
        try? prepare()
        try? Data().write(to:lease)
        var found=[PlaybackSource:(Reading,URL)]()
        for url in (try? FileManager.default.contentsOfDirectory(at:directory,includingPropertiesForKeys:nil)) ?? [] where url.pathExtension=="json" {
            guard fresh(url) else {try? FileManager.default.removeItem(at:url);continue}
            guard let data=try? Data(contentsOf:url),data.count<=16384,
                  let state=try? JSONDecoder().decode(WebState.self,from:data),state.valid else {continue}
            let site=state.site
            if let old=found[site] {
                if old.0.playing && !state.playing {continue}
                if old.0.playing==state.playing && url != prefer {continue}
            }
            let stamp=(try? url.resourceValues(forKeys:[.contentModificationDateKey]).contentModificationDate) ?? Date()
            var item=state.reading
            if state.playing {
                let lag=min(1.5,max(0,-stamp.timeIntervalSinceNow))
                item=Reading(track:item.track,playing:true,position:min(item.track.duration,item.position+lag*(state.rate ?? 1)))
            }
            found[site]=(item,url)
        }
        return found
    }
    static func send(_ command:String,to url:URL,track:Track)->Bool {
        let actions=["playpause":"toggle","next track":"next","previous track":"prev"]
        var packet:[String:Any]=["title":track.title,"artist":track.artist,"album":track.album,"at":Date().timeIntervalSince1970*1000]
        if let action=actions[command] {packet["action"]=action}
        else if command.hasPrefix("set player position to "),let value=Double(command.split(separator:" ").last ?? "") {
            packet["action"]="seek";packet["value"]=value
        } else {return false}
        guard fresh(url),let data=try? JSONSerialization.data(withJSONObject:packet) else {return false}
        do {try data.write(to:url.appendingPathExtension("cmd"),options:.atomic);return true} catch {return false}
    }
}
struct WebState:Decodable {
    let site:PlaybackSource
    let title,artist,album,cover:String
    let duration,position:Double
    let playing:Bool
    var rate:Double?=nil
    var valid:Bool {
        site.web && (0...16).contains(rate ?? 1) && !title.isEmpty && !artist.isEmpty && title.count<=512 && artist.count<=512 &&
        album.count<=512 && duration>0 && duration<86400 && position>=0 && position<=duration+1
    }
    var reading:Reading {
        let t=Track(id:"\(site.rawValue):track:\(artist)\u{1f}\(title)\u{1f}\(album)",title:title,artist:artist,
                    album:album,owner:"",duration:duration,cover:cover)
        return Reading(track:t,playing:playing,position:min(position,duration))
    }
}

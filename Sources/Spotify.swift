import AppKit

struct Reading {
    let track: Track
    let playing: Bool
    let position: Double
}
enum PlayerFailure: Error {
    case closed, idle, permission, script(String)
}

final class MediaBridge {
    let service:PlaybackSource
    init(_ service:PlaybackSource) {self.service=service}
    private let queue = DispatchQueue(label:"local.lyric.playback")
    private var reader: NSAppleScript?
    static let spotifyScript = """
        if application id "com.spotify.client" is not running then return "closed"
        with timeout of 3 seconds
            tell application id "com.spotify.client"
                if player state is stopped then return "idle"
                set lcCurrentItem to current track
                set albumCreator to ""
                set art to ""
                try
                    set albumCreator to album artist of lcCurrentItem
                end try
                try
                    set art to artwork url of lcCurrentItem
                end try
                return {id of lcCurrentItem, name of lcCurrentItem, artist of lcCurrentItem, album of lcCurrentItem, albumCreator, duration of lcCurrentItem, art, player state is playing, player position}
            end tell
        end timeout
        """
    static let musicScript = """
        if application id "com.apple.Music" is not running then return "closed"
        with timeout of 3 seconds
            tell application id "com.apple.Music"
                set playbackState to player state
                if playbackState is stopped then return "idle"
                set lcCurrentItem to current track
                set songID to ""
                set albumCreator to ""
                set albumTitle to ""
                set performer to ""
                set trackLength to 0
                try
                    set songID to persistent ID of lcCurrentItem
                end try
                try
                    set albumCreator to album artist of lcCurrentItem
                end try
                try
                    set albumTitle to album of lcCurrentItem
                end try
                try
                    set performer to artist of lcCurrentItem
                end try
                try
                    set trackLength to duration of lcCurrentItem
                end try
                return {songID, name of lcCurrentItem, performer, albumTitle, albumCreator, trackLength, "", playbackState is playing, player position}
            end tell
        end timeout
        """
    static let artworkScript = """
        if application id "com.apple.Music" is not running then return "closed"
        with timeout of 3 seconds
            tell application id "com.apple.Music"
                set lcCurrentItem to current track
                set songTitle to name of lcCurrentItem
                set performer to artist of lcCurrentItem
                set albumTitle to album of lcCurrentItem
                try
                    set coverBytes to raw data of artwork 1 of lcCurrentItem
                on error
                    set coverBytes to data of artwork 1 of lcCurrentItem
                end try
                if name of current track is not songTitle then return "changed"
                return {songTitle, performer, albumTitle, coverBytes}
            end tell
        end timeout
        """
    private static func field(_ d:NSAppleEventDescriptor,_ i:Int)->String {
        let s=d.atIndex(i)?.stringValue ?? ""
        return s=="missing value" ? "" : s
    }
    func decode(_ d:NSAppleEventDescriptor) -> Result<Reading,PlayerFailure> {
        guard d.numberOfItems == 9 else {return .failure(d.stringValue=="closed" ? .closed : .idle)}
        func str(_ i:Int)->String { Self.field(d,i) }
        guard !str(2).isEmpty else {return .failure(.idle)}
        let length=d.atIndex(6)?.doubleValue ?? 0
        let seconds=service == .music ? length : length/1000
        guard seconds.isFinite, seconds>0 else {return .failure(.idle)}
        var id=str(1)
        if service == .music {
            // Streamed tracks may have no library ID, or share a placeholder.
            let metadata=[str(2),str(3),str(4)].joined(separator:"\u{1f}")
            id="music:track:"+id+":"+metadata
        }
        guard !id.isEmpty else {return .failure(.idle)}
        let t=Track(id:id,title:str(2),artist:str(3),album:str(4),owner:str(5),
                    duration:max(1,seconds),cover:str(7))
        let position=d.atIndex(9)?.doubleValue ?? 0
        return .success(Reading(track:t,playing:d.atIndex(8)?.booleanValue ?? false,position:min(seconds,max(0,position))))
    }
    static func artworkData(_ d:NSAppleEventDescriptor,for t:Track)->Data? {
        guard d.numberOfItems==4, field(d,1)==t.title, field(d,2)==t.artist, field(d,3)==t.album else {return nil}
        return d.atIndex(4)?.data
    }
    func artwork(for t:Track) async -> Data? {
        guard service == .music else {return nil}
        return await withCheckedContinuation { continuation in
            queue.async {
                var error:NSDictionary?
                let d=NSAppleScript(source:Self.artworkScript)?.executeAndReturnError(&error)
                continuation.resume(returning:d.flatMap{ Self.artworkData($0,for:t) })
            }
        }
    }
    func read(_ completion:@escaping (Result<Reading,PlayerFailure>)->Void) {
        guard !NSRunningApplication.runningApplications(withBundleIdentifier:service.bundleID).isEmpty else {
            completion(.failure(.closed)); return
        }
        queue.async {
            if self.reader == nil { self.reader = NSAppleScript(source:self.service == .music ? Self.musicScript : Self.spotifyScript) }
            var error: NSDictionary?
            let d = self.reader?.executeAndReturnError(&error)
            let result: Result<Reading,PlayerFailure>
            if let e = error {
                let code = e[NSAppleScript.errorNumber] as? Int ?? 0
                switch code {
                case -1743,-1744: result = .failure(.permission)
                case -1728,-1700: result = .failure(.idle)
                case -600: result = .failure(.closed)
                default: result = .failure(.script("\(self.service.name) 暂未响应（\(code)）"))
                }
            } else if let d { result = self.decode(d) }
            else { result = .failure(.script("未读取到播放信息")) }
            DispatchQueue.main.async { completion(result) }
        }
    }
    func commandScript(_ command:String)->String {
        """
        if application id "\(service.bundleID)" is running then
            with timeout of 3 seconds
                tell application id "\(service.bundleID)" to \(command)
            end timeout
        end if
        """
    }
    func send(_ command:String, done:@escaping (Bool)->Void) {
        queue.async {
            var error:NSDictionary?
            let script=NSAppleScript(source:self.commandScript(command))
            script?.executeAndReturnError(&error)
            let ok=script != nil && error == nil
            DispatchQueue.main.asyncAfter(deadline:.now()+0.15){done(ok)}
        }
    }
}

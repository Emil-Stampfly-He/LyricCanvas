import SwiftUI
import AVFoundation

@main struct PhoneChecks {
    @MainActor static func main() async throws {
        let _ = NSApplication.shared
        let id = UUID().uuidString
        for host in ["127.0.0.1","10.0.0.1.example.com","8.8.8.8","localhost","user@10.1.1.1","192.168.1.999","172.32.1.5"] {
            precondition(MacConnection("http://\(host):4000/\(id)/") == nil)
        }
        let url = "http://192.168.0.1:12345/\(id)/"
        precondition(MacConnection(url) != nil && MacConnection(url+"state") == nil)
        let folder = URL(fileURLWithPath:"work/ios/client")
        try FileManager.default.createDirectory(at:folder,withIntermediateDirectories:true)
        let model = PlayerModel(directory:folder)
        precondition(model.text(0) == Lyrics.preview(0)[3].text)
        model.control(.next)
        precondition(model.track == Track.previews[1])
        let wav = folder.appendingPathComponent("test.wav")
        let format = AVAudioFormat(standardFormatWithSampleRate:44100,channels:1)!
        do {
            let file = try AVAudioFile(forWriting:wav,settings:format.settings)
            let pcm = AVAudioPCMBuffer(pcmFormat:format,frameCapacity:88200)!
            pcm.frameLength = 88200
            pcm.floatChannelData![0].initialize(repeating:0,count:88200)
            try file.write(from:pcm)
        }
        try model.openAudio(wav)
        let lrc = folder.appendingPathComponent("test.lrc")
        try "[00:00]Intro\n[00:01]Line 2\n[00:01]第二行".write(to:lrc,atomically:true,encoding:.utf8)
        try model.importLyrics(lrc,for:model.track.id)
        model.seek(1.2)
        precondition(model.text(0)=="Line 2\n第二行")
        try model.openAudio(wav)
        precondition(model.lines.count==2)
        print("Local audio, lyric persistence, seek, bilingual lines and link validation OK")
        if CommandLine.arguments.count>1 {
            let value=try String(contentsOfFile:CommandLine.arguments[1],encoding:.utf8)
            let client=MacConnection(value,testLoopback:true)!
            let initial=try await client.state()
            let picture=try await client.cover(initial.cover)
            precondition(NSImage(data:picture) != nil)
            try await client.send(.toggle)
            let paused=try await client.state()
            precondition(initial.playing != paused.playing)
            try await client.send(.next)
            let next=try await client.state()
            precondition(next.title != initial.title)
            try await client.send(.previous)
            model.start(client)
            try await Task.sleep(nanoseconds:1_000_000_000)
            precondition(model.remote?.title==initial.title && model.art != nil)
            model.disconnect()
            try await Task.sleep(nanoseconds:600_000_000)
            precondition(model.mode == .demo && model.remote == nil)
            print("Mac server state, cover, pause, next, previous and disconnect OK")
        }
        for size in [CGSize(width:390,height:760), CGSize(width:754,height:369)] {
            let renderer=ImageRenderer(content:PhoneHome().environment(\.colorScheme,.dark).frame(width:size.width,height:size.height))
            let rep=NSBitmapImageRep(cgImage:renderer.cgImage!)
            try rep.representation(using:.png,properties:[:])!.write(to:folder.appendingPathComponent("phone-\(Int(size.width)).png"))
        }
    }
}

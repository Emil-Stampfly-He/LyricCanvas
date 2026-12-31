import AppKit
import SwiftUI

// App-level smoke test with no Apple Events, network, sound or changes to user preferences.
MainActor.assumeIsolated {
    TypefaceLibrary.bootstrap(URL(fileURLWithPath:"Resources/Fonts"))
    let app = App()
    let player = app.player
    app.window = NSWindow(contentRect:NSRect(x:0,y:0,width:980,height:600),styleMask:[.titled],backing:.buffered,defer:false)
    app.floatItem = NSMenuItem()
    app.deskItem = NSMenuItem()
    if NSRunningApplication.runningApplications(withBundleIdentifier:PlaybackSource.music.bundleID).isEmpty {
        player.connect(.music)
        precondition(player.service == .music && player.track == nil && player.notice.contains("打开 Apple Music"))
        player.demo(0)
        precondition(!player.prefs.live && player.service == .music)
        player.connect()
        precondition(player.prefs.live && player.service == .music && !player.playing)
        player.prefs.playbackSource=nil
        precondition(player.service == .spotify)
        print("Music closed, demo, reconnect and legacy source OK")
    }
    player.demo(2)
    player.toggle()
    player.lines = Lyrics.parse("[00:00.00]一\n[00:01.50]二\n[00:02.50]三")
    player.seek(1.8)
    precondition(player.current == "二" && !player.playing)
    player.toggle()
    player.seek(2.81)
    player.tick()
    precondition(player.current == "三" && player.playing)
    player.seek(0.4)
    precondition(player.current == "一")
    player.demo(0)
    player.art = NSImage(contentsOfFile:"work/Scene0.png")
    player.prefs.showRibbon=true
    player.prefs.barY=nil
    player.lines = [Line(time:0,text:"a little heart in the morning light")]
    precondition(Lettering.compose("abcdefghijklmnopqrstuvwxyz 1234567890!") != nil)
    precondition(Lettering.compose("中文") == nil)
    app.toggleFloat()
    func capture(_ panel:NSWindow, _ name:String) {
        RunLoop.current.run(until:Date().addingTimeInterval(0.5))
        let view = panel.contentView!
        let b = view.bitmapImageRepForCachingDisplay(in:view.bounds)!
        view.cacheDisplay(in:view.bounds,to:b)
        let data = b.representation(using:.png,properties:[:])!
        precondition(data.count>3000)
        try! data.write(to:URL(fileURLWithPath:"work/"+name+".png"))
    }
    let mini = app.mini!
    precondition(mini.isVisible && mini.ignoresMouseEvents && mini.level == .floating)
    precondition(abs(mini.frame.maxY - mini.screen!.visibleFrame.maxY)<2)
    let visible=mini.screen!.visibleFrame
    app.adjustBar(scale:0.55,opacity:0.62)
    let compactFrame=mini.frame
    precondition(abs(compactFrame.midX-visible.midX)<1 && abs(compactFrame.width-visible.width*0.55)<1)
    capture(mini,"Floating")
    app.showBarControls()
    capture(app.controls!,"BarControls")
    app.controls?.close()
    app.adjustBar(scale:1,opacity:1)
    precondition(abs(mini.frame.height*0.55-compactFrame.height)<1)
    capture(mini,"Original")
    player.prefs.barX=1;player.prefs.barY=1
    app.adjustBar(scale:0.30,opacity:0.15)
    precondition(abs(mini.frame.maxX-visible.maxX)<1 && abs(mini.frame.minY-visible.minY)<1)
    app.resetBar()
    app.adjustBar(scale:0.55,opacity:0.62)
    precondition(abs(mini.frame.midX-visible.midX)<1 && abs(mini.frame.maxY-visible.maxY)<1)
    print("Scale, opacity, corner placement and reset OK")
    app.toggleMove()
    precondition(!mini.ignoresMouseEvents)
    app.toggleMove()
    precondition(mini.ignoresMouseEvents)
    player.lines = [Line(time:0,text:"we drew a little city on the window while the last train went by")]
    capture(mini,"Long")
    player.lines = [Line(time:0,text:"月光落在衣袖\nMoonlight on my sleeve")]
    capture(mini,"Bilingual")
    player.lines = [Line(time:0,text:"A little heart in the morning light")]
    player.track?.owner = "Sabrina Carpenter"
    player.track?.album = "Short n' Sweet"
    player.track?.id = "mock"
    capture(mini,"Script")
    player.prefs.floatSize=27
    player.art=nil
    for (artist,album,example,file) in [
        ("ADÉLA","PRIMA","PRIMA","Flint"),
        ("ADÉLA","PRIMA","A NEW CITY AFTER DARK","FlintSample"),
        ("The Weeknd","Starboy","Starboy · A city under electric skies","Solar"),
        ("Ariana Grande","petal","petal   a little garden for the moon","Petal"),
        ("The Weeknd","After Hours","After Hours    Another neon sunrise","Vesper"),
        ("The Weeknd","Hurry Up Tomorrow","Hurry Up Tomorrow   Will we cross the city?","Hurry"),
        ("The Weeknd","Dawn FM","dawn fm   the glow across the avenue","Dawn")] {
        var t=Track.previews[0]
        t.id="fixture"; t.artist=artist;t.owner=artist;t.album=album;t.title=album
        player.track=t
        player.match=Concepts.find(t)!
        precondition(NSFont(name:player.face,size:32) != nil, player.face)
        player.lines=[Line(time:0,text:example)]
        capture(mini,file)
    }
    // An F has much more ink at its top than at its foot. Check the full window
    // with the overlay running, including preroll, advancing and backward seeking.
    do {
        let t=Track(id:"fixture",title:"Problem",artist:"Ariana Grande",album:"My Everything (Deluxe)",owner:"Ariana Grande",duration:180)
        player.track=t
        player.match=Concepts.find(t)!
        precondition(player.face=="Didot")
        player.lines=(1...6).map{Line(time:Double($0)*2,text:"FFFF")}
        let panel=NSPanel(contentRect:NSRect(x:0,y:0,width:980,height:660),styleMask:[.borderless],backing:.buffered,defer:false)
        panel.contentView=NSHostingView(rootView:CanvasView(m:player,app:app).frame(width:980,height:660))
        panel.orderFront(nil)
        for (name,time) in [("Before",1.0),("Current",6.2),("Back",1.0)] {
            player.seek(time)
            capture(panel,"Didot"+name)
            let b=NSBitmapImageRep(data:try! Data(contentsOf:URL(fileURLWithPath:"work/Didot"+name+".png")))!
            let scale=CGFloat(b.pixelsWide)/980
            let rows=(Int(110*scale)..<Int(515*scale)).map { y in
                (Int(465*scale)..<Int(670*scale)).reduce(0) { n,x in
                    n + (b.colorAt(x:x,y:y)!.redComponent>0.30 ? 1 : 0)
                }
            }
            var bands=[[Int]]()
            for (y,n) in rows.enumerated() where n>0 {
                if y==0 || rows[y-1]==0 {bands.append([])}
                bands[bands.count-1].append(n)
            }
            let glyphs=bands.filter{$0.count>Int(14*scale) && $0.max()!>Int(32*scale)}
            print("Didot",name,glyphs.count,"visible rows")
            precondition(glyphs.count >= (time < 2 ? 2 : 3))
            for band in glyphs {
                let third=band.count/3
                precondition(band.prefix(third).reduce(0,+) > band.suffix(third).reduce(0,+),"Vertically inverted lyric")
            }
        }
        panel.orderOut(nil)
    }
    var copy=Track.previews[0]
    copy.id="fixture";copy.album="you seem pretty sad for a girl so in love";copy.artist="Olivia Rodrigo"
    precondition(RibbonStyle.resolve(copy,Appearance()) == .loops)
    copy.album="GUTS";precondition(RibbonStyle.resolve(copy,Appearance()) == .album)
    player.prefs.showRibbon=false
    app.toggleDesktop()
    let desk=app.desk!
    precondition(!mini.isVisible && desk.isVisible && desk.ignoresMouseEvents && desk.level.rawValue < NSWindow.Level.normal.rawValue)
    player.demo(2)
    player.art = NSImage(contentsOfFile:"work/Scene2.png")
    precondition(abs(desk.frame.width-compactFrame.width)<1)
    capture(desk,"Desktop")
    app.toggleDesktop()
    precondition(!mini.isVisible && !desk.isVisible)
    app.typeGallery()
    capture(app.gallery!,"Specimens")
    let rows=TypeGallery.rows
    let exported=rows.map { t -> [String:String] in
        let m=Concepts.find(t)!
        let face=RibbonStyle.resolve(t,Appearance()).face(m.font)
        let family=NSFont(name:face,size:22)?.familyName ?? face
        return ["artist":t.artist,"album":t.album,"family":family,"font":face,"color":String(format:"#%06x",m.treatment.color),"case":m.treatment.casing.rawValue]
    }
    try! JSONSerialization.data(withJSONObject:exported,options:[.prettyPrinted,.sortedKeys]).write(to:URL(fileURLWithPath:"work/styles.json"))
    for start in stride(from:0,to:rows.count,by:8) {
        let page=Array(rows.dropFirst(start).prefix(8))
        for t in page {
            let choice=Concepts.find(t)!
            precondition(NSFont(name:RibbonStyle.resolve(t,Appearance()).face(choice.font),size:30) != nil,t.album)
        }
        let proof=VStack(spacing:0) {
            ForEach(page,id: \.albumKey){ t in TypeGallery.specimen(t,sample:"") }
        }.padding(.horizontal,24).frame(width:910,height:744).background(Color(hex:0x121215)).preferredColorScheme(.dark)
        let pane=NSPanel(contentRect:NSRect(x:0,y:0,width:910,height:744),styleMask:[.borderless],backing:.buffered,defer:false)
        pane.contentView=NSHostingView(rootView:proof)
        capture(pane,"Collection-\(start/8+1)")
        pane.orderOut(nil)
    }
    print("Verified",rows.count,"gallery entries")
    app.gallery?.close()
    do {
        let root=URL(fileURLWithPath:"work").appendingPathComponent(UUID().uuidString)
        defer {try? FileManager.default.removeItem(at:root)}
        let model=Player(library:Library(root:root))
        model.demo(0)
        model.art=NSImage(contentsOfFile:"work/Scene0.png")
        let t=model.track!
        let link=model.assistant
        precondition(!FileManager.default.fileExists(atPath:root.path))
        _=try! link.start(t,art:model.art,root:root)
        let request=link.request!,dir=link.directory!
        precondition(FileManager.default.fileExists(atPath:dir.appendingPathComponent("cover.jpg").path))
        let message=try! String(contentsOf:dir.appendingPathComponent("request.txt"),encoding:.utf8)
        precondition(message.contains(request.id) && !message.contains(model.current))
        let raw="""
        {"id":"\(request.id)","font":"Georgia-Bold","color":"#FFF1D8","edge":"#211522","casing":"keep","tracking":0.01,"width":1.0,"glow":0.0,"reason":"暖色印刷"}
        """
        for bad in [raw.replacingOccurrences(of:request.id,with:"wrong"),raw.replacingOccurrences(of:"Georgia-Bold",with:"unknown"),raw.replacingOccurrences(of:"1.0",with:"1000"),"{}"] {
            link.accept(Data(bad.utf8))
            precondition(link.draft==nil)
        }
        let before=model.face
        try! raw.write(to:dir.appendingPathComponent("answer.json"),atomically:true,encoding:.utf8)
        RunLoop.current.run(until:Date().addingTimeInterval(1.6))
        precondition(link.draft?.font=="Georgia-Bold" && model.face==before)
        let pane=NSPanel(contentRect:NSRect(x:0,y:0,width:364,height:385),styleMask:[.borderless],backing:.buffered,defer:false)
        pane.contentView=NSHostingView(rootView:AssistantPane(m:model,link:link).padding(18).frame(width:364,height:385).background(Color(hex:0x202126)).preferredColorScheme(.dark))
        capture(pane,"AssistantPane")
        model.applyAssistant()
        precondition(model.face=="Georgia-Bold" && model.folder.load().styles[t.albumKey]?.reference?.font=="Georgia-Bold")
        let fresh=link.prepare(t,art:nil)
        let fenced=" ```json\n"+raw.replacingOccurrences(of:request.id,with:fresh.id)+"\n```"
        link.accept(Data(fenced.utf8))
        precondition(link.draft != nil)
        model.demo(1)
        precondition(link.draft==nil && link.request==nil)
        let standalone=Library.dataRoot(bundle:URL(fileURLWithPath:"/Applications/Lyric Canvas.app"),support:root)
        precondition(standalone.path==root.appendingPathComponent("LyricCanvas").path)
        print("Assistant file round trip, validation, chat JSON, preview, persistence, track switch and standalone storage OK")
    }
    if AutoType.available && CommandLine.arguments.contains("--test-ai") {
        let root=URL(fileURLWithPath:"work").appendingPathComponent(UUID().uuidString)
        try! FileManager.default.createDirectory(at:root,withIntermediateDirectories:true)
        defer { try? FileManager.default.removeItem(at:root) }
        let player=Player(library:Library(root:root))
        var t=Track.previews[0]
        t.id="music:track:ai-test";t.album="Sunset Studies";t.owner="Fixture"
        player.track=t
        player.art=NSImage(contentsOfFile:"work/Scene0.png")
        player.prefs.localAI=true
        player.match=Matcher.provisional(t)
        @MainActor func waitForAI() {
            let end=Date().addingTimeInterval(45)
            while player.aiBusy && Date()<end {RunLoop.current.run(until:Date().addingTimeInterval(0.1))}
            precondition(!player.aiBusy, "Model timeout")
        }
        player.runAI()
        waitForAI()
        precondition(player.automaticDesign != nil,player.aiStatus)
        let first=player.face
        let cached=Player(library:Library(root:root))
        cached.track=t
        cached.runAI()
        precondition(!cached.aiBusy && cached.face==first && cached.automaticDesign != nil)
        cached.toggleAI(false)
        precondition(cached.automaticDesign==nil)
        cached.track=Track(id:"spotify:track:example",title:"Test",artist:"The Weeknd",album:"Starboy",owner:"The Weeknd",duration:200)
        cached.toggleAI(true)
        precondition(!cached.aiBusy && cached.automaticDesign==nil)
        player.runAI(preview:true)
        waitForAI()
        precondition(player.face==first && player.suggestion != nil && player.suggestion?.font != first)
        let pane=NSPanel(contentRect:NSRect(x:0,y:0,width:368,height:330),styleMask:[.titled],backing:.buffered,defer:false)
        pane.contentView=NSHostingView(rootView:AIControls(m:player).padding().frame(width:368,height:330).background(Color(hex:0x202126)).preferredColorScheme(.dark))
        capture(pane,"AIControls")
        player.useSuggestion()
        precondition(player.face != first)
        print("Local AI automatic, preview and apply OK",first,player.face)
    }
    print("Playback, seek, header position, lettering, languages, lock and overlays OK")
}

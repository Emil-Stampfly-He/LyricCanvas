import AppKit
import Foundation

@main struct Verify {
    static func main() throws {
    TypefaceLibrary.bootstrap(URL(fileURLWithPath:"Resources/Fonts"))
        precondition(PlaybackSource.choose([.spotify:false,.youtube:true],current:.spotify) == .youtube)
        precondition(PlaybackSource.choose([.spotify:true,.cloud:true],current:.cloud) == .cloud)
        precondition(PlaybackSource.choose([.netease:false],current:nil) == .netease)
        precondition(PlaybackSource.choose([:],current:.spotify) == nil)
        let web=WebState(site:.youtube,title:"Demo",artist:"The Weeknd",album:"Starboy",cover:"",duration:100,position:10,playing:true)
        precondition(web.valid && web.reading.track.canMatchArt && web.reading.track.id.hasPrefix("youtube:track:"))
        precondition(!WebState(site:.music,title:"x",artist:"A",album:"",cover:"",duration:100,position:5,playing:false).valid)
        precondition(CloudClient.time("02:25")==145 && CloudClient.time("2:68")==nil)
        print("Source switching, browser metadata, native timing OK")
        for e in CollectionType.entries {
            let track=Track(id:"check",title:"",artist:e.artist,album:e.title,owner:e.artist,duration:1)
            if NSFont(name:e.match.font,size:32)==nil || Match.preset(track)?.font != e.match.font {
                fatalError("Missing font or match: "+e.title+" "+e.match.font)
            }
        }
        for (album, expected) in [("Positions (Deluxe)","positions"),("Dangerous Woman (Tenth Anniversary Edition)","Dangerous Woman"),("eternal sunshine deluxe: brighter days ahead","eternal sunshine deluxe: brighter days ahead"),("the eternal sunshine tour live","the eternal sunshine tour live"),("thank u, next","thank u, next"),("My Everything (Deluxe)","My Everything")] {
            let t=Track(id:"test", title:"test", artist:"Ariana Grande",album:album,owner:"Ariana Grande",duration:1)
            let face=CollectionType.entries.first{$0.title==expected}!.match.font
            precondition(Match.preset(t)?.font==face,album)
        }
        print("Verified",CollectionType.entries.count,"collection styles and edition aliases")
        let lines = Lyrics.parse("[offset:100]\n[00:03][00:01.50]one\n[00:01.500]译文\n[00:02.2]\n[00:04.010]<00:04.010>two")
        let directory = URL(fileURLWithPath:"work").appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at:directory) }
        let lib = Library(root:directory)
        let original = Track.previews[0]
        let imported = try lib.store(Data("[00:01.50]Hi".utf8),for:original)
        precondition(imported == [Line(time:1.5,text:"Hi")])
        do { _ = try lib.store(Data("invalid".utf8),for:original); fatalError() } catch SourceError.invalid {}
        let stored = try String(contentsOf:lib.file(original),encoding:.utf8)
        precondition(stored == "[00:01.50]Hi")
        var prefs = Preferences()
        prefs.styles[original.albumKey] = Appearance(font:"Didot",theme:3,size:1.25)
        prefs.corrections[original.key] = 0.25
        try lib.save(prefs)
        let saved = lib.load()
        precondition(saved.styles[original.albumKey]?.font == "Didot" && saved.corrections[original.key] == 0.25)
        var special = original
        special.title = "日 + 夜 & Rain"
        let url = FinderService.request(special,search:false).url!
        precondition(url.absoluteString.contains("%2B") && url.absoluteString.contains("%26"))
        let json = #"{"trackName":"Letters at Dusk","artistName":"Mara Vale","instrumental":false,"duration":48,"syncedLyrics":"[00:00.50]An original line"}"#
        let song = try JSONDecoder().decode(Record.self,from:Data(json.utf8))
        precondition(song.matches(original) && !song.matches(special))
        precondition(Lyrics.parse(song.syncedLyrics!).first?.time == 0.5)
        var japanese=Track(id:"fixture",title:"はいよろこんで",artist:"Kocchi no Kento",album:"はいよろこんで",owner:"",duration:161.8)
        let jpRecord=Record(albumName:"はいよろこんで",syncedLyrics:nil,instrumental:false,duration:162,trackName:"はいよろこんで",artistName:"こっちのけんと")
        let queries=LyricCredits.searches(japanese)
        precondition(queries.count==2 && queries[1].artist=="こっちのけんと" && jpRecord.matches(japanese))
        precondition(LyricCredits.searches(queries[1]).count==1)
        japanese.title="Hai Yorokonde"
        precondition(jpRecord.matches(japanese))
        let english=Record(albumName:"Hai Yorokonde (English ver)",syncedLyrics:nil,instrumental:false,duration:161,trackName:"Hai Yorokonde",artistName:"Kocchi no Kento")
        precondition(!english.matches(japanese))
        japanese.duration=157
        precondition(!jpRecord.matches(japanese))
        japanese.duration=162;japanese.artist="Another singer"
        precondition(!jpRecord.matches(japanese))
        print("Japanese and Latin credits, timing, cover and English version guards OK")
        var error:NSDictionary?
        precondition(NSAppleScript(source:MediaBridge.spotifyScript)!.compileAndReturnError(&error),String(describing:error))
        let script = NSAppleScript(source:#"return {"track:sample", "Title", "Artist", "Album", "Owner", 185234, "https://i.scdn.co/example", true, 31.25}"#)!
        let data = script.executeAndReturnError(&error)
        let r = try MediaBridge(.spotify).decode(data).get()
        precondition(r.playing && r.position == 31.25 && r.track.duration == 185.234 && r.track.owner == "Owner")
        print("LRC, preferences, query, response, AppleScript, player position OK")
        let apple=MediaBridge(.music)
        for scriptText in [MediaBridge.musicScript,MediaBridge.artworkScript]+["playpause","previous track","next track","set player position to 17.25"].map(apple.commandScript) {
            var compileError:NSDictionary?
            guard let script=NSAppleScript(source:scriptText),script.compileAndReturnError(&compileError) else {
                fatalError("Apple Music script: "+String(describing:compileError))
            }
        }
        let musicFixture=NSAppleScript(source:#"return {missing value, "Title", "Artist", "Starboy", "The Weeknd", 185.234, "", false, 31.25}"#)!
        let payload=musicFixture.executeAndReturnError(&error)
        let reading=try apple.decode(payload).get()
        precondition(!reading.playing && reading.position==31.25 && reading.track.duration==185.234)
        precondition(reading.track.canMatchArt && reading.track.id.hasPrefix("music:track:"))
        precondition(Match.preset(reading.track)?.font=="CanvasSolar-Black")
        let picture=NSAppleEventDescriptor.list()
        for word in ["Title","Artist","Starboy"] {picture.insert(NSAppleEventDescriptor(string:word),at:0)}
        let png=try Data(contentsOf:URL(fileURLWithPath:"work/Scene0.png"))
        picture.insert(NSAppleEventDescriptor(descriptorType:0x74647461,data:png)!,at:0)
        precondition(MediaBridge.artworkData(picture,for:reading.track)==png)
        var different=reading.track;different.album="Other"
        precondition(MediaBridge.artworkData(picture,for:different)==nil)
        var chosen=Preferences()
        chosen.playbackSource = .music
        try lib.save(chosen)
        precondition(lib.load().playbackSource == .music)
        print("Apple Music scripts, seconds, streaming ID, album preset, artwork guard and saved source OK")
        var prima=Track(id:"spotify:track:fixture",title:"Test",artist:"ADÉLA",album:"PRIMA",owner:"ADÉLA",duration:180)
        precondition(Match.preset(prima)?.font=="CanvasFlint-Regular")
        prima.owner="Another performer"
        precondition(Match.preset(prima)==nil)
        var title=Match.fallback
        title.coverTitle=true
        var promo=Match.fallback
        promo.score=1
        precondition(!title.permitsCampaign(promo))
        print("PRIMA and exact cover title priority OK")
        let album="DeBÍ TiRAR MáS FOToS"
        var dto=Track(id:"music:track:test",title:"Test",artist:"Bad Bunny",album:album,owner:"Bad Bunny",duration:200)
        precondition(Match.preset(dto)==nil)
        let logo=VisualSearch.Page(key:"File:logo.svg",title:"Bad Bunny - Debí Tirar Más Fotos (logo).svg",excerpt:"",thumbnail:nil)
        precondition(VisualSearch.related(logo,dto))
        dto.owner="A different artist"
        precondition(!VisualSearch.related(logo,dto))
        precondition(VisualSearch.trusted("https://thumb.wikimedia.org.fake.test/wikipedia/image.jpg")==nil)
        precondition(VisualSearch.trusted("https://upload.wikimedia.org/wikipedia/commons/logo.png") != nil)
        var treatment=Treatment()
        treatment.mixedTitle=Treatment.pattern(album)
        precondition(treatment.format(album)==album && treatment.format("Una tarde")=="UnA TaRDE")
        precondition(Treatment.pattern("A Normal Title")==nil && Treatment.pattern("PRIMA")==nil)
        let oldCache=try JSONDecoder().decode(ArtCache.self,from:Data(#"{"date":999999999}"#.utf8))
        precondition(!oldCache.active && ArtCache(date:Date(),result:nil).active)
        print("Mixed case, source restrictions, artist filtering and cache migration OK")
        let artist = "The Weeknd"
        let star=Track(id:"spotify:track:test",title:"Test",artist:artist+", Guest",album:"Starboy (Deluxe)",owner:artist,duration:101)
        precondition(Concepts.find(star)?.font == "CanvasSolar-Black")
        precondition(Concepts.find(star)?.treatment.casing == .upper)
        var other=star
        other.owner="Not the Weeknd"
        precondition(Concepts.find(other)==nil)
        let sample = #"{"resources":{"results":{"products":[{"title":"STARBOY poster","url":"/products/star?track=1","vendor":"The Weeknd","image":"https://cdn.shopify.com/s/files/example.jpg"},{"title":"STARBOY shirt","url":"/products/wrong","vendor":"Someone else","image":"https://cdn.shopify.com/s/files/example2.jpg"},{"title":"STARBOY CD","url":"/products/block","vendor":"The Weeknd","image":"https://invalid.example/bad.png"}]}}}"#
        let items = Campaign.candidates(Data(sample.utf8),host:"shop.umusic.ca",t:star)
        precondition(items.count==1 && items.first?.source.absoluteString=="https://shop.umusic.ca/products/star")
        let mock=SavedDesign(Concepts.find(star)!)
        let bytes=try JSONEncoder().encode(mock)
        let clone=try JSONDecoder().decode(SavedDesign.self,from:bytes)
        precondition(clone==mock)
        let old=try JSONDecoder().decode(Preferences.self,from:Data(#"{"live":true,"online":true,"floatSize":18,"styles":{"sample":{"font":"Didot","theme":4,"size":1}},"showRibbon":false,"corrections":{}}"#.utf8))
        precondition(old.styles["sample"]?.font=="Didot" && old.showRibbon==false && old.floatSize==18)
        precondition(old.scale==0.55 && old.opacity==0.62)
        var adjusted=old
        adjusted.barX=0.72;adjusted.barScale=0.41;adjusted.barOpacity=0.38
        try lib.save(adjusted)
        let again=lib.load()
        precondition(again.scale==0.41 && again.opacity==0.38 && again.barX==0.72 && again.floatSize==18)
        let font=try TypefaceLibrary.saveFont(URL(fileURLWithPath:"Resources/Fonts/MonteCarlo-Regular.ttf"),in:directory.appendingPathComponent("Fonts"))
        precondition(font=="MonteCarlo-Regular")
        print("Album disambiguation, artwork sources, style cache, v1.1 migration, local font import OK")
        precondition(lines.count == 4 && lines[0].text == "one\n译文" && lines[1].text == "" && lines[3].text == "two")
        precondition(Lyrics.index(at:1.39,in:lines) == -1 && Lyrics.index(at:1.4,in:lines) == 0 && Lyrics.index(at:30,in:lines) == 3)
        for i in 0...2 {
            var t = Track.previews[i]
            let image = Matcher.decode(try Data(contentsOf:URL(fileURLWithPath:"work/Scene\(i).png")))!
            print("Preset",Match.preset(t)!.font)
            t.owner = "Unlisted"
            let m = Matcher.analyze(image,t)
            print("Vision",m.why,m.font)
            precondition(m.font == Match.preset(Track.previews[i])!.font)
        }
        let unknown=Track(id:"fixture",title:"Track",artist:"Test",album:"Untitled",owner:"Test",duration:20)
        var families=Set<String>()
        for rgb in [0x101010,0x132358,0x561018,0xf3cfda,0xfdc610,0x739ecc,0xb28062] {
            let ctx=CGContext(data:nil,width:96,height:96,bitsPerComponent:8,bytesPerRow:384,space:CGColorSpaceCreateDeviceRGB(),bitmapInfo:CGImageAlphaInfo.noneSkipLast.rawValue)!
            ctx.setFillColor(red:CGFloat(rgb>>16)/255,green:CGFloat(rgb>>8 & 255)/255,blue:CGFloat(rgb & 255)/255,alpha:1)
            ctx.fill(CGRect(x:0,y:0,width:96,height:96))
            let image=ctx.makeImage()!
            let match=Matcher.analyze(image,unknown)
            var next=unknown; next.title="Second";next.id="other"
            let again=Matcher.coverStyle(image,next)
            precondition(match.score==0 && match.font==again.font && match.treatment==again.treatment)
            precondition(NSFont(name:match.font,size:32) != nil && match.font != Match.fallback.font)
            families.insert(match.font)
            print(match.why,match.font)
        }
        precondition(families.count>=4)
        print("OK")
    }
}

import AppKit
import CoreText

enum LetterCase:String,Codable,CaseIterable {
    case keep = "原样", upper = "大写", lower = "小写"
    func format(_ s:String)->String {
        switch self {
        case .keep: return s
        case .upper: return s.uppercased()
        case .lower: return s.lowercased()
        }
    }
    static func detect(_ text:String)->Self {
        let letters = text.filter { $0.isUppercase || $0.isLowercase }
        guard letters.count > 1 else {return .keep}
        if letters.uppercased() == letters {return .upper}
        if letters.lowercased() == letters {return .lower}
        return .keep
    }
}
struct Treatment:Equatable,Codable {
    var color:Int = 0xfff8ef
    var edge:Int = 0x242133
    var casing:LetterCase = .keep
    var width:Double = 1
    var weight:Double = 6.4
    var glow:Double = 0
    var kern:Double = 0
    var swash:Bool = false
    var chrome:Bool = false
    var mixedTitle:String?
    // Repeat the capitalization of each word only for strongly stylized titles.
    static func pattern(_ title:String)->String? {
        let words=title.split(whereSeparator:{$0.isWhitespace})
        let unusual=words.filter { word in
            let letters=word.filter{$0.isLetter}
            return letters.first?.isUppercase==true && letters.dropFirst().contains(where:{$0.isLowercase}) && letters.dropFirst().contains(where:{$0.isUppercase})
        }
        return unusual.count>=2 && unusual.count*2>=words.count ? title : nil
    }
    func format(_ text:String)->String {
        guard let title=mixedTitle else {return casing.format(text)}
        let patterns=title.split(whereSeparator:{$0.isWhitespace}).map{$0.filter{$0.isLetter}.map{$0.isUppercase}}.filter{!$0.isEmpty}
        guard !patterns.isEmpty else {return text}
        var result="",word=0,index=0
        for ch in text {
            if ch.isWhitespace && index>0 {word+=1;index=0}
            guard ch.isLetter else {result.append(ch);continue}
            let mask=patterns[word%patterns.count]
            result += mask[index%mask.count] ? ch.uppercased() : ch.lowercased()
            index+=1
        }
        return result
    }
    static func contrast(_ rgb:Int)->Int {
        ((rgb>>16)*299 + (rgb>>8 & 255)*587 + (rgb & 255)*114) < 119000 ? 0xf8f3e9 : 0x18151e
    }
}
enum TypefaceLibrary {
    static let extensions = ["ttf","otf","ttc"]
    static let root = Library.appRoot.appendingPathComponent("Fonts")
    static func names(_ file:URL)->[String] {
        let list = CTFontManagerCreateFontDescriptorsFromURL(file as CFURL) as? [CTFontDescriptor] ?? []
        return list.compactMap { CTFontDescriptorCopyAttribute($0,kCTFontNameAttribute) as? String }
    }
    @discardableResult static func register(_ url:URL)->[String] {
        _ = CTFontManagerRegisterFontsForURL(url as CFURL,.process,nil)
        return names(url).filter{NSFont(name:$0,size:24) != nil}
    }
    static func bootstrap(_ from:URL? = nil) {
        let bundled = from ?? Bundle.main.resourceURL!.appendingPathComponent("Fonts")
        for dir in [bundled,root] {
            let files = (try? FileManager.default.contentsOfDirectory(at:dir,includingPropertiesForKeys:nil)) ?? []
            for f in files where extensions.contains(f.pathExtension.lowercased()) { register(f) }
        }
    }
    static func normalized(_ raw:String) -> String {
        raw.lowercased().folding(options:.diacriticInsensitive,locale:Locale(identifier:"en_US")).filter{$0.isLetter || $0.isNumber}
    }
    static func available(_ needles:[String])->String? {
        let exact = needles.map(normalized)
        return NSFontManager.shared.availableFonts.first{ face in
            let key = normalized(face)
            return exact.contains(where:{key.hasSuffix($0) || key.hasSuffix($0+"regular")})
        }
    }
    static func saveFont(_ url:URL, in directory:URL = root) throws -> String {
        guard extensions.contains(url.pathExtension.lowercased()), !names(url).isEmpty else {throw CocoaError(.fileReadCorruptFile)}
        try FileManager.default.createDirectory(at:directory,withIntermediateDirectories:true)
        let target = directory.appendingPathComponent(UUID().uuidString).appendingPathExtension(url.pathExtension)
        try FileManager.default.copyItem(at:url,to:target)
        guard let face = register(target).first else {
            try? FileManager.default.removeItem(at:target)
            throw CocoaError(.fileReadCorruptFile)
        }
        return face
    }
}
extension Track {
    var releaseTitle:String {
        album.replacingOccurrences(of:#"(?i)\s*[\(\[\-–—:]\s*(?:the )?(deluxe|expanded|bonus|special|anniversary|explicit|clean|remaster|international|standard|platinum|collector|alternate|edition|super deluxe|tour edition|complete|digital|spilled|3am edition|the anthology|extended|[0-9]+(?:st|nd|rd|th) anniversary).*"#,with:"",options:.regularExpression).trimmingCharacters(in:.whitespaces)
    }
    var creditedArtist:String { owner.isEmpty || owner == "missing value" ? artist : owner }
    var artistKey:String { TypefaceLibrary.normalized(creditedArtist) }
    var albumID:String { TypefaceLibrary.normalized(releaseTitle) }
    var isOliviaSketch:Bool {
        return artistKey.hasPrefix("oliviarodrigo") && (albumID.hasPrefix("youseemprettysad") || albumID == "dropdead")
    }
}
enum Concepts {
    static func find(_ t:Track)->Match? {
        let a=t.artistKey, b=t.albumID
        let xo = a.hasPrefix("theweeknd")
        let midnight=Palette(0x54111f,0x100a14,0xec202e)
        let black=Palette(0x343235,0x0c0c0e,0x89898f)
        if a=="adela" && b=="prima" {
            return Match(font:"CanvasFlint-Regular",why:"封面标题 · 黑色手绘笔触近似",
                         palette:Palette(0xf7eeee,0xe1c3ce,0xd82962,true),
                         treatment:Treatment(color:0x090508,edge:0xffedf1,casing:.upper,weight:2.8,kern:0.004),
                         source:"https://music.apple.com/us/album/prima/6807192580")
        }
        if xo && b == "starboy" {
            return Match(font:"CanvasSolar-Black",why:"封面黄字 · 自绘近似",palette:Palette(0x86152d,0x0b101e,0xd2242a),
                         treatment:Treatment(color:0xf5c619,edge:0x421020,casing:.upper,weight:3.4),
                         source:"https://dose.store/products/the-weeknd-starboy-cd")
        }
        if xo && b == "afterhours" {
            let face=TypefaceLibrary.available(["AbelRoman","AbelRomanRegular"])
            return Match(font:face ?? "CanvasVesper-Regular",why:face == nil ? "宣发海报 · Abel Roman 的自绘近似" : "宣发海报 · 本机 Abel Roman",
                         palette:midnight,treatment:Treatment(color:0xff422f,edge:0x320507,casing:.upper,width:0.94,weight:1.85,glow:0.16,kern:0.004),
                         source:"https://aleksitammi.com/#the-weeknd")
        }
        if xo && b == "hurryuptomorrow" {
            return Match(font:"Anton-Regular",why:"先导海报 · 压缩粗体近似",palette:Palette(0x381014,0x090708,0xce1e17),
                         treatment:Treatment(color:0xff241d,edge:0x480000,casing:.upper,width:0.92,weight:1.6,glow:0.82,kern:-0.012),
                         source:"https://pixelframe.design/the-weeknd-hurry-up-tomorrow-text-generator/")
        }
        if xo && b == "dawnfm" {
            let f=TypefaceLibrary.available(["Klarissa","Titania"])
            return Match(font:f ?? "BodoniSvtyTwoITCTT-Bold",why:f == nil ? "宣发标志 · 金属字近似" : "宣发标志 · 本机标题字体",palette:Palette.choices[2],
                         treatment:Treatment(color:0xbbe6fc,edge:0x152939,casing:.lower,width:1.09,weight:5,kern:-0.035,chrome:true),
                         source:"https://fontsinuse.com/uses/44537/the-weeknd-dawn-fm-album-art")
        }
        if a.hasPrefix("arianagrande") && (b == "petal" || b.hasPrefix("petalthe")) {
            let f=TypefaceLibrary.available(["PanamericanaUno","PanamericanaUnoOT","PanamericanaUnoPro"])
            return Match(font:f ?? "MonteCarlo-Regular",why:f == nil ? "宣发花体 · Panamericana Uno 的替代字" : "宣发花体 · 本机 Panamericana Uno",palette:black,
                         treatment:Treatment(color:0xfff9ef,edge:0x241a24,casing:.lower,width:0.96,weight:2.9,swash:true),
                         source:"https://fontsinuse.com/uses/82041/ariana-grande-petal-album-art-and-campaign")
        }
        if a.hasPrefix("charlixcx") && b.hasPrefix("brat") {
            return Match(font:"ArialNarrow",why:"封面近似 · 小写窄体",palette:Palette.choices[1],
                         treatment:Treatment(color:0x121212,edge:0xb4f42a,casing:.lower,weight:7))
        }
        if a.hasPrefix("taylorswift") && b.hasPrefix("midnights") {
            let f=TypefaceLibrary.available(["NeueHaasDisplayBold","NHaasGroteskDSPro-75Bd","NeueHaasGroteskDisplayPro-Bold"])
            return Match(font:f ?? "HelveticaNeue-Bold",why:f == nil ? "封面标题 · Neue Haas Grotesk 近似" : "本机 Neue Haas Grotesk",
                         palette:Palette(0xe1e6ea,0xbdbdc9,0xffffff,true),
                         treatment:Treatment(color:0x293b60,edge:0xece9ed,weight:4,kern:-0.03),
                         source:"https://fontmeme.com/midnights-taylor-swift-font/")
        }
        if a.hasPrefix("taylorswift") && ["evermore","folklore"].contains(b) {
            return Match(font:"IM_FELL_DW_Pica_Italic",why:"专辑字库 · IM Fell DW Pica Italic",palette:b == "folklore" ? black : Palette.choices[5],
                         treatment:Treatment(color:0xece9df,edge:0x312722,casing:.lower,weight:4),source:"https://fontmeme.com/"+b+"-album-font/")
        }
        return CollectionType.find(t)
    }
}

// Use release metadata, since Spotify does not pass the containing playlist.
enum CollectionType {
    struct Entry {
        let artist:String, title:String, match:Match
        let key:String, artistID:String
        init(_ artist:String,_ title:String,_ face:String,_ color:Int,_ edge:Int,_ casing:LetterCase,
             _ width:Double,_ spacing:Double,_ note:String,_ link:String?=nil, glow:Double=0) {
            self.artist=artist;self.title=title
            key=TypefaceLibrary.normalized(title);artistID=TypefaceLibrary.normalized(artist)
            let light=Treatment.contrast(color)==0xf8f3e9
            let palette=light ? Palette.choices[5] : Palette(edge,0x0d0c12,color)
            match=Match(font:face,why:note+" · 近似",palette:palette,
                        treatment:Treatment(color:color,edge:edge,casing:casing,width:width,weight:3.3,glow:glow,kern:spacing),source:link)
        }
    }
    static let ar="Ariana Grande", xo="The Weeknd", sc="Sabrina Carpenter"
    static let entries:[Entry]=[
        Entry(sc,"Short n’ Sweet","SnellRoundhand-Bold",0xffe4eb,0x701e36,.keep,1,0,"巡演签名","https://maketypework.com/sabrina-carpenter-short-n-sweet-tour-fonts/"),
        Entry("Billie Eilish","HIT ME HARD AND SOFT","HelveticaNeue-CondensedBlack",0x94cffa,0x082a4f,.upper,0.92,-0.025,"深海蓝标题","https://fontmeme.com/hit-me-hard-and-soft-font/"),
        Entry(ar,"positions","HelveticaNeue-BoldItalic",0xcff5dd,0x285249,.lower,1.26,-0.045,"薄荷绿横向拉伸"),
        Entry(ar,"the eternal sunshine tour live","Palatino-Italic",0xffe6c9,0x452e26,.lower,0.92,0.012,"巡演暖光斜体",glow:0.32),
        Entry("cupcakKe","Ephorize","Arial-Black",0x7de6ff,0x442359,.upper,0.94,-0.03,"蓝紫霓虹",glow:0.52),
        Entry(ar,"Dangerous Woman","BodoniSvtyTwoITCTT-Book",0xf1edef,0x29252d,.upper,0.9,0.13,"黑白时装刊头"),
        Entry("Harry Styles","Harry’s House","Baskerville-SemiBoldItalic",0xffdea8,0x563728,.keep,1.04,-0.025,"复古斜体标题","https://www.dafont.com/forum/read/500587/harry-s-house"),
        Entry(sc,"Man’s Best Friend","Didot-Italic",0xffe4d8,0x611420,.keep,0.97,-0.02,"酒红衬线斜体"),
        Entry(ar,"thank u, next","PermanentMarker-Regular",0xffcee2,0x49233a,.lower,0.9,-0.02,"粉色涂写"),
        Entry(ar,"My Everything","Didot",0xf4f0ec,0x24212c,.upper,0.89,0.17,"封面细衬线疏排"),
        Entry(ar,"Yours Truly","SnellRoundhand",0xf9aeba,0x40212e,.keep,1.04,0.005,"封面粉色落款"),
        Entry("Lorde","Melodrama","Futura-Medium",0xffd4b0,0x152354,.upper,1,0.105,"唱片内页几何体","https://influencesindesign.wordpress.com/2018/10/29/l-o-r-d-e-melodrama-2017/"),
        Entry(ar,"Christmas & Chill","AmericanTypewriter",0xffefd3,0x75201d,.lower,0.96,0.03,"圣诞打字机"),
        Entry(ar,"Santa Tell Me","SnellRoundhand-Black",0xffdfdf,0x7c1423,.keep,1,0,"圣诞签名"),
        Entry("Mariah Carey","Mariah Carey’s Magical Christmas Special","Didot-Bold",0xffde87,0x632033,.keep,1,0.012,"金色圣诞标题",glow:0.22),
        Entry("Kelly Clarkson","When Christmas Comes Around...","Baskerville-Italic",0xffebe2,0x67201f,.keep,1,0.01,"暖白圣诞斜体"),
        Entry(xo,"Beauty Behind The Madness","SpecialElite-Regular",0xeae8df,0x282727,.upper,0.91,0.018,"黑白拼贴旧印刷"),
        Entry("Glass Animals","Dreamland","TitanOne",0xff53cb,0x592b8a,.upper,0.94,-0.045,"封面粉紫泡泡字",glow:0.38),
        Entry("Lorde","Virgin","TimesNewRomanPSMT",0xd7f7ff,0x104360,.keep,0.97,-0.018,"透蓝罗马体","https://www.reddit.com/r/lorde/comments/1l4piu4/"),
        Entry(xo,"Kiss Land","HelveticaNeue-Medium",0x6cffb7,0x063328,.upper,0.8,0.007,"封面荧绿窄体",glow:0.31),
        Entry(ar,"sweetener","Baskerville",0x72412c,0xffebd5,.lower,1,0.018,"封面焦糖色小写"),
        Entry("Zara Larsson","Midnight Sun","Arial-Black",0xffe324,0x862e12,.keep,0.85,-0.054,"封面阳光黄压缩粗体","https://fontid.co/22961/help-id-font-used-on-the-cover-of-zara-larssons-midnight-sun"),
        Entry(ar,"eternal sunshine deluxe: brighter days ahead","Baskerville-Italic",0xffebca,0x233442,.lower,0.99,-0.015,"聚光灯暖白斜体",glow:0.42),
        Entry(ar,"eternal sunshine","Baskerville-SemiBoldItalic",0xd32d20,0xffedda,.lower,0.96,-0.025,"红色斜体字标","https://commons.wikimedia.org/wiki/File:Eternal_sunshine_logo.png"),
        Entry(ar,"k bye for now (swt live)","SpecialElite-Regular",0xf1eddf,0x262529,.lower,1,0.02,"黑白现场打字机"),
        Entry("Backstreet Boys","DNA","AvenirNext-UltraLight",0xf9f9fb,0x202028,.upper,0.92,0.082,"封面纤细几何字"),
        Entry("cupcakKe","Dauntless Manifesto","Forum",0xffd374,0x583314,.upper,1.04,0.055,"鎏金碑刻",glow:0.27),
        Entry("Lady Gaga","MAYHEM","UnifrakturCook-Bold",0xf8f6f2,0x232328,.upper,0.91,-0.03,"黑白尖角哥特体","https://pixelframe.design/mayhem-font-generator/"),
        Entry("ROSALÍA","LUX","TimesNewRomanPS-BoldMT",0x202539,0xf3f3f5,.upper,1.03,-0.045,"古典罗马大写","https://www.dafont.com/forum/read/584539/rosalia-s-new-album-lux"),
        Entry("Justice","My Only Vice [From GTAVI: Original Score]","AvenirNext-HeavyItalic",0xff8ccc,0x36215d,.upper,0.93,-0.03,"霓虹海岸斜体",glow:0.42),
        Entry("Various Artists","Beyond core EVANGELIX 01","Orbitron-Regular",0xbbf4ff,0x25214a,.upper,0.91,0.032,"电子几何字","https://ototoy.jp/_/default/p/483626",glow:0.32)
    ]
    static func find(_ t:Track)->Match? {
        let a=t.artistKey, b=t.albumID, full=TypefaceLibrary.normalized(t.album)
        for entry in entries {
            let k=entry.key
            guard a.hasPrefix(entry.artistID) || k=="beyondcoreevangelix01" ||
                (k=="myonlyvicefromgtavioriginalscore" && t.artist.lowercased().contains("justice")) ||
                (k=="mariahcareysmagicalchristmasspecial" && a=="variousartists") else {continue}
            if b==k || full==k {return entry.match}
            guard full.hasPrefix(k) else {continue}
            let suffix=String(full.dropFirst(k.count))
            if ["deluxe","bonus","tenthanniversary","10thanniversary","platinum","expanded","thecomplete","thedeluxe","international","appletv","live","the10thanniversary","thetenthanniversary","tourversion","requiem","more","reissue"].contains(where:{suffix.hasPrefix($0)}) {return entry.match}
        }
        return nil
    }
}

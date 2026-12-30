import AppKit
import Vision
import CoreText

struct Palette {
    let top: Int
    let base: Int
    let glow: Int
    let light: Bool
    init(_ top:Int, _ base:Int, _ glow:Int, _ light:Bool = false) {
        self.top = top; self.base = base; self.glow = glow; self.light = light
    }
    static let choices = [
        Palette(0x5e3343,0x151321,0xf9915b),
        Palette(0xc8f847,0xa1d330,0xcaf442,true),
        Palette(0x234762,0x091226,0x69aac6),
        Palette(0x3c254d,0x100e1b,0xb86ecc),
        Palette(0x26453c,0x0c191e,0x80b89e),
        Palette(0xe8dfce,0xcfc6b5,0xfff5e7,true),
        Palette(0x303033,0x0c0c0e,0x89898f)
    ]
    static let names = ["落日","青柠","深海","暮紫","松林","纸白","墨黑"]
}
struct Match {
    var font: String
    var why: String
    var palette: Palette
    var treatment = Treatment()
    var source:String? = nil
    var score = 0.0
    var coverTitle=false
    func permitsCampaign(_ candidate:Match) -> Bool {
        !coverTitle && candidate.score >= score
    }
    static let fallback = Match(font:"HelveticaNeue-Medium",why:"默认字体",palette:Palette.choices[3])
    static func preset(_ t:Track) -> Match? {
        if let concept = Concepts.find(t) { return concept }
        let name = t.album.lowercased()
        let artist = t.albumKey.lowercased()
        let defaults: [(String,String,String,Int)] = [
            ("mara vale","low tide","Baskerville-Italic",0),
            ("phase","signal","HelveticaNeue-Bold",1),
            ("云岫","山月","STSongti-SC-Regular",2),
        ]
        for (s,a,f,k) in defaults where artist.hasPrefix(s+" • ") && (name == a || name.hasPrefix(a+" (")) {
            let face = NSFont(name:f,size:24)?.fontName ?? "Baskerville-Italic"
            return Match(font:face,why:"专辑预设",palette:Palette.choices[k])
        }
        return nil
    }
}

enum Matcher {
    static let candidates = [
        "TitanOne","Orbitron-Regular","PermanentMarker-Regular","SpecialElite-Regular","UnifrakturCook-Bold",
        "CanvasFlint-Regular","CanvasSolar-Black","CanvasVesper-Regular","Forum","IM_FELL_DW_Pica_Italic","IM_FELL_English_Italic","Anton-Regular","ArchivoBlack-Regular",
        "MonteCarlo-Regular","Impact","SnellRoundhand-Bold","STIXTwoText","AvenirNextCondensed-Heavy","TimesNewRomanPS-BoldMT",
        "ArialNarrow","ArialNarrow-Bold","Arial-Black","HelveticaNeue","HelveticaNeue-Light",
        "HelveticaNeue-Bold","HelveticaNeue-BoldItalic","HelveticaNeue-CondensedBlack","DINCondensed-Bold",
        "Futura-Medium","Futura-Bold","GillSans","Georgia","Georgia-Bold","Georgia-Italic","Baskerville",
        "Baskerville-Italic","Baskerville-Bold","Didot","Didot-Italic","TimesNewRomanPSMT",
        "BodoniSvtyTwoITCTT-Bold","Courier-Bold","AmericanTypewriter","Menlo-Regular",
        "BradleyHandITCTT-Bold","SnellRoundhand","Copperplate","AvenirNext-Heavy","AvenirNext-UltraLight"
    ]
    static let chinese = ["PingFangSC-Light","PingFangSC-Medium","PingFangSC-Semibold","STKaitiSC-Regular","STSongti-SC-Regular","STSongti-SC-Black"]
    static func decode(_ data:Data) -> CGImage? {
        guard let source = CGImageSourceCreateWithData(data as CFData,nil) else { return nil }
        let options = [kCGImageSourceCreateThumbnailFromImageAlways:true,
                       kCGImageSourceThumbnailMaxPixelSize:1024,
                       kCGImageSourceCreateThumbnailWithTransform:true] as CFDictionary
        return CGImageSourceCreateThumbnailAtIndex(source,0,options)
    }

    // Stable across tracks and restarts. No cover or OCR evidence is implied.
    static func provisional(_ t:Track) -> Match {
        let title=t.releaseTitle.isEmpty ? t.title : t.releaseTitle
        let options:[String]
        if title.unicodeScalars.contains(where:{(0x3400...0x9fff).contains($0.value)}) {
            options=["STSongti-SC-Regular","PingFangSC-Medium","STKaitiSC-Regular"]
        } else {
            switch LetterCase.detect(title) {
            case .upper: options=["Futura-Bold","AvenirNextCondensed-Heavy","HelveticaNeue-CondensedBlack"]
            case .lower: options=["Baskerville-Italic","Georgia-Italic","AvenirNext-Medium"]
            case .keep: options=["Baskerville","Futura-Medium","AvenirNext-DemiBold","AmericanTypewriter"]
            }
        }
        return Match(font:pick(options,t),why:"暂无封面 · 按专辑名排版",palette:Palette.choices[3])
    }

    private static func pick(_ options:[String],_ t:Track)->String {
        let offset=Int(t.keyForArt.prefix(4),radix:16)! % options.count
        for i in options.indices {
            let face=options[(offset+i)%options.count]
            if NSFont(name:face,size:24) != nil {return face}
        }
        return Match.fallback.font
    }

    static func coverStyle(_ image:CGImage,_ t:Track) -> Match {
        let side = 36
        let ctx = CGContext(data:nil,width:side,height:side,bitsPerComponent:8,bytesPerRow:side*4,
                            space:CGColorSpaceCreateDeviceRGB(),bitmapInfo:CGImageAlphaInfo.noneSkipLast.rawValue)!
        ctx.draw(image,in:CGRect(x:0,y:0,width:side,height:side))
        let p = ctx.data!.assumingMemoryBound(to:UInt8.self)
        var bins: [Int:(SIMD3<Double>,Double)] = [:]
        var level = 0.0, saturation = 0.0, squares = 0.0
        for n in 0..<(side*side) {
            let r = Double(p[4*n]), g = Double(p[4*n+1]), b = Double(p[4*n+2])
            let v = SIMD3(r,g,b)
            let sat = v.max()-v.min()
            saturation += sat
            let luma=0.2126*r+0.7152*g+0.0722*b
            level += luma
            squares += luma*luma
            let w = 1+sat*0.08+v.max()/180
            let k = Int(r/48)*36 + Int(g/48)*6 + Int(b/48)
            let (sum,total) = bins[k] ?? (.zero,0)
            bins[k] = (sum+v*w,total+w)
        }
        let ordered=bins.sorted{$0.key<$1.key}.map{$0.value}
        let (sum,total) = ordered.max(by:{$0.1 < $1.1})!
        let c = sum/total
        let vivid = c / max(1,c.max()) * 200
        func hex(_ rgb:SIMD3<Double>) -> Int {
            let x = rgb.clamped(lowerBound:.zero,upperBound:.init(repeating:255))
            return Int(x[0])*65536 + Int(x[1])*256 + Int(x[2])
        }
        let palette = Palette(hex(vivid*0.33+SIMD3(15,11,18)),hex(c*0.064+SIMD3(10,10,15)),hex(vivid+SIMD3(repeating:12)))
        let avg = Double(side*side)
        let mean=level/avg
        let contrast=sqrt(max(0,squares/avg-mean*mean))
        let chroma=saturation/avg
        let dark=mean<94, cool=c.z>c.x+10
        let label:String, options:[String]
        var width=1.0, spacing=0.0, glow=0.0
        if chroma<20 {
            if contrast>64 {
                label="黑白高反差"; options=["Didot-Bold","BodoniSvtyTwoITCTT-Bold","SpecialElite-Regular"]
                spacing=0.026
            } else {
                label="灰阶柔光"; options=["Baskerville","Didot","Georgia-Italic"]
            }
        } else if dark && cool {
            label="冷调夜色"; options=["Orbitron-Regular","AvenirNextCondensed-Heavy","Futura-Medium"]
            glow=0.27; spacing=0.023
        } else if dark {
            label="暗调暖光"; options=["Baskerville-SemiBoldItalic","Didot-Bold","BodoniSvtyTwoITCTT-Bold"]
            glow=0.18
        } else if chroma>100 {
            label="明亮高彩"; options=["TitanOne","ArchivoBlack-Regular","Futura-Bold","Arial-Black"]
            width=0.94; spacing = -0.024
        } else if mean>164 && contrast<56 {
            label="浅色柔光"; options=["Baskerville-Italic","SnellRoundhand-Bold","Didot-Italic"]
        } else if cool {
            label="冷色几何"; options=["AvenirNext-Heavy","Futura-Medium","HelveticaNeue-BoldItalic"]
            spacing=0.018
        } else {
            label="暖色印刷"; options=["AmericanTypewriter","Georgia-Bold","Baskerville-Italic"]
        }
        let han=t.album.unicodeScalars.contains{(0x3400...0x9fff).contains($0.value)}
        let faces=han ? (cool || chroma>100 ? ["PingFangSC-Semibold","PingFangSC-Medium"] : ["STSongti-SC-Regular","STKaitiSC-Regular"]) : options
        // Reward strong accent colours, but discount tiny highlights and portrait skin tones.
        var accent=c, best=0.0
        for (sum,mass) in ordered where mass>avg*0.045 {
            let rgb=sum/mass
            let warm=rgb.x>rgb.y && rgb.y>rgb.z && rgb.x-rgb.z<125
            let rank=(rgb.max()-rgb.min())*sqrt(mass)*(warm ? 0.52 : 1.0)
            if rank>best {best=rank;accent=rgb}
        }
        let tint=accent/max(1,accent.max())
        let ink=chroma<20 ? 0xf2eee9 : hex(tint*145+SIMD3(repeating:110))
        let edge=chroma<20 ? 0x1c1b20 : hex(tint*48+SIMD3(repeating:9))
        let look=Treatment(color:ink,edge:edge,width:width,weight:4.2,glow:glow,kern:spacing)
        return Match(font:pick(faces,t),why:"封面推测 · "+label,palette:palette,treatment:look)
    }

    // Compare the cover crop against the same string typeset in installed faces.
    // Correlation ignores ink polarity, and the aspect penalty preserves proportions.
    static let width = 144, height = 36
    static func mask(_ draw:(CGContext)->Void) -> [Double] {
        let ctx = CGContext(data:nil,width:width,height:height,bitsPerComponent:8,bytesPerRow:width,
                            space:CGColorSpaceCreateDeviceGray(),bitmapInfo:CGImageAlphaInfo.none.rawValue)!
        ctx.interpolationQuality = .high
        draw(ctx)
        let bytes = ctx.data!.assumingMemoryBound(to:UInt8.self)
        let values = (0..<(width*height)).map{ Double(bytes[$0]) }
        let mean = values.reduce(0,+)/Double(values.count)
        let length = sqrt(values.reduce(0){ $0+($1-mean)*($1-mean) })
        return values.map{ ($0-mean)/max(1,length) }
    }
    // Use the fitted glyph mask to sample ink rather than the background of the crop.
    static func color(_ crop:CGImage, _ stencil:[Double]) -> Int {
        let ctx=CGContext(data:nil,width:width,height:height,bitsPerComponent:8,bytesPerRow:width*4,
                          space:CGColorSpace(name:CGColorSpace.sRGB)!,bitmapInfo:CGImageAlphaInfo.noneSkipLast.rawValue)!
        ctx.interpolationQuality = .high
        ctx.draw(crop,in:CGRect(x:0,y:0,width:width,height:height))
        let p=ctx.data!.assumingMemoryBound(to:UInt8.self)
        var red=[Int](), green=[Int](), blue=[Int]()
        let cutoff=(stencil.max() ?? 0)*0.55
        for i in stencil.indices where stencil[i]>cutoff {
            red.append(Int(p[i*4]));green.append(Int(p[i*4+1]));blue.append(Int(p[i*4+2]))
        }
        guard red.count>5 else {return 0xfff8ef}
        let n=red.count/2
        return red.sorted()[n]*65536+green.sorted()[n]*256+blue.sorted()[n]
    }
    static func compare(_ crop:CGImage, text:String,only:String?=nil) -> (String,Double,Int,Double)? {
        let target = mask { $0.draw(crop,in:CGRect(x:0,y:0,width:width,height:height)) }
        let ratio = Double(crop.width)/Double(crop.height)
        let list = text.unicodeScalars.contains(where:{ $0.value >= 0x3400 }) ? chinese : candidates
        var best = 0.0, bestMask=[Double](),chosen="",stretch=1.0
        for name in only.map({[$0]}) ?? list {
            if Task.isCancelled {return nil}
            if name.hasPrefix("Canvas") && text != text.uppercased() {continue}
            guard let font = NSFont(name:name,size:72) else { continue }
            let string = NSAttributedString(string:text,attributes:[.font:font,.foregroundColor:NSColor.white])
            let line = CTLineCreateWithAttributedString(string)
            let box = CTLineGetBoundsWithOptions(line,.useGlyphPathBounds)
            guard box.width>0, box.height>0 else { continue }
            let pixels = mask { ctx in
                ctx.scaleBy(x:CGFloat(width)/box.width,y:CGFloat(height)/box.height)
                ctx.translateBy(x:-box.minX,y:-box.minY)
                ctx.textMatrix = .identity
                CTLineDraw(line,ctx)
            }
            let factor = ratio*box.height/box.width
            var dot = 0.0
            for i in pixels.indices {dot += pixels[i]*target[i]}
            let score = abs(dot) - 0.23*abs(log(factor))
            if score > best { best=score; chosen=name; bestMask=pixels;stretch=max(0.76,min(1.24,factor)) }
        }
        if bestMask.isEmpty {return nil}
        return (chosen,best,color(crop,bestMask),stretch)
    }
    static func relevance(_ raw:String,_ t:Track)->Double {
        let word = TypefaceLibrary.normalized(raw)
        guard word.count>=2 else {return 0}
        if word == t.albumID { return 1.35 }
        if word == t.artistKey { return 0.55 }
        if word.count>=3 && (word.contains(t.albumID) || t.albumID.contains(word)) && !t.albumID.isEmpty {
            return 0.98
        }
        if word.count>=4 && (word.contains(t.artistKey) || t.artistKey.contains(word)) && !t.artistKey.isEmpty {return 0.50}
        return 0
    }
    static func analyze(_ image:CGImage,_ t:Track, strict:Bool = false, userImage:Bool = false) -> Match {
        if !strict && !userImage,let m = Match.preset(t) { return m }
        let fallback = coverStyle(image,t)
        let palette = fallback.palette
        let recognition = VNRecognizeTextRequest()
        recognition.recognitionLevel = .accurate
        let han = t.album.unicodeScalars.contains { (0x3400...0x9fff).contains($0.value) }
        recognition.recognitionLanguages = han ? ["zh-Hans","en-US"] : ["en-US","zh-Hans"]
        recognition.usesLanguageCorrection = false
        recognition.minimumTextHeight = strict ? 0.022 : 0.03
        guard (try? VNImageRequestHandler(cgImage:image,options:[:]).perform([recognition])) != nil else { return fallback }
        let boxes = (recognition.results ?? []).sorted { $0.boundingBox.height > $1.boundingBox.height }
        var winner = fallback
        for box in boxes.prefix(7) {
            guard !Task.isCancelled,let result = box.topCandidates(1).first, result.confidence >= 0.28,
                  (2...38).contains(result.string.count) else { continue }
            let text = result.string.trimmingCharacters(in:.whitespacesAndNewlines)
            if ["parental","advisory","explicit","content","copyright","records","manufactured"].contains(where:text.lowercased().contains){continue}
            let relevance = relevance(text,t)
            if strict && relevance == 0 {continue}
            let b = box.boundingBox
            let iw = CGFloat(image.width), ih = CGFloat(image.height)
            let rect = CGRect(x:b.minX*iw,y:(1-b.maxY)*ih,width:b.width*iw,height:b.height*ih)
            guard let crop = image.cropping(to:rect),
                  let (name,score,ink,stretch) = compare(crop,text:text), score > (strict ? 0.265 : 0.20) else { continue }
            let exact = !strict && !userImage && relevance==1.35 && result.confidence>=0.45 && score>=0.265
            let rank = score * max(relevance,userImage ? 0.92 : 0.33) * min(1,0.65+1.7*b.height)
            if (exact && !winner.coverTitle) || (exact==winner.coverTitle && rank>winner.score) {
                let design = Treatment(color:ink,edge:Treatment.contrast(ink),casing:LetterCase.detect(text),width:stretch,weight:4.4)
                winner=Match(font:name,why:userImage ? "导入图片 · 字形近似" : exact ? "封面标题 · 字形近似" : "封面文字 · 字形近似",palette:palette,treatment:design,score:rank,coverTitle:exact)
            }
        }
        return winner
    }
}

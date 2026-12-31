import SwiftUI

// Original pen strokes, in a 31-unit em. Each entry is an advance and
// a sequence of moves, lines or cubic curves. No external font is installed.
enum Lettering {
    private static let letters:[Character:(CGFloat,String)] = [
        "a":(16,"M11 14 C9 6 1 9 2 16 C3 23 11 20 11 13 C10 18 12 21 15 19"),
        "b":(16,"M3 19 C4 10 3 -3 1 1 C-1 5 4 24 11 19 C18 12 10 6 6 12 C4 16 10 18 11 14"),
        "c":(14,"M8 14 C13 15 12 8 6 10 C-2 12 2 25 13 18"),
        "d":(16,"M11 14 C8 7 0 10 2 17 C4 23 11 20 11 12 L11 0 M11 11 C11 18 12 21 15 18"),
        "e":(15,"M7 13 C6 17 15 14 10 10 C6 7 0 12 3 17 C5 21 11 21 14 17"),
        "f":(14,"M9 5 C12 5 13 -1 8 0 C4 1 6 15 6 23 C7 33 -3 29 1 24 M1 10 L12 9"),
        "g":(16,"M11 13 C7 6 0 10 2 16 C4 22 11 20 11 12 C10 23 15 29 6 30 C-2 30 1 20 6 24 C9 26 5 28 5 26"),
        "h":(17,"M1 3 C-2 -2 5 -2 5 3 L5 19 C5 10 12 6 12 14 C12 18 13 21 16 18"),
        "i":(8,"M4 10 C3 13 4 17 4 20 M4 6 C-3 2 1 -1 4 2 C7 -2 11 2 4 6"),
        "j":(10,"M6 10 C6 20 9 30 2 29 C-4 28 -1 22 2 24 M6 6 C-1 2 3 -1 6 2 C9 -2 13 2 6 6"),
        "k":(16,"M3 0 L3 19 M4 14 C13 15 15 6 10 9 C7 12 10 21 15 19"),
        "l":(9,"M2 3 C-1 2 2 -2 5 1 C6 3 5 14 6 20"),
        "m":(23,"M2 10 L3 20 C3 9 11 6 11 14 L11 20 C11 9 19 6 19 14 C19 20 20 20 22 18"),
        "n":(16,"M2 10 L3 20 C3 8 12 7 12 14 C12 19 13 21 15 18"),
        "o":(15,"M8 10 C1 8 -1 19 6 20 C13 22 15 11 9 10 C3 9 6 16 9 14"),
        "p":(16,"M3 10 C3 23 3 31 -3 29 C-9 27 -4 21 -2 25 M3 16 C6 6 14 8 13 15 C12 23 4 20 7 15"),
        "q":(15,"M11 14 C8 6 0 10 2 16 C3 22 11 20 11 11 C10 22 10 28 14 29"),
        "r":(14,"M2 10 L3 20 C3 13 5 7 10 10 C14 13 10 16 8 14"),
        "s":(14,"M10 12 C14 8 2 8 5 13 C6 15 13 15 10 19 C7 22 0 19 2 16"),
        "t":(14,"M5 3 C5 12 4 20 10 20 C14 20 13 14 10 16 M1 10 L11 9"),
        "u":(16,"M2 10 C1 23 11 23 11 12 L11 10 C10 19 13 21 15 19"),
        "v":(15,"M1 10 C4 12 4 18 7 20 C10 18 14 9 11 9 C9 9 8 12 11 13"),
        "w":(22,"M2 10 C1 22 10 24 10 12 C10 22 20 24 19 11 C19 8 15 9 16 13"),
        "x":(15,"M2 10 C6 10 8 20 13 19 M12 10 C8 10 5 20 2 20"),
        "y":(16,"M2 10 C0 21 11 23 11 10 C11 20 15 30 6 30 C-1 30 0 21 5 24 C8 26 5 28 4 26"),
        "z":(15,"M2 11 C5 9 10 11 12 10 L3 20 C8 18 13 23 14 18"),
        " ":(9,""), "'":(6,"M3 4 L2 7"), ".":(6,"M3 19 L3 20"), ",":(6,"M4 19 L2 23"),
        "-":(11,"M2 14 L9 14"), "!":(7,"M3 2 L4 14 M4 19 L4 20"),
        "?":(15,"M2 6 C1 -2 14 -2 12 6 C11 11 6 8 7 14 M7 19 L7 20"),
        "\"":(10,"M3 4 L2 7 M8 4 L7 7"), ":":(6,"M3 11 L3 12 M3 19 L3 20"),
        "(":(9,"M7 1 C0 5 0 19 7 24"), ")":(9,"M2 1 C9 5 9 19 2 24"),
        "0":(15,"M8 2 C1 2 -1 20 7 20 C15 20 15 2 8 2"),
        "1":(11,"M1 7 L6 2 L6 20 M2 20 L10 20"),
        "2":(15,"M2 6 C2 0 13 0 12 7 C11 13 4 14 2 20 L13 20"),
        "3":(15,"M2 5 C6 -2 20 4 7 10 C19 10 12 25 2 18"),
        "4":(16,"M11 20 L11 2 L1 14 L14 14"),
        "5":(15,"M12 2 L3 2 L2 10 C16 4 15 24 3 19"),
        "6":(15,"M11 2 C4 1 -3 20 7 20 C16 20 13 6 3 12"),
        "7":(15,"M1 2 L13 2 C10 7 6 13 6 20"),
        "8":(15,"M7 10 C-6 3 16 -3 12 6 C10 11 2 11 2 16 C2 23 15 21 12 15 C11 12 9 11 7 10"),
        "9":(15,"M12 8 C13 1 2 -1 2 7 C2 14 12 13 12 6 C12 15 9 20 3 20")
    ]
    private static func path(_ raw:String) -> Path {
        var p = Path()
        let tokens = raw.replacingOccurrences(of:"M",with:"M ").replacingOccurrences(of:"C",with:"C ").replacingOccurrences(of:"L",with:"L ").split(separator:" ")
        var i = 0
        func point() -> CGPoint {
            defer { i += 2 }
            return CGPoint(x:Double(tokens[i])!,y:Double(tokens[i+1])!)
        }
        while i < tokens.count {
            let cmd = tokens[i]; i += 1
            switch cmd {
            case "M": p.move(to:point())
            case "L": p.addLine(to:point())
            default: let a = point(), b = point(); p.addCurve(to:point(),control1:a,control2:b)
            }
        }
        return p
    }
    static let curl = path("M0 0 C-1 4 8 3 5 -2 C2 -7 -7 -2 -4 4 C1 13 17 3 31 3 C50 3 52 10 70 7 C83 5 88 0 87 -6 C86 -11 79 -8 82 -5")
    private static let glyphs = letters.mapValues { ($0.0,path($0.1)) }
    static func compose(_ string:String) -> (Path,CGFloat)? {
        let value = string.lowercased().replacingOccurrences(of:"’",with:"'").replacingOccurrences(of:"‘",with:"'").replacingOccurrences(of:"…",with:"...").replacingOccurrences(of:"—",with:"-").replacingOccurrences(of:"“",with:"\"").replacingOccurrences(of:"”",with:"\"")
        var result = Path(), cursor = CGFloat(0)
        for (i,char) in value.folding(options:.diacriticInsensitive,locale:Locale(identifier:"en_US")).enumerated() {
            guard let (advance,letter) = glyphs[char] else { return nil }
            let lift = sin(Double(i)*1.94)*0.65
            let shift = CGAffineTransform(translationX:cursor,y:lift).rotated(by:cos(Double(i)*2.67)*0.033)
            result.addPath(letter,transform:shift)
            cursor += advance+0.65
        }
        return (result,cursor)
    }
}

struct InkLine:View, Equatable {
    let string:String
    let swash:Bool
    var body:some View {
        if let (strokes,length) = Lettering.compose(string), length > 0 {
            Canvas { context,size in
                let s = min(size.width/(length+12),size.height/(swash ? 46 : 37))
                let x = swash ? 7*s : (size.width-length*s)/2
                let origin = CGAffineTransform(translationX:x,y:size.height/2-(swash ? 18.8 : 14)*s).scaledBy(x:s,y:s)
                var ink = strokes
                if swash && length > 40 {
                    let width = min(1.18,length/95)
                    ink.addPath(Lettering.curl,transform:CGAffineTransform(translationX:length-88*width,y:32.5).scaledBy(x:width,y:0.65))
                }
                let outline = Color(hex:0x272239)
                context.translateBy(x:origin.tx,y:origin.ty)
                context.scaleBy(x:s,y:s)
                for (path,weight,tint) in [(ink,5.15,outline),(ink,2.90,Color(hex:0xfff5ed))] {
                    context.stroke(path,with:.color(tint),style:StrokeStyle(lineWidth:weight,lineCap:.round,lineJoin:.round))
                }
            }.accessibilityLabel(string)
        } else {
            OutlinedLine(text:string,face:"STKaitiSC-Bold",color:0xfff5ed,edge:0x272239,center:!swash)
        }
    }
}

struct OutlinedLine: View, Equatable {
    let text:String
    let face:String
    let color:Int
    let edge:Int
    var center = false
    var treatment = Treatment()
    var body:some View {
        Canvas { context,size in
            context.withCGContext { c in
                let font = NSFont(name:face,size:90) ?? NSFont.boldSystemFont(ofSize:90)
                func rgb(_ value:Int) -> NSColor {
                    NSColor(srgbRed:Double(value>>16 & 255)/255,green:Double(value>>8 & 255)/255,blue:Double(value & 255)/255,alpha:1)
                }
                let formatted=treatment.format(text)
                let str = NSMutableAttributedString(string:formatted,attributes:[.font:font,.foregroundColor:rgb(color)])
                let whole = NSRange(location:0,length:str.length)
                if treatment.kern != 0 {str.addAttribute(.kern,value:treatment.kern*90,range:whole)}
                if treatment.swash && face == "MonteCarlo-Regular" && (!center || text.count<=9) {
                    var last = -5
                    let raw = formatted as NSString
                    for i in 0..<raw.length {
                        let value=raw.character(at:i)
                        guard i-last>3,let letter=UnicodeScalar(value),"pgfdlyhk".unicodeScalars.contains(letter) else {continue}
                        let tag = "pgy".unicodeScalars.contains(letter) ? "ss04" : "ss11"
                        let descriptor = font.fontDescriptor.addingAttributes([.featureSettings:[[kCTFontOpenTypeFeatureTag:tag,kCTFontOpenTypeFeatureValue:1]]])
                        if let flourish=NSFont(descriptor:descriptor,size:90) {
                            str.addAttribute(.font,value:flourish,range:NSRange(location:i,length:1))
                            last=i
                        }
                    }
                }
                let line = CTLineCreateWithAttributedString(str)
                let box = CTLineGetBoundsWithOptions(line,.useGlyphPathBounds)
                guard box.width > 0 && box.height > 0 else {return}
                let sx=treatment.width
                let pad = 9 + treatment.glow*8
                let scale = min(size.width/((box.width+pad*2)*sx),size.height/max(treatment.swash ? 106 : 140,box.height+2*pad))
                // Core Text can change the text matrix, which isn't restored by restoreGState().
                let originalTextMatrix = c.textMatrix
                c.saveGState()
                defer {
                    c.restoreGState()
                    c.textMatrix = originalTextMatrix
                }
                c.translateBy(x:center ? (size.width-box.width*sx*scale)/2 : pad*sx*scale,y:size.height/2)
                c.scaleBy(x:scale*sx,y:-scale)
                c.textMatrix = .identity
                c.setLineJoin(.round)
                let stroke=NSMutableAttributedString(attributedString:str)
                stroke.addAttributes([.foregroundColor:rgb(edge),.strokeColor:rgb(edge),.strokeWidth:treatment.weight],range:whole)
                let border=CTLineCreateWithAttributedString(stroke)
                let start=CGPoint(x:-box.minX,y:-box.midY)
                if treatment.glow>0 && !center {
                    c.saveGState()
                    c.setShadow(offset:.zero,blur:14*scale*treatment.glow,color:rgb(color).withAlphaComponent(0.96).cgColor)
                    c.textPosition=start;CTLineDraw(line,c)
                    c.restoreGState()
                }
                for layer in [border,line] {
                    c.textPosition=start;CTLineDraw(layer,c)
                }
                if treatment.chrome, !center {
                    c.saveGState()
                    c.setTextDrawingMode(.clip)
                    c.textPosition=start;CTLineDraw(line,c)
                    let colors=[0x6883b6,0xfafcff,0x43749e,0x18305e,0xffffff,0x789ccd,0xe1f6ff].map{rgb($0).cgColor}
                    if let g=CGGradient(colorsSpace:CGColorSpace(name:CGColorSpace.sRGB),colors:colors as CFArray,locations:nil) {
                        c.drawLinearGradient(g,start:CGPoint(x:0,y:-box.height/2),end:CGPoint(x:0,y:box.height/2),options:[])
                    }
                    c.restoreGState()
                }
            }
        }.accessibilityLabel(text)
    }
}

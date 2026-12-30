import AppKit

// Procedural artwork for the silent typography previews. No remote assets.
var seed: UInt64 = 19831
func noise() -> Double {
    seed = seed &* 6364136223846793005 &+ 1
    return Double(seed >> 32) / 4294967296 - 0.5
}
typealias RGB = SIMD3<Double>
func mix(_ a: RGB, _ b: RGB, _ t: Double) -> RGB { a + (b-a) * min(1,max(0,t)) }
func art(_ name: String, _ side: Int, _ kind: Int) {
    let rep = NSBitmapImageRep(bitmapDataPlanes:nil,pixelsWide:side,pixelsHigh:side,bitsPerSample:8,samplesPerPixel:4,hasAlpha:true,isPlanar:false,colorSpaceName:.deviceRGB,bytesPerRow:side*4,bitsPerPixel:32)!
    let bytes = rep.bitmapData!
    for j in 0..<side {
        let y = Double(j)/Double(side)
        let wave = noise()
        for i in 0..<side {
            let x = Double(i)/Double(side)
            var color = RGB.zero
            if kind == 0 {
                let sun = hypot(x-0.63,y-0.485)
                color = mix(RGB(59,42,76), RGB(241,115,92), pow(y*1.75,0.85))
                color = mix(color,RGB(255,188,116),0.9-sun*2.3)
                if sun < 0.111 { color = RGB(255,233,174) }
                if y > 0.61 {
                    let water = sin(330*y+sin(22*x+y*24)+55*wave)
                    color = mix(RGB(228,125,102), RGB(33,29,56),(y-0.61)*2.65) + RGB(repeating:water*7+wave*16)
                    if abs(x-0.63+wave*0.095) < (0.23-y*0.23)*(1+noise()) && wave > -0.13 {
                        color = mix(color,RGB(255,218,135),1.75-y*1.6)
                    }
                }
                for k in 0..<4 {
                    let a = Double(k)
                    let z = k%2 == 0 ? x : 1-x
                    let edge = 0.43 + a*0.115 + z*(0.26+a*0.15) + 0.025*sin(10*z+3*a) + 0.01*sin(z*33) + 0.005*sin(z*93+a) + noise()*0.004
                    if y > edge && (y < 0.627 + a*0.091 + wave*0.004 || k == 3) {
                        color = mix(RGB(143,66,83),RGB(21,21,43),a/3)
                        color += RGB(repeating: (edge-y)*55)
                    }
                }
            } else if kind == 1 {
                color = RGB(192,241,54)
                let d = hypot((x-0.5)*0.8,y-0.68+0.09*sin(6*x))
                if d<0.29 && sin(d*130+atan2(y-0.68,x-0.5)*2)>0 { color = RGB(18,25,18) }
            } else if kind == 2 {
                color = mix(RGB(11,20,52),RGB(93,170,195),y)
                if hypot(x-0.77,y-0.41) < 0.095 { color = RGB(228,238,237) }
                for k in 0...7 {
                    let a = Double(k)
                    if y > 0.51+0.052*a+0.085*sin(x*5+a)+0.02*sin(22*x+a*1.6)+0.004*sin(70*x+a) {
                        color = mix(RGB(79,130,168),RGB(12,17,52),a/7)
                    }
                }
            } else {
                color = mix(RGB(65,47,106),RGB(26,19,48),y)
                if hypot(x-0.5,y-0.5) < 0.304 { color = mix(RGB(255,216,145),RGB(255,86,99),y*1.45-0.24) }
            }
            let n = noise() * (kind == 3 ? 3 : 21)
            let p = bytes + (j*side+i)*4
            for c in 0..<3 { p[c] = UInt8(clamping:Int(color[c]+n)) }
            p[3] = 255
            if kind == 3 {
                let dx = max(abs(x-0.5)-0.247,0), dy = max(abs(y-0.5)-0.247,0)
                if hypot(dx,dy)>0.16 { for c in 0...3 { p[c] = 0 } }
            }
        }
    }
    NSGraphicsContext.saveGraphicsState()
    let gc = NSGraphicsContext(bitmapImageRep:rep)!
    NSGraphicsContext.current = gc
    let s = CGFloat(side)
    func label(_ text:String, _ font:String, _ size:CGFloat, _ y:CGFloat, _ space:CGFloat) {
        let a:[NSAttributedString.Key:Any] = [.font:NSFont(name:font,size:s*size) ?? NSFont.systemFont(ofSize:s*size),.kern:s*space,.foregroundColor:kind == 1 ? NSColor.black : NSColor(red:1,green:0.955,blue:0.85,alpha:1)]
        let t = text as NSString
        t.draw(at:NSPoint(x:(s-t.size(withAttributes:a).width)/2, y:s*y),withAttributes:a)
    }
    if kind == 0 {
        label("Low Tide","Baskerville-Italic",0.191,0.691,-0.008)
        label("M A R A     V A L E","HelveticaNeue-Medium",0.023,0.905,0.004)
    } else if kind == 1 {
        label("SIGNAL","HelveticaNeue-Bold",0.227,0.675,-0.014)
        label("PHASE   /   02","HelveticaNeue-Bold",0.04,0.656,0)
    } else if kind == 2 {
        label("山月","STSongti-SC-Regular",0.156,0.65,0.005)
        label("云  岫","STSongti-SC-Regular",0.038,0.588,0.005)
    } else {
        NSColor(calibratedRed:0.15,green:0.1,blue:0.24,alpha:1).setFill()
        for (k,h) in [0.10,0.22,0.39,0.17,0.29,0.13].enumerated() {
            NSBezierPath(roundedRect:NSRect(x:s*(0.295+Double(k)*0.072), y:s*(0.50-h/2),width:s*0.05,height:s*h),xRadius:0.025*s,yRadius:0.025*s).fill()
        }
    }
    gc.flushGraphics()
    NSGraphicsContext.restoreGraphicsState()
    try! rep.representation(using:.png,properties:[:])!.write(to:URL(fileURLWithPath:"work/"+name+".png"))
}
for k in 0...2 { art("Scene\(k)",960,k) }
for size in [16,32,128,256,512] {
    for scale in 1...2 { art("Canvas.iconset/icon_\(size)x\(size)"+(scale==2 ? "@2x" : ""),size*scale,3) }
}

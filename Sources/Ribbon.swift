import SwiftUI

enum RibbonStyle: String, CaseIterable {
    case album = "专辑字体"
    case loops = "卷心手写"
    case blush = "玫瑰签名"
    case lime = "青柠窄体"
    case moon = "月白宋体"

    static func resolve(_ track:Track?,_ appearance:Appearance) -> RibbonStyle {
        if let manual = appearance.ribbon.flatMap(Self.init(rawValue:)) { return manual }
        guard let t = track, appearance.font.isEmpty, appearance.reference==nil else { return .album }
        let artist = (t.owner+" "+t.artist).lowercased()
        if t.isOliviaSketch || t.id == "demo:0" { return .loops }
        if artist.contains("sabrina carpenter") && t.albumID.hasPrefix("shortnsweet") { return .blush }
        if (artist.contains("charli xcx") && t.album.lowercased().contains("brat")) || t.id == "demo:1" { return .lime }
        if t.id == "demo:2" { return .moon }
        return .album
    }
    var ink:Int {
        switch self {
        case .blush: return 0xffe4eb
        case .lime: return 0x191919
        case .moon: return 0xf3fcff
        default: return 0xfff8ef
        }
    }
    var edge:Int {
        switch self {
        case .blush: return 0x701e36
        case .lime: return 0xb4f42a
        case .moon: return 0x122d51
        default: return 0x242133
        }
    }
    func face(_ font:String) -> String {
        switch self {
        case .blush: return "SnellRoundhand-Bold"
        case .lime: return "ArialNarrow-Bold"
        case .moon: return "STSongti-SC-Bold"
        default: return font
        }
    }
}
struct StyledWords: View, Equatable {
    let value:String
    let mode:RibbonStyle
    let font:String
    var caption = false
    var treatment=Treatment()
    var body:some View {
        if mode == .loops {
            InkLine(string:value,swash:!caption).equatable()
        } else {
            OutlinedLine(text:mode == .lime ? value.lowercased() : value,face:mode.face(font),color:treatment.color,edge:treatment.edge,center:caption,treatment:treatment).equatable()
        }
    }
}

struct Badge: View {
    let cover:NSImage?
    let size:CGFloat
    let mode:RibbonStyle
    let treatment:Treatment
    var body:some View {
        ZStack {
            if let cover {
                Image(nsImage:cover).resizable().scaledToFill().frame(width:size,height:size).clipShape(Circle())
            } else {
                Circle().fill(Color(hex:treatment.edge))
                Image(systemName:"music.note").foregroundStyle(Color(hex:treatment.color)).font(.system(size:size*0.42))
            }
            Circle().stroke(Color(hex:treatment.edge),lineWidth:size*0.067).frame(width:size,height:size)
            Circle().stroke(Color(hex:treatment.color),lineWidth:size*0.027).frame(width:size,height:size)
            if mode == .loops {
                Canvas { context,s in
                    context.translateBy(x:(s.width-size)*0.5,y:0)
                    for i in 0..<2 {
                        var p = Path()
                        let r = size
                        let x = i == 0 ? 1.033 : -0.024
                        let y = i == 0 ? 0.284 : 0.804
                        for j in 0...100 {
                            let t = CGFloat(j)/100
                            let a = (i == 0 ? 0.13 : 1.07)*CGFloat.pi + t*CGFloat.pi*3.5
                            let radius = 0.011+t*0.084
                            let point = CGPoint(x:(x+cos(a)*radius)*r,y:(y+sin(a)*radius)*r)
                            if j == 0 {p.move(to:point)} else {p.addLine(to:point)}
                        }
                        for (w,c) in [(0.049,treatment.edge),(0.024,treatment.color)] {
                            context.stroke(p,with:.color(Color(hex:c)),style:StrokeStyle(lineWidth:w*r,lineCap:.round))
                        }
                    }
                }.frame(width:size*1.37,height:size)
            }
            if mode == .blush {
                Image(systemName:"heart.fill").foregroundStyle(Color(hex:treatment.color)).font(.system(size:size*0.23))
                    .rotationEffect(.degrees(18)).offset(x:size*0.4,y:size*0.32).shadow(color:Color(hex:treatment.edge),radius:1)
            }
        }.frame(width:size,height:size)
    }
}

struct Ribbon: View, Equatable {
    let cover:NSImage?
    let track:Track?
    let text:String
    let mode:RibbonStyle
    let font:String
    let pointSize:Double
    let treatment:Treatment
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    static func == (a:Self,b:Self)->Bool {
        a.cover === b.cover && a.track == b.track && a.text == b.text && a.mode == b.mode && a.font == b.font && a.pointSize == b.pointSize && a.treatment == b.treatment
    }
    var body:some View {
        GeometryReader { g in
            let height = g.size.height
            let d = min(height*0.615,g.size.width*0.109)
            let parts = text.split(separator:"\n",maxSplits:1).map(String.init)
            let secondary = parts.count>1
            let lineHeight = min(height*(secondary ? 0.63 : 0.89),pointSize*4.65)
            HStack(alignment:.top,spacing:d*0.075) {
                VStack(spacing:0) {
                    Badge(cover:cover,size:d,mode:mode,treatment:treatment)
                    StyledWords(value:track?.title ?? "Lyric Canvas",mode:mode,font:font,caption:true,treatment:treatment)
                        .frame(width:d*1.36,height:d*0.275).padding(.top,d*0.045)
                    if let artist = track?.artist,!artist.isEmpty {
                        StyledWords(value:artist,mode:mode,font:font,caption:true,treatment:treatment).frame(width:d*1.32,height:d*0.182)
                    }
                }
                .frame(width:d*1.42)

                .id(track?.id)
                VStack(alignment:.leading,spacing:0) {
                    StyledWords(value:parts.first ?? "♪",mode:mode,font:font,treatment:treatment)
                        .equatable().frame(height:lineHeight)
                    if secondary {
                        OutlinedLine(text:parts[1].replacingOccurrences(of:"\n",with:"  "),face:"PingFangSC-Semibold",color:treatment.color,edge:treatment.edge)
                            .frame(height:min(height*0.26,pointSize*1.28))
                    }
                }
                .frame(maxWidth:.infinity,minHeight:d*1.08,alignment:.leading)
                .id(text)
                .transition(.asymmetric(insertion:.opacity.combined(with:.offset(y:6)),removal:.opacity.combined(with:.offset(y:-5))))
            }
            .padding(.leading,6).padding(.trailing,15).padding(.top,height*0.047)
            .shadow(color:.black.opacity(0.55),radius:2.1,y:1.8)
            .animation(reduceMotion ? nil : .easeOut(duration:0.19),value:text)
            .animation(reduceMotion ? nil : .easeInOut(duration:0.32),value:track?.id)
        }
    }
}

struct OverlayView:View {
    @ObservedObject var m:Player
    let app:App
    let wallpaper:Bool
    var body:some View {
        let mode = RibbonStyle.resolve(m.track,m.style)
        ZStack {
            if m.track != nil {
                GeometryReader { geo in
                    let scale=m.prefs.scale
                    Ribbon(cover:m.art,track:m.track,text:m.current,mode:mode,font:m.face,pointSize:m.prefs.floatSize,treatment:mode == .album ? m.design : Treatment(color:mode.ink,edge:mode.edge)).equatable()
                        .frame(width:geo.size.width/scale,height:geo.size.height/scale)
                        .scaleEffect(scale,anchor:.topLeading)
                        .compositingGroup()
                        .opacity(m.prefs.opacity)
                }
                    .allowsHitTesting(false)
            }
            if !wallpaper && m.moving {
                RoundedRectangle(cornerRadius:18).fill(.black.opacity(0.08))
                    .overlay(RoundedRectangle(cornerRadius:18).strokeBorder(.white.opacity(0.6),style:StrokeStyle(lineWidth:1.5,dash:[7,6])))
                    .contentShape(Rectangle())
                    .gesture(DragGesture(minimumDistance:1,coordinateSpace:.global)
                        .onChanged{_ in app.dragBar()}.onEnded{_ in app.endDrag()})
                VStack {
                    Spacer()
                    HStack(spacing:6) {
                        Image(systemName:"arrow.up.and.down.and.arrow.left.and.right")
                        Text("拖动定位")
                        Button("移到顶部"){app.resetBar()}
                        Button("锁定"){app.toggleMove()}.buttonStyle(.borderedProminent)
                    }
                    .font(.system(size:13,weight:.semibold))
                    .padding(.horizontal,9).padding(.vertical,4).background(.ultraThinMaterial,in:Capsule())
                }.padding(.bottom,4)
            }
        }
    }
}

struct BarControls:View {
    @ObservedObject var m:Player
    let app:App

    var body:some View {
        VStack(alignment:.leading,spacing:15) {
            HStack {
                Text("整条缩放").frame(width:66,alignment:.leading)
                Slider(value:Binding(get:{m.prefs.scale},set:{app.adjustBar(scale:$0)}),in:0.30...1,step:0.01)
                    .accessibilityLabel("整条缩放")
                percent(m.prefs.scale)
            }
            HStack {
                Text("不透明度").frame(width:66,alignment:.leading)
                Slider(value:Binding(get:{m.prefs.opacity},set:{app.adjustBar(opacity:$0)}),in:0.15...1,step:0.01)
                    .accessibilityLabel("不透明度")
                percent(m.prefs.opacity)
            }
            Text("封面、歌名、艺人和歌词一起调整。顶部和桌面歌词共用此设置。")
                .font(.callout).foregroundStyle(.secondary).fixedSize(horizontal:false,vertical:true)
            Divider()
            HStack {
                Button("恢复默认"){app.adjustBar(scale:0.55,opacity:0.62)}
                Spacer()
                if m.floating {
                    Button(m.moving ? "锁定位置" : "移动歌词条"){app.toggleMove()}
                } else if !m.desktop {
                    Button("显示歌词条"){app.toggleFloat()}
                }
                Button("完成"){
                    if m.moving {app.toggleMove()}
                    app.controls?.close()
                }.keyboardShortcut(.defaultAction)
            }
        }.padding(20).frame(width:368,height:225)
    }
    private func percent(_ fraction:Double)->some View {
        Text("\(Int((fraction*100).rounded()))%").monospacedDigit().frame(width:43,alignment:.trailing)
    }
}

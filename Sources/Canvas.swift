import SwiftUI

extension Color {
    init(hex:Int) {
        self.init(.sRGB, red:Double(hex>>16&255)/255,green:Double(hex>>8&255)/255,blue:Double(hex&255)/255)
    }
}
extension Palette {
    var ink: Color { light ? Color(hex:0x171916) : Color(hex:0xfff8ed) }
}
struct Backdrop: View {
    let p: Palette
    var body: some View {
        GeometryReader { g in
            ZStack {
                LinearGradient(colors:[Color(hex:p.top),Color(hex:p.base)],startPoint:.topLeading,endPoint:.bottomTrailing)
                RadialGradient(colors:[Color(hex:p.glow).opacity(p.light ? 0.24 : 0.46),.clear],center:UnitPoint(x:0.14,y:0.46),startRadius:0,endRadius:g.size.width*0.47)
                LinearGradient(colors:[.clear, Color(hex:p.base).opacity(0.68)],startPoint:.center,endPoint:.bottom)
            }
        }.ignoresSafeArea()
    }
}

struct Tool: View {
    let icon: String
    let help: String
    var size: CGFloat = 16
    var selected = false
    let action: () -> Void
    @State private var hover = false
    init(_ icon:String,_ help:String,_ size:CGFloat = 16, selected:Bool = false,action:@escaping ()->Void) {
        self.icon=icon; self.help=help; self.size=size; self.selected=selected; self.action=action
    }
    var body: some View {
        Button(action:action) {
            Image(systemName:icon).font(.system(size:size,weight:.medium))
                .frame(width:max(34,size+16),height:max(32,size+15))
                .background(.primary.opacity(hover ? 0.14 : selected ? 0.10 : 0),in:RoundedRectangle(cornerRadius:9))
                .contentShape(Rectangle())
        }.buttonStyle(.plain).help(help).accessibilityLabel(help).onHover{hover = $0}
    }
}
struct Chip: View {
    var text: String
    var icon: String
    var action: ()->Void
    @State var hover = false
    var body: some View {
        Button(action:action) {
            Label(text,systemImage:icon).font(.system(size:13,weight:.medium))
                .padding(.horizontal,14).frame(height:34)
                .background(.primary.opacity(hover ? 0.21 : 0.12),in:Capsule())
        }.buttonStyle(.plain).onHover {hover=$0}
    }
}

struct CanvasView: View {
    @ObservedObject var m: Player
    let app: App
    @State private var styling = false
    @State private var timing = false
    @State private var details = false
    @State private var drag: Double?
    @Environment(\.accessibilityReduceMotion) var reduceMotion
    var ink: Color { m.palette.ink }
    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width, h = geo.size.height
            let side = min(w*0.318,h*0.505)
            ZStack {
                Backdrop(p:m.palette)
                VStack(spacing:0) {
                    header
                    if let t = m.track {
                        HStack(alignment:.center,spacing:w*0.069) {
                            album(t,side)
                            if m.lines.isEmpty { noWords }
                            else { verses(w*0.465,h*0.63) }
                        }
                        .frame(maxWidth:.infinity,maxHeight:.infinity,alignment:.leading)
                        .padding(.horizontal,w*0.073)
                        .id(t.id)
                        .transition(.opacity)
                        footer(t).padding(.horizontal,w*0.055).padding(.bottom,22)
                    } else { empty }
                }
            }
            .animation(reduceMotion ? nil : .easeOut(duration:0.36),value:m.track?.id)
        }
        .foregroundStyle(ink)
        .preferredColorScheme(m.palette.light ? .light : .dark)
        .ignoresSafeArea()
        .alert("Lyric Canvas",isPresented:Binding(get:{!m.message.isEmpty},set:{ if !$0 {m.message=""} })) {
            Button("好") { m.message="" }
        } message: { Text(m.message) }
    }

    private var header: some View {
        HStack(spacing:7) {
            Image(systemName:"waveform").font(.system(size:17,weight:.bold))
            Text("Lyric Canvas").font(.system(size:15,weight:.semibold,design:.rounded))
            Spacer()
            Button(action:{details.toggle()}) {
                HStack(spacing:7) {
                    Circle().fill(!m.prefs.live ? Color.secondary : m.track == nil ? .orange : Color(hex:m.service == .music ? 0xff4865 : 0x48d984)).frame(width:8,height:8)
                    Text(m.prefs.live ? m.displaySource.name : "连接播放器").fontWeight(.medium)
                    Image(systemName:"chevron.down").font(.caption2)
                }.padding(.horizontal,10).frame(height:30).contentShape(Rectangle())
            }.buttonStyle(.plain).popover(isPresented:$details) { connection }
            Divider().frame(height:18).padding(.horizontal,7)
            Tool("pip","顶部歌词条  ⌘2",selected:m.floating){app.toggleFloat()}
            if m.floating {
                Tool(m.moving ? "lock.open" : "lock",m.moving ? "锁定并穿透点击" : "移动歌词条"){app.toggleMove()}
            }
            Tool("menubar.dock.rectangle","桌面歌词  ⌘3",selected:m.desktop){app.toggleDesktop()}
            Tool("arrow.up.left.and.arrow.down.right","切换全屏  ⌃⌘F"){app.window.toggleFullScreen(nil)}
            Tool("slider.horizontal.3","字体与配色  ⌘,",selected:styling){styling.toggle()}
                .popover(isPresented:$styling,arrowEdge:.bottom){StylePane(m:m,app:app)}
                .keyboardShortcut(",",modifiers:.command)
        }.padding(.leading,87).padding(.trailing,24).frame(height:68)
    }
    private var connection: some View {
        VStack(alignment:.leading,spacing:16) {
            Text("播放来源").font(.headline)
            ForEach(PlaybackSource.allCases,id:\.self) { choice in
                Button {
                    details=false
                    m.connect(choice)
                } label: {
                    HStack {
                        Image(systemName:m.prefs.live && m.service==choice ? "checkmark.circle.fill" : "circle")
                        Text(choice.name)
                        Spacer()
                        if choice == .music || choice == .spotify {Text(choice == .music ? "⌘7" : "⌘L").foregroundStyle(.secondary)}
                    }.contentShape(Rectangle())
                }.buttonStyle(.plain)
            }
            Divider()
            Button("配置 Chrome 扩展…") {
                details=false
                do {
                    let folder=try BrowserHost.install()
                    NSWorkspace.shared.open(folder)
                    m.message="已注册本机连接。请在 Chrome 的 chrome://extensions 开启开发者模式，选择「加载已解压的扩展程序」并选中打开的 Browser 文件夹，再刷新音乐网页。"
                } catch {m.message=error.localizedDescription}
            }
            Toggle("自动联网找词",isOn:Binding(get:{m.prefs.online},set:{m.online($0)})).toggleStyle(.switch)
            Text("开启后会把歌名、艺人、专辑和时长发送至 LRCLIB。本地歌词优先。").font(.callout).foregroundStyle(.secondary).fixedSize(horizontal:false,vertical:true)
            Divider()
            if m.prefs.live && m.service != .automatic { Button("打开 "+m.service.name){details=false;m.openPlayer()} }
            Button("返回无声演示"){details=false;m.demo(save:true)}
        }.padding(20).frame(width:254)
    }

    private func album(_ t:Track,_ side:CGFloat) -> some View {
        VStack(alignment:.leading,spacing:0) {
            Group {
                if let art = m.art { Image(nsImage:art).resizable().scaledToFit() }
                else {
                    ZStack {
                        Color.black.opacity(0.17)
                        Image(systemName:"music.note").font(.system(size:side*0.22)).opacity(0.6)
                    }
                }
            }
            .frame(width:side,height:side)
            .clipShape(RoundedRectangle(cornerRadius:12,style:.continuous))
            .overlay(RoundedRectangle(cornerRadius:12).strokeBorder(.white.opacity(0.11)))
            .shadow(color:.black.opacity(0.24),radius:22,y:14)
            Text(t.title).font(.system(size:min(34,side*0.081),weight:.bold)).lineLimit(1)
                .minimumScaleFactor(0.57).padding(.top,side*0.067)
            Text([t.artist,t.album].filter{!$0.isEmpty}.joined(separator:"  ·  "))
                .font(.system(size:min(20,side*0.05),weight:.medium)).opacity(0.72)
                .lineLimit(1).padding(.top,6)
        }.frame(width:side,alignment:.leading).textSelection(.enabled)
    }

    private func verses(_ w:CGFloat,_ h:CGFloat) -> some View {
        let idx = m.index
        let step = h/5.15
        let size = min(step*0.54,w*0.088)*m.style.size
        let lo = max(0,idx-3)
        let hi = min(m.lines.count,idx+4)
        return ZStack(alignment:.leading) {
            ForEach(Array(lo..<hi),id:\.self) { i in
                let dist = abs(i-idx)
                let item = m.lines[i]
                Button { m.seek(item.time-m.correction) } label: {
                    Text(verbatim:item.text.isEmpty ? "♪" : m.design.format(item.text))
                        .font(.custom(m.face,fixedSize:size*(m.design.swash ? 1.22 : 1)))
                        .foregroundStyle(m.mainInk)
                        .shadow(color:m.mainInk.opacity(m.design.glow*0.8),radius:m.design.glow*7)
                        .tracking(size*m.design.kern)
                        .lineLimit(2).minimumScaleFactor(0.42)
                        .multilineTextAlignment(.leading)
                        .frame(width:w,height:step*0.98,alignment:.leading)
                        // Composite the upright glyphs before animating the row's scale and offset.
                        .drawingGroup()
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .scaleEffect(dist == 0 ? 1 : 0.82,anchor:.leading)
                .opacity(dist == 0 ? 1 : dist == 1 ? 0.54 : dist == 2 ? 0.28 : 0)
                .offset(y:CGFloat(i-idx)*step)
                .transition(.opacity)
                .help("跳到 \(stamp(item.time))")
            }
            if idx < 0 { Text("♪").font(.system(size:size)) }
        }
        .frame(width:w,height:h,alignment:.leading).clipped()
        .animation(reduceMotion ? nil : .easeInOut(duration:0.37),value:idx)
    }
    private var noWords: some View {
        VStack(alignment:.leading,spacing:17) {
            Text(m.problem).font(.system(size:24,weight:.semibold))
            if !m.prefs.online {
                Text("自动查找会将歌名、艺人、专辑和时长发送至 LRCLIB。也可以只用本地 LRC 文件。")
                    .font(.system(size:14)).opacity(0.75).lineSpacing(5).fixedSize(horizontal:false,vertical:true)
            }
            HStack {
                if !m.prefs.online {
                    Chip(text:"开启联网找词",icon:"globe"){m.online(true)}
                } else if !m.problem.contains("查找") {
                    Chip(text:"重试",icon:"arrow.clockwise"){m.loadLyrics()}
                }
                Chip(text:"导入 LRC",icon:"doc.badge.plus"){m.chooseFile()}
            }
        }.padding(.trailing,8)
    }
    private var empty: some View {
        VStack(spacing:21) {
            Image(systemName:"waveform").font(.system(size:58)).opacity(0.65)
            Text(m.notice).font(.title2.bold())
            if m.notice.contains("辅助功能") {
                Chip(text:"打开辅助功能设置",icon:"gear"){NSWorkspace.shared.open(URL(string:"x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!)}
                Chip(text:"重试",icon:"arrow.clockwise"){m.connect()}
            } else if m.notice.contains("允许") {
                Text("系统设置 → 隐私与安全性 → 自动化 → Lyric Canvas → "+(m.service == .music ? "音乐" : "Spotify"))
                HStack {
                    Chip(text:"打开自动化设置",icon:"gear"){NSWorkspace.shared.open(URL(string:"x-apple.systempreferences:com.apple.preference.security?Privacy_Automation")!)}
                    Chip(text:"重试",icon:"arrow.clockwise"){m.connect()}
                }
            } else {
                Chip(text:m.service == .automatic ? "重新检测":"打开 "+m.service.name,icon:"arrow.up.forward.app"){m.openPlayer()}
            }
            Button("返回无声演示"){m.demo(save:true)}.buttonStyle(.plain).opacity(0.75)
        }.frame(maxWidth:.infinity,maxHeight:.infinity)
    }
    func stamp(_ v:Double) -> String {
        let s = max(0,Int(v)); return String(format:"%d:%02d",s/60,s%60)
    }
    private func footer(_ t: Track) -> some View {
        VStack(spacing:9) {
            HStack(spacing:14) {
                Text(stamp(drag ?? m.position))
                GeometryReader { g in
                    let fraction = min(1,max(0,(drag ?? m.position)/t.duration))
                    ZStack(alignment:.leading) {
                        Capsule().fill(ink.opacity(0.18)).frame(height:4)
                        Capsule().fill(ink.opacity(0.92)).frame(width:fraction*g.size.width,height:4)
                        Circle().fill(ink).frame(width:10,height:10).offset(x:fraction*g.size.width-5)
                    }.frame(height:20).contentShape(Rectangle())
                     .gesture(DragGesture(minimumDistance:0).onChanged{ v in
                         drag = t.duration*min(1,max(0,v.location.x/g.size.width))
                     }.onEnded{ _ in if let drag { m.seek(drag) };drag=nil })
                }.frame(height:20)
                Text(stamp(t.duration)).opacity(0.74)
            }.monospacedDigit().font(.system(size:12,weight:.medium))
            ZStack {
                HStack(spacing:18) {
                    Tool("backward.fill","上一首",19){m.skip(-1)}
                    Button(action:{m.toggle()}) {
                        Image(systemName:m.playing ? "pause.fill" : "play.fill")
                            .font(.system(size:20,weight:.bold)).foregroundStyle(Color(hex:m.palette.base))
                            .frame(width:48,height:48).background(ink,in:Circle())
                    }.buttonStyle(.plain).keyboardShortcut(.space,modifiers:[])
                    .help(m.playing ? "暂停" : "播放")
                    Tool("forward.fill","下一首",19){m.skip(1)}
                }
                HStack(spacing:10) {
                    Image(systemName:t.isDemo ? "speaker.slash" : "text.quote")
                    Text(m.source.isEmpty ? m.service.name : m.source).fontWeight(.medium)
                    if t.isDemo { Text("·   \(Int(t.id.suffix(1))!+1) / 3").opacity(0.63) }
                    Spacer()
                    if !t.isDemo { Tool("doc.badge.plus","导入或替换本地 LRC"){m.chooseFile()} }
                    Tool("timer","调整歌词时间"){timing.toggle()}.popover(isPresented:$timing){timingPane}
                    Button(action:{styling.toggle()}) {
                        HStack(spacing:7) {
                            Text("Aa").font(.system(size:17,weight:.semibold,design:.serif))
                            Text(m.face).font(.system(size:12)).lineLimit(1).frame(maxWidth:130,alignment:.leading)
                        }.fixedSize(horizontal:false,vertical:true)
                    }.buttonStyle(.plain).help("修改专辑字体")
                }.opacity(0.83)
            }
        }
    }
    var timingPane: some View {
        VStack(spacing:14) {
            Text("歌词时间校准").font(.headline)
            HStack(spacing:12) {
                Button("延后"){m.correction -= 0.25}
                Text(String(format:"%+.2f 秒",m.correction)).monospacedDigit().frame(width:80)
                Button("提前"){m.correction += 0.25}
            }
            Text("每次调整 0.25 秒，仅对本曲生效。").font(.caption)
            Button("重置"){m.correction=0}
        }.padding(20)
    }
}

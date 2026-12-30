import SwiftUI
import UniformTypeIdentifiers
import CoreText
#if os(iOS)
import UIKit
@main
struct LyricCanvasApp: App {
    var body: some Scene {
        WindowGroup { PhoneHome().preferredColorScheme(.dark) }
    }
}
#endif

extension Color {
    static func lyric(_ value:String) -> Color {
        let rgb = Int(value.trimmingCharacters(in:CharacterSet(charactersIn:"#")),radix:16) ?? 0xffdeb5
        return Color(red:Double(rgb>>16 & 255)/255,green:Double(rgb>>8 & 255)/255,blue:Double(rgb & 255)/255)
    }
}

struct PhoneHome: View {
    @StateObject private var model = PlayerModel()
    @Environment(\.scenePhase) private var phase
    @AppStorage("phone.scale") private var scale = 1.0
    @State private var connecting = false
    @State private var settings = false
    @State private var importing = false
    @State private var importID: String?
    @State private var askLookup = false
    @State private var focus = false
    private let ticker = Timer.publish(every:0.2,on:.main,in:.common).autoconnect()
    private var accent: Color {Color.lyric(model.tint)}
    private var ink: Color {
        let c = CharacterSet(charactersIn:"#")
        let rgb = Int(model.tint.trimmingCharacters(in:c),radix:16) ?? 0xffdeb5
        return ((rgb>>16 & 255)*299+(rgb>>8 & 255)*587+(rgb & 255)*114) < 96000 ? .white : accent
    }
    private var picture: Image? {
        guard let cover = model.art else {return nil}
        #if os(iOS)
        return Image(uiImage:cover)
        #else
        return Image(nsImage:cover)
        #endif
    }
    var body: some View {
        GeometryReader { geo in
            let wide = geo.size.width > geo.size.height
            VStack(spacing:wide ? 6 : 16) {
                if !focus {header}
                if focus {
                    words(geo.size.width,wide)
                } else if wide {
                    HStack(spacing:26) {
                        VStack(spacing:8) {
                            album(true,min(100,geo.size.height*0.26))
                            transport(true)
                        }.frame(width:min(235,geo.size.width*0.34))
                        VStack(spacing:4) { words(geo.size.width*0.6,true); tools }
                    }
                } else {
                    album(false,min(113,geo.size.height*0.155))
                    words(geo.size.width,false)
                    transport(false)
                    tools
                }
            }
            .padding(.horizontal,wide ? 14 : 24).padding(.vertical,10)
            .frame(width:geo.size.width,height:geo.size.height)
        }
        .background {
            ZStack {
                Color(red:0.076,green:0.066,blue:0.105)
                if let picture {picture.resizable().scaledToFill().blur(radius:60).opacity(0.42)}
                LinearGradient(colors:[accent.opacity(0.23),.clear,.black.opacity(0.65)],startPoint:.topLeading,endPoint:.bottomTrailing)
            }.ignoresSafeArea()
        }
        .foregroundStyle(.white).buttonStyle(.plain)
        .onReceive(ticker){_ in model.tick()}
        .onChange(of:phase){state in model.scene(active:state == .active)}
        .sheet(isPresented:$connecting){ PairingView(model:model).preferredColorScheme(.dark) }
        .sheet(isPresented:$settings){ preferences.preferredColorScheme(.dark) }
        .fileImporter(isPresented:$importing,allowedContentTypes:importID == nil ? [.audio] : [.data]) { result in
            do {
                let url = try result.get()
                if let importID {try model.importLyrics(url,for:importID)}
                else {try model.openAudio(url)}
            } catch {model.error = error.localizedDescription}
        }
        .alert("Lyric Canvas",isPresented:Binding(get:{!model.error.isEmpty},set:{if !$0 {model.error = ""}})){
            Button("好") {model.error = ""}
        } message:{ Text(model.error) }
        .alert("查找这首歌的歌词？",isPresented:$askLookup){
            Button("取消",role:.cancel){}
            Button("查找"){model.lookup()}
        } message:{ Text("会将当前歌名、艺人、专辑和歌曲时长发送至 LRCLIB。") }
    }
    private var header: some View {
        HStack(spacing:10) {
            Image(systemName:"waveform").foregroundStyle(ink)
            Text("Lyric Canvas").font(.headline)
            Spacer()
            Menu {
                Button {connecting = true} label: {Label("连接 Mac",systemImage:"desktopcomputer")}
                Button {chooseAudio()} label: {Label("打开本机音频",systemImage:"folder")}
                #if os(iOS)
                Button {model.useMusic()} label: {Label("Apple Music",systemImage:"music.note")}
                #endif
                Button {model.demo(0)} label: {Label("无声演示",systemImage:"sparkles")}
            } label:{
                HStack(spacing:6) {
                    Text(model.mode == .mac && model.ready ? "跟随 Mac" : model.mode.rawValue)
                    Image(systemName:"chevron.down").font(.caption2)
                }.font(.subheadline.weight(.medium)).padding(.horizontal,12).padding(.vertical,9)
                 .background(.white.opacity(0.1),in:Capsule())
            }
            Button {settings = true} label:{ Image(systemName:"slider.horizontal.3").frame(width:34,height:44) }
                .accessibilityLabel("歌词设置")
        }.lineLimit(1).minimumScaleFactor(0.72)
    }
    private func chooseAudio(){importID = nil; importing = true}
    private func album(_ wide:Bool,_ side:CGFloat) -> some View {
        let layout = wide ? AnyLayout(VStackLayout(spacing:6)) : AnyLayout(HStackLayout(spacing:16))
        return layout {
            ZStack {
                if let picture {picture.resizable().scaledToFill()}
                else if model.mode == .demo {DemoCover(number:model.track.id)}
                else {
                    LinearGradient(colors:[Color(red:0.22,green:0.13,blue:0.29),accent,Color(red:0.42,green:0.15,blue:0.22)],startPoint:.topLeading,endPoint:.bottomTrailing)
                    Image(systemName:"waveform").font(.system(size:side*0.35,weight:.bold)).shadow(radius:3)
                }
            }.frame(width:side,height:side).clipShape(RoundedRectangle(cornerRadius:side*0.16)).shadow(color:.black.opacity(0.3),radius:12,y:6)
            VStack(alignment:wide ? .center : .leading,spacing:4) {
                Text(model.track.title).font(wide ? .headline : .title3.bold())
                if !model.track.artist.isEmpty {Text(model.track.artist).font(.subheadline).opacity(0.82)}
                if !wide {Text(model.track.album).font(.caption).opacity(0.6)}
            }.lineLimit(1).minimumScaleFactor(0.8).frame(maxWidth:.infinity,alignment:wide ? .center : .leading)
        }
    }
    private func words(_ width: CGFloat,_ wide:Bool) -> some View {
        let size = min(wide ? 46.0 : 38.0,width*0.095)*scale
        let font = CTFontCopyPostScriptName(CTFontCreateWithName(model.face as CFString,24,nil)) as String
        return VStack(alignment:.leading,spacing:wide ? 10 : 21) {
            Spacer(minLength:0)
            Text(model.text(-1)).opacity(0.42).lineLimit(2)
            Text(model.text(0)).font(.custom(font,size:size)).foregroundStyle(ink)
                .lineLimit(6).minimumScaleFactor(0.42).layoutPriority(2)
                .shadow(color:.black.opacity(0.38),radius:3,y:2)
                .id(model.text(0)).transition(.opacity)
            Text(model.text(1)).opacity(0.52).lineLimit(2)
            Spacer(minLength:0)
        }.font(.system(size:wide ? 17 : 19,weight:.medium,design:.rounded))
         .frame(maxWidth:.infinity,maxHeight:.infinity,alignment:.leading).contentShape(Rectangle())
         .animation(.easeOut(duration:0.18),value:model.text(0))
         .onTapGesture {focus.toggle()}
         .accessibilityHint("轻点切换专注模式")
    }
    private func stamp(_ time:Double)->String {
        let t = Int(min(999999,max(0,time)))
        return String(format:"%d:%02d",t/60,t%60)
    }
    private func transport(_ wide:Bool) -> some View {
        VStack(spacing:6) {
            GeometryReader { geometry in
                let width = max(1,geometry.size.width)
                let progress = min(1,max(0,model.position/max(1,model.track.duration)))
                ZStack(alignment:.leading) {
                    Capsule().fill(.white.opacity(0.21)).frame(height:4)
                    Capsule().fill(ink).frame(width:width*progress,height:4)
                    if model.mode != .mac && model.ready {
                        Circle().fill(ink).frame(width:11,height:11).offset(x:(width-11)*progress)
                    }
                }.frame(width:width,height:22,alignment:.leading)
                 .contentShape(Rectangle())
                 .gesture(DragGesture(minimumDistance:0).onChanged { value in
                     if model.ready && model.mode != .mac {model.seek(value.location.x/width*model.track.duration)}
                 })
            }.frame(height:22)
             .accessibilityElement().accessibilityLabel("播放进度")
             .accessibilityValue(stamp(model.position))
             .accessibilityAdjustableAction {direction in
                 if model.ready && model.mode != .mac {model.seek(model.position + (direction == .increment ? 5 : -5))}
             }
            HStack { Text(stamp(model.position)); Spacer(); Text(stamp(model.track.duration)) }
                .font(.caption.monospacedDigit()).opacity(0.6)
            HStack(spacing:wide ? 13 : 32) {
                control(.previous,model.mode == .local ? "gobackward.10" : "backward.end.fill",wide)
                control(.toggle,model.playing ? "pause.fill":"play.fill",wide)
                control(.next,model.mode == .local ? "goforward.10":"forward.end.fill",wide)
            }.disabled(!model.ready).opacity(model.ready ? 1:0.38)
        }
    }
    private func control(_ command:MacConnection.Command,_ icon:String,_ wide:Bool)->some View {
        let side:CGFloat = command == .toggle && !wide ? 62 : 44
        return Button {model.control(command)} label:{
            Image(systemName:icon).font(.system(size:wide ? 18:23,weight:.bold))
                .frame(width:side,height:side).foregroundColor(command == .toggle ? .black : .white)
                .background(command == .toggle ? Color.white : Color.clear,in:Circle())
        }
    }
    private var tools: some View {
        VStack(spacing:7) {
            HStack(spacing:20) {
                if model.canImport {
                    Button("导入 LRC") {importID = model.track.id;importing = true}
                    Button("联网找词"){askLookup = true}
                } else {
                    Button(model.mode == .mac && model.ready ? "断开 Mac" : "连接 Mac"){
                        if model.mode == .mac && model.ready {model.disconnect()} else {connecting = true}
                    }
                    Button("打开音频"){chooseAudio()}
                }
            }.font(.subheadline.bold()).padding(.vertical,10).padding(.horizontal,19).background(.white.opacity(0.1),in:Capsule())
            Text(model.status).font(.caption).opacity(0.68).lineLimit(2).minimumScaleFactor(0.8)
        }
    }
    private var preferences: some View {
        NavigationStack {
            Form {
                Section("歌词字号 · \(Int(scale*100))%") { Slider(value:$scale,in:0.65...1.6,step:0.05) }
                if model.canImport {
                    Section("歌词时间") {
                        Stepper(String(format:"提前 %+.2f 秒",model.offset),value:$model.offset,in:-30...30,step:0.25)
                        Button("重置时间"){model.offset = 0}
                    }
                }
                Section("专辑字样") {
                    Text(model.face)
                    Text("自动匹配专辑预设。跟随 Mac 时沿用电脑的配色和字样，缺少的字体由系统替代。")
                }
                Section {Text("轻点歌词进入专注模式，再点一次恢复。横放手机可切换布局。")}
            }.navigationTitle("歌词设置").toolbar {Button("完成"){settings = false}}
        }
    }
}


struct DemoCover: View {
    let number: String
    var body: some View {
        GeometryReader { geo in
            let side = geo.size.width
            let night = number == "demo:1"
            let mist = number == "demo:2"
            ZStack {
                LinearGradient(colors: night ? [.indigo,.cyan,.indigo] :
                    (mist ? [.indigo,.blue,.white] : [Color.lyric("472D50"),Color.lyric("FF9367"),Color.lyric("722D46")]),
                    startPoint:.top,endPoint:.bottom)
                Circle().fill(.white.opacity(0.18)).frame(width:side*0.44).blur(radius:7)
                    .offset(x:side*0.15,y:-side*0.02)
                Circle().fill(mist || night ? Color.white : Color.lyric("FFE6AA")).frame(width:side*0.23)
                    .offset(x:side*0.15,y:-side*0.02)
                ForEach(0..<3,id:\.self) { layer in
                    Path { path in
                        path.move(to:CGPoint(x:0,y:side))
                        for n in 0...20 {
                            let x = Double(n)/20
                            let y = 0.61+Double(layer)*0.105 + sin(x*9+Double(layer)*2)*0.055 + cos(x*19)*0.023
                            path.addLine(to:CGPoint(x:side*x,y:side*y))
                        }
                        path.addLine(to:CGPoint(x:side,y:side));path.closeSubpath()
                    }.fill(Color.lyric(night || mist ? "0D203B":"281327").opacity(0.42+Double(layer)*0.24))
                }
                Text(night ? "SIGNAL" : (mist ? "山 月" : "Low Tide"))
                    .font(.custom("Baskerville-Italic",size:side*0.145))
                    .offset(y:-side*0.28)
            }
        }
    }
}

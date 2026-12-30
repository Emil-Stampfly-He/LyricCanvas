import SwiftUI

struct StylePane: View {
    @ObservedObject var m: Player
    let app:App
    @State private var section=0
    var mode:RibbonStyle { RibbonStyle.resolve(m.track,m.style) }
    var body:some View {
        VStack(alignment:.leading,spacing:12) {
            HStack {
                Text("专辑样式").font(.title3.bold())
                Spacer()
                Button("恢复自动"){m.resetType()}
            }
            Text(m.track?.albumKey ?? "等待播放").foregroundStyle(.secondary).lineLimit(1)
            let look = mode == .album ? m.design : Treatment(color:mode.ink,edge:mode.edge)
            StyledWords(value:m.track?.album ?? "Lyric Canvas",mode:mode,font:m.face,treatment:look)
                .equatable().padding(.horizontal,14).frame(height:70)
                .background(LinearGradient(colors:[Color(hex:m.palette.top),Color(hex:m.palette.base)],startPoint:.topLeading,endPoint:.bottomTrailing),in:RoundedRectangle(cornerRadius:10))
            Picker("",selection:$section) {
                Text("字形与来源").tag(0)
                Text("字号与配色").tag(1)
                Text("AI 配字").tag(2)
                Text("AI 助手").tag(3)
            }.labelsHidden().pickerStyle(.segmented)
            if section==0 { typeControls } else if section==1 { dimensions } else if section==2 {AIControls(m:m)} else {AssistantPane(m:m,link:m.assistant)}
        }.padding(18).frame(width:364).disabled(m.track==nil)
    }
    var typeControls:some View {
        VStack(alignment:.leading,spacing:11) {
            HStack {
                Text("字体")
                FontPopup(selected:Binding(get:{m.style.font},set:m.setTypeface),automatic:m.effective.font).id(m.fontRevision).frame(width:283,height:24)
            }
            HStack {
                Text(m.style.font.isEmpty ? m.effective.why : "手动指定 · \(m.face)").lineLimit(2).minimumScaleFactor(0.84)
                Spacer()
                if let source=m.effective.source,let url=URL(string:source),url.scheme=="https" {
                    Link("查看参考 ↗",destination:url)
                }
            }.font(.callout).foregroundStyle(.secondary)
            Picker("歌词条",selection:Binding(get:{m.style.ribbon ?? ""},set:{m.style.ribbon = $0.isEmpty ? nil : $0})) {
                Text("自动 · "+RibbonStyle.resolve(m.track,Appearance(font:m.style.font,reference:m.style.reference)).rawValue).tag("")
                ForEach(RibbonStyle.allCases,id:\.self) { item in Text(item.rawValue).tag(item.rawValue) }
            }
            HStack {
                Button("导入宣发图…"){m.importType(image:true)}
                Button("导入字体…"){m.importType(image:false)}
                if m.importing { ProgressView().controlSize(.small) }
            }.disabled(m.importing)
            Divider()
            Toggle("自动查找专辑宣发图",isOn:Binding(get:{m.prefs.onlineArt ?? true},set:m.toggleArt)).toggleStyle(.switch)
            if !m.campaignStatus.isEmpty {Text(m.campaignStatus).font(.callout)}
            Text("用艺人和专辑名查找 Wikimedia 的 Logo、海报和巡演图，并用专辑名查询唱片商店。字形在本机比对，只缓存结果。")
                .font(.caption).foregroundStyle(.secondary).fixedSize(horizontal:false,vertical:true)
        }
    }
    var dimensions:some View {
        VStack(alignment:.leading,spacing:12) {
            Picker("字母",selection:$m.style.lettering) {
                Text("自动").tag(nil as LetterCase?)
                ForEach(LetterCase.allCases,id:\.self) { t in Text(t.rawValue).tag(Optional(t)) }
            }.pickerStyle(.segmented)
            HStack {
                ColorPicker("歌词颜色",selection:Binding(get:{ Color(hex:m.design.color) },set:{value in
                    guard let c=NSColor(value).usingColorSpace(.sRGB) else {return}
                    m.style.ink = Int(c.redComponent*255)*65536 + Int(c.greenComponent*255)*256 + Int(c.blueComponent*255)
                }),supportsOpacity:false)
                Spacer()
                Button("自动取色"){m.style.ink=nil}
            }
            if mode != .album {Text("选择「专辑字体」后，歌词条会跟随以上设置。").font(.caption)}
            HStack {
                Text("主窗字号")
                Slider(value:$m.style.size,in:0.7...1.35,step:0.05)
                Text("\(Int(round(m.style.size*100)))%").monospacedDigit().frame(width:42)
            }
            HStack {
                Text("歌词条字号")
                Slider(value:$m.prefs.floatSize,in:18...56,step:1,onEditingChanged:{ editing in if !editing {m.persist()} })
                Text("\(Int(m.prefs.floatSize))").monospacedDigit()
            }
            Button("歌词条大小与透明度…  ⌘6"){app.showBarControls()}
            Text("背景配色").fontWeight(.medium)
            HStack(spacing:9) {
                ForEach(0...Palette.choices.count,id:\.self){ n in
                    Button(action:{m.style.theme=n}) {
                        ZStack {
                            if n == 0 { Image(systemName:"wand.and.stars").frame(width:23,height:23) }
                            else { Circle().fill(Color(hex:Palette.choices[n-1].top)).frame(width:23,height:23) }
                        }.padding(3).overlay(Circle().stroke(.primary.opacity(m.style.theme==n ? 0.95 : 0.19),lineWidth:m.style.theme==n ? 2 : 1))
                    }.buttonStyle(.plain).help(n==0 ? "自动" : Palette.names[n-1])
                }
            }
        }
    }
}

struct FontPopup:NSViewRepresentable {
    @Binding var selected:String
    let automatic:String
    final class Handler:NSObject {
        var value:Binding<String>
        init(_ value:Binding<String>) { self.value=value }
        @objc func choose(_ sender:NSPopUpButton) {
            if let name=sender.selectedItem?.representedObject as? String {value.wrappedValue=name}
        }
    }
    func makeCoordinator() -> Handler { Handler($selected) }
    func makeNSView(context:Context) -> NSPopUpButton {
        let popup = NSPopUpButton(frame:.zero,pullsDown:false)
        popup.setContentCompressionResistancePriority(.defaultLow,for:.horizontal)
        popup.setContentHuggingPriority(.defaultLow,for:.horizontal)
        let menu = NSMenu()
        func add(_ title:String,_ name:String) {
            let item = NSMenuItem(title:title,action:nil,keyEquivalent:"")
            item.representedObject=name
            menu.addItem(item)
        }
        add("自动 · "+automatic,"")
        menu.addItem(.separator())
        let favorites = ["Baskerville-Italic","HelveticaNeue-Bold","ArialNarrow","Futura-Medium","Didot","STSongti-SC-Regular","STKaitiSC-Regular","PingFangSC-Semibold"]
        for name in favorites { add(name,name) }
        menu.addItem(.separator())
        for name in NSFontManager.shared.availableFonts.sorted() where !favorites.contains(name) { add(name,name) }
        popup.menu=menu
        popup.target=context.coordinator
        popup.action=#selector(Handler.choose(_:))
        return popup
    }
    func updateNSView(_ popup:NSPopUpButton,context:Context) {
        context.coordinator.value=$selected
        if popup.item(at:0)?.title != "自动 · "+automatic { popup.item(at:0)?.title="自动 · "+automatic }
        if popup.selectedItem?.representedObject as? String != selected {
            popup.selectItem(at:max(0,popup.indexOfItem(withRepresentedObject:selected)))
        }
    }
}

struct TypeGallery:View {
    @State private var sample=""
    @State private var query=""
    static let rows:[Track] = ([
        ("The Weeknd","Starboy"),("Ariana Grande","petal"),
        ("The Weeknd","After Hours"),("The Weeknd","Hurry Up Tomorrow"),
        ("The Weeknd","Dawn FM"),("Charli XCX","brat")
    ] + CollectionType.entries.map{($0.artist,$0.title)} + [
        ("Taylor Swift","folklore"),
        ("Taylor Swift","Midnights"),("Taylor Swift","evermore"),("ADÉLA","PRIMA")
    ]).map {Track(id:"preview",title:$0.1,artist:$0.0,album:$0.1,owner:$0.0,duration:1)}
    var body:some View {
        VStack(spacing:0) {
            HStack {
                Text("专辑字样").font(.system(size:23,weight:.bold))
                Text(String(Self.rows.count)).foregroundStyle(.secondary)
                TextField("搜索专辑或艺人",text:$query).textFieldStyle(.roundedBorder).frame(width:160)
                Spacer()
                TextField("输入一句话，比较不同专辑的排版",text:$sample)
                    .textFieldStyle(.roundedBorder).frame(width:290)
            }.padding(.vertical,18)
            let key=TypefaceLibrary.normalized(query)
            let results=Self.rows.filter {key.isEmpty || $0.albumID.contains(key) || $0.artistKey.contains(key)}
            if results.isEmpty { ContentUnavailableView("没有匹配的专辑",systemImage:"magnifyingglass") }
            ScrollView {
            LazyVStack(spacing:0) {
                ForEach(results,id:\.albumKey) { t in
                    Self.specimen(t, sample:sample)
                }
            }
            }.id(key)
        }
        .padding(.horizontal,28).padding(.bottom,14)
        .frame(minWidth:700,minHeight:540)
        .background(Color(hex:0x121215)).preferredColorScheme(.dark)
    }

    @ViewBuilder static func specimen(_ t:Track, sample:String) -> some View {
        let picked=Concepts.find(t) ?? .fallback
        let look=picked.treatment
        Divider()
        HStack(spacing:20) {
            VStack(alignment:.leading,spacing:5) {
                Text(t.album).font(.system(size:15,weight:.semibold)).lineLimit(2).help(t.album)
                Text(t.artist).font(.system(size:12)).foregroundStyle(.secondary)
                Text(RibbonStyle.resolve(t,Appearance()).face(picked.font)).font(.system(size:10,design:.monospaced)).foregroundStyle(.secondary).lineLimit(1)
            }.frame(width:205,alignment:.leading)
            StyledWords(value:sample.isEmpty ? t.album : String(sample.prefix(140)),mode:RibbonStyle.resolve(t,Appearance()),font:picked.font,treatment:look)
                .equatable().frame(maxWidth:.infinity,maxHeight:.infinity)
        }.frame(height:90).padding(.trailing,12).help(picked.why)
    }
}

struct AIControls:View {
    @ObservedObject var m:Player
    var body:some View {
        VStack(alignment:.leading,spacing:12) {
            Toggle("本机 AI 自动配字",isOn:Binding(get:{m.prefs.localAI ?? true},set:m.toggleAI)).toggleStyle(.switch)
            Text("优先保留专辑预设、可靠的标题匹配和手动选择。其他专辑由 Apple Intelligence 结合封面特征与专辑信息配字，结果保存在本机。")
                .font(.callout).foregroundStyle(.secondary).fixedSize(horizontal:false,vertical:true)
            Divider()
            if !AutoType.available {
                Text("请在支持的 Mac 上启用 Apple Intelligence，等待本机模型就绪。")
            } else {
                if let draft=m.suggestion {
                    StyledWords(value:m.track?.album ?? "Lyric Canvas",mode:.album,font:draft.font,treatment:draft.treatment)
                        .frame(height:62).padding(.horizontal,10).background(Color(hex:0x24222b),in:RoundedRectangle(cornerRadius:9))
                    Text(draft.why+" · "+draft.font).font(.callout)
                } else {
                    Text("当前 · "+m.face).lineLimit(1)
                    Text(m.style.font.isEmpty ? m.effective.why : "手动指定").font(.callout).foregroundStyle(.secondary)
                }
                if !m.aiStatus.isEmpty {Text(m.aiStatus).font(.callout).fixedSize(horizontal:false,vertical:true)}
                HStack {
                    if m.aiBusy {ProgressView().controlSize(.small)}
                    Button(m.suggestion==nil ? "为这张试排" : "换一个方案"){m.runAI(preview:true)}
                    if m.suggestion != nil {
                        Button("应用到这张专辑"){m.useSuggestion()}.buttonStyle(.borderedProminent)
                    }
                }.disabled(m.aiBusy)
            }
        }
    }
}

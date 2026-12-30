import SwiftUI

final class DragHost<Content:View>: NSHostingView<Content> {
    override var mouseDownCanMoveWindow: Bool { true }
}

@MainActor
final class App:NSObject, NSApplicationDelegate {
    let player = Player()
    lazy var phoneLink=PhoneLink(player)
    @objc func showPhone(){phoneLink.show()}
    var window: NSWindow!
    var gallery: NSWindow?
    var mini: NSPanel?
    var desk: NSPanel?
    var item: NSStatusItem!
    var floatItem: NSMenuItem!
    var deskItem: NSMenuItem!
    var displayItems:[NSMenuItem] = []
    var syncedItems:[NSMenuItem] = []
    var dragStart:NSPoint?
    var controls:NSPanel?
    @objc func showBarControls() {
        if controls == nil {
            let panel=NSPanel(contentRect:NSRect(x:0,y:0,width:368,height:225),styleMask:[.titled,.closable],backing:.buffered,defer:false)
            panel.title="歌词条大小与透明度"
            panel.isReleasedWhenClosed=false
            panel.hidesOnDeactivate=false
            panel.level = .floating
            panel.contentView=NSHostingView(rootView:BarControls(m:player,app:self))
            panel.center()
            controls=panel
        }
        NSApp.activate(ignoringOtherApps:true)
        controls?.makeKeyAndOrderFront(nil)
    }
    func adjustBar(scale:Double?=nil, opacity:Double?=nil) {
        if let scale { player.prefs.barScale=scale; resizeBars() }
        if let opacity { player.prefs.barOpacity=opacity }
        player.persist()
    }
    func barRect(_ screen:NSScreen) -> NSRect {
        let frame = screen.visibleFrame
        let scale=player.prefs.scale
        let width=frame.width*scale
        let height = scale*min(214,max(118,min(frame.width*0.139,frame.height*0.224)))
        let fraction = max(0,min(1,player.prefs.barY ?? 0))
        let x=frame.minX+(frame.width-width)*max(0,min(1,player.prefs.barX ?? 0.5))
        return NSRect(x:x,y:frame.maxY-height-(frame.height-height)*fraction,width:width,height:height)
    }
    func dragBar() {
        guard let panel = mini, let screen = panel.screen else {return}
        let frame = screen.visibleFrame
        let mouse = NSEvent.mouseLocation
        if dragStart == nil { dragStart=NSPoint(x:mouse.x-panel.frame.minX,y:mouse.y-panel.frame.minY) }
        guard let offset=dragStart else { return }
        let x=max(frame.minX,min(mouse.x-offset.x,frame.maxX-panel.frame.width))
        let y=max(frame.minY,min(mouse.y-offset.y,frame.maxY-panel.frame.height))
        panel.setFrameOrigin(NSPoint(x:x,y:y))
    }
    func endDrag() {
        dragStart = nil
        guard let panel = mini, let frame = panel.screen?.visibleFrame else { return }
        if frame.width-panel.frame.width > 1 {
            player.prefs.barX=max(0,min(1,(panel.frame.minX-frame.minX)/(frame.width-panel.frame.width)))
        }
        player.prefs.barY = max(0,min(1,(frame.maxY-panel.frame.maxY)/max(1,frame.height-panel.frame.height)))
        player.persist()
    }
    @objc func resetBar() {
        player.prefs.barX = nil
        player.prefs.barY = nil
        player.persist()
        resizeBars()
    }
    @objc func resizeBars() {
        for panel in [mini,desk].compactMap({$0}) {
            if let screen = panel.screen ?? window.screen ?? NSScreen.main {
                panel.setFrame(barRect(screen),display:true)
            }
        }
    }
    @objc func toggleMove() {
        if !player.floating {toggleFloat()}
        player.moving.toggle()
        mini?.ignoresMouseEvents = !player.moving
        for button in syncedItems {button.title = player.moving ? "锁定并穿透点击" : "移动歌词条"}
    }
    func applicationDidFinishLaunching(_ notification: Notification) {
        let root = CanvasView(m:player,app:self)
        let view = DragHost(rootView:root)
        let screen = NSScreen.main?.visibleFrame.size ?? CGSize(width:1280,height:800)
        let rect = NSRect(x:0,y:0,width:min(1120,screen.width*0.87),height:min(710,screen.height*0.87))
        window = NSWindow(contentRect:rect,styleMask:[.titled,.resizable,.closable,.miniaturizable,.fullSizeContentView],backing:.buffered,defer:false)
        window.title = "Lyric Canvas"
        window.titlebarAppearsTransparent = true
        window.titleVisibility = .hidden
        window.isMovableByWindowBackground = true
        window.isReleasedWhenClosed = false
        window.minSize = NSSize(width:820,height:540)
        window.collectionBehavior = [.fullScreenPrimary]
        view.sizingOptions = []
        window.contentView = view
        window.center()
        if CommandLine.arguments.contains("--preview") {
            player.demo()
            window.orderFront(nil)
            DispatchQueue.main.asyncAfter(deadline:.now()+0.6) {
                self.capture(view,name:"Main")
                self.player.demo(1)
                self.window.setContentSize(NSSize(width:820,height:540))
                DispatchQueue.main.asyncAfter(deadline:.now()+0.55) {
                    self.capture(view,name:"Small")
                    self.player.demo(2)
                    DispatchQueue.main.asyncAfter(deadline:.now()+0.55) {
                        self.capture(view,name:"Chinese")
                        NSApp.terminate(nil)
                    }
                }
            }
            return
        }
        menus()
        show()
        player.start(connectNow:CommandLine.arguments.contains("--connect"))
        if player.prefs.showRibbon ?? true {toggleFloat()}
        if CommandLine.arguments.contains("--bar-controls") {showBarControls()}
        if CommandLine.arguments.contains("--samples") {typeGallery()}
        NotificationCenter.default.addObserver(self,selector:#selector(resizeBars),name:NSApplication.didChangeScreenParametersNotification,object:nil)
    }
    func capture(_ view:NSView,name:String) {
        guard let bitmap = view.bitmapImageRepForCachingDisplay(in:view.bounds) else { return }
        view.cacheDisplay(in:view.bounds,to:bitmap)
        let url = Bundle.main.bundleURL.deletingLastPathComponent().appendingPathComponent("work/\(name).png")
        try? bitmap.representation(using:.png,properties:[:])?.write(to:url)
    }
    func menus() {
        let bar = NSMenu()
        let appMenu = NSMenu()
        bar.addItem(withTitle:"Lyric Canvas",action:nil,keyEquivalent:"").submenu = appMenu
        appMenu.addItem(withTitle:"隐藏 Lyric Canvas",action:#selector(NSApplication.hide(_:)),keyEquivalent:"h")
        appMenu.addItem(withTitle:"退出 Lyric Canvas",action:#selector(NSApplication.terminate(_:)),keyEquivalent:"q")
        let edit=NSMenu(title:"编辑")
        bar.addItem(withTitle:"编辑",action:nil,keyEquivalent:"").submenu=edit
        edit.addItem(withTitle:"剪切",action:#selector(NSText.cut(_:)),keyEquivalent:"x")
        edit.addItem(withTitle:"复制",action:#selector(NSText.copy(_:)),keyEquivalent:"c")
        edit.addItem(withTitle:"粘贴",action:#selector(NSText.paste(_:)),keyEquivalent:"v")
        edit.addItem(withTitle:"全选",action:#selector(NSText.selectAll(_:)),keyEquivalent:"a")
        let viewMenu = NSMenu(title:"显示")
        bar.addItem(withTitle:"显示",action:nil,keyEquivalent:"").submenu = viewMenu
        let status = NSMenu()
        for menu in [viewMenu,status] {
            menu.addItem(withTitle:"显示主窗口",action:#selector(show),keyEquivalent:"1").target = self
            let f = menu.addItem(withTitle:"顶部歌词条",action:#selector(toggleFloat),keyEquivalent:"2")
            let d = menu.addItem(withTitle:"桌面歌词",action:#selector(toggleDesktop),keyEquivalent:"3")
            f.target=self;d.target=self
            if menu === viewMenu {displayItems=[f,d]}
            if menu === status { floatItem=f; deskItem=d }
            menu.addItem(withTitle:"歌词条大小与透明度…",action:#selector(showBarControls),keyEquivalent:"6").target=self
            let move = menu.addItem(withTitle:"移动歌词条",action:#selector(toggleMove),keyEquivalent:"4")
            move.target=self
            syncedItems.append(move)
            menu.addItem(withTitle:"歌词条移到顶部",action:#selector(resetBar),keyEquivalent:"").target=self
            menu.addItem(.separator())
            menu.addItem(withTitle:"手机歌词屏…",action:#selector(showPhone),keyEquivalent:"").target=self
            menu.addItem(withTitle:"自动识别播放器",action:#selector(autoSource),keyEquivalent:"").target=self
            menu.addItem(withTitle:"连接 Apple Music",action:#selector(useMusic),keyEquivalent:"7").target=self
            menu.addItem(withTitle:"连接 Spotify",action:#selector(live),keyEquivalent:"l").target = self
            menu.addItem(withTitle:"专辑字样",action:#selector(typeGallery),keyEquivalent:"5").target=self
            menu.addItem(withTitle:"无声演示",action:#selector(preview),keyEquivalent:"d").target = self
            menu.addItem(withTitle:"打开数据目录",action:#selector(folder),keyEquivalent:"").target = self
        }
        viewMenu.addItem(withTitle:"切换全屏",action:#selector(NSWindow.toggleFullScreen(_:)),keyEquivalent:"f").keyEquivalentModifierMask = [.control,.command]
        viewMenu.addItem(withTitle:"关闭窗口",action:#selector(NSWindow.performClose(_:)),keyEquivalent:"w")
        viewMenu.addItem(withTitle:"最小化",action:#selector(NSWindow.performMiniaturize(_:)),keyEquivalent:"m")
        status.addItem(.separator())
        status.addItem(withTitle:"退出 Lyric Canvas",action:#selector(NSApplication.terminate(_:)),keyEquivalent:"q")
        item = NSStatusBar.system.statusItem(withLength:NSStatusItem.squareLength)
        item.button?.image = NSImage(systemSymbolName:"waveform",accessibilityDescription:"Lyric Canvas")
        item.menu = status
        NSApp.mainMenu = bar
    }
    @objc func typeGallery() {
        if gallery==nil {
            let screen=(window.screen ?? NSScreen.main!).visibleFrame
            let frame=NSRect(x:0,y:0,width:min(910,screen.width*0.9),height:min(806,screen.height*0.9))
            let panel=NSWindow(contentRect:frame,styleMask:[.titled,.resizable,.closable,.miniaturizable],backing:.buffered,defer:false)
            let host=NSHostingView(rootView:TypeGallery())
            host.sizingOptions=[]
            panel.contentView=host
            panel.title="Lyric Canvas · 专辑字样"
            panel.isReleasedWhenClosed=false
            panel.minSize=NSSize(width:730,height:580)
            panel.appearance=NSAppearance(named:.darkAqua)
            panel.center()
            gallery=panel
        }
        gallery?.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps:true)
    }
    @objc func folder() { NSWorkspace.shared.open(player.folder.root) }
    @objc func autoSource() {player.connect(.automatic);show()}
    @objc func live() { player.connect(.spotify); show() }
    @objc func useMusic() {player.connect(.music); show()}
    @objc func preview() { player.demo(save:true); if !player.floating { toggleFloat() }; show() }
    private func accommodateBar() {
        guard player.floating, let screen = window.screen, !window.styleMask.contains(.fullScreen),
              (player.prefs.barY ?? 0) < 0.01 else {return}
        let frame = screen.visibleFrame
        let high = barRect(screen).minY
        guard high-frame.minY >= window.minSize.height, window.frame.maxY > high else {return}
        var rect = window.frame
        rect.size.height = min(rect.height,high-frame.minY)
        rect.origin.y = high-rect.height
        window.setFrame(rect,display:true)
    }
    @objc func show() {
        if window.isMiniaturized {window.deminiaturize(nil)}
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps:true)
    }
    func applicationShouldHandleReopen(_ sender:NSApplication,hasVisibleWindows flag:Bool)->Bool { show();return true }
    func overlay(_ wallpaper:Bool) -> NSPanel {
        let rect = barRect(window.screen ?? NSScreen.main!)
        let panel = NSPanel(contentRect:rect,styleMask:[.nonactivatingPanel,.borderless],backing:.buffered,defer:false)
        panel.isOpaque=false; panel.backgroundColor = .clear; panel.hasShadow=false
        panel.hidesOnDeactivate=false; panel.isReleasedWhenClosed=false
        panel.isMovableByWindowBackground = false; panel.ignoresMouseEvents = true
        panel.collectionBehavior = [.canJoinAllSpaces,.fullScreenAuxiliary,.ignoresCycle,.stationary]
        panel.level = wallpaper ? NSWindow.Level(rawValue:Int(CGWindowLevelForKey(.desktopWindow))+1) : .floating
        let host = DragHost(rootView:OverlayView(m:player,app:self,wallpaper:wallpaper))
        host.sizingOptions = []
        panel.contentView = host
        return panel
    }
    @objc func toggleFloat() {
        if mini == nil { mini = overlay(false) }
        if player.moving {toggleMove()}
        if player.desktop {toggleDesktop()}
        player.floating.toggle()
        if player.prefs.showRibbon != player.floating {
            player.prefs.showRibbon = player.floating
            player.persist()
        }
        resizeBars()
        floatItem.state = player.floating ? .on : .off
        displayItems.first?.state = floatItem.state
        if player.floating { mini?.orderFrontRegardless(); accommodateBar() } else {mini?.orderOut(nil)}
    }
    @objc func toggleDesktop() {
        if desk == nil { desk = overlay(true) }
        if player.floating {toggleFloat()}
        player.desktop.toggle()
        resizeBars()
        deskItem.state = player.desktop ? .on : .off
        displayItems.last?.state = deskItem.state
        if player.desktop {desk?.orderFrontRegardless()} else {desk?.orderOut(nil)}
    }
}

if CommandLine.arguments.dropFirst().first == BrowserHost.origin {
    BrowserHost.run()
    exit(0)
}
MainActor.assumeIsolated {
let application = NSApplication.shared
TypefaceLibrary.bootstrap()
let delegate = App()
application.delegate = delegate
application.setActivationPolicy(.regular)
application.run()
}

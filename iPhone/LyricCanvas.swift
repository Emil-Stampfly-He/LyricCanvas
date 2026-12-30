import SwiftUI
import WebKit
import MediaPlayer

@main
struct LyricCanvasApp: App {
    var body: some Scene {
        WindowGroup {
            PhonePlayer().ignoresSafeArea().preferredColorScheme(.dark)
        }
    }
}

struct PhonePlayer: UIViewRepresentable {
    func makeCoordinator() -> Controller { Controller() }
    func makeUIView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.allowsInlineMediaPlayback = true
        config.userContentController.add(context.coordinator, name: "canvas")
        let view = WKWebView(frame: .zero, configuration: config)
        view.scrollView.contentInsetAdjustmentBehavior = .never
        view.navigationDelegate = context.coordinator
        view.uiDelegate = context.coordinator
        view.isOpaque = false
        view.backgroundColor = .black
        context.coordinator.web = view
        do {
            let html = try PhonePage.html(resources: Bundle.main.resourceURL!)
            view.loadHTMLString(html, baseURL: nil)
        } catch {
            view.loadHTMLString("<body style='color:white'>缺少歌词界面资源，请重新安装。</body>",baseURL:nil)
        }
        return view
    }
    func updateUIView(_ view: WKWebView, context: Context) {}
    static func dismantleUIView(_ view: WKWebView, coordinator: Controller) {
        coordinator.stop()
        view.configuration.userContentController.removeScriptMessageHandler(forName: "canvas")
    }
}

@MainActor final class Controller: NSObject, WKScriptMessageHandler, WKNavigationDelegate, WKUIDelegate {
    weak var web: WKWebView?
    private let finder = FinderService()
    private var music: MPMusicPlayerController?
    private var track: Track?
    private var timer: Timer?
    private var search: Task<Void,Never>?
    private var generation = 0
    private var artwork = ""

    func stop() {
        generation += 1
        timer?.invalidate()
        timer = nil
        search?.cancel()
        music = nil
        track = nil
        artwork = ""
    }
    func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction,
                 decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
        decisionHandler(navigationAction.request.url?.scheme == "about" ? .allow : .cancel)
    }
    func webView(_ webView: WKWebView, runJavaScriptConfirmPanelWithMessage message: String,
                 initiatedByFrame frame: WKFrameInfo, completionHandler: @escaping (Bool) -> Void) {
        guard let presenter=webView.window?.rootViewController, presenter.presentedViewController==nil else {
            completionHandler(false)
            return
        }
        let alert=UIAlertController(title:"联网找词",message:message,preferredStyle:.alert)
        alert.addAction(UIAlertAction(title:"取消",style:.cancel){ _ in completionHandler(false) })
        alert.addAction(UIAlertAction(title:"查找",style:.default){ _ in completionHandler(true) })
        presenter.present(alert,animated:true)
    }
    func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
        guard message.frameInfo.isMainFrame,let data = message.body as? [String:Any],
              let action = data["action"] as? String else {return}
        switch action {
        case "music":
            stop()
            let ticket = generation
            MPMediaLibrary.requestAuthorization { [weak self] status in
                Task { @MainActor in
                    guard let self,self.generation == ticket else {return}
                    guard status == .authorized else {
                        self.emit("musicState",["id":"denied","title":"需要媒体资料库权限","message":"请在设置中允许访问媒体与 Apple Music"])
                        return
                    }
                    self.music = MPMusicPlayerController.systemMusicPlayer
                    self.refresh()
                    self.timer = Timer.scheduledTimer(withTimeInterval:0.35,repeats:true) { [weak self] _ in
                        Task { @MainActor in self?.refresh() }
                    }
                }
            }
        case "local": stop()
        case "toggle":
            if music?.playbackState == .playing { music?.pause() } else { music?.play() }
        case "next": music?.skipToNextItem()
        case "previous": music?.skipToPreviousItem()
        case "lookup":
            guard let token=data["token"] as? Int, let current=track else {return}
            search?.cancel()
            search=Task {
                do {
                    let lines=try await finder.find(current)
                    guard !Task.isCancelled,track?.id==current.id else {return}
                    let rows:[[Any]]=lines.map{[$0.time,$0.text]}
                    emit("lyricsResult",["id":current.id,"token":token,"lines":rows,"message":"LRCLIB · 同步歌词"])
                } catch {
                    guard !Task.isCancelled else {return}
                    emit("lyricsResult",["id":current.id,"token":token,"lines":[],"message":"未找到同步歌词，请导入 LRC"])
                }
            }
        default: break
        }
    }
    private func emit(_ event:String,_ payload:[String:Any]) {
        web?.callAsyncJavaScript("window."+event+"(payload)",arguments:["payload":payload],
                                in:nil,in:.page,completionHandler:nil)
    }
    private func refresh() {
        guard let music,UIApplication.shared.applicationState == .active else {return}
        guard let item=music.nowPlayingItem,let title=item.title else {
            track=nil
            emit("musicState",["id":"","title":"请在「音乐」播放一首歌","artist":"","album":"","cover":"","message":"等待播放"])
            return
        }
        let artist=item.artist ?? "",album=item.albumTitle ?? ""
        let id="music:track:\(item.persistentID):\(artist):\(title):\(album)"
        let changed=track?.id != id
        if changed {
            search?.cancel()
            track=Track(id:id,title:title,artist:artist,album:album,owner:item.albumArtist ?? "",duration:item.playbackDuration)
            let bytes=item.artwork?.image(at:CGSize(width:360,height:360))?.jpegData(compressionQuality:0.82)
            artwork=bytes.map{"data:image/jpeg;base64,"+$0.base64EncodedString()} ?? ""
        }
        let seconds=music.currentPlaybackTime
        var state:[String:Any]=["id":id,"title":title,"artist":artist,"album":album,
                              "position":seconds.isFinite ? max(0,seconds):0,"duration":item.playbackDuration,
                              "playing":music.playbackState == .playing]
        if changed {state["cover"]=artwork}
        emit("musicState",state)
    }
}

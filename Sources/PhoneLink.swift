import SwiftUI
import Network
import CoreImage.CIFilterBuiltins

@MainActor final class PhoneLink: NSObject, NSWindowDelegate {
    private let player:Player
    private var server:NWListener?
    private var panel:NSPanel?
    private var secret=""
    private var page=Data()
    private var artID=""
    private var picture:Data?
    private var clients=[ObjectIdentifier:NWConnection]()
    init(_ player:Player) {self.player=player}

    static func address()->String? {
        var list:UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&list)==0,let first=list else {return nil}
        defer {freeifaddrs(first)}
        var results=[(String,String)]()
        for ptr in sequence(first:first,next:{$0.pointee.ifa_next}) {
            let a=ptr.pointee
            guard let sa=a.ifa_addr,sa.pointee.sa_family==AF_INET else {continue}
            let name=String(cString:a.ifa_name)
            guard name.hasPrefix("en") else {continue}
            var buf=[CChar](repeating:0,count:Int(NI_MAXHOST))
            if getnameinfo(sa,socklen_t(sa.pointee.sa_len),&buf,socklen_t(buf.count),nil,0,NI_NUMERICHOST)==0 {
                let ip=String(cString:buf)
                if ip.hasPrefix("10.") || ip.hasPrefix("192.168.") || (ip.hasPrefix("172.") && (16...31).contains(Int(ip.split(separator:".")[1]) ?? 0)) {results.append((name,ip))}
            }
        }
        return results.sorted{$0.0<$1.0}.first?.1
    }
    func show() {
        guard let ip=Self.address() else {warn("请先连接与手机相同的家庭 Wi-Fi。");return}
        start(ip:ip) { [weak self] link in self?.present(link) }
    }
    func start(ip:String,ready:@escaping (String)->Void) {
        if let panel {panel.makeKeyAndOrderFront(nil);NSApp.activate(ignoringOtherApps:true);return}
        guard server==nil else {return}
        do {
            guard let base=Bundle.main.resourceURL else {throw CocoaError(.fileNoSuchFile)}
            page=Data(try PhonePage.html(resources:base).utf8)
            let params=NWParameters.tcp
            params.requiredLocalEndpoint = .hostPort(host:NWEndpoint.Host(ip),port:.any)
            let listener=try NWListener(using:params)
            server=listener
            secret=UUID().uuidString
            listener.stateUpdateHandler={ [weak self,weak listener] state in
                Task { @MainActor in
                    guard let self,let listener,self.server === listener else {return}
                    switch state {
                    case .ready:
                        if let port=listener.port {ready("http://\(ip):\(port.rawValue)/\(self.secret)/")}
                    case .failed: self.stop();self.warn("连接失败，请检查本地网络权限。")
                    default: break
                    }
                }
            }
            listener.newConnectionHandler={ [weak self,weak listener] c in
                Task { @MainActor in
                    guard let self,let listener,self.server === listener,self.clients.count<12 else {c.cancel();return}
                    self.clients[ObjectIdentifier(c)]=c
                    c.start(queue:.main)
                    self.read(c,Data())
                    DispatchQueue.main.asyncAfter(deadline:.now()+12) {[weak self,weak c] in if let c {self?.finish(c)}}
                }
            }
            listener.start(queue:.main)
        } catch {stop();warn(error.localizedDescription)}
    }
    private func warn(_ text:String) {
        let alert=NSAlert();alert.messageText=text;alert.runModal()
    }
    private func present(_ link:String) {
        let filter=CIFilter.qrCodeGenerator()
        filter.message=Data(link.utf8)
        guard let code=filter.outputImage?.transformed(by:CGAffineTransform(scaleX:8,y:8)),
              let image=CIContext().createCGImage(code,from:code.extent) else {stop();return}
        let panel=NSPanel(contentRect:NSRect(x:0,y:0,width:354,height:432),styleMask:[.titled,.closable],backing:.buffered,defer:false)
        panel.title="手机歌词屏";panel.isReleasedWhenClosed=false;panel.hidesOnDeactivate=false;panel.delegate=self
        panel.contentView=NSHostingView(rootView:VStack(spacing:14){
            Text("用 iPhone 相机扫码").font(.title2.bold())
            Image(decorative:image,scale:1).interpolation(.none).resizable().frame(width:206,height:206).padding(22).background(.white).cornerRadius(14)
            Text("只在可信的同一 Wi-Fi 下使用。连接未加密，持有链接的人可以查看歌词和封面、控制播放。关闭此窗口即断开。").font(.callout).foregroundStyle(.secondary).frame(width:292)
            Button("复制本次连接地址"){NSPasteboard.general.clearContents();NSPasteboard.general.setString(link,forType:.string)}
        }.frame(width:354,height:432))
        self.panel=panel;panel.center();panel.makeKeyAndOrderFront(nil);NSApp.activate(ignoringOtherApps:true)
    }
    func windowWillClose(_ notification:Notification) {stop()}
    func stop() {
        panel=nil;server?.cancel();server=nil;secret="";page=Data();picture=nil;artID=""
        for c in clients.values {c.cancel()};clients.removeAll()
    }
    private func finish(_ c:NWConnection){clients.removeValue(forKey:ObjectIdentifier(c));c.cancel()}
    private func read(_ c:NWConnection,_ previous:Data) {
        c.receive(minimumIncompleteLength:1,maximumLength:8192) { [weak self] data,_,end,error in
            Task { @MainActor in
                guard let self,self.clients[ObjectIdentifier(c)] != nil else {return}
                guard let data,error==nil,previous.count+data.count<=16384 else {self.finish(c);return}
                let bytes=previous+data
                guard let boundary=bytes.range(of:Data([13,10,13,10])) else {
                    if end {self.finish(c)} else {self.read(c,bytes)}
                    return
                }
                let header=String(decoding:bytes[..<boundary.lowerBound],as:UTF8.self)
                let result=self.response(header)
                let (type,body)=result ?? ("text/plain",Data())
                let status=result==nil ? "404 Not Found":"200 OK"
                let head="HTTP/1.1 \(status)\r\nContent-Type: \(type)\r\nContent-Length: \(body.count)\r\nConnection: close\r\nCache-Control: no-store\r\nX-Frame-Options: DENY\r\nReferrer-Policy: no-referrer\r\nX-Content-Type-Options: nosniff\r\n\r\n"
                c.send(content:Data(head.utf8)+body,completion:.contentProcessed{ [weak self] _ in
                    Task { @MainActor in self?.finish(c) }
                })
            }
        }
    }
    private func response(_ header:String)->(String,Data)? {
        let parts=header.components(separatedBy:"\r\n")
        let line=parts[0].split(separator:" ")
        let prefix="/"+secret+"/"
        guard !secret.isEmpty,line.count==3,line[1].hasPrefix(prefix) else {return nil}
        let path=String(line[1].dropFirst(prefix.count))
        if line[0]=="POST",parts.contains(where:{$0.lowercased()=="x-lyric-canvas: control"}) {
            switch path {
            case "toggle":player.toggle()
            case "next":player.skip(1)
            case "previous":player.skip(-1)
            default:return nil
            }
            return ("text/plain",Data())
        }
        guard line[0]=="GET" else {return nil}
        if path.isEmpty {return ("text/html; charset=utf-8",page)}
        if path=="cover/"+artID,let picture {return ("image/jpeg",picture)}
        guard path=="state" else {return nil}
        let id=player.track?.key ?? ""
        if id != artID || (picture==nil && player.art != nil) {
            artID=id;picture=nil
            if let art=player.art {
                let small=NSImage(size:NSSize(width:320,height:320))
                small.lockFocus();art.draw(in:NSRect(x:0,y:0,width:320,height:320));small.unlockFocus()
                picture=small.tiffRepresentation.flatMap{NSBitmapImageRep(data:$0)?.representation(using:.jpeg,properties:[.compressionFactor:0.8])}
            }
        }
        let i=player.index
        func lyric(_ n:Int)->String {player.lines.indices.contains(n) ? player.lines[n].text:""}
        let state:[String:Any]=["title":player.track?.title ?? "等待播放","artist":player.track?.artist ?? "",
            "album":player.track?.album ?? "","duration":player.track?.duration ?? 0,"position":player.position,
            "playing":player.playing,"line":player.design.format(player.current),"before":lyric(i-1),"after":lyric(i+1),
            "color":String(format:"#%06x",player.design.color),"font":player.face,"cover":picture==nil ? "":"cover/"+id]
        guard let data=try? JSONSerialization.data(withJSONObject:state) else {return nil}
        return ("application/json",data)
    }
}

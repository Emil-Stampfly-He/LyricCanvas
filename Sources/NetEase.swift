import AppKit
import ApplicationServices

// Only inspect NetEase's compact player or the playback strip at the bottom
// of its main window. Never use unrelated labels from playlists as metadata.
final class CloudClient {
    private let queue=DispatchQueue(label:"local.lyric.netease")
    private var controls=[String:AXUIElement]()
    private var slider:AXUIElement?
    private var fullScale=0.0
    private var duration=0.0
    private func attr<T>(_ node:AXUIElement,_ key:String)->T? {
        var value:CFTypeRef?
        guard AXUIElementCopyAttributeValue(node,key as CFString,&value) == .success else {return nil}
        return value as? T
    }
    private func rect(_ node:AXUIElement)->CGRect? {
        guard let p:AXValue=attr(node,kAXPositionAttribute),let s:AXValue=attr(node,kAXSizeAttribute) else {return nil}
        var point=CGPoint.zero,size=CGSize.zero
        guard AXValueGetValue(p,.cgPoint,&point),AXValueGetValue(s,.cgSize,&size) else {return nil}
        return CGRect(origin:point,size:size)
    }
    static func time(_ text:String)->Double? {
        let parts=text.split(separator:":")
        guard parts.count==2,let minutes=Int(parts[0]),let seconds=Int(parts[1]),minutes>=0,(0..<60).contains(seconds) else {return nil}
        return Double(minutes*60+seconds)
    }
    func read(_ completion:@escaping(Result<Reading,PlayerFailure>)->Void) {
        guard let app=NSRunningApplication.runningApplications(withBundleIdentifier:PlaybackSource.netease.bundleID).first else {completion(.failure(.closed));return}
        guard AXIsProcessTrusted() else {completion(.failure(.permission));return}
        let pid=app.processIdentifier
        queue.async {
            let result=self.inspect(pid)
            DispatchQueue.main.async {completion(result)}
        }
    }
    private func inspect(_ pid:pid_t)->Result<Reading,PlayerFailure> {
        let app=AXUIElementCreateApplication(pid)
        AXUIElementSetMessagingTimeout(app,0.2)
        let windows:[AXUIElement]=attr(app,kAXWindowsAttribute) ?? []
        for window in windows.prefix(4) {
            guard let frame=rect(window) else {continue}
            let compact=frame.width<620 && frame.height<260
            var texts=[String](),times=[Double](),active:Bool?,budget=180
            controls.removeAll();slider=nil
            func visit(_ item:AXUIElement,_ depth:Int) {
                guard depth<11,budget>0 else {return}
                budget-=1
                guard let role:String=attr(item,kAXRoleAttribute),
                      !["AXList","AXTable","AXOutline","AXTextField","AXScrollArea"].contains(role) else {return}
                let bounds=rect(item)
                if !compact,let bounds,bounds.maxY<frame.maxY-105 {return}
                let label:String=attr(item,kAXDescriptionAttribute) ?? ""
                let title:String=attr(item,kAXTitleAttribute) ?? ""
                let name=label.isEmpty ? title:label
                if role=="AXButton" {
                    if name.hasPrefix("暂停") || name.hasPrefix("Pause") {active=true;controls["playpause"]=item}
                    if name=="播放" || name=="Play" || name.hasPrefix("播放(") {active=false;controls["playpause"]=item}
                    if name.hasPrefix("上一首") || name=="Previous" {controls["previous track"]=item}
                    if name.hasPrefix("下一首") || name=="Next" {controls["next track"]=item}
                }
                if role=="AXSlider",!name.contains("音量"),let max:NSNumber=attr(item,kAXMaxValueAttribute),
                   (name.contains("进度") || (bounds?.width ?? 0)>220) {
                    slider=item;fullScale=max.doubleValue
                }
                if role=="AXStaticText" || role=="AXLink" {
                    let raw:String=attr(item,kAXValueAttribute) ?? name
                    let value=raw.trimmingCharacters(in:.whitespacesAndNewlines)
                    let stamps=value.components(separatedBy:"/").compactMap{Self.time($0.trimmingCharacters(in:.whitespaces))}
                    if !stamps.isEmpty {times+=stamps}
                    else if !value.isEmpty,value.count<=200,!texts.contains(value),!["标准","极高","无损","歌词","词","倍速","音质","播放列表"].contains(value),
                            compact || (bounds?.minX ?? frame.maxX)<frame.minX+frame.width*0.36 {texts.append(value)}
                }
                let children:[AXUIElement]=attr(item,kAXChildrenAttribute) ?? []
                for child in children where budget>0 {visit(child,depth+1)}
            }
            visit(window,0)
            if texts.count==1 {texts=texts[0].components(separatedBy:" - ")}
            guard let playing=active,texts.count>=2,times.count==2,times[1]>0,times[0]<=times[1] else {continue}
            duration=times[1]
            let t=Track(id:"netease:track:\(texts[0])\u{1f}\(texts[1])",title:texts[0],artist:texts[1],album:"",owner:"",duration:duration)
            return .success(Reading(track:t,playing:playing,position:times[0]))
        }
        return .failure(.script("未读到网易云播放栏，请切到迷你播放器或使用网页版"))
    }
    func send(_ command:String,done:@escaping(Bool)->Void) {
        queue.async {
            var ok=false
            if let button=self.controls[command] {ok=AXUIElementPerformAction(button,kAXPressAction as CFString) == .success}
            else if command.hasPrefix("set player position to "),let value=Double(command.split(separator:" ").last ?? ""),
                    let slider=self.slider,self.duration>0,self.fullScale>0 {
                ok=AXUIElementSetAttributeValue(slider,kAXValueAttribute as CFString,NSNumber(value:value/self.duration*self.fullScale)) == .success
            }
            DispatchQueue.main.async {done(ok)}
        }
    }
}

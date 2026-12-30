import SwiftUI
#if os(iOS)
import VisionKit
import Vision
import AVFoundation
#endif
struct PairingView: View {
    @ObservedObject var model: PlayerModel
    @Environment(\.dismiss) private var dismiss
    @State private var address = ""
    @State private var message = ""
    @State private var scanning = false
    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Label("让手机和 Mac 连接同一个可信 Wi-Fi。",systemImage:"wifi")
                    Label("在 Mac 版 Lyric Canvas 选择「显示 → 手机歌词屏」，保持二维码窗口打开。",systemImage:"desktopcomputer")
                }
                Section {
                    #if os(iOS)
                    Button {
                        Task {
                            guard await AVCaptureDevice.requestAccess(for:.video),
                                  DataScannerViewController.isSupported, DataScannerViewController.isAvailable else {
                                message = "无法使用相机，请粘贴连接地址，或检查相机权限。"
                                return
                            }
                            scanning = true
                        }
                    } label: {Label("扫描 Mac 上的二维码",systemImage:"qrcode.viewfinder")}
                    #endif
                    SecureField("或粘贴本次连接地址",text:$address)
                        .autocorrectionDisabled()
                        #if os(iOS)
                        .textInputAutocapitalization(.never)
                        #endif
                    Button("连接这台 Mac") {
                        if model.connect(address) {dismiss()}
                        else {message = model.error;model.error = ""}
                    }.disabled(address.isEmpty)
                    if !message.isEmpty {Text(message).foregroundStyle(.orange)}
                } footer: {
                    Text("局域网连接未经加密。请只扫描自己 Mac 上的二维码。关闭电脑上的二维码窗口即可停止分享。")
                }
            }.navigationTitle("连接 Mac")
            .toolbar {Button("取消"){dismiss()}}
            #if os(iOS)
            .fullScreenCover(isPresented:$scanning) {
                ZStack(alignment:.bottom) {
                    Scanner { result in
                        scanning = false
                        if let result,MacConnection(result) != nil {
                            address = result; message = "二维码已识别，请点「连接这台 Mac」。"
                        } else {message = "未识别到有效的歌词屏二维码，可粘贴地址连接。"}
                    }.ignoresSafeArea()
                    Button("取消扫描"){scanning = false}.buttonStyle(.borderedProminent).padding()
                }
            }
            #endif
        }
    }
}
#if os(iOS)
struct Scanner: UIViewControllerRepresentable {
    let finish: (String?) -> Void
    func makeCoordinator() -> Handler {Handler(finish)}
    func makeUIViewController(context:Context) -> DataScannerViewController {
        let scanner = DataScannerViewController(recognizedDataTypes:[.barcode(symbologies:[.qr])],recognizesMultipleItems:false)
        scanner.delegate = context.coordinator
        let handler = context.coordinator
        DispatchQueue.main.async {
            do {try scanner.startScanning()} catch {handler.complete(nil)}
        }
        return scanner
    }
    func updateUIViewController(_ scanner:DataScannerViewController,context:Context) {}
    static func dismantleUIViewController(_ scanner:DataScannerViewController,coordinator:Handler) {scanner.stopScanning()}
    @MainActor final class Handler:NSObject,DataScannerViewControllerDelegate {
        private var callback: ((String?) -> Void)?
        init(_ callback:@escaping (String?) -> Void){self.callback = callback}
        func complete(_ text:String?) {let done = callback; callback = nil;done?(text)}
        func dataScanner(_ dataScanner: DataScannerViewController, didAdd addedItems: [RecognizedItem], allItems: [RecognizedItem]) {
            for case .barcode(let code) in addedItems {
                dataScanner.stopScanning()
                complete(code.payloadStringValue)
                return
            }
        }
    }
}
#endif

import Foundation

enum PhonePage {
    static func html(resources:URL) throws -> String {
        let root=resources.appendingPathComponent("Phone")
        let fonts=resources.appendingPathComponent("Fonts")
        let css=try FileManager.default.contentsOfDirectory(at:fonts,includingPropertiesForKeys:nil)
            .filter{$0.pathExtension=="ttf"}.sorted{$0.path<$1.path}.map { url -> String in
                let name=url.deletingPathExtension().lastPathComponent
                let bytes=try Data(contentsOf:url).base64EncodedString()
                return "@font-face{font-family:'\(name)';src:url(data:font/ttf;base64,\(bytes))}"
            }.joined()
        let nested=root.appendingPathComponent("styles.json")
        let catalog=FileManager.default.fileExists(atPath:nested.path) ? nested : resources.appendingPathComponent("styles.json")
        let styles=try Data(contentsOf:catalog).base64EncodedString()
        return try String(contentsOf:root.appendingPathComponent("index.html"),encoding:.utf8)
          .replacingOccurrences(of:"/*FONTS*/",with:css).replacingOccurrences(of:"__STYLES__",with:styles)
    }
}

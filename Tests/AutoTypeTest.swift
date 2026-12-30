import AppKit
@main struct TestAI {
    static func main() async throws {
        TypefaceLibrary.bootstrap(URL(fileURLWithPath:"Resources/Fonts"))
        guard AutoType.available else {print("model unavailable");return}
        for i in [0,1] {
            let image=Matcher.decode(try Data(contentsOf:URL(fileURLWithPath:"work/Scene\(i).png")))!
            let t=Track.previews[i]
            let result=try await AutoType.generate(t,image:image,base:Matcher.provisional(t),avoid:nil)
            precondition(NSFont(name:result.font,size:26) != nil)
            print(AutoType.tags(image),result.font,result.why,result.treatment.color)
        }
    }
}

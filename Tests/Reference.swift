import AppKit
@main struct Reference {
    static func main() async throws {
        TypefaceLibrary.bootstrap(URL(fileURLWithPath:"Resources/Fonts"))
        for (a,b,file) in [("Ariana Grande","petal","fiu-post0.jpg"),("The Weeknd","After Hours","at0.jpg"),("The Weeknd","Starboy","star.png"),("The Weeknd","Hurry Up Tomorrow","promo1.jpg")] {
            let t=Track(id:"spotify:track:example",title:"",artist:a,album:b,owner:a,duration:160)
            if let data=try? Data(contentsOf:URL(fileURLWithPath:"work/reference/"+file)),let image=Matcher.decode(data) {
                let m=Matcher.analyze(image,t,strict:true)
                print("optical",b,m.font,m.score,String(m.treatment.color,radix:16))
            }
        }
        for (a,b) in [("Olivia Rodrigo","GUTS"),("The Weeknd","After Hours"),("Ariana Grande","petal"),("Taylor Swift","Midnights")] {
            let t=Track(id:"spotify:track:example",title:"",artist:a,album:b,owner:a,duration:160)
            let (found,ok)=await Campaign.lookup(t)
            print("online",b,ok,found?.font ?? "-", found?.score ?? 0,found?.source ?? "")
        }
    }
}

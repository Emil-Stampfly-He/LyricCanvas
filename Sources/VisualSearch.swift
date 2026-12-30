import AppKit

// Only accept thumbnails from Wikimedia, tied to the album AND the credited artist.
enum VisualSearch {
    struct Page:Decodable {
        let key:String, title:String, excerpt:String
        struct Thumb:Decodable {let url:String}
        let thumbnail:Thumb?
    }
    struct Search:Decodable {let pages:[Page]}
    struct Summary:Decodable {
        struct Original:Decodable {let source:String}
        let originalimage:Original?
    }
    struct Item {
        let image:URL, source:URL, label:String
        let logo:Bool
    }
    static func trusted(_ raw:String)->URL? {
        guard let url=URL(string:raw.hasPrefix("//") ? "https:"+raw : raw),
              url.scheme=="https",url.user==nil,url.password==nil,url.port==nil,
              ["thumb.wikimedia.org","upload.wikimedia.org"].contains(url.host ?? ""),
              url.path.hasPrefix("/wikipedia/"),["png","jpg","jpeg","webp"].contains(url.pathExtension.lowercased()) else {return nil}
        var parts=URLComponents(url:url,resolvingAgainstBaseURL:false)
        parts?.query=nil
        return parts?.url
    }
    static func related(_ page:Page,_ t:Track)->Bool {
        let title=TypefaceLibrary.normalized(page.title)
        if t.albumID.count<=4 {
            let words=page.title.components(separatedBy:CharacterSet.alphanumerics.inverted).map(TypefaceLibrary.normalized)
            guard words.contains(t.albumID) else {return false}
        }
        let context=title+TypefaceLibrary.normalized(page.excerpt.replacingOccurrences(of:"<[^>]+>",with:"",options:.regularExpression))
        guard t.albumID.count>=2,t.artistKey.count>=2,title.contains(t.albumID),context.contains(t.artistKey) else {return false}
        return !["fanart","parody","tribute","bootleg"].contains(where:title.contains)
    }
    static func search(_ t:Track,kind:String, broad:Bool=false) async -> [Item] {
        let tour=kind=="tour"
        let host=tour ? "en.wikipedia.org" : "commons.wikimedia.org"
        var query=URLComponents(string:"https://"+host+"/w/rest.php/v1/search/page")!
        query.queryItems=[URLQueryItem(name:"q",value:t.creditedArtist+" "+(broad ? t.releaseTitle.capitalized : t.releaseTitle+" "+kind))]
        query.percentEncodedQuery=query.percentEncodedQuery?.replacingOccurrences(of:"+",with:"%2B")
        guard let url=query.url,let data=try? await Campaign.get(url,limit:900_000,image:false),
              let search=try? JSONDecoder().decode(Search.self,from:data) else {return []}
        var items=[Item]()
        for page in search.pages.filter({related($0,t)}).prefix(4) {
            if Task.isCancelled {break}
            let title=page.title.lowercased()
            let path=page.key.addingPercentEncoding(withAllowedCharacters:.alphanumerics.union(CharacterSet(charactersIn:"_-:()."))) ?? ""
            guard !path.isEmpty,let source=URL(string:"https://"+host+"/wiki/"+path) else {continue}
            if tour {
                guard title.contains("tour"),let url=URL(string:"https://en.wikipedia.org/api/rest_v1/page/summary/"+path),
                      let bytes=try? await Campaign.get(url,limit:300_000,image:false),
                      let summary=try? JSONDecoder().decode(Summary.self,from:bytes),
                      let raw=summary.originalimage?.source,let image=trusted(raw),
                      TypefaceLibrary.normalized(image.lastPathComponent).contains(t.albumID) else {continue}
                return [Item(image:image,source:source,label:"巡演视觉",logo:false)]
            }
            guard page.key.hasPrefix("File:"),let thumb=page.thumbnail?.url,
                  let image=trusted(thumb.replacingOccurrences(of:"/[0-9]+px-",with:"/960px-",options:.regularExpression)) else {continue}
            let logo=["logo","wordmark","logotipo","lettering"].contains(where:title.contains)
            guard logo || ["poster","tour","lithograph","affiche","vinyl","packaging","booklet"].contains(where:title.contains) else {continue}
            items.append(Item(image:image,source:source,label:logo ? "专辑 Logo" : "宣传海报",logo:logo))
            if items.count==2 {break}
        }
        return items
    }
    static func lookup(_ t:Track) async -> Match? {
        guard !t.creditedArtist.isEmpty,t.creditedArtist.count<100 else {return nil}
        var logos=await search(t,kind:"logo")
        if logos.isEmpty { logos=await search(t,kind:"logo",broad:true) }
        var winner:Match?
        var seen=Set<URL>()
        for kind in ["logo","poster","tour"] {
          if Task.isCancelled {return nil}
          let group=kind=="logo" ? logos : await search(t,kind:kind)
          for item in group {
            if Task.isCancelled || seen.count>=4 {break}
            guard seen.insert(item.image).inserted else {continue}
            var data=try? await Campaign.get(item.image,limit:7_000_000,image:true)
            if data==nil, item.image.host=="thumb.wikimedia.org",
               let backup=trusted(item.image.absoluteString.replacingOccurrences(of:"thumb.wikimedia.org",with:"upload.wikimedia.org")) {
                data=try? await Campaign.get(backup,limit:7_000_000,image:true)
            }
            guard let data,let image=Matcher.decode(data) else {continue}
            var result=Matcher.analyze(image,t,strict:true)
            if item.logo,let fitted=logoMatch(image,t) {result=fitted}
            guard result.score>max(0.24,winner?.score ?? 0) else {continue}
            result.why=item.label+" · 字形近似"
            result.source=item.source.absoluteString
            winner=result
            if item.logo && result.score>0.53 {return result}
          }
        }
        return winner
    }

    // Segment transparent stacked wordmarks. Compare every row against the same
    // typeface, keeping the title's original accents and capitalization.
    static func logoMatch(_ image:CGImage,_ t:Track)->Match? {
        let w=image.width,h=image.height
        guard w>60,h>20,w<=1024,h<=1024,t.releaseTitle.count<=52,
              let ctx=CGContext(data:nil,width:w,height:h,bitsPerComponent:8,bytesPerRow:w*4,
                                space:CGColorSpace(name:CGColorSpace.sRGB)!,bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue),
              let bytes=ctx.data?.assumingMemoryBound(to:UInt8.self) else {return nil}
        ctx.draw(image,in:CGRect(x:0,y:0,width:w,height:h))
        var spans=[ClosedRange<Int>](),hist=[Int:Int](),count=0
        for y in 0..<h {
            var n=0
            for x in 0..<w {
                let i=(w*y+x)*4
                guard bytes[i+3]>190 else {continue}
                n+=1;count+=1
                if bytes[i+3]==255 && x%3==0 {
                    let color=Int(bytes[i])*65536+Int(bytes[i+1])*256+Int(bytes[i+2])
                    hist[color,default:0]+=1
                }
            }
            guard n>=max(2,w/100) else {continue}
            if let last=spans.last,y-last.upperBound<=max(1,h/250) {spans[spans.count-1]=last.lowerBound...y}
            else {spans.append(y...y)}
        }
        let words=t.releaseTitle.split(whereSeparator:{$0.isWhitespace}).map(String.init)
        guard count>w*h/20,count<w*h*4/5,let ink=hist.max(by:{$0.value<$1.value})?.key else {return nil}
        let tallest=spans.map{$0.count}.max() ?? 0
        spans=spans.filter{$0.count>tallest/3}
        let lines=spans.count==1 ? [t.releaseTitle] : words
        guard lines.count==spans.count,lines.count<=7 else {return nil}
        for i in 0..<(w*h) {
            let a=bytes[i*4+3]
            for c in 0..<3 {bytes[i*4+c]=a}
            bytes[i*4+3]=255
        }
        guard let mask=ctx.makeImage() else {return nil}
        var crops=[(CGImage,String)]()
        for (span,text) in zip(spans,lines) {
            var left=w,right=0
            for y in span {
                for x in 0..<w where bytes[(w*y+x)*4]>128 {left=min(left,x);right=max(right,x)}
            }
            guard right>left,let crop=mask.cropping(to:CGRect(x:left,y:span.lowerBound,width:right-left+1,height:span.count)) else {return nil}
            crops.append((crop,text))
        }
        var best=0.0,face="",stretch=1.0
        for name in Matcher.candidates {
            if Task.isCancelled {return nil}
            let hits=crops.compactMap{Matcher.compare($0.0,text:$0.1,only:name)}
            guard hits.count==lines.count else {continue}
            let score=hits.map{$0.1}.reduce(0,+)/Double(lines.count)
            if score>best {best=score;face=name;stretch=hits.map{$0.3}.reduce(0,+)/Double(lines.count)}
        }
        guard best>0.31 else {return nil}
        let look=Treatment(color:ink,edge:Treatment.contrast(ink),casing:LetterCase.detect(t.releaseTitle),width:stretch,weight:3.4,kern:-0.024)
        return Match(font:face,why:"专辑 Logo",palette:Palette.choices[6],treatment:look,score:best*1.35)
    }
}

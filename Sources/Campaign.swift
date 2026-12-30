import AppKit

// Search public campaign art and physical editions. No storefront login, cookies, ad links or audio.
enum Campaign {
    static let artists = [
        "theweeknd":"shop.theweeknd.com", "arianagrande":"shop.arianagrande.com",
        "oliviarodrigo":"store.oliviarodrigo.com","taylorswift":"store.taylorswift.com",
        "billieeilish":"store.billieeilish.com","sabrinacarpenter":"store.sabrinacarpenter.com",
        "ladygaga":"shop.ladygaga.com","lanadelrey":"store.lanadelrey.com",
        "postmalone":"shop.postmalone.com","gracieabrams":"shop.gracieabrams.com"
    ]
    static let general = ["shop.umusic.ca","store.warnermusic.ca","www.turntablelab.com"]
    struct Products: Decodable {
        struct Resources:Decodable {struct Results:Decodable {let products:[Product]};let results:Results}
        let resources:Resources
    }
    struct Product:Decodable {
        let title:String
        let image:String?
        let vendor:String?
        let url:String
    }
    struct Candidate {
        let image:URL
        let source:URL
        let rank:Int
    }
    static func candidates(_ data:Data,host:String,t:Track)->[Candidate] {
        guard let items = try? JSONDecoder().decode(Products.self,from:data).resources.results.products else {return []}
        let dedicated = artists[t.artistKey] == host
        guard dedicated || general.contains(host) else {return []}
        return items.compactMap { product -> Candidate? in
            let title = TypefaceLibrary.normalized(product.title)
            let artist = TypefaceLibrary.normalized(product.vendor ?? "")
            guard !t.albumID.isEmpty, title.contains(t.albumID), !t.artistKey.isEmpty,
                  dedicated || artist == t.artistKey || title.hasPrefix(t.artistKey),
                  !["tribute","karaoke","unofficial","parody","originalscore","soundtrack"].contains(where:title.contains),
                  let image = product.image, var components=URLComponents(string:image), components.scheme == "https",
                  components.host == "cdn.shopify.com" || components.host == host,
                  product.url.hasPrefix("/products/"),let path=product.url.split(separator:"?").first,
                  let link=URL(string:"https://"+host+String(path)) else { return nil }
            var query=components.queryItems ?? []
            query.removeAll{$0.name=="width"}
            query.append(.init(name:"width",value:"900"))
            components.queryItems=query
            guard let url=components.url else {return nil}
            let priority = ["poster","lithograph","script","logo","print","tour","shirt","hoodie","crewneck","sweatshirt","book","jacket","cassette","vinyl","cd"]
            let rank=priority.firstIndex(where:title.contains) ?? 14
            return Candidate(image:url,source:link,rank:rank)
        }.sorted{$0.rank < $1.rank}
    }
    static func products(host:String, t:Track) async throws -> [Candidate] {
        guard general.contains(host) || artists[t.artistKey]==host else {return []}
        var c=URLComponents(string:"https://"+host+"/search/suggest.json")!
        c.queryItems=[URLQueryItem(name:"q",value:t.releaseTitle),
                      URLQueryItem(name:"resources[type]",value:"product"),
                      URLQueryItem(name:"resources[limit]",value:"10")]
        c.percentEncodedQuery = c.percentEncodedQuery?.replacingOccurrences(of:"+",with:"%2B")
        let data=try await get(c.url!,limit:1_500_000,image:false)
        return candidates(data,host:host,t:t)
    }
    static func get(_ url:URL,limit:Int,image:Bool) async throws -> Data {
        try Task.checkCancellation()
        var r=URLRequest(url:url,cachePolicy:.reloadIgnoringLocalCacheData,timeoutInterval:7)
        r.setValue("LyricCanvas/1.8 (macOS album artwork)",forHTTPHeaderField:"User-Agent")
        let (data,response)=try await session.data(for:r)
        guard let http=response as? HTTPURLResponse,http.statusCode==200,
              response.url?.scheme=="https",data.count <= limit,
              !image || response.mimeType?.hasPrefix("image/")==true else {throw URLError(.badServerResponse)}
        return data
    }
    static func lookup(_ t:Track) async -> (Match?,Bool) {
        guard !t.isDemo, t.canMatchArt, !t.albumID.isEmpty, t.releaseTitle.count<=120 else {return (nil,false)}
        if let found=await VisualSearch.lookup(t) {return (found,true)}
        guard !Task.isCancelled else {return (nil,false)}
        var reached=false
        var winner:Match?
        var visited=Set<URL>()
        let specific=artists[t.artistKey].map{[$0]} ?? []
        for host in specific+general {
            if Task.isCancelled || visited.count>=4 {break}
            guard let options=try? await products(host:host,t:t) else {continue}
            reached=true
            for option in options.prefix(specific.contains(host) ? 3 : 2) {
                if Task.isCancelled || visited.count>=4 {break}
                guard visited.insert(option.image).inserted,
                      let data=try? await get(option.image,limit:7_000_000,image:true),
                      !Task.isCancelled, let image=Matcher.decode(data) else {continue}
                var result=Matcher.analyze(image,t,strict:true)
                if result.score > max(0.18,winner?.score ?? 0) {
                    result.why = (option.rank < 12 ? "宣发图" : "实体版包装") + " · 字形近似"
                    result.source=option.source.absoluteString
                    winner=result
                    if result.score>0.52 {return (winner,true)}
                }
            }
        }
        return (winner,reached)
    }
}

struct SavedDesign:Codable,Equatable {
    let font:String
    let treatment:Treatment
    let why:String
    let link:String?
    init(_ match:Match) {
        font=match.font; treatment=match.treatment; why=match.why; link=match.source
    }
    func match(_ palette:Palette)->Match {
        Match(font:font,why:why,palette:palette,treatment:treatment,source:link,score:1)
    }
}
struct ArtCache:Codable {
    var date:Date
    var result:SavedDesign?
    var version:Int? = 2
    var active:Bool {version==2 && Date().timeIntervalSince(date) < (result == nil ? 86400 : 2592000)}
}

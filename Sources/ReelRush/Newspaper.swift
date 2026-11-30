import SpriteKit

// MARK: - Crab pots & foraging

enum Shellfish {
    /// What a crab pot brings up in each kind of water (id, weight).
    static func table(_ h: Habitat) -> [(String, Double)] {
        switch h {
        case .northSea: return [("shell.snowcrab", 50), ("shell.lobster", 25), ("shell.shrimp", 25)]
        case .southSea: return [("shell.spiny", 40), ("shell.shrimp", 40), ("shell.bluecrab", 20)]
        case .midSea: return [("shell.lobster", 35), ("shell.bluecrab", 30), ("shell.mussel", 35)]
        case .tidePool: return [("shell.mussel", 50), ("shell.dungeness", 30), ("shell.shrimp", 20)]
        case .mangrove: return [("shell.bluecrab", 50), ("shell.shrimp", 30), ("shell.mussel", 20)]
        case .ocean, .lagoon, .atoll, .deepSea, .kelp, .trench:
            return [("shell.bluecrab", 40), ("shell.dungeness", 25), ("shell.shrimp", 20), ("shell.mussel", 10), ("shell.lobster", 5)]
        default: return [("shell.crayfish", 85), ("shell.mussel", 15)]
        }
    }

    static func roll(_ h: Habitat) -> String {
        let t = table(h)
        var r = Double.random(in: 0..<t.reduce(0) { $0 + $1.1 })
        for (id, w) in t { if r < w { return id }; r -= w }
        return t[0].0
    }
}

enum Forage {
    /// Seasonal finds on grass; beaches and the islands have their own.
    static func item(season: Season, onSand: Bool, island: String?, roll: Double) -> String {
        if island == "cay" { return roll < 0.5 ? "forage.coconut" : (roll < 0.8 ? "forage.cockle" : "forage.seaglass") }
        if island == "frost" { return roll < 0.6 ? "forage.cloudberry" : "forage.rosehip" }
        if onSand { return roll < 0.7 ? "forage.cockle" : "forage.seaglass" }
        let pool: [String]
        switch season {
        case .spring: pool = ["forage.morel", "forage.ramps", "forage.dandelion", "forage.fiddlehead"]
        case .summer: pool = ["forage.strawberry", "forage.elderflower", "forage.chanterelle", "forage.blackberry"]
        case .fall: pool = ["forage.chanterelle", "forage.blackberry", "forage.hazelnut", "forage.porcini"]
        case .winter: pool = ["forage.rosehip", "forage.velvetshank", "forage.rosehip", "forage.hazelnut"]
        }
        return pool[min(pool.count - 1, Int(roll * Double(pool.count)))]
    }
}

// MARK: - Calendar of festivals

/// Big days in the valley. The fair comes twice a year; the derby and ice fishing are festival contests.
enum Festival: String, CaseIterable {
    case springFair, derby, harvestFair, iceFishing

    var name: String {
        switch self {
        case .springFair: return "Spring Fair"
        case .derby: return "Midsummer Fishing Derby"
        case .harvestFair: return "Harvest Fair"
        case .iceFishing: return "Ice Fishing Festival"
        }
    }
    var season: Season { [.spring, .summer, .fall, .winter][Festival.allCases.firstIndex(of: self)!] }
    static let dayOfSeason = 10
    var isFair: Bool { self == .springFair || self == .harvestFair }
    var blurb: String {
        switch self {
        case .springFair, .harvestFair: return "GAMES, PRIZES AND A BEST-CATCH CONTEST IN THE TOWN SQUARE, 9 AM - 6 PM."
        case .derby: return "BIGGEST FISH AT PINECREST LAKE WINS. ENTER AT THE TOWN BOARD."
        case .iceFishing: return "MOST FISH THROUGH THE ICE AT GLACIER TARN WINS. ENTER AT THE TOWN BOARD."
        }
    }

    static func on(day: Int) -> Festival? {
        guard GameCalendar.dayOfSeason(day) == dayOfSeason else { return nil }
        return allCases.first { $0.season == GameCalendar.season(day) }
    }

    static func next(after day: Int) -> (Festival, Int) {
        for d in day...(day + 60) { if let f = on(day: d) { return (f, d) } }
        return (.springFair, day)
    }
}

// MARK: - The Valley Gazette

/// The morning paper from the mailbox: weather, what the town wants, fish prices, contests and festivals.
final class NewspaperScene: BaseScene {
    private var built = false

    override func sceneDidAppear() {
        guard !built else { return }
        built = true
        Game.shared.save.paperReadDay = Game.shared.save.day
        backgroundColor = PColor(0x2A1408).ns
        let s = Game.shared.save
        let paper = panelSprite(1180, 780, scale: 4)
        paper.position = CGPoint(x: 640, y: 400)
        addChild(paper)
        let mast = inkLabel("THE VALLEY GAZETTE", scale: 6)
        mast.position = CGPoint(x: 640, y: 728)
        addChild(mast)
        let date = inkLabel("\(GameCalendar.label(s.day).uppercased())  ·  YEAR \(GameCalendar.year(s.day))  ·  DELIVERED FRESH TO \(s.playerName)", scale: 2, color: PColor(0x7A5A3A))
        date.position = CGPoint(x: 640, y: 684)
        addChild(date)
        let rule = SKSpriteNode(color: PColor(0x5A3418).ns, size: CGSize(width: 1080, height: 4))
        rule.position = CGPoint(x: 640, y: 666)
        addChild(rule)

        // Left column: weather, events, town wants
        var y: CGFloat = 630
        func head(_ t: String, _ x: CGFloat) { let l = inkLabel(t, scale: 3, color: PColor(0x9A3A1A), align: .left); l.position = CGPoint(x: x, y: y); addChild(l); y -= 34 }
        func line(_ t: String, _ x: CGFloat, color: PColor = .ink) {
            for part in PixelFont.wrap(t, maxWidth: 260).split(separator: "\n") {
                let l = inkLabel(String(part), scale: 2, color: color, align: .left); l.position = CGPoint(x: x, y: y); addChild(l); y -= 24
            }
        }
        let lx: CGFloat = 110
        head("WEATHER", lx)
        line("TODAY: \(s.weather.name.uppercased()). " + weatherTip(s.weather), lx)
        y -= 14
        head("EVENTS", lx)
        if let f = Festival.on(day: s.day) { line("TODAY: \(f.name.uppercased())! " + f.blurb, lx, color: PColor(0x2E8A2A)) }
        if let c = Competition.on(day: s.day) { line("CONTEST TODAY: \(c.name.uppercased()) AT \(c.habitat.spotName.uppercased()) · ENTRY \(c.fee)G · 6 AM - 4 PM AT THE TOWN BOARD.", lx, color: PColor(0x2E8A2A)) }
        if let e = WorldEvent.on(day: s.day) { line(e.headline, lx, color: PColor(0x2A64C8)) }
        if Festival.on(day: s.day) == nil && Competition.on(day: s.day) == nil && WorldEvent.on(day: s.day) == nil { line("NOTHING ON TODAY.", lx, color: PColor(0x7A5A3A)) }
        let (nf, nd) = Festival.next(after: s.day + 1), (nc, ncd) = Competition.next(after: s.day + 1)
        line("COMING UP: \(nc.name.uppercased()) (\(GameCalendar.label(ncd).uppercased())), \(nf.name.uppercased()) (\(GameCalendar.label(nd).uppercased())).", lx, color: PColor(0x7A5A3A))
        y -= 14
        head("TOWN WANTS", lx)
        if s.requests.isEmpty { line("NOBODY NEEDS ANYTHING TODAY.", lx, color: PColor(0x7A5A3A)) }
        for r in s.requests.prefix(5) {
            let who = Villager.byID[r.npc]?.name.uppercased() ?? r.npc.uppercased()
            line("\(who): \(r.qty) \(r.itemName.uppercased()) BY \(GameCalendar.label(r.due).uppercased()) · PAYS \(r.reward)G", lx)
        }
        do {
            let sp = Market.fishOfDay(s.day)
            y -= 8
            line("BAIT & TACKLE FISH OF THE DAY: \(sp.name.uppercased()) - TRIPLE PRICE TODAY!", lx, color: PColor(0x2A64C8))
        }

        // Right column: the fish market
        y = 630
        let rx: CGFloat = 700
        let all = FishSpecies.all.filter { $0.habitat != .cavern }.map { ($0, Market.multiplier($0, day: s.day)) }.sorted { $0.1 > $1.1 }
        head("FISH IN HIGH DEMAND", rx)
        for (sp, m) in all.prefix(6) { marketRow(sp, m, rx, &y) }
        y -= 14
        head("NOBODY'S BUYING", rx)
        for (sp, m) in all.suffix(6).reversed() { marketRow(sp, m, rx, &y) }

        let help = inkLabel("SPACE / ESC: FOLD THE PAPER", scale: 2, color: PColor(0x9A6A3A))
        help.position = CGPoint(x: 640, y: 40)
        addChild(help)
    }

    private func marketRow(_ sp: FishSpecies, _ m: Double, _ x: CGFloat, _ y: inout CGFloat) {
        let icon = pixelSprite(FishPixel.texture(sp, length: 14), scale: 2)
        icon.position = CGPoint(x: x + 14, y: y)
        addChild(icon)
        let n = inkLabel(sp.name.uppercased(), scale: 2, color: sp.rarity.inkColor, align: .left)
        n.position = CGPoint(x: x + 40, y: y)
        addChild(n)
        let p = inkLabel("\(m >= 1 ? "+" : "")\(Int(((m - 1) * 100).rounded()))%  \(sp.habitat.spotName.uppercased())", scale: 1.5,
                         color: m >= 1 ? PColor(0x2E8A2A) : PColor(0xC8281A), align: .right)
        p.position = CGPoint(x: x + 470, y: y)
        addChild(p)
        y -= 30
    }

    private func weatherTip(_ w: Weather) -> String {
        switch w {
        case .sunny: return "FISH BITE AT DAWN AND DUSK - THEY HIDE FROM THE MIDDAY SUN."
        case .cloudy: return "A GOOD STEADY DAY FOR FISHING."
        case .rain: return "RARE FISH ARE MORE ACTIVE. SOME ONLY BITE IN THE RAIN!"
        case .storm: return "STAY SAFE! LEGENDARY FISH ARE SAID TO STIR IN STORMS."
        case .fog: return "FOGGY WATERS HIDE UNCOMMON AND RARE FISH."
        case .snow: return "BUNDLE UP. THE ICE ROD SHINES IN THE COLD."
        }
    }

    override func keyPressed(_ key: UInt16) {
        if key == Key.esc || key == Key.space || key == Key.ret || key == Key.enter { Game.shared.showMap() }
    }
}

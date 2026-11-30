import SpriteKit

/// Something to find on each far island.
enum IslandSpot: String, CaseIterable {
    case lighthouse   // Gull Rock: Keeper Mae shares legendary fish lore
    case cabin        // Frostholm Isle: the old whaler's cabin (warm stove, captain's journal)
    case treasure     // Turtle Cove: buried treasure, once a season
    case bottle       // Paradise Isle: a message in a bottle, about once a week

    /// Tile the feature stands on (made solid) and where you interact from.
    var tile: (Int, Int) {
        switch self {
        case .lighthouse: return (322, 99)
        case .cabin: return (321, 171)
        case .treasure: return (309, 29)
        case .bottle: return (222, 95)
        }
    }
    var solid: Bool { self == .lighthouse || self == .cabin }
}

enum IslandLore {
    /// Mae's tips: legendary fish that can bite this season, with when and where.
    static func keeperTips(day: Int) -> [String] {
        let season = GameCalendar.season(day)
        let fish = FishSpecies.all.filter { $0.rarity == .legendary && $0.seasons.contains(season) }
        var rng = SeededRNG(seed: UInt64(day * 31 + 7))
        let picks = fish.shuffled(using: &rng).prefix(2)
        guard !picks.isEmpty else { return ["NO LEGENDS STIR THIS SEASON. REST YOUR LINE."] }
        return picks.map { f in
            let when = ["DAWN/DUSK": "AT DAWN AND DUSK", "DAYTIME": "IN THE DAYTIME", "NIGHT": "AT NIGHT", "ALL DAY": "AT ANY HOUR"][f.feeding.label] ?? ""
            return "THE \(f.name.uppercased()) STIRS AT \(f.habitat.spotName.uppercased()) \(when)" + (f.rainOnly ? " - BUT ONLY IN THE RAIN." : ".")
                + (f.isShark ? " YOU'LL NEED A SALT-WATER ROD." : "")
        }
    }

    static let bottleNotes = [
        "\"TO WHOEVER FINDS THIS: THE KELP FOREST GLOWS ON SUMMER NIGHTS. - A SAILOR\"",
        "\"BURIED SOMETHING ON TURTLE COVE. LOOK FOR THE X. - CAPT. ROWE\"",
        "\"DEEP BAIT FOR BOTTOM FEEDERS, SHALLOW FOR THE SURFACE CRUISERS. - OLD PETE\"",
        "\"THE GREENLAND SHARK IS OLDER THAN THE TOWN ITSELF.\"",
        "\"IF YOU'RE READING THIS, YOU'RE A LONG WAY FROM HOME. KEEP FISHING!\"",
    ]

    static func treasure(_ day: Int) -> (String, Int)? {
        var rng = SeededRNG(seed: UInt64(day * 13 + 5))
        switch Int.random(in: 0..<5, using: &rng) {
        case 0: return ("goldbar", 2)
        case 1: return ("diamond", 1)
        case 2: return ("emerald", 2)
        case 3: return ("ruby", 1)
        default: return nil  // a chest of coins
        }
    }
}

extension PropArt {
    static func lighthouse() -> SKTexture {
        Tex.get("lighthouse") {
            let b = PixelBuffer(24, 70)
            b.rect(2, 0, 20, 6, PColor(0x6E7480))
            for y in 6..<54 { let w = 14 - (y - 6) / 8; b.rect(12 - w / 2 - 1, y, w + 2, 1, ((y - 6) / 8) % 2 == 0 ? PColor(0xF0F0F0) : PColor(0xC83A3A)) }
            b.rect(9, 6, 6, 9, PColor(0x5A3418))
            b.rect(6, 54, 12, 3, PColor(0x3A3A44))
            b.rect(7, 57, 10, 8, PColor(0xFFE08A)); for x in [9, 12, 15] { b.rect(x, 57, 1, 8, PColor(0x3A3A44)) }
            b.triangle((5, 65), (12, 70), (19, 65), PColor(0xC83A3A))
            b.outline(PColor(0x2A1408))
            return b
        }
    }

    static func cabin() -> SKTexture {
        Tex.get("whalercabin") {
            let b = PixelBuffer(56, 44)
            b.rect(3, 0, 50, 22, PColor(0x6A4A2E)); for y in stride(from: 2, to: 22, by: 4) { b.rect(3, y, 50, 1, PColor(0x4A3220)) }
            b.rect(24, 0, 9, 15, PColor(0x3A2414)); b.set(31, 7, PColor(0xFFD23A))
            b.rect(8, 9, 9, 7, PColor(0xFFC86A)); b.rect(39, 9, 9, 7, PColor(0xFFC86A))
            for row in 0..<20 { let inset = row * 9 / 20; b.rect(inset, 22 + row, 56 - inset * 2, 1, row % 4 == 3 ? PColor(0xC8D4DE) : PColor(0xF4F8FC)) }
            b.rect(42, 30, 5, 10, PColor(0x5A5A64))
            b.outline(PColor(0x2A1408))
            return b
        }
    }

    static func xMark(dug: Bool) -> SKTexture {
        Tex.get("xmark|\(dug)") {
            let b = PixelBuffer(16, 12)
            if dug { b.ellipse(8, 6, 6, 4, PColor(0xB8985A)); b.ellipse(8, 6, 4, 2.5, PColor(0x8A6A3A)) }
            else { b.line(2, 1, 13, 10, PColor(0xC83A3A), thick: 2); b.line(2, 10, 13, 1, PColor(0xC83A3A), thick: 2) }
            return b
        }
    }

    static func bottle() -> SKTexture {
        Tex.get("msgbottle") {
            let b = PixelBuffer(14, 8)
            b.rect(1, 2, 9, 4, PColor(0x6AC8A0, 220)); b.rect(10, 3, 3, 2, PColor(0x6AC8A0, 220)); b.rect(12, 3, 2, 2, PColor(0x8A5A30))
            b.rect(3, 3, 5, 2, PColor(0xF2E8C8))
            b.outline(PColor(0x1E3A2E))
            return b
        }
    }

    static func turtle(_ frame: Int) -> SKTexture {
        Tex.get("seaturtle|\(frame)") {
            let b = PixelBuffer(18, 12)
            b.ellipse(8, 6, 6, 4.5, PColor(0x5A7A3A)); b.ellipse(8, 6, 4, 3, PColor(0x7A9A4A))
            for (x, y) in [(5, 5), (8, 7), (11, 5)] { b.set(x, y, PColor(0x3A5A2A)) }
            b.ellipse(15, 6, 2.5, 2, PColor(0x8AAA6A)); b.set(16, 7, PColor(0x14141A))
            let f = frame == 0 ? 1 : 0
            b.rect(3, 1 + f, 3, 2, PColor(0x8AAA6A)); b.rect(11, 1 + (1 - f), 3, 2, PColor(0x8AAA6A))
            b.rect(3, 9 - f, 3, 2, PColor(0x8AAA6A)); b.rect(11, 9 - (1 - f), 3, 2, PColor(0x8AAA6A))
            b.outline(PColor(0x1E3A14))
            return b
        }
    }
}

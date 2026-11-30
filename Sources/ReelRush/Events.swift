import SpriteKit

/// Rare things that happen in the valley now and then (rolled from the date, so everyone sees the same days).
enum WorldEvent: Equatable {
    case redTide            // Coral Bay closed to fishing for the day (summer/fall)
    case whale              // a whale off the Deep Sea Pier: +5% luck there
    case meteorShower       // winter night sky; a meteorite lands near your farm next morning
    case frenzy(Habitat)    // one water is boiling with fish: double schools, faster bites

    static let frenzyWaters: [Habitat] = [.pond, .lake, .river, .stream, .swamp, .ocean, .lagoon, .alpine, .waterfall, .kelp]

    static func on(day: Int) -> WorldEvent? {
        guard day > 3 else { return nil }  // let new players settle in first
        var rng = SeededRNG(seed: UInt64(day * 977 + 41))
        let r = Double.random(in: 0..<1, using: &rng)
        let season = GameCalendar.season(day)
        if season == .winter && r < 0.08 { return .meteorShower }
        if (season == .summer || season == .fall) && r < 0.05 { return .redTide }
        if r > 0.90 { return .whale }
        if r > 0.83 { return .frenzy(frenzyWaters[Int.random(in: 0..<frenzyWaters.count, using: &rng)]) }
        return nil
    }

    var headline: String {
        switch self {
        case .redTide: return "RED TIDE! CORAL BAY IS CLOSED TO FISHING TODAY."
        case .whale: return "WHALE SIGHTED OFF THE DEEP SEA PIER! FISH THERE ARE BITING (+5% LUCK)."
        case .meteorShower: return "METEOR SHOWER TONIGHT! WATCH THE SKY - SOMETHING MAY LAND NEAR YOUR FARM."
        case .frenzy(let h): return "FEEDING FRENZY AT \(h.spotName.uppercased())! EXTRA SCHOOLS AND FAST BITES TODAY."
        }
    }

    /// Is this water closed today?
    static func closed(_ h: Habitat, day: Int) -> Bool { h == .ocean && on(day: day) == .redTide }
    static func frenzyWater(day: Int) -> Habitat? { if case .frenzy(let h) = on(day: day) { return h }; return nil }
}

extension PropArt {
    static func whale(_ frame: Int) -> SKTexture {
        Tex.get("whale|\(frame)") {
            let b = PixelBuffer(48, 26)
            b.ellipse(22, 6, 20, 6, PColor(0x2A3A5A))
            b.ellipse(22, 4, 16, 3, PColor(0x4A5A7A))
            b.polygon([(40, 6), (47, 12), (47, 2)], PColor(0x2A3A5A))
            b.set(10, 7, PColor(0xF0F0F0))
            if frame == 1 {
                for (dx, dy) in [(0, 0), (-3, 4), (3, 4), (-5, 9), (5, 9), (0, 7)] { b.rect(14 + dx, 13 + dy, 2, 3, PColor(0xEAF6FF, 220)) }
            }
            b.outline(PColor(0x14203A))
            return b
        }
    }

    static func dog(_ frame: Int) -> SKTexture {
        Tex.get("dog|\(frame)") {
            let b = PixelBuffer(18, 14)
            let fur = PColor(0xC8884A), dark = PColor(0x8A5A2A)
            if frame == 2 {  // sitting
                b.ellipse(8, 5, 5, 4, fur); b.rect(4, 0, 3, 3, fur); b.rect(9, 0, 3, 3, fur)
                b.ellipse(12, 9, 4, 3.5, fur); b.rect(13, 11, 3, 3, dark)
                b.set(14, 10, PColor(0x14141A)); b.set(16, 9, PColor(0x2A1A1A))
                b.rect(1, 4, 3, 2, dark)
            } else {
                b.ellipse(8, 6, 6, 3.5, fur)
                let l = frame == 0 ? 0 : 1
                b.rect(3 + l, 0, 2, 4, dark); b.rect(11 - l, 0, 2, 4, dark)
                b.ellipse(14, 9, 3.5, 3, fur); b.rect(13, 11, 3, 3, dark)
                b.set(15, 9, PColor(0x14141A)); b.set(17, 8, PColor(0x2A1A1A))
                b.rect(0, 7 + l, 3, 2, dark)
            }
            b.outline(PColor(0x3A2214))
            return b
        }
    }

    static func smokehouse() -> SKTexture {
        Tex.get("bld|smokehouse") {
            let b = PixelBuffer(52, 50)
            b.rect(2, 0, 48, 2, PColor(0x000000, 60))
            b.rect(4, 2, 44, 24, PColor(0x5A3A26)); for x in stride(from: 4, to: 48, by: 4) { b.rect(x, 2, 1, 24, PColor(0x3A2414)) }
            b.rect(20, 2, 12, 16, PColor(0x2A1A10)); b.rect(22, 10, 8, 6, PColor(0xE8823A))
            for row in 0..<18 { let inset = row * 9 / 18; b.rect(1 + inset, 26 + row, 50 - inset * 2, 1, row % 3 == 2 ? PColor(0x4A4A52) : PColor(0x6A6A72)) }
            b.rect(36, 34, 6, 14, PColor(0x6A6A72))
            for (i, y) in [44, 47].enumerated() { b.ellipse(39 + Double(i) * 2, Double(y), 3, 2, PColor(0xC8C8D0, 160)) }
            b.rect(8, 22, 34, 5, PColor(0x2A1A10)); b.blit(PixelFont.render("SMOKE", color: PColor(0xFFD23A), shadow: nil, align: .left), 11, 21)
            b.outline(PColor(0x2A1408))
            return b
        }
    }
}

// MARK: - Smokehouse

/// Load fish in the evening (1 timber each); next morning they come out smoked: never spoil, worth 50% more.
final class SmokehouseScene: BaseScene {
    static let capacity = 12
    private var selected = 0
    private var built = false
    private let content = SKNode()
    private let feedback = inkLabel("", scale: 3)

    private var candidates: [CaughtFish] { Game.shared.save.cooler.filter { !$0.isSmoked } }

    override func sceneDidAppear() {
        guard !built else { return }
        built = true
        backgroundColor = PColor(0x2A1408).ns
        let paper = panelSprite(1264, 788, scale: 4)
        paper.position = CGPoint(x: 640, y: 400)
        addChild(paper)
        let t = inkLabel("SMOKEHOUSE", scale: 5)
        t.position = CGPoint(x: 640, y: 746)
        addChild(t)
        let tip = inkLabel("SMOKED FISH NEVER SPOIL AND SELL FOR 50% MORE. LOAD THEM TODAY, COLLECT THEM TOMORROW. 1 TIMBER EACH.", scale: 2, color: PColor(0x9A6A3A))
        tip.position = CGPoint(x: 640, y: 704)
        addChild(tip)
        addChild(content)
        feedback.position = CGPoint(x: 640, y: 92)
        addChild(feedback)
        let help = inkLabel("↑↓: CHOOSE   SPACE: LOAD FISH   C: COLLECT   ESC: BACK", scale: 2, color: PColor(0x9A6A3A))
        help.position = CGPoint(x: 640, y: 44)
        addChild(help)
        rebuild()
    }

    private func rebuild() {
        content.removeAllChildren()
        let s = Game.shared.save
        let list = candidates
        selected = max(0, min(selected, list.count - 1))
        let head = inkLabel("YOUR COOLER", scale: 3)
        head.position = CGPoint(x: 340, y: 650)
        content.addChild(head)
        if list.isEmpty { let e = inkLabel("NO FRESH FISH", scale: 3, color: PColor(0x9A7A5A)); e.position = CGPoint(x: 340, y: 470); content.addChild(e) }
        let start = max(0, min(selected - 5, list.count - 10))
        for (i, c) in list.enumerated() where i >= start && i < start + 10 {
            guard let sp = FishSpecies.byID[c.id] else { continue }
            let r = panelSprite(520, 42, scale: 2, style: i == selected ? .slotLit : .slot)
            r.position = CGPoint(x: 340, y: 594 - CGFloat(i - start) * 46)
            content.addChild(r)
            let n = inkLabel("\(sp.name.uppercased())  \(formatSize(c.size))  \(Int(c.freshness * 100))%", scale: 2, color: sp.rarity.inkColor, align: .left)
            n.position = CGPoint(x: -230, y: 0)
            r.addChild(n)
        }
        let right = inkLabel("IN THE SMOKER \(s.smoker.count)/\(Self.capacity)", scale: 3)
        right.position = CGPoint(x: 940, y: 650)
        content.addChild(right)
        let state = s.smoker.isEmpty ? "EMPTY" : (s.smokerReady ? "READY! PRESS C TO COLLECT" : "SMOKING... READY TOMORROW")
        let st = inkLabel(state, scale: 3, color: s.smokerReady ? PColor(0x2E8A2A) : PColor(0x9A6010))
        st.position = CGPoint(x: 940, y: 590)
        content.addChild(st)
        for (i, c) in s.smoker.prefix(10).enumerated() {
            let n = inkLabel((FishSpecies.byID[c.id]?.name ?? c.id).uppercased(), scale: 2, align: .left)
            n.position = CGPoint(x: 760, y: 540 - CGFloat(i) * 32)
            content.addChild(n)
        }
    }

    private func say(_ t: String, _ ok: Bool) {
        feedback.text = t
        feedback.textColor = ok ? PColor(0x2E8A2A) : PColor(0xC8281A)
        Sound.play(ok ? "Tink" : "Funk", volume: 0.35)
    }

    private func load() {
        let game = Game.shared
        let list = candidates
        guard selected < list.count else { return }
        guard !game.save.smokerReady else { say("COLLECT THE FINISHED BATCH FIRST (C).", false); return }
        guard game.save.smoker.count < Self.capacity else { say("THE SMOKER IS FULL.", false); return }
        guard game.save.take("timber") else { say("YOU NEED TIMBER FOR THE FIRE.", false); return }
        let fish = list[selected]
        if let i = game.save.cooler.firstIndex(where: { $0.id == fish.id && $0.size == fish.size && !$0.isSmoked }) { game.save.cooler.remove(at: i) }
        game.save.smoker.append(fish)
        game.save.smokerDay = game.save.day
        say("LOADED THE \((FishSpecies.byID[fish.id]?.name ?? "").uppercased()).", true)
        rebuild()
    }

    private func collect() {
        let game = Game.shared
        guard game.save.smokerReady else { say(game.save.smoker.isEmpty ? "NOTHING IN THE SMOKER." : "NOT READY YET - COME BACK TOMORROW.", false); return }
        var moved = 0, chested = 0
        for var f in game.save.smoker {
            f.smoked = true
            f.fresh = 1
            if game.save.cooler.count < game.save.coolerCapacity { game.save.cooler.append(f); moved += 1 }
            else if game.save.chestUsed < game.save.chestCapacity { game.save.chest.append(f); chested += 1 }
            else { break }
        }
        game.save.smoker.removeFirst(moved + chested)
        game.save.persist()
        say("COLLECTED \(moved + chested) SMOKED FISH" + (chested > 0 ? " (\(chested) WENT TO YOUR CHESTS)" : "") + "!", moved + chested > 0)
        rebuild()
    }

    override func keyPressed(_ key: UInt16) {
        switch key {
        case Key.up, Key.w: selected = max(0, selected - 1); rebuild()
        case Key.down, Key.s: selected += 1; rebuild()
        case Key.space, Key.ret, Key.enter: load()
        case Key.c: collect()
        case Key.esc:
            let map = Game.shared.mapScene
            map.placeAt(map.world.building(.smokehouse).door)
            Game.shared.showMap()
        default: break
        }
    }
}

import SpriteKit

/// The Spring and Harvest Fairs: booths with games that pay out star tokens, a best-catch contest, and a prize booth.
final class FairScene: BaseScene {
    private enum Booth: Int, CaseIterable { case strength, pond, rings, wheel, judging, prizes }
    private enum Mode { case hub, strength, pond, rings, wheel, judging, prizes }

    private var mode: Mode = .hub
    private var booth = 0
    /// Set when you walk into one booth's tent in town: that game opens directly and you head back to town after.
    private var directBooth: Int?
    private var enteredAt = Date()

    static func booth(_ i: Int) -> FairScene {
        let f = FairScene(size: Game.sceneSize)
        f.directBooth = i
        f.booth = i
        return f
    }

    static let boothTitles = boothNames
    private var backText: String { directBooth != nil ? "SPACE: BACK TO TOWN" : "SPACE: BACK TO THE FAIR" }
    static let boothCosts = ["50G", "50G", "50G", "TOKENS", "FREE", "TOKENS"]
    private var built = false
    private let layer = SKNode()
    private let tokenLabel = PixelLabel("", scale: 3, color: .gold, align: .right)
    private let message = PixelLabel("", scale: 3, color: .white)
    private let help = PixelLabel("", scale: 2, color: PColor(0xF2E6C8))
    private var lastTime: TimeInterval = 0
    static let playCost = 50

    // Mini-game state
    private var t = 0.0, needle = 0.0, needleDir = 1.0, swingDone = false
    private var hookX: CGFloat = 640, hookY: CGFloat = 0, hookDropping = false, hookUp = false, fishCaught = 0, timeLeft = 0.0
    private var pondFish: [(node: SKSpriteNode, speed: CGFloat)] = []
    private var ringX: CGFloat = 0, ringDir: CGFloat = 1, ringsLeft = 0, ringers = 0, bottles: [SKSpriteNode] = []
    private var bet = 10, betGreen = true, spinning = false
    private var pick = 0, prizeIdx = 0
    private var meter = SKSpriteNode(), hook = SKSpriteNode(), ring = SKSpriteNode(), wheel = SKSpriteNode()

    override func sceneDidAppear() {
        Music.shared.play(.fair)
        enteredAt = Date()
        guard !built else { return }
        built = true
        backgroundColor = PColor(0x1E2A4A).ns
        addChild(SKSpriteNode(texture: Self.backdrop(), size: CGSize(width: 1280, height: 800)).then { $0.position = CGPoint(x: 640, y: 400); $0.texture?.filteringMode = .nearest })
        addChild(layer)
        tokenLabel.position = CGPoint(x: 1240, y: 760)
        addChild(tokenLabel)
        message.position = CGPoint(x: 640, y: 110)
        addChild(message)
        help.position = CGPoint(x: 640, y: 40)
        addChild(help)
        if let b = directBooth { refreshTokens(); enterBooth(b) } else { showHub() }
    }

    private var save: SaveData { Game.shared.save }
    private func refreshTokens() { tokenLabel.text = "\(save.fairTokens) STAR TOKENS   \(save.coins)G" }

    // MARK: Hub

    private static let boothNames = ["STRENGTH TEST", "FISHING POND", "RING TOSS", "LUCKY WHEEL", "BEST CATCH", "PRIZE BOOTH"]
    private static let boothBlurbs = ["\(playCost)G · STOP THE NEEDLE HIGH TO RING THE BELL", "\(playCost)G · HOOK AS MANY FISH AS YOU CAN IN 20 SECONDS",
                                      "\(playCost)G · 5 RINGS - LAND THEM ON THE BOTTLES", "BET STAR TOKENS ON GREEN OR ORANGE",
                                      "SHOW YOUR BEST FISH TO THE JUDGES (ONCE PER FAIR)", "TRADE STAR TOKENS FOR PRIZES"]

    private func enterBooth(_ i: Int) {
        let ok: Bool
        switch Booth(rawValue: i)! {
        case .strength: ok = beginPaid(startStrength)
        case .pond: ok = beginPaid(startPond)
        case .rings: ok = beginPaid(startRings)
        case .wheel: startWheel(); ok = true
        case .judging: startJudging(); ok = mode == .judging
        case .prizes: startPrizes(); ok = true
        }
        if !ok && directBooth != nil {
            // Couldn't play (no money, already judged): say why, then head back out.
            help.text = "SPACE / ESC: BACK TO TOWN"
            mode = .hub
        }
    }

    private func beginPaid(_ start: () -> Void) -> Bool {
        let before = save.coins
        start()
        return save.coins < before
    }

    /// Back to town: the time you spent at the fair passes on the clock too.
    private func leave() {
        _ = Game.shared.save.advance(seconds: min(Date().timeIntervalSince(enteredAt), 600))
        Game.shared.showMap()
    }

    /// Done with a game: back to town when you came from a tent, otherwise back to the booth list.
    private func showHub() {
        if directBooth != nil { leave(); return }
        mode = .hub
        layer.removeAllChildren()
        refreshTokens()
        let title = PixelLabel(Festival.on(day: save.day)?.name.uppercased() ?? "THE FAIR", scale: 6, color: .gold, shadow: PColor(0x000000, 200))
        title.position = CGPoint(x: 640, y: 700)
        layer.addChild(title)
        for (i, name) in Self.boothNames.enumerated() {
            let x = 160 + CGFloat(i) * 192
            let tent = pixelSprite(Self.tent(i), scale: 4)
            tent.position = CGPoint(x: x, y: 420)
            if i == booth { tent.run(.repeatForever(.sequence([.moveBy(x: 0, y: 8, duration: 0.3), .moveBy(x: 0, y: -8, duration: 0.3)]))) }
            layer.addChild(tent)
            let l = PixelLabel(name, scale: 2, color: i == booth ? .gold : .white, shadow: PColor(0x000000, 200))
            l.position = CGPoint(x: x, y: 300)
            layer.addChild(l)
        }
        message.text = Self.boothBlurbs[booth]
        message.textColor = .white
        help.text = "←→: CHOOSE A BOOTH   SPACE: GO IN   ESC: LEAVE THE FAIR"
    }

    // MARK: Strength test

    private func startStrength() {
        guard pay() else { return }
        mode = .strength
        layer.removeAllChildren()
        let tower = SKSpriteNode(color: PColor(0x5A3418).ns, size: CGSize(width: 60, height: 460))
        tower.position = CGPoint(x: 640, y: 400)
        layer.addChild(tower)
        for i in 0..<10 {
            let seg = SKSpriteNode(color: NSColor(hue: 0.33 - CGFloat(i) * 0.033, saturation: 0.8, brightness: 0.9, alpha: 1), size: CGSize(width: 40, height: 40))
            seg.position = CGPoint(x: 640, y: 192 + CGFloat(i) * 46)
            layer.addChild(seg)
        }
        let bell = SKSpriteNode(color: PColor(0xFFD23A).ns, size: CGSize(width: 70, height: 30))
        bell.position = CGPoint(x: 640, y: 650)
        layer.addChild(bell)
        meter = SKSpriteNode(color: .white, size: CGSize(width: 80, height: 8))
        layer.addChild(meter)
        needle = 0; needleDir = 1; swingDone = false
        message.text = "SPACE WHEN THE BAR IS AT THE TOP!"
        help.text = "SPACE: SWING THE HAMMER"
    }

    private func swing() {
        guard !swingDone else { showHub(); return }
        swingDone = true
        let level = Int(needle * 10)
        let tokens = level >= 10 ? 12 : [0, 0, 1, 1, 2, 3, 4, 5, 6, 8][min(9, level)]
        Game.shared.save.fairTokens += tokens
        message.text = level >= 10 ? "DING! YOU RANG THE BELL! +\(tokens) TOKENS" : "LEVEL \(level)/10 · +\(tokens) TOKENS"
        message.textColor = level >= 10 ? .gold : .white
        Sound.play(level >= 10 ? "Hero" : "Pop", volume: 0.5)
        help.text = backText
        refreshTokens()
    }

    // MARK: Fishing pond

    private func startPond() {
        guard pay() else { return }
        mode = .pond
        layer.removeAllChildren()
        let tank = SKSpriteNode(color: PColor(0x2A7AB8).ns, size: CGSize(width: 1000, height: 420))
        tank.position = CGPoint(x: 640, y: 380)
        layer.addChild(tank)
        pondFish = []
        let kinds = FishSpecies.all.filter { $0.rarity == .common }.shuffled().prefix(8)
        for (i, sp) in kinds.enumerated() {
            let n = SKSpriteNode()
            n.setPixelTexture(FishPixel.texture(sp, length: 18), scale: 3)
            n.position = CGPoint(x: CGFloat.random(in: 180...1100), y: 200 + CGFloat(i) * 44)
            let sp = CGFloat.random(in: 90...200) * (Bool.random() ? 1 : -1)
            n.xScale = sp < 0 ? -1 : 1
            layer.addChild(n)
            pondFish.append((n, sp))
        }
        hook = SKSpriteNode(color: PColor(0xE8E8F0).ns, size: CGSize(width: 10, height: 24))
        hookX = 640; hookY = 600; hookDropping = false; hookUp = false
        hook.position = CGPoint(x: hookX, y: hookY)
        layer.addChild(hook)
        fishCaught = 0; timeLeft = 20
        message.text = "←→ TO AIM, SPACE TO DROP THE HOOK!"
        help.text = "20 SECONDS · 2 TOKENS A FISH"
    }

    // MARK: Ring toss

    private func startRings() {
        guard pay() else { return }
        mode = .rings
        layer.removeAllChildren()
        bottles = []
        for i in 0..<7 {
            let b = SKSpriteNode(color: [PColor(0x3A8A4A), PColor(0x5AB8E8), PColor(0xC8582A)][i % 3].ns, size: CGSize(width: 22, height: 70))
            b.position = CGPoint(x: 280 + CGFloat(i) * 120, y: 360)
            layer.addChild(b)
            bottles.append(b)
        }
        ring = SKSpriteNode(color: PColor(0xFFD23A).ns, size: CGSize(width: 44, height: 10))
        ringX = 260; ringDir = 1
        ring.position = CGPoint(x: ringX, y: 560)
        layer.addChild(ring)
        ringsLeft = 5; ringers = 0
        message.text = "SPACE TO THROW WHEN THE RING IS OVER A BOTTLE!"
        help.text = "5 RINGS · 3 TOKENS EACH RINGER"
    }

    private func throwRing() {
        guard ringsLeft > 0 else { showHub(); return }
        ringsLeft -= 1
        let hit = bottles.contains { abs($0.position.x - ringX) < 14 }
        if hit { ringers += 1; Game.shared.save.fairTokens += 3; Sound.play("Glass", volume: 0.4) } else { Sound.play("Pop", volume: 0.3) }
        let r = SKSpriteNode(color: PColor(0xFFD23A).ns, size: CGSize(width: 44, height: 10))
        r.position = CGPoint(x: ringX, y: 560)
        layer.addChild(r)
        r.run(.sequence([.move(to: CGPoint(x: ringX, y: hit ? 390 : 320), duration: 0.35), .wait(forDuration: hit ? 3 : 0.4), .fadeOut(withDuration: 0.3), .removeFromParent()]))
        message.text = (hit ? "RINGER! " : "MISSED! ") + "\(ringers) RINGERS · \(ringsLeft) LEFT"
        if ringsLeft == 0 { message.text += " · +\(ringers * 3) TOKENS"; help.text = backText }
        refreshTokens()
    }

    // MARK: Lucky wheel

    private func startWheel() {
        mode = .wheel
        layer.removeAllChildren()
        wheel = SKSpriteNode(texture: Self.wheelTexture(), size: CGSize(width: 360, height: 360))
        wheel.texture?.filteringMode = .nearest
        wheel.position = CGPoint(x: 640, y: 440)
        layer.addChild(wheel)
        let pointer = SKSpriteNode(color: .white, size: CGSize(width: 12, height: 40))
        pointer.position = CGPoint(x: 640, y: 640)
        layer.addChild(pointer)
        spinning = false
        bet = min(max(10, bet), max(10, save.fairTokens))
        wheelText()
    }

    private func wheelText() {
        message.text = "BET \(bet) ON \(betGreen ? "GREEN" : "ORANGE") · DOUBLE OR NOTHING"
        message.textColor = betGreen ? PColor(0x6ADC5A) : PColor(0xF2A04A)
        help.text = "↑↓: BET   ←→: COLOUR   SPACE: SPIN   ESC: BACK"
    }

    private func spin() {
        guard !spinning else { return }
        guard save.fairTokens >= bet, bet > 0 else { message.text = "NOT ENOUGH TOKENS TO BET \(bet)!"; message.textColor = PColor(0xFF8A7A); return }
        spinning = true
        Game.shared.save.fairTokens -= bet
        refreshTokens()
        let green = Bool.random()
        let turns = CGFloat.pi * 2 * CGFloat(Int.random(in: 4...6)) + (green ? 0 : .pi / 6)
        wheel.zRotation = 0
        wheel.run(.sequence([.rotate(byAngle: turns, duration: 2.4).withEase(), .run { [weak self] in
            guard let self else { return }
            self.spinning = false
            if green == self.betGreen {
                Game.shared.save.fairTokens += self.bet * 2
                self.message.text = "\(green ? "GREEN" : "ORANGE")! YOU WIN \(self.bet * 2) TOKENS!"; self.message.textColor = .gold
                Sound.play("Hero", volume: 0.4)
            } else {
                self.message.text = "\(green ? "GREEN" : "ORANGE")... BETTER LUCK NEXT TIME."; self.message.textColor = PColor(0xFF8A7A)
                Sound.play("Funk", volume: 0.3)
            }
            self.refreshTokens()
        }]))
    }

    // MARK: Best catch judging

    private var entries: [CaughtFish] {
        (save.cooler + save.chest + save.fridgeFish + save.freezer).sorted { judgeScore($0) > judgeScore($1) }
    }

    private func judgeScore(_ c: CaughtFish) -> Int {
        guard let sp = FishSpecies.byID[c.id] else { return 0 }
        let sizeFrac = (c.size - sp.minSize) / max(1, sp.maxSize - sp.minSize)
        return Int(Double(sp.rarity.rawValue) * 22 + min(1.2, max(0, sizeFrac)) * 30 + c.freshness * 18)
    }

    private func startJudging() {
        guard save.fairJudgedDay != save.day else { message.text = "THE JUDGES ALREADY SAW YOUR FISH TODAY!"; message.textColor = PColor(0xFF8A7A); return }
        mode = .judging
        pick = 0
        drawJudging()
    }

    private func drawJudging() {
        layer.removeAllChildren()
        let list = entries
        let title = PixelLabel("CHOOSE A FISH FOR THE JUDGES", scale: 4, color: .gold, shadow: PColor(0x000000, 200))
        title.position = CGPoint(x: 640, y: 690)
        layer.addChild(title)
        guard !list.isEmpty else { message.text = "YOU HAVE NO FISH! CATCH SOME FIRST."; help.text = "ESC: BACK"; return }
        pick = min(pick, list.count - 1)
        let c = list[pick], sp = FishSpecies.byID[c.id]!
        let f = SKSpriteNode()
        f.setPixelTexture(FishPixel.texture(sp, length: 30), scale: 6)
        f.position = CGPoint(x: 640, y: 440)
        layer.addChild(f)
        let n = PixelLabel("\(sp.name.uppercased()) · \(formatSize(c.size)) · \(Int(c.freshness * 100))% FRESH", scale: 3, color: sp.rarity.color, shadow: PColor(0x000000, 200))
        n.position = CGPoint(x: 640, y: 300)
        layer.addChild(n)
        message.text = "\(pick + 1) OF \(list.count) · YOU KEEP YOUR FISH"
        message.textColor = .white
        help.text = "←→: CHOOSE   SPACE: SHOW THE JUDGES   ESC: BACK"
    }

    private func judge() {
        let list = entries
        guard pick < list.count else { return }
        let score = judgeScore(list[pick])
        let (place, tokens) = score >= 80 ? ("FIRST PLACE - BLUE RIBBON!", 60) : (score >= 55 ? ("SECOND PLACE!", 30) : (score >= 35 ? ("THIRD PLACE!", 15) : ("A FINE EFFORT.", 5)))
        Game.shared.save.fairTokens += tokens
        Game.shared.save.fairJudgedDay = save.day
        if score >= 80 { Game.shared.save.trophies.append("FAIR BLUE RIBBON · \(GameCalendar.label(save.day).uppercased())") }
        layer.removeAllChildren()
        let l = PixelLabel("THE JUDGES SCORE IT \(score)/100", scale: 4, color: .white, shadow: PColor(0x000000, 200))
        l.position = CGPoint(x: 640, y: 480)
        layer.addChild(l)
        message.text = "\(place) +\(tokens) TOKENS"
        message.textColor = .gold
        help.text = backText
        Sound.play("Hero", volume: 0.5)
        mode = .judging
        pick = Int.max  // next SPACE returns to the hub
        refreshTokens()
    }

    // MARK: Prize booth

    private static let prizes: [(name: String, cost: Int, give: (inout SaveData) -> Void)] = [
        ("3 HONEY CAKES", 20, { $0.items["food.cake", default: 0] += 3 }),
        ("2 CRAB POTS", 30, { $0.items["tool.crabpot", default: 0] += 2 }),
        ("FESTIVAL CAP (HAT)", 60, { $0.owned.insert("hat.fair") }),
        ("GOLDEN SPOON LURE", 120, { $0.owned.insert("lure.golden") }),
        ("DIAMOND", 150, { $0.items["diamond", default: 0] += 1 }),
    ]

    private func startPrizes() {
        mode = .prizes
        drawPrizes()
    }

    private func drawPrizes() {
        layer.removeAllChildren()
        let title = PixelLabel("PRIZE BOOTH", scale: 5, color: .gold, shadow: PColor(0x000000, 200))
        title.position = CGPoint(x: 640, y: 690)
        layer.addChild(title)
        for (i, p) in Self.prizes.enumerated() {
            let row = panelSprite(700, 56, scale: 2, style: i == prizeIdx ? .slotLit : .slot)
            row.position = CGPoint(x: 640, y: 580 - CGFloat(i) * 70)
            layer.addChild(row)
            let n = inkLabel(p.name, scale: 3, align: .left)
            n.position = CGPoint(x: -320, y: 0)
            row.addChild(n)
            let c = inkLabel("\(p.cost) TOKENS", scale: 3, color: save.fairTokens >= p.cost ? PColor(0x9A6010) : PColor(0xC8281A), align: .right)
            c.position = CGPoint(x: 320, y: 0)
            row.addChild(c)
        }
        help.text = "↑↓: CHOOSE   SPACE: TRADE TOKENS   ESC: BACK"
    }

    private func buyPrize() {
        let p = Self.prizes[prizeIdx]
        guard save.fairTokens >= p.cost else { message.text = "YOU NEED \(p.cost - save.fairTokens) MORE TOKENS!"; message.textColor = PColor(0xFF8A7A); return }
        Game.shared.save.fairTokens -= p.cost
        p.give(&Game.shared.save)
        Game.shared.save.persist()
        message.text = "YOU WON \(p.name)!"
        message.textColor = .gold
        Sound.play("Hero", volume: 0.4)
        refreshTokens()
        drawPrizes()
    }

    // MARK: Shared

    private func pay() -> Bool {
        guard save.coins >= Self.playCost else { message.text = "IT COSTS \(Self.playCost)G TO PLAY!"; message.textColor = PColor(0xFF8A7A); return false }
        Game.shared.save.coins -= Self.playCost
        refreshTokens()
        return true
    }

    override func update(_ currentTime: TimeInterval) {
        let dt = lastTime == 0 ? 0 : min(1.0 / 30, currentTime - lastTime)
        lastTime = currentTime
        switch mode {
        case .strength where !swingDone:
            needle += needleDir * dt * 1.9
            if needle >= 1.02 { needle = 1.02; needleDir = -1 } else if needle <= 0 { needle = 0; needleDir = 1 }
            meter.position = CGPoint(x: 640, y: 192 + CGFloat(min(1, needle)) * 460)
        case .pond:
            for i in pondFish.indices {
                let f = pondFish[i]
                f.node.position.x += f.speed * CGFloat(dt)
                if f.node.position.x > 1120 || f.node.position.x < 160 { pondFish[i].speed = -f.speed; f.node.xScale = -f.node.xScale }
            }
            if timeLeft > 0 {
                timeLeft -= dt
                if isDown(Key.left, Key.a) && !hookDropping { hookX = max(170, hookX - 420 * CGFloat(dt)) }
                if isDown(Key.right, Key.d) && !hookDropping { hookX = min(1110, hookX + 420 * CGFloat(dt)) }
                if hookDropping {
                    hookY += (hookUp ? 700 : -700) * CGFloat(dt)
                    if !hookUp, let i = pondFish.firstIndex(where: { abs($0.node.position.x - hookX) < 30 && abs($0.node.position.y - hookY) < 18 }) {
                        fishCaught += 1
                        Sound.play("Pop", volume: 0.4)
                        pondFish[i].node.position = CGPoint(x: Bool.random() ? 170 : 1100, y: pondFish[i].node.position.y)
                        hookUp = true
                    }
                    if hookY < 180 { hookUp = true }
                    if hookUp && hookY >= 600 { hookY = 600; hookDropping = false; hookUp = false }
                }
                hook.position = CGPoint(x: hookX, y: hookY)
                message.text = "FISH: \(fishCaught)   TIME: \(Int(ceil(timeLeft)))"
                if timeLeft <= 0 {
                    Game.shared.save.fairTokens += fishCaught * 2
                    message.text = "TIME! \(fishCaught) FISH · +\(fishCaught * 2) TOKENS"
                    message.textColor = .gold
                    help.text = backText
                    refreshTokens()
                }
            }
        case .rings where ringsLeft > 0:
            ringX += ringDir * 380 * CGFloat(dt)
            if ringX > 1060 { ringDir = -1 } else if ringX < 220 { ringDir = 1 }
            ring.position = CGPoint(x: ringX, y: 560)
        default: break
        }
    }

    override func keyPressed(_ key: UInt16) {
        let act = key == Key.space || key == Key.ret || key == Key.enter
        if key == Key.esc {
            if mode == .hub { leave() } else if !spinning { showHub() }
            return
        }
        switch mode {
        case .hub where directBooth != nil:
            if act { leave() }
        case .hub:
            if key == Key.left || key == Key.a { booth = (booth + Booth.allCases.count - 1) % Booth.allCases.count; showHub() }
            if key == Key.right || key == Key.d { booth = (booth + 1) % Booth.allCases.count; showHub() }
            if act { enterBooth(booth) }
        case .strength: if act { swing() }
        case .pond:
            if act { if timeLeft <= 0 { showHub() } else if !hookDropping { hookDropping = true } }
        case .rings: if act { throwRing() }
        case .wheel:
            guard !spinning else { return }
            if key == Key.up || key == Key.w { bet = min(max(10, save.fairTokens), bet + 10); wheelText() }
            if key == Key.down || key == Key.s { bet = max(10, bet - 10); wheelText() }
            if key == Key.left || key == Key.right || key == Key.a || key == Key.d { betGreen.toggle(); wheelText() }
            if act { spin() }
        case .judging:
            if pick == Int.max { if act { showHub() }; return }
            if key == Key.left || key == Key.a { pick = max(0, pick - 1); drawJudging() }
            if key == Key.right || key == Key.d { pick += 1; drawJudging() }
            if act && !entries.isEmpty { judge() }
        case .prizes:
            if key == Key.up || key == Key.w { prizeIdx = max(0, prizeIdx - 1); drawPrizes() }
            if key == Key.down || key == Key.s { prizeIdx = min(Self.prizes.count - 1, prizeIdx + 1); drawPrizes() }
            if act { buyPrize() }
        }
    }

    /// Snapshot helper: open a booth by number once the scene is on screen.
    func debugOpen(_ i: Int) {
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { [weak self] in
            guard let self else { return }
            self.booth = i
            self.keyPressed(Key.space)
        }
    }

    // MARK: Art

    private static func backdrop() -> SKTexture {
        Tex.get("fair.backdrop") {
            let b = PixelBuffer(320, 200)
            for y in 0..<200 { b.rect(0, y, 320, 1, PColor(0x5AA8E8).shade(Double(y - 100) / 300)) }
            b.rect(0, 0, 320, 70, PColor(0x5FA83E)); for x in stride(from: 0, to: 320, by: 2) { b.set(x, 69 - Int(hrand(x, 3) * 3), PColor(0x4C9030)) }
            for i in 0..<40 { b.ellipse(hrand(i, 4) * 320, hrand(i, 5) * 60, 1, 1, PColor(0xFFE14A)) }
            // string lights
            for x in stride(from: 0, to: 320, by: 8) {
                let y = 182 - Int(sin(Double(x) / 320 * .pi * 4) * 6)
                b.set(x, y, PColor(0x3A3A44)); b.rect(x, y - 3, 2, 2, [PColor(0xFFD23A), PColor(0xE84A6A), PColor(0x5AB8E8)][(x / 8) % 3])
            }
            return b
        }
    }

    private static func tent(_ i: Int) -> SKTexture {
        Tex.get("fair.tent|\(i)") {
            let c = PColor([0xE84A4A, 0x3A8AE8, 0xF2A83A, 0x6ADC5A, 0xB86AE8, 0xFFD23A][i])
            let b = PixelBuffer(36, 34)
            b.rect(3, 0, 30, 18, PColor(0xF2E8D0))
            for x in stride(from: 3, to: 33, by: 6) { b.rect(x, 0, 3, 18, c) }
            b.rect(13, 0, 10, 12, PColor(0x3A2A1A))
            b.triangle((0, 17), (18, 33), (36, 17), c)
            b.triangle((10, 17), (18, 33), (26, 17), PColor(0xF2E8D0))
            b.rect(17, 31, 2, 3, PColor(0x5A3418))
            b.outline(PColor(0x2A1408))
            return b
        }
    }

    private static func wheelTexture() -> SKTexture {
        Tex.get("fair.wheel") {
            let n = 90, c = 45.0
            let b = PixelBuffer(n, n)
            for y in 0..<n {
                for x in 0..<n {
                    let dx = Double(x) - c, dy = Double(y) - c
                    guard dx * dx + dy * dy <= 44 * 44 else { continue }
                    let a = atan2(dy, dx) + .pi
                    b[x, y] = Int(a / (.pi / 6)) % 2 == 0 ? PColor(0x6ADC5A) : PColor(0xF2A04A)
                }
            }
            b.ellipse(c, c, 6, 6, PColor(0x3A2A1A))
            b.outline(PColor(0x2A1408))
            return b
        }
    }
}

private extension SKNode {
    func then(_ f: (Self) -> Void) -> Self { f(self); return self }
}

private extension SKAction {
    func withEase() -> SKAction { timingMode = .easeOut; return self }
}

import SpriteKit

/// The home fish tank: your record catches swimming, rarest first.
final class AquariumScene: BaseScene {
    private var built = false
    private var swimmers: [(node: SKSpriteNode, speed: CGFloat, phase: CGFloat)] = []
    private var lastTime: TimeInterval = 0

    override func sceneDidAppear() {
        guard !built else { return }
        built = true
        backgroundColor = PColor(0x2A1408).ns
        let frame = panelSprite(1240, 780, scale: 4, style: .wood)
        frame.position = CGPoint(x: 640, y: 400)
        addChild(frame)
        let title = PixelLabel("YOUR FISH TANK", scale: 5, color: .gold)
        title.position = CGPoint(x: 640, y: 740)
        addChild(title)

        // Water with light rays, sand and plants
        let water = SKSpriteNode(texture: Tex.get("aquarium.water") {
            let b = PixelBuffer(280, 150)
            for y in 0..<150 { b.rect(0, y, 280, 1, PColor(0x1E5A8A).shade(Double(y) / 150 * 0.35)) }
            for i in 0..<5 { b.line(16 + i * 52, 148, 40 + i * 52, 20, PColor(0x8AD8F2, 40), thick: 4) }
            b.rect(0, 0, 280, 14, PColor(0xE8D8A8)); for x in stride(from: 0, to: 280, by: 3) { b.set(x, 13 - Int(hrand(x, 9) * 4), PColor(0xC8B888)) }
            for i in 0..<9 {
                let x0 = 10 + Int(hrand(i, 11) * 260), h = 30 + Int(hrand(i, 12) * 50)
                for y in 10..<h { b.rect(x0 + Int(sin(Double(y) * 0.2 + Double(i)) * 3), y, 2, 1, PColor(0x3A8A4A)) }
            }
            for i in 0..<6 { b.ellipse(30 + hrand(i, 13) * 220, 12, 6 + hrand(i, 14) * 6, 4, PColor(0x8A8E96)) }
            return b
        }, size: CGSize(width: 1120, height: 600))
        water.texture?.filteringMode = .nearest
        water.position = CGPoint(x: 640, y: 380)
        addChild(water)

        let s = Game.shared.save
        let best = s.records.compactMap { id, r -> (FishSpecies, FishRecord)? in
            guard r.count > 0, let sp = FishSpecies.byID[id] else { return nil }
            return (sp, r)
        }.sorted { ($0.0.rarity.rawValue, $0.0.baseValue) > ($1.0.rarity.rawValue, $1.0.baseValue) }.prefix(12)
        if best.isEmpty {
            let e = PixelLabel("CATCH SOME FISH TO FILL YOUR TANK!", scale: 4, color: .white)
            e.position = CGPoint(x: 640, y: 400)
            addChild(e)
        }
        for (i, (sp, rec)) in best.enumerated() {
            let n = SKSpriteNode()
            n.setPixelTexture(FishPixel.texture(sp, length: 26), scale: 3)
            n.position = CGPoint(x: CGFloat.random(in: 160...1120), y: 160 + CGFloat(i % 6) * 84 + CGFloat.random(in: -10...10))
            addChild(n)
            let tag = PixelLabel("\(sp.name.uppercased()) · \(formatSize(rec.best))", scale: 1.5, color: sp.rarity.color)
            tag.position = CGPoint(x: 0, y: -30)
            n.addChild(tag)
            let speed = CGFloat.random(in: 30...70) * (Bool.random() ? 1 : -1)
            n.xScale = speed < 0 ? -1 : 1
            tag.xScale = n.xScale
            swimmers.append((n, speed, CGFloat.random(in: 0...6)))
        }
        let help = PixelLabel("\(s.records.values.filter { $0.count > 0 }.count) SPECIES CAUGHT · SHOWING YOUR RAREST 12   ·   ESC: BACK", scale: 2, color: PColor(0xF2E6C8))
        help.position = CGPoint(x: 640, y: 40)
        addChild(help)
    }

    override func update(_ currentTime: TimeInterval) {
        let dt = lastTime == 0 ? 0 : min(1.0 / 30, currentTime - lastTime)
        lastTime = currentTime
        for i in swimmers.indices {
            var s = swimmers[i]
            s.phase += CGFloat(dt) * 2
            s.node.position.x += s.speed * CGFloat(dt)
            s.node.position.y += sin(s.phase) * 0.3
            if s.node.position.x > 1140 || s.node.position.x < 140 {
                s.speed = -s.speed
                s.node.xScale = s.speed < 0 ? -1 : 1
                s.node.children.first?.xScale = s.node.xScale
            }
            swimmers[i] = s
        }
    }

    override func keyPressed(_ key: UInt16) {
        if key == Key.esc || key == Key.space || key == Key.ret { Game.shared.showHouse() }
    }
}

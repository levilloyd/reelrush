import SpriteKit

/// A wandering townsperson.
final class NPCNode: SKSpriteNode {
    let villager: Villager
    var dir: Dir = .down
    var target: CGPoint
    var pause = 0.0
    var walk = 0.0
    /// Street route to the current destination, and what part of the day it's for.
    var path: [CGPoint] = []
    var mode: TownLife.Mode?
    let bubble = PixelLabel("!", scale: 4, color: .gold)

    init(_ v: Villager, at p: CGPoint) {
        villager = v
        target = p
        super.init(texture: nil, color: .clear, size: .zero)
        anchorPoint = CGPoint(x: 0.5, y: 0)
        setPixelTexture(PlayerArt.texture(.down, frame: 0, outfit: v.outfit), scale: 2)
        position = p
        bubble.position = CGPoint(x: 0, y: 66)
        bubble.run(.repeatForever(.sequence([.moveBy(x: 0, y: 6, duration: 0.4), .moveBy(x: 0, y: -6, duration: 0.4)])))
        addChild(bubble)
        nameTag.text = v.name.uppercased()
        nameTag.position = CGPoint(x: 0, y: -8)
        nameTag.isHidden = true
        addChild(nameTag)
    }

    /// Villager names only show when you're close, so a busy town stays readable.
    let nameTag = PixelLabel("", scale: 1.5, color: PColor(0xF2E6C8))

    required init?(coder: NSCoder) { fatalError() }
}

final class MapScene: BaseScene {
    let world = WorldMap()
    private var built = false
    private let cam = SKCameraNode()
    private var lastTime: TimeInterval = 0
    private var clock = 0.0

    // Player / boat
    private let player = SKSpriteNode()
    private var playerDir: Dir = .down
    private var walkPhase = 0.0
    private var boatNode: BoatNode?
    private var boatVel = CGVector.zero
    private var wakeTimer = 0.0
    private(set) var inBoat = false
    private var moored = false
    private var carNode: CarNode?
    private var driving = false
    private var carVel = CGVector.zero

    // World objects
    private var treeSprites: [String: (SKSpriteNode, TreeSpot)] = [:]
    private var chopHits: [String: Int] = [:]
    private var plotNodes: [String: (SKSpriteNode, SKSpriteNode)] = [:]
    private var npcs: [NPCNode] = []
    private var bgSprite = SKSpriteNode()
    private let frost = SKSpriteNode(color: PColor(0xF4F8FF).ns, size: WorldMap.size)
    private var shownSeason: Season?

    // HUD
    private let hud = SKNode()
    private let dayLabel = inkLabel("", scale: 2, align: .left)
    private let timeLabel = inkLabel("", scale: 4)
    private let coinLabel = inkLabel("", scale: 3, align: .left)
    private let weatherIcon = SKSpriteNode()
    private let coolerLabel = inkLabel("", scale: 3, align: .left)
    private let gearLabel = inkLabel("", scale: 2, align: .left)
    private let baitLabel = inkLabel("", scale: 2, align: .left)
    private let seedLabel = inkLabel("", scale: 2, align: .left)
    private let energyFill = SKSpriteNode(color: .green, size: CGSize(width: 24, height: 4))
    private let energyLabel = PixelLabel("", scale: 2)
    private let prompt = SKNode()
    private var promptBG = SKSpriteNode()
    private let promptLabel = PixelLabel("", scale: 3)
    private let toastLabel = PixelLabel("", scale: 4, color: .gold)
    private let minimap = SKNode()
    // Fish finder (sonar shown while out in a boat)
    private let finder = SKNode()
    private let finderSweep = SKSpriteNode()
    private let finderLabel = PixelLabel("", scale: 2, color: PColor(0x8AF2A8))
    private var finderBlips: [SKSpriteNode] = []
    private let finderRadius: CGFloat = 76          // on-screen radius of the sonar disc
    private let finderRange: CGFloat = 2400         // world distance covered (75 tiles)
    private let miniDot = SKSpriteNode(color: PColor(0xFF3B3B).ns, size: CGSize(width: 6, height: 6))
    /// Keeps the minimap the same size on screen however big the world gets.
    private var miniScale: CGFloat { 233 / WorldMap.size.width }
    private let compPanel = SKNode()
    private var compBG = SKSpriteNode()
    private let compLabel = PixelLabel("", scale: 2)

    // Dialogue
    private let dialog = SKNode()
    private let dialogName = PixelLabel("", scale: 3, color: .gold, align: .left)
    private let dialogText = PixelLabel("", scale: 2, align: .left)
    private let dialogHint = PixelLabel("", scale: 2, color: PColor(0x8AE8FF), align: .left)
    private var talking: NPCNode?
    // Game warden & gas
    private var wardenOpen = false
    // Trolling: lines out behind a moving motorboat
    private var trolling = false
    private var trollClock = 0.0
    private var wardenClock = 0.0      // seconds spent driving/boating without a license since the last check
    private var wardenCooldown = 0.0   // no second stop right after one
    private var lowFuelWarned: Set<String> = []
    private let fuelGauge = SKNode()
    private let fuelFill = SKSpriteNode(color: .green, size: CGSize(width: 4, height: 16))
    private let fuelLabel = PixelLabel("", scale: 2, align: .left)
    private let fuelWidth: CGFloat = 200
    private var garageSprite: SKSpriteNode?
    private var garageLabel: PixelLabel?
    /// Set by the garage screen so the chosen car is waiting at the garage door.
    var parkAtGarage = false
    private let bigMap = SKNode()
    private var bigMapDot = SKSpriteNode()
    private var mapTexture: SKTexture?

    // Atmosphere
    private let darkness = SKSpriteNode(color: .black, size: CGSize(width: 1400, height: 900))
    private var glows: [(SKSpriteNode, CGFloat)] = []
    private let lantern = SKSpriteNode(texture: Tex.glow())
    private let weatherLayer = SKNode()
    private var drops: [SKSpriteNode] = []
    private var shownWeather: Weather?
    private var lightningTimer = 8.0
    private let flash = SKSpriteNode(color: .white, size: CGSize(width: 1400, height: 900))

    // Schools
    private var schools: [SKSpriteNode] = []
    private var schoolTimer = 1.0
    private lazy var schoolSpots: [(Int, Int)] = world.schoolCandidates()
    private lazy var schoolSpotsByWater: [Habitat: [(Int, Int)]] = world.schoolSpotsByHabitat()
    private var quietUntil: [Habitat: Double] = [:]
    private var lastSchoolCounts: [String: Int] = [:]
    private func schoolTarget(_ h: Habitat) -> Int {
        if WorldEvent.frenzyWater(day: Game.shared.save.day) == h { return 5 }
        switch h {
        case .ocean, .deepSea: return 3
        case .kelp, .trench, .lake, .lagoon, .river, .northSea, .southSea, .mirrorLake, .midSea: return 2
        default: return 1
        }
    }

    // Interaction state
    private enum Action {
        case none, fish(Habitat), chop(String), farm(String), door(BuildingKind), board, talk(NPCNode), gas, mail, pot(String), forage(String), fair(Int), island(IslandSpot), dog
    }
    private var action: Action = .none
    private var facingHabitat: Habitat?
    private var facingPoint = CGPoint.zero
    private var shoreTarget: (CGPoint, Dir)?

    override func sceneDidAppear() {
        if !built { build(); built = true }
        lastTime = 0
        player.setPixelTexture(PlayerArt.texture(playerDir, frame: 0), scale: 2)
        if let n = boatNode { n.setDir(n.dir, force: true) }
        if let boat = Game.shared.save.boat, let node = boatNode, node.kind != boat.kind {
            let pos = node.position
            node.removeFromParent()
            boatNode = makeBoat(boat, at: pos)
        }
        for key in Game.shared.save.plots.keys { refreshPlot(key) }
        closeDialog()
        syncCar()
        refreshGarage()
        refreshSeasonArt()
        refreshPots()
        refreshForage()
        refreshFestival()
        refreshIslandExtras()
        refreshSmokehouse()
        refreshEvent()
        dogMorningDig()
        mailboxSprite?.setPixelTexture(PropArt.mailbox(flagUp: Game.shared.save.paperReadDay < Game.shared.save.day), scale: 2)
        refreshHUD()
        showNews()
        if let l = Game.shared.pendingWarden {
            Game.shared.pendingWarden = nil
            showWarden(l)
        }
    }

    private func showNews() {
        let n = Game.shared.save.news
        guard !n.isEmpty else { return }
        Game.shared.save.news = []
        toast(n.map { PixelFont.wrap($0, maxWidth: 300) }.joined(separator: "\n"))
    }

    /// Makes sure the parked car matches the one selected at the Auto Shop.
    private func syncCar() {
        guard let car = Game.shared.save.activeCar else {
            carNode?.removeFromParent(); carNode = nil; driving = false; player.isHidden = inBoat
            return
        }
        if carNode?.car.id != car.id {
            let old = carNode?.position
            carNode?.removeFromParent()
            let n = CarNode(car: car)
            n.position = old ?? parkingSpot
            addChild(n)
            carNode = n
        }
        if parkAtGarage {
            parkAtGarage = false
            driving = false
            carNode?.position = parkingSpot
        }
        carNode?.setDir(carNode!.dir, force: true)
        carNode?.zPosition = depth(carNode!.position.y)
        syncTrailer()
    }

    // MARK: - Build

    private func depth(_ y: CGFloat) -> CGFloat { 5 + (WorldMap.size.height - y) / WorldMap.size.height * 5 }

    /// Season the world art is currently drawn for.
    private var artSeason: Season?

    /// Repaints the ground and trees when the season changes (spring green, summer, autumn colours, winter snow).
    private func refreshSeasonArt() {
        let season = Game.shared.save.season
        guard season != artSeason else { return }
        let bg = bgSprite
        artSeason = season
        world.season = season
        PropArt.season = season
        let f0 = world.texture(frame: 0), f1 = world.texture(frame: 1)
        bg.removeAllActions()
        bg.texture = f0
        bg.run(.repeatForever(.animate(with: [f0, f1], timePerFrame: 0.7)))
        mapTexture = f0
        minimapImage?.texture = f0
        for (_, (s, t)) in treeSprites { s.texture = PropArt.tree(t.kind, variant: t.variant, snowy: world.snowy(t.x, t.y)) }
        for (s, t) in townTreeSprites { s.texture = PropArt.tree(.oak, variant: (t.0 + t.1) % 6) }
    }
    private var minimapImage: SKSpriteNode?
    private var mailboxSprite: SKSpriteNode?
    private var potSprites: [String: SKSpriteNode] = [:]
    private var festivalNodes: [SKNode] = []
    private var xMarkSprite: SKSpriteNode?
    private var smokeSprite: SKSpriteNode?
    private var smokeLabel: PixelLabel?
    private let dogNode = SKSpriteNode()
    private var dogWalk = 0.0
    private var eventNodes: [SKNode] = []
    private var eventDay = -1

    // MARK: Smokehouse

    private func refreshSmokehouse() {
        let built = Game.shared.save.smokehouseBuilt
        smokeSprite?.setPixelTexture(built ? PropArt.smokehouse() : PropArt.garageLot(), scale: built ? 2 : 1.5)
        smokeLabel?.text = built ? (Game.shared.save.smokerReady ? "SMOKEHOUSE (READY!)" : "SMOKEHOUSE") : "SMOKEHOUSE LOT"
        if let s = smokeSprite { smokeLabel?.position.y = s.position.y + s.size.height + 14 }
    }

    private func buildSmokehouse() {
        let g = Game.shared
        guard g.save.coins >= 1500, g.save.count("timber") >= 30, g.save.count("stone") >= 15 else {
            toast("A SMOKEHOUSE NEEDS 1500G, 30 TIMBER AND 15 STONE.")
            Sound.play("Funk", volume: 0.3)
            return
        }
        g.save.coins -= 1500
        _ = g.save.take("timber", 30)
        _ = g.save.take("stone", 15)
        g.save.smokehouseBuilt = true
        g.save.persist()
        refreshSmokehouse()
        toast("YOU BUILT A SMOKEHOUSE!\nSMOKED FISH NEVER SPOIL AND SELL FOR 50% MORE.")
        Sound.play("Hero", volume: 0.5)
        refreshHUD()
    }

    // MARK: The dog

    private var dogHomeSpot: CGPoint { CGPoint(x: world.mailboxSpot.x + 44, y: world.mailboxSpot.y - 6) }

    private func setUpDog() {
        dogNode.anchorPoint = CGPoint(x: 0.5, y: 0)
        dogNode.setPixelTexture(PropArt.dog(2), scale: 2)
        dogNode.position = dogHomeSpot
        addChild(dogNode)
    }

    /// Before adoption a puppy waits by the mailbox; afterwards Biscuit trots after you on foot.
    private func updateDog(_ dt: Double) {
        let s = Game.shared.save
        dogNode.isHidden = !s.dogAdopted && s.day < 2
        guard s.dogAdopted else { dogNode.position = dogHomeSpot; dogNode.zPosition = depth(dogNode.position.y); return }
        if inBoat || driving { dogNode.texture = PropArt.dog(2); return }   // waits on shore / by the car
        let target = CGPoint(x: player.position.x + (playerDir == .left ? 34 : -34), y: player.position.y - 4)
        let dx = target.x - dogNode.position.x, dy = target.y - dogNode.position.y
        let dist = hypot(dx, dy)
        if dist > 700 { dogNode.position = target; return }
        if dist > 18 {
            let step = min(dist, max(150, dist * 2.5) * CGFloat(dt))
            let next = CGPoint(x: dogNode.position.x + dx / dist * step, y: dogNode.position.y + dy / dist * step)
            if world.tile(at: next).walkable || dist > 200 { dogNode.position = next }
            dogWalk += dt * 9
            dogNode.texture = PropArt.dog(Int(dogWalk) % 2)
            if abs(dx) > 2 { dogNode.xScale = dx < 0 ? -1 : 1 }
        } else {
            dogNode.texture = PropArt.dog(2)
        }
        dogNode.zPosition = depth(dogNode.position.y)
    }

    private func petDog() {
        let g = Game.shared
        if !g.save.dogAdopted {
            g.save.dogAdopted = true
            g.save.dogPetDay = g.save.day
            g.save.persist()
            toast("YOU ADOPTED THE PUPPY!\nYOU NAME HER BISCUIT.")
            Sound.play("Hero", volume: 0.5)
            return
        }
        guard g.save.dogPetDay != g.save.day else { toast("BISCUIT WAGS HER TAIL."); return }
        g.save.dogPetDay = g.save.day
        let before = g.save.energy
        g.save.energy = min(Energy.max, g.save.energy + 5)
        toast("YOU PET BISCUIT. SHE LOVES YOU!" + (g.save.energy > before ? "\n+\(g.save.energy - before) ENERGY" : ""))
        Sound.play("Purr", volume: 0.4)
        dogNode.run(.sequence([.moveBy(x: 0, y: 10, duration: 0.12), .moveBy(x: 0, y: -10, duration: 0.12)]))
        refreshHUD()
    }

    /// Some mornings Biscuit digs something up by the house.
    private func dogMorningDig() {
        let g = Game.shared
        guard g.save.dogAdopted, g.save.dogDigDay != g.save.day else { return }
        g.save.dogDigDay = g.save.day
        var rng = SeededRNG(seed: UInt64(g.save.day * 53 + 9))
        guard Double.random(in: 0..<1, using: &rng) < 0.3 else { return }
        let id = Forage.item(season: g.save.season, onSand: false, island: nil, roll: Double.random(in: 0..<1, using: &rng))
        dropItem(id, 1, at: CGPoint(x: dogHomeSpot.x + 30, y: dogHomeSpot.y - 30))
        g.save.news.append("BISCUIT DUG SOMETHING UP BY THE HOUSE!")
    }

    // MARK: World events

    /// A whale spouting off the pier, shooting stars on meteor nights, and the meteorite the morning after.
    private func refreshEvent() {
        let s = Game.shared.save
        guard eventDay != s.day else { return }
        eventDay = s.day
        eventNodes.forEach { $0.removeFromParent() }
        eventNodes = []
        let ev = WorldEvent.on(day: s.day)
        if ev == .whale, let sign = world.signs.first(where: { $0.habitat == .deepSea }) {
            let w = SKSpriteNode()
            w.setPixelTexture(PropArt.whale(0), scale: 2)
            w.position = world.center(sign.waterTile.0 + 8, sign.waterTile.1 + 2)
            w.zPosition = 3
            w.run(.repeatForever(.animate(with: [PropArt.whale(0), PropArt.whale(0), PropArt.whale(1)], timePerFrame: 0.8)))
            w.run(.repeatForever(.sequence([.moveBy(x: 120, y: 0, duration: 8), .run { w.xScale = -1 }, .moveBy(x: -120, y: 0, duration: 8), .run { w.xScale = 1 }])))
            addChild(w)
            eventNodes.append(w)
        }
        if ev == .meteorShower, let cam = camera {
            let sky = SKNode()
            sky.zPosition = 51
            cam.addChild(sky)
            sky.run(.repeatForever(.sequence([.wait(forDuration: 1.2, withRange: 1.6), .run { [weak self, weak sky] in
                guard let self, let sky else { return }
                let h = Clock.hour(Game.shared.save.minutes)
                guard h >= 19 || h < 5 else { return }
                let star = SKSpriteNode(color: PColor(0xFFF4C8).ns, size: CGSize(width: 26, height: 3))
                star.zRotation = -.pi / 6
                star.position = CGPoint(x: CGFloat.random(in: -600...500), y: CGFloat.random(in: 120...380))
                sky.addChild(star)
                star.run(.sequence([.group([.moveBy(x: 260, y: -150, duration: 0.6), .fadeOut(withDuration: 0.6)]), .removeFromParent()]))
                _ = self
            }])))
            eventNodes.append(sky)
        }
    }
    private var bottleSprite: SKSpriteNode?

    /// Island features: Gull Rock's lighthouse, Frostholm's cabin, Turtle Cove's treasure and turtles, Paradise's bottle.
    private func buildIslandExtras() {
        func place(_ tex: SKTexture, _ spot: IslandSpot, dy: CGFloat = -4) -> SKSpriteNode {
            let s = pixelSprite(tex, scale: 2)
            s.anchorPoint = CGPoint(x: 0.5, y: 0)
            let p = world.center(spot.tile.0, spot.tile.1)
            s.position = CGPoint(x: p.x, y: p.y - WorldMap.ts / 2 + dy)
            s.zPosition = depth(s.position.y)
            addChild(s)
            return s
        }
        _ = place(PropArt.lighthouse(), .lighthouse)
        _ = place(PropArt.cabin(), .cabin)
        xMarkSprite = place(PropArt.xMark(dug: false), .treasure, dy: 6)
        xMarkSprite?.zPosition = 2
        bottleSprite = place(PropArt.bottle(), .bottle, dy: 8)
        bottleSprite?.run(.repeatForever(.sequence([.moveBy(x: 0, y: 3, duration: 0.9), .moveBy(x: 0, y: -3, duration: 0.9)])))
        // Turtles wander the sandy rim of Turtle Cove
        let cay = WorldMap.isles["cay"]!
        let rim = [2.5, 3.4, 4.4, 5.6].map { a in (Int((cay.cx + cay.rx * 0.78 * cos(a)).rounded()), Int((cay.cy + cay.ry * 0.78 * sin(a)).rounded())) }
        for (i, (x, y)) in rim.enumerated() {
            let t = SKSpriteNode()
            t.setPixelTexture(PropArt.turtle(0), scale: 2)
            t.position = world.center(x, y)
            t.zPosition = depth(t.position.y)
            t.xScale = i % 2 == 0 ? 1 : -1
            addChild(t)
            t.run(.repeatForever(.animate(with: [PropArt.turtle(0), PropArt.turtle(1)], timePerFrame: 0.6)))
            t.run(.repeatForever(.sequence([.moveBy(x: 30 * t.xScale, y: 0, duration: 6), .run { t.xScale *= -1 }, .moveBy(x: -30 * t.xScale, y: 0, duration: 6), .run { t.xScale *= -1 }])))
        }
        refreshIslandExtras()
    }

    private func refreshIslandExtras() {
        let s = Game.shared.save
        let dugSeason = s.islandDays["treasure"].map { GameCalendar.season($0) == s.season && GameCalendar.year($0) == GameCalendar.year(s.day) } ?? false
        xMarkSprite?.setPixelTexture(PropArt.xMark(dug: dugSeason), scale: 2)
        bottleSprite?.isHidden = s.day - (s.islandDays["bottle"] ?? -99) < 7
    }

    private func useIsland(_ spot: IslandSpot) {
        let game = Game.shared
        let day = game.save.day
        switch spot {
        case .lighthouse:
            let tips = IslandLore.keeperTips(day: day)
            eventLines = ["WELCOME TO GULL ROCK! I'M MAE - I KEEP THE LIGHT. FROM UP THERE I SEE EVERY FIN IN THE SEA."] + tips + ["COME BACK TOMORROW AND I'LL TELL YOU MORE."]
            eventGift = nil
            dialogName.text = "KEEPER MAE · LIGHTHOUSE"
            eventOpen = true
            showEventLine()
        case .cabin:
            var lines = ["THE OLD WHALER'S CABIN. SNOW DRIFTS AGAINST THE DOOR, BUT THE STOVE STILL WORKS."]
            if game.save.islandDays["cabin"] != day {
                game.save.islandDays["cabin"] = day
                let before = game.save.energy
                game.save.energy = min(Energy.max, game.save.energy + 40)
                lines.append("YOU WARM UP BY THE FIRE. +\(game.save.energy - before) ENERGY.")
            } else {
                lines.append("THE FIRE HAS BURNED LOW. COME BACK TOMORROW TO WARM UP AGAIN.")
            }
            if !game.save.captainsJournal {
                game.save.captainsJournal = true
                lines += ["ON THE TABLE: CAPTAIN ROWE'S JOURNAL. \"THE COLD SEA GIVES ONLY TO THE PATIENT...\"",
                          "YOU LEARN THE OLD WHALERS' TRICKS. PERMANENT +3% LUCK IN THE FROST SEA!"]
            }
            eventLines = lines
            eventGift = nil
            dialogName.text = "FROSTHOLM ISLE"
            eventOpen = true
            showEventLine()
            refreshHUD()
        case .treasure:
            let last = game.save.islandDays["treasure"]
            if let l = last, GameCalendar.season(l) == game.save.season && GameCalendar.year(l) == GameCalendar.year(day) {
                toast("YOU ALREADY DUG HERE THIS SEASON.\nTHE TIDE WILL BURY SOMETHING NEW NEXT SEASON.")
                return
            }
            guard game.save.spend(Energy.till * 3) else { tired(); return }
            game.save.islandDays["treasure"] = day
            if let (id, n) = IslandLore.treasure(day) {
                let got = game.save.add(id, n)
                _ = SaveData.takeOverflow()
                toast("BURIED TREASURE! +\(got) \((Good.byID[id]?.name ?? id).uppercased())" + (got < n ? "\n(YOUR BAG WAS FULL)" : ""))
            } else {
                let coins = Int.random(in: 600...1200)
                game.save.coins += coins
                toast("A CHEST OF OLD COINS! +\(coins)G")
            }
            Sound.play("Hero", volume: 0.5)
            refreshIslandExtras()
            refreshHUD()
        case .bottle:
            game.save.islandDays["bottle"] = day
            let note = IslandLore.bottleNotes[day % IslandLore.bottleNotes.count]
            let coins = Int.random(in: 50...250)
            game.save.coins += coins
            eventLines = ["A MESSAGE IN A BOTTLE! A FEW OLD COINS RATTLE INSIDE (+\(coins)G).", note]
            eventGift = nil
            dialogName.text = "MESSAGE IN A BOTTLE"
            eventOpen = true
            showEventLine()
            refreshIslandExtras()
            refreshHUD()
        }
    }
    private var festivalDay = -1
    /// Each fair game has its own tent around town (same order as the fair's booths).
    private var fairTents: [CGPoint] {
        [(114.5, 85), (119, 85), (135.5, 85), (140.5, 85), (130.5, 85), (128.5, 76)].map { CGPoint(x: ($0.0 + 0.5) * WorldMap.ts, y: $0.1 * WorldMap.ts) }
    }

    /// Bunting goes up on festival days, and the fair tent on fair days.
    private func refreshFestival() {
        let day = Game.shared.save.day
        guard festivalDay != day else { return }
        festivalDay = day
        festivalNodes.forEach { $0.removeFromParent() }
        festivalNodes = []
        guard let f = Festival.on(day: day) else { return }
        for x in stride(from: 112, through: 142, by: 3) {
            let flag = SKSpriteNode(color: [PColor(0xE84A4A), PColor(0xFFD23A), PColor(0x3A8AE8), PColor(0x6ADC5A)][(x / 3) % 4].ns, size: CGSize(width: 14, height: 18))
            flag.position = CGPoint(x: (CGFloat(x) + 0.5) * WorldMap.ts, y: 85.7 * WorldMap.ts)
            flag.zRotation = .pi / 4
            flag.zPosition = 39
            addChild(flag)
            festivalNodes.append(flag)
        }
        if f.isFair {
            let colors: [UInt32] = [0xE84A4A, 0x3A8AE8, 0xF2A83A, 0x6ADC5A, 0xB86AE8, 0xFFD23A]
            for (i, spot) in fairTents.enumerated() {
                let c = PColor(colors[i])
                let tent = pixelSprite(Tex.get("fair.tent.map|\(i)") {
                    let b = PixelBuffer(40, 36)
                    b.rect(3, 0, 34, 20, PColor(0xF2E8D0)); for x in stride(from: 3, to: 37, by: 6) { b.rect(x, 0, 3, 20, c) }
                    b.rect(14, 0, 12, 13, PColor(0x3A2A1A))
                    b.triangle((0, 19), (20, 35), (40, 19), c); b.rect(19, 33, 2, 3, PColor(0xFFD23A))
                    b.outline(PColor(0x2A1408))
                    return b
                }, scale: 2)
                tent.anchorPoint = CGPoint(x: 0.5, y: 0)
                tent.position = CGPoint(x: spot.x, y: spot.y - 4)
                tent.zPosition = depth(tent.position.y)
                addChild(tent)
                let l = PixelLabel(FairScene.boothTitles[i], scale: 1.5, color: .gold, shadow: PColor(0x000000, 200))
                l.position = CGPoint(x: spot.x, y: spot.y + 78)
                l.zPosition = 40
                addChild(l)
                festivalNodes += [tent, l]
            }
        }
    }
    private var forageNodes: [String: (node: SKSpriteNode, id: String)] = [:]
    private var forageBuiltDay = -1
    /// Grass and sand tiles where foraged things can turn up (not in town or on the farm).
    private lazy var forageTiles: [(Int, Int)] = {
        var out: [(Int, Int)] = []
        let r = world.plazaRect, f = world.farmRect
        for y in 1..<(WorldMap.rows - 1) {
            for x in 1..<(WorldMap.cols - 1) where world[x, y] == .grass || world[x, y] == .sand {
                if x >= r.x - 2 && x <= r.x + r.w + 2 && y >= r.y - 2 && y <= r.y + r.h + 2 { continue }
                if x >= f.x - 2 && x <= f.x + f.w + 2 && y >= f.y - 2 && y <= f.y + f.h + 2 { continue }
                out.append((x, y))
            }
        }
        return out
    }()
    private var townTreeSprites: [(SKSpriteNode, (Int, Int))] = []

    private func build() {
        backgroundColor = Habitat.deepSea.water.ns
        world.season = Game.shared.save.season
        PropArt.season = world.season
        artSeason = world.season
        let f0 = world.texture(frame: 0), f1 = world.texture(frame: 1)
        let bg = pixelSprite(f0, scale: WorldMap.scale)
        bg.anchorPoint = .zero
        bg.zPosition = 0
        addChild(bg)
        bg.run(.repeatForever(.animate(with: [f0, f1], timePerFrame: 0.7)))
        bgSprite = bg
        frost.anchorPoint = .zero
        frost.zPosition = 0.5
        frost.alpha = 0
        addChild(frost)

        let save = Game.shared.save
        for t in world.trees {
            if let cut = save.removedTrees[t.key] {
                if save.day - cut < 10 { world.setTile(t.x, t.y, .grass); continue }
                Game.shared.save.removedTrees[t.key] = nil
            }
            let s = pixelSprite(PropArt.tree(t.kind, variant: t.variant, snowy: world.snowy(t.x, t.y)), scale: 2)
            s.anchorPoint = CGPoint(x: 0.5, y: 0)
            s.position = CGPoint(x: (CGFloat(t.x) + 0.5) * WorldMap.ts, y: CGFloat(t.y) * WorldMap.ts + 2)
            s.zPosition = depth(s.position.y)
            addChild(s)
            treeSprites[t.key] = (s, t)
        }

        for b in world.buildings {
            let s = pixelSprite(PropArt.building(b.kind, variant: b.variant), scale: 2)
            s.anchorPoint = CGPoint(x: 0.5, y: 0)
            s.position = CGPoint(x: b.door.x, y: b.door.y - (b.kind == .mine ? 0 : 4))
            s.zPosition = depth(s.position.y)
            addChild(s)
            if b.kind == .garage { garageSprite = s }
            if b.kind == .smokehouse { smokeSprite = s }
            if [.tackle, .general, .house, .cottageA, .cottageB, .cottageC, .villa, .autos, .townHall, .gas].contains(b.kind) {
                for dx in [-0.28, 0.28] as [CGFloat] {
                    addGlow(at: CGPoint(x: s.position.x + s.size.width * dx, y: s.position.y + 32), radius: 56, color: PColor(0xF2A050), strength: 0.3)
                }
            }
            let names: [BuildingKind: String] = [.tackle: "BAIT & TACKLE", .general: "HARDWARE", .cottageA: "BOUTIQUE", .cottageB: "MARKET", .cottageC: "HOME GOODS",
                                                 .house: "HOME", .mine: "MINE", .shed: "WORKSHOP", .boatShed: "BOAT SHED", .autos: "AUTO SHOP", .townHall: "TOWN HALL", .gas: "GAS STATION", .garage: "GARAGE", .smokehouse: "SMOKEHOUSE"]
            if let n = names[b.kind] {
                let l = PixelLabel(n, scale: 2, color: .gold)
                l.position = CGPoint(x: s.position.x, y: s.position.y + s.size.height + 14)
                l.zPosition = 40
                addChild(l)
                if b.kind == .garage { garageLabel = l }
                if b.kind == .smokehouse { smokeLabel = l }
            }
        }
        refreshGarage()
        refreshSmokehouse()
        setUpDog()
        let board = pixelSprite(PropArt.board(), scale: 2)
        board.anchorPoint = CGPoint(x: 0.5, y: 0)
        board.position = CGPoint(x: world.boardSpot.x, y: world.boardSpot.y + 2)
        board.zPosition = depth(board.position.y)
        addChild(board)
        let mb = pixelSprite(PropArt.mailbox(flagUp: true), scale: 2)
        mb.anchorPoint = CGPoint(x: 0.5, y: 0)
        mb.position = CGPoint(x: world.mailboxSpot.x, y: world.mailboxSpot.y + 2)
        mb.zPosition = depth(mb.position.y)
        addChild(mb)
        mailboxSprite = mb
        buildIslandExtras()
        let bl = PixelLabel("TOWN BOARD", scale: 2, color: .gold)
        bl.position = CGPoint(x: board.position.x, y: board.position.y + 66)
        bl.zPosition = 40
        addChild(bl)

        for t in WorldMap.townTrees {
            let s = pixelSprite(PropArt.tree(.oak, variant: (t.0 + t.1) % 6), scale: 2)
            s.anchorPoint = CGPoint(x: 0.5, y: 0)
            s.position = CGPoint(x: (CGFloat(t.0) + 0.5) * WorldMap.ts, y: CGFloat(t.1) * WorldMap.ts + 2)
            s.zPosition = depth(s.position.y)
            addChild(s)
            townTreeSprites.append((s, t))
        }
        for (k, p) in world.decor {
            let s = pixelSprite(PropArt.decor(k), scale: 2)
            s.anchorPoint = CGPoint(x: 0.5, y: 0)
            s.position = CGPoint(x: p.x, y: p.y - 12)
            s.zPosition = depth(s.position.y)
            addChild(s)
        }

        for lp in world.lamps {
            let l = pixelSprite(PropArt.lamp(), scale: 2)
            l.anchorPoint = CGPoint(x: 0.5, y: 0)
            l.position = CGPoint(x: lp.x, y: lp.y - 12)
            l.zPosition = depth(l.position.y)
            addChild(l)
            addGlow(at: CGPoint(x: lp.x, y: lp.y + 28), radius: 110, color: PColor(0xF2A860), strength: 0.35)
        }

        for s in world.signs {
            let p = world.center(s.standTile.0, s.standTile.1)
            let sign = pixelSprite(PropArt.sign(), scale: 2)
            sign.anchorPoint = CGPoint(x: 0.5, y: 0)
            sign.position = CGPoint(x: p.x + 14, y: p.y - 4)
            sign.zPosition = depth(sign.position.y)
            addChild(sign)
            let label = PixelLabel(s.habitat.spotName.uppercased(), scale: 2)
            label.position = CGPoint(x: sign.position.x, y: sign.position.y + 46)
            label.zPosition = 40
            addChild(label)
        }

        for v in Villager.all {
            let n = NPCNode(v, at: randomPlazaPoint())
            addChild(n)
            npcs.append(n)
        }

        player.anchorPoint = CGPoint(x: 0.5, y: 0)
        player.setPixelTexture(PlayerArt.texture(.down, frame: 0), scale: 2)
        player.position = world.spawn
        addChild(player)

        lantern.size = CGSize(width: 260, height: 260)
        lantern.blendMode = .add
        lantern.color = PColor(0xFFA850).ns
        lantern.colorBlendFactor = 1
        lantern.zPosition = 55
        addChild(lantern)

        camera = cam
        addChild(cam)
        darkness.zPosition = 50
        cam.addChild(darkness)
        weatherLayer.zPosition = 52
        cam.addChild(weatherLayer)
        flash.alpha = 0
        flash.zPosition = 53
        cam.addChild(flash)
        mapTexture = f0
        buildHUD(f0)
        updateCamera()
        updateAtmosphere(0)
    }

    private func randomPlazaPoint() -> CGPoint {
        let r = world.plazaRect
        for _ in 0..<40 {
            let x = r.x + 1 + Int.random(in: 0..<(r.w - 2)), y = r.y + 1 + Int.random(in: 0..<(r.h - 2))
            if world[x, y] == .plaza && world[x, y + 1] == .plaza { return world.center(x, y) }
        }
        return world.center(r.x + r.w / 2, r.y + 2)
    }

    private func addGlow(at p: CGPoint, radius: CGFloat, color: PColor, strength: CGFloat) {
        let g = SKSpriteNode(texture: Tex.glow())
        g.size = CGSize(width: radius * 2, height: radius * 2)
        g.position = p
        g.blendMode = .add
        g.color = color.ns
        g.colorBlendFactor = 1
        g.zPosition = 55
        addChild(g)
        glows.append((g, strength))
    }

    private func buildHUD(_ mapTex: SKTexture) {
        hud.zPosition = 100
        cam.addChild(hud)

        let clockPanel = panelSprite(252, 132)
        clockPanel.position = CGPoint(x: 640 - 136, y: 400 - 76)
        hud.addChild(clockPanel)
        dayLabel.position = CGPoint(x: -104, y: 40)
        clockPanel.addChild(dayLabel)
        weatherIcon.position = CGPoint(x: 84, y: 4)
        clockPanel.addChild(weatherIcon)
        timeLabel.position = CGPoint(x: -22, y: 4)
        clockPanel.addChild(timeLabel)
        let coin = pixelSprite(Icons.coin(), scale: 3)
        coin.position = CGPoint(x: -84, y: -36)
        clockPanel.addChild(coin)
        coinLabel.position = CGPoint(x: -66, y: -36)
        clockPanel.addChild(coinLabel)

        let info = panelSprite(430, 144)
        info.position = CGPoint(x: -640 + 225, y: 400 - 82)
        hud.addChild(info)
        let fish = pixelSprite(Icons.fish(), scale: 3)
        fish.position = CGPoint(x: -178, y: 40)
        info.addChild(fish)
        coolerLabel.position = CGPoint(x: -154, y: 40)
        info.addChild(coolerLabel)
        gearLabel.position = CGPoint(x: -190, y: 12)
        info.addChild(gearLabel)
        baitLabel.position = CGPoint(x: -190, y: -12)
        info.addChild(baitLabel)
        seedLabel.position = CGPoint(x: -190, y: -36)
        info.addChild(seedLabel)

        let eb = panelSprite(48, 220, scale: 2, style: .wood)
        eb.position = CGPoint(x: 640 - 40, y: -400 + 136)
        hud.addChild(eb)
        let track = SKSpriteNode(color: PColor(0x2A1A0E).ns, size: CGSize(width: 24, height: 180))
        track.position = CGPoint(x: 0, y: -6)
        eb.addChild(track)
        energyFill.anchorPoint = CGPoint(x: 0.5, y: 0)
        energyFill.position = CGPoint(x: 0, y: -96)
        eb.addChild(energyFill)
        let eLetter = PixelLabel("E", scale: 2, color: .gold)
        eLetter.position = CGPoint(x: 0, y: 98)
        eb.addChild(eLetter)
        energyLabel.position = CGPoint(x: 640 - 40, y: -400 + 14)
        hud.addChild(energyLabel)

        let mw = WorldMap.size.width * miniScale, mh = WorldMap.size.height * miniScale
        minimap.position = CGPoint(x: 640 - 80 - mw / 2 - 12, y: -400 + mh / 2 + 22)
        hud.addChild(minimap)
        minimap.addChild(panelSprite(mw + 24, mh + 24, scale: 2, style: .dark))
        let mini = SKSpriteNode(texture: mapTex, size: CGSize(width: mw, height: mh))
        minimap.addChild(mini)
        minimapImage = mini
        for s in world.signs {
            let d = SKSpriteNode(color: .white, size: CGSize(width: 4, height: 4))
            d.position = miniPoint(world.center(s.waterTile.0, s.waterTile.1))
            minimap.addChild(d)
        }
        for b in world.buildings where b.kind != .fountain {
            let d = SKSpriteNode(color: (b.kind == .house ? PColor(0x5AB4FF) : PColor(0xFFD23A)).ns, size: CGSize(width: 6, height: 6))
            d.position = miniPoint(b.door)
            minimap.addChild(d)
        }
        miniDot.run(.repeatForever(.sequence([.fadeAlpha(to: 0.3, duration: 0.35), .fadeAlpha(to: 1, duration: 0.35)])))
        minimap.addChild(miniDot)

        buildFinder(above: minimap.position, mapHeight: mh)

        compPanel.position = CGPoint(x: 0, y: 400 - 40)
        compPanel.addChild(compBG)
        compPanel.addChild(compLabel)
        compPanel.isHidden = true
        hud.addChild(compPanel)

        prompt.position = CGPoint(x: 0, y: -300)
        prompt.addChild(promptBG)
        prompt.addChild(promptLabel)
        prompt.isHidden = true
        hud.addChild(prompt)

        toastLabel.position = CGPoint(x: 0, y: 190)
        toastLabel.alpha = 0
        hud.addChild(toastLabel)

        dialog.position = CGPoint(x: -80, y: -290)
        dialog.addChild(panelSprite(1060, 170, scale: 3, style: .dark))
        dialogName.position = CGPoint(x: -490, y: 50)
        dialog.addChild(dialogName)
        dialogText.position = CGPoint(x: -490, y: 4)
        dialog.addChild(dialogText)
        dialogHint.position = CGPoint(x: -490, y: -56)
        dialog.addChild(dialogHint)
        dialog.isHidden = true
        hud.addChild(dialog)

        bigMap.zPosition = 200
        bigMap.isHidden = true
        hud.addChild(bigMap)

        fuelGauge.position = CGPoint(x: -464, y: 214)
        fuelGauge.addChild(panelSprite(fuelWidth + 120, 44, scale: 2, style: .dark))
        let gasWord = PixelLabel("GAS", scale: 2, color: .gold, align: .left)
        gasWord.position = CGPoint(x: -fuelWidth / 2 - 48, y: 0)
        fuelGauge.addChild(gasWord)
        let fuelTrack = SKSpriteNode(color: PColor(0x2A1A0E).ns, size: CGSize(width: fuelWidth, height: 16))
        fuelTrack.position = CGPoint(x: 0, y: 0)
        fuelGauge.addChild(fuelTrack)
        fuelFill.anchorPoint = CGPoint(x: 0, y: 0.5)
        fuelFill.position = CGPoint(x: -fuelWidth / 2, y: 0)
        fuelGauge.addChild(fuelFill)
        fuelLabel.position = CGPoint(x: fuelWidth / 2 + 8, y: 0)
        fuelGauge.addChild(fuelLabel)
        fuelGauge.isHidden = true
        hud.addChild(fuelGauge)

        let help = PixelLabel("SPACE: ACT  E: BOAT  C: CAR  Q: SEED  I: BAG  G: GEAR  J: JOURNAL  M: MAP  N: MUSIC  H: HELP  ESC: MENU", scale: 2, align: .left)
        help.position = CGPoint(x: -628, y: -384)
        hud.addChild(help)
    }

    private func miniPoint(_ p: CGPoint) -> CGPoint {
        CGPoint(x: p.x * miniScale - WorldMap.size.width * miniScale / 2, y: p.y * miniScale - WorldMap.size.height * miniScale / 2)
    }

    private func refreshHUD() {
        let s = Game.shared.save
        dayLabel.text = GameCalendar.label(s.day)
        timeLabel.text = Clock.timeString(s.minutes)
        coinLabel.text = "\(s.coins)G"
        weatherIcon.setPixelTexture(Icons.weather(s.weather), scale: 3)
        coolerLabel.text = "COOLER \(s.cooler.count)/\(s.coolerCapacity)"
        coolerLabel.textColor = s.coolerFull ? PColor(0xC8281A) : .ink
        gearLabel.text = s.rod.name.uppercased() + "  ·  " + (s.boat?.name.uppercased() ?? "NO BOAT")
        let lure = s.item(.lure)?.name.uppercased() ?? "NONE"
        let bait = s.item(.bait).map { "\($0.name.uppercased()) ×\(s.baitLeft)" } ?? "NONE"
        baitLabel.text = "LURE: \(lure)  ·  BAIT: \(bait)"
        seedLabel.text = "SEED (Q): " + (s.selectedSeed.map { "\($0.name.uppercased()) ×\(s.count($0.seedID))" } ?? "NONE") + "  ·  TIMBER \(s.count("timber"))"
        let frac = CGFloat(s.energy) / CGFloat(Energy.max)
        energyFill.size.height = max(4, snap(180 * frac, 4))
        energyFill.color = NSColor(hue: 0.33 * frac, saturation: 0.75, brightness: 0.9, alpha: 1)
        energyLabel.text = "\(s.energy)"
        energyLabel.textColor = s.nightFactor > 1 ? PColor(0xFF9A4A) : .white
        for n in npcs { n.bubble.isHidden = !s.requests.contains { $0.npc == n.villager.id } }
        if let c = s.comp {
            let st = c.standings(final: false)
            let place = (st.firstIndex { $0.2 } ?? 0) + 1
            let secs = Int(max(0, c.timeLeft))
            let text = "\(c.comp.name.uppercased())  \(secs / 60):\(String(format: "%02d", secs % 60))  ·  YOU \(c.comp.format(c.playerScore))  ·  #\(place) OF 5  ·  \(c.comp.habitat.spotName.uppercased())"
            if compLabel.text != text {
                compLabel.text = text
                compBG.removeFromParent()
                compBG = panelSprite(compLabel.size.width + 40, 48, scale: 2, style: .dark)
                compPanel.insertChild(compBG, at: 0)
            }
            compPanel.isHidden = false
        } else if let ch = s.charter {
            let text = "CHARTER: \(ch.client) WANTS \(ch.target) FISH AT \(ch.water.spotName.uppercased())  ·  \(ch.caught)/\(ch.target)  ·  \(ch.perFish)G EACH"
            if compLabel.text != text {
                compLabel.text = text
                compBG.removeFromParent()
                compBG = panelSprite(compLabel.size.width + 40, 48, scale: 2, style: .dark)
                compPanel.insertChild(compBG, at: 0)
            }
            compPanel.isHidden = false
        } else {
            compPanel.isHidden = true
        }
    }

    func toast(_ text: String) {
        toastLabel.text = text
        toastLabel.removeAllActions()
        toastLabel.alpha = 1
        toastLabel.run(.sequence([.wait(forDuration: 2.4), .fadeOut(withDuration: 0.5)]))
    }

    private func setPrompt(_ text: String?) {
        guard let text, talking == nil else { prompt.isHidden = true; return }
        prompt.isHidden = false
        if promptLabel.text != text {
            promptLabel.text = text
            promptBG.removeFromParent()
            promptBG = panelSprite(promptLabel.size.width + 48, 60, style: .dark)
            prompt.insertChild(promptBG, at: 0)
        }
    }

    private func tired() {
        toast("TOO TIRED! EAT SOMETHING (I) OR SLEEP.")
        Sound.play("Funk", volume: 0.3)
    }

    // MARK: - Update

    override func update(_ currentTime: TimeInterval) {
        let dt = lastTime == 0 ? 0 : min(1.0 / 30, currentTime - lastTime)
        lastTime = currentTime
        clock += dt

        if Game.shared.save.advance(seconds: dt) {
            refreshEvent()
            refreshSmokehouse()
            dogMorningDig()
            if let e = WorldEvent.on(day: Game.shared.save.day) { Game.shared.save.news.append(e.headline) }
            refreshFestival()
            refreshPots()
            refreshForage()
            refreshSeasonArt()
            let s = Game.shared.save
            if let c = Competition.on(day: s.day) {
                toast("\(GameCalendar.label(s.day))\nTODAY: \(c.name.uppercased())! SEE THE BOARD")
            } else {
                toast("\(GameCalendar.label(s.day))  ·  \(s.weather.name.uppercased())")
            }
            for key in s.plots.keys { refreshPlot(key) }
            s.persist()
            run(.sequence([.wait(forDuration: 2.6), .run { [weak self] in self?.showNews() }]))
        }
        if Game.shared.tickCompetition(dt) { return }
        let h = Clock.hour(Game.shared.save.minutes)
        if Int(h) != Int(Clock.hour(Game.shared.save.minutes - dt * Clock.minutesPerSecond)) {
            if Int(h) == 20 { toast("IT'S GETTING LATE...\nEVERYTHING TAKES 50% MORE ENERGY") }
            if Int(h) == 0 { toast("IT'S PAST MIDNIGHT!\nEVERYTHING TAKES DOUBLE ENERGY. GO TO BED!") }
        }

        var ix: CGFloat = 0, iy: CGFloat = 0
        if talking == nil && !wardenOpen && !eventOpen && bigMap.isHidden {
            if isDown(Key.left, Key.a) { ix -= 1 }
            if isDown(Key.right, Key.d) { ix += 1 }
            if isDown(Key.up, Key.w) { iy += 1 }
            if isDown(Key.down, Key.s) { iy -= 1 }
        }
        if inBoat { updateBoat(dt, ix, iy) } else if driving { updateDriving(dt, ix, iy) } else { updateWalking(dt, ix, iy) }
        updateFuelGauge()
        updateDog(dt)
        updateMusic(dt)
        troll(dt)
        patrol(dt)
        pickUpDrops()

        updateNPCs(dt)
        updateCamera()
        updateSchools(dt)
        updateFinder(dt)
        updateInteraction()
        updateAtmosphere(dt)
        if Int(clock * 4) != Int((clock - dt) * 4) { refreshHUD() }
    }

    private func updateWalking(_ dt: Double, _ ix: CGFloat, _ iy: CGFloat) {
        let moving = ix != 0 || iy != 0
        if moving {
            let len = sqrt(ix * ix + iy * iy)
            let step = 260 * CGFloat(dt)
            let nx = player.position.x + ix / len * step
            if canStand(CGPoint(x: nx, y: player.position.y)) { player.position.x = nx }
            let ny = player.position.y + iy / len * step
            if canStand(CGPoint(x: player.position.x, y: ny)) { player.position.y = ny }
            if ix != 0 && iy == 0 { playerDir = ix < 0 ? .left : .right }
            else if iy != 0 && ix == 0 { playerDir = iy < 0 ? .down : .up }
            else if (playerDir == .up || playerDir == .down) == false { playerDir = ix < 0 ? .left : .right }
            else { playerDir = iy < 0 ? .down : .up }
            walkPhase += dt * 8
        } else {
            walkPhase = 0
        }
        let frame = moving ? [1, 0, 2, 0][Int(walkPhase) % 4] : 0
        player.texture = PlayerArt.texture(playerDir, frame: frame)
        player.zPosition = depth(player.position.y)
        lantern.position = CGPoint(x: player.position.x, y: player.position.y + 24)
    }

    private func carFits(_ p: CGPoint) -> Bool {
        for (ox, oy) in [(-14.0, 0.0), (14.0, 0.0), (-14.0, 14.0), (14.0, 14.0)] {
            let t = world.tile(at: CGPoint(x: p.x + ox, y: p.y + oy))
            if !t.walkable || t == .soil { return false }
        }
        return true
    }

    private func updateDriving(_ dt: Double, _ ix: CGFloat, _ iy: CGFloat) {
        guard let node = carNode else { driving = false; return }
        let t = CGFloat(dt)
        let tile = world.tile(at: node.position)
        let road = tile == .path || tile == .plaza || tile == .bridge || tile == .pier
        let empty = Game.shared.save.fuelLevel(node.car.id) <= 0
        let maxSp = CGFloat(node.car.speed) * (road ? 1 : (node.car.id == "car.jeep" ? 0.9 : 0.55)) * (empty ? 0.2 : 1)
        let start = node.position
        let len = max(1, sqrt(ix * ix + iy * iy))
        carVel.dx += ix / len * 1400 * t
        carVel.dy += iy / len * 1400 * t
        let drag = 1 - min(1, 4 * t)
        carVel.dx *= drag
        carVel.dy *= drag
        let sp = sqrt(carVel.dx * carVel.dx + carVel.dy * carVel.dy)
        if sp > maxSp { carVel.dx *= maxSp / sp; carVel.dy *= maxSp / sp }
        let nx = CGPoint(x: node.position.x + carVel.dx * t, y: node.position.y)
        if carFits(nx) { node.position = nx } else { carVel.dx = 0 }
        let ny = CGPoint(x: node.position.x, y: node.position.y + carVel.dy * t)
        if carFits(ny) { node.position = ny } else { carVel.dy = 0 }
        if sp > 20 {
            if abs(carVel.dx) > abs(carVel.dy) { node.setDir(carVel.dx < 0 ? .left : .right) } else { node.setDir(carVel.dy < 0 ? .down : .up) }
        }
        node.zPosition = depth(node.position.y)
        player.position = node.position
        lantern.position = node.position
        useFuel(node.car.id, name: node.car.name, from: start, to: node.position, range: node.car.range)
    }

    /// Burns gas for the distance travelled and warns when the tank runs low or dry.
    private func useFuel(_ id: String, name: String, from a: CGPoint, to b: CGPoint, range: Double) {
        let tiles = Double(hypot(b.x - a.x, b.y - a.y) / WorldMap.ts)
        guard tiles > 0 else { return }
        let before = Game.shared.save.fuelLevel(id)
        Game.shared.save.burnFuel(id, tiles: tiles, range: range)
        let after = Game.shared.save.fuelLevel(id)
        if before > 0.2 && after <= 0.2 && !lowFuelWarned.contains(id) {
            lowFuelWarned.insert(id)
            toast("LOW ON GAS!\n" + (inBoat ? "FILL UP AT THE PIER'S FUEL DOCK (F)" : "FILL UP AT THE GAS STATION IN TOWN"))
            Sound.play("Funk", volume: 0.3)
        }
        if before > 0 && after <= 0 {
            toast("YOUR \(name.uppercased()) IS OUT OF GAS!\nCRAWLING ALONG ON FUMES...")
            Sound.play("Funk", volume: 0.4)
        }
        if after > 0.2 { lowFuelWarned.remove(id) }
    }

    private func updateFuelGauge() {
        let s = Game.shared.save
        var vehicle: (id: String, name: String)?
        if inBoat, let b = s.boat, b.motorized { vehicle = (b.id, b.name) }
        else if driving, let c = carNode?.car { vehicle = (c.id, c.name) }
        guard let v = vehicle else { fuelGauge.isHidden = true; return }
        fuelGauge.isHidden = false
        let f = s.fuelLevel(v.id)
        fuelFill.size.width = max(f > 0 ? 4 : 0, snap(fuelWidth * CGFloat(f), 4))
        fuelFill.color = f <= 0.2 ? PColor(0xE84A3A).ns : (f <= 0.5 ? PColor(0xE8C83A).ns : PColor(0x6ADC5A).ns)
        let text = f <= 0 ? "EMPTY!" : "\(Int((f * 100).rounded()))%"
        if fuelLabel.text != text { fuelLabel.text = text; fuelLabel.textColor = f <= 0.2 ? PColor(0xFF7A6A) : .white }
    }

    // MARK: Dropped items

    private var groundItems: [(node: SKSpriteNode, id: String, count: Int)] = []

    /// Leaves items on the ground; walking over them picks up as many as fit.
    private func dropItem(_ id: String, _ n: Int, at p: CGPoint) {
        let s = pixelSprite(GoodArt.icon(id), scale: 2)
        s.position = p
        s.zPosition = depth(p.y)
        s.run(.repeatForever(.sequence([.moveBy(x: 0, y: 4, duration: 0.5), .moveBy(x: 0, y: -4, duration: 0.5)])))
        let c = PixelLabel("×\(n)", scale: 1.5, color: .white)
        c.position = CGPoint(x: 0, y: -18)
        s.addChild(c)
        addChild(s)
        groundItems.append((s, id, n))
    }

    private func pickUpDrops() {
        guard !groundItems.isEmpty, !inBoat, !driving else { return }
        for i in groundItems.indices.reversed() {
            let d = groundItems[i]
            guard hypot(d.node.position.x - player.position.x, d.node.position.y - player.position.y) < 30 else { continue }
            let got = Game.shared.save.add(d.id, d.count)
            _ = SaveData.takeOverflow()
            guard got > 0 else { continue }
            let name = Good.byID[d.id]?.name.uppercased() ?? d.id.uppercased()
            if got == d.count {
                d.node.removeFromParent()
                groundItems.remove(at: i)
                toast("+\(got) \(name)")
            } else {
                groundItems[i].count -= got
                (d.node.children.first as? PixelLabel)?.text = "×\(groundItems[i].count)"
                toast("+\(got) \(name) (BAG FULL)")
            }
            Sound.play("Pop", volume: 0.3)
        }
    }

    // MARK: Gas

    private var nearGasPumps: Bool {
        guard driving, let node = carNode else { return false }
        let d = world.building(.gas).door
        return hypot(d.x - node.position.x, d.y - node.position.y) < 110
    }

    private var nearFuelDock: Bool {
        guard inBoat, let node = boatNode, Game.shared.save.boat?.motorized == true else { return false }
        let c = world.tileCoord(node.position)
        for dy in -2...2 { for dx in -2...2 where world[c.0 + dx, c.1 + dy] == .pier { return true } }
        return false
    }

    private func gasCost(_ gallons: Double) -> Int { Int((gallons * Double(Gas.pricePerGallon)).rounded(.up)) }

    /// Fills the given tanks (car and/or hitched boat), as far as your coins stretch.
    private func fillUp(car: Bool, boat: Bool) {
        let game = Game.shared
        let need = game.save.gasNeeded
        var tanks: [(id: String, gallons: Double, tank: Double)] = []
        if car, let c = game.save.activeCar, need.car > 0.01 { tanks.append((c.id, need.car, c.tank)) }
        if boat, let b = game.save.boat, b.motorized, need.boat > 0.01 { tanks.append((b.id, need.boat, game.save.boatTank(b))) }
        guard !tanks.isEmpty else { toast("YOUR TANK\(tanks.count == 1 ? " IS" : "S ARE") ALREADY FULL!"); return }
        var budget = Double(game.save.coins) / Double(Gas.pricePerGallon)
        guard budget >= 0.5 else { toast("YOU CAN'T AFFORD ANY GAS!"); Sound.play("Funk", volume: 0.3); return }
        var bought = 0.0
        for t in tanks {
            let g = min(t.gallons, budget)
            budget -= g; bought += g
            game.save.fuel[t.id] = min(1, game.save.fuelLevel(t.id) + g / t.tank)
            lowFuelWarned.remove(t.id)
        }
        let cost = min(game.save.coins, gasCost(bought))
        game.save.coins -= cost
        let full = tanks.allSatisfy { game.save.fuelLevel($0.id) >= 0.999 }
        toast(String(format: "PUMPED %.1f GALLONS FOR \(cost)G", bought) + (full ? "" : "\n(THAT'S ALL YOU COULD AFFORD)"))
        Sound.play("Bottle", volume: 0.4)
        refreshHUD()
    }

    // MARK: Visiting villagers

    private var eventLines: [String] = []
    private var eventGift: (String, Int)?
    private var eventOpen = false

    /// Knocking on a neighbour's door: if they're in, they chat - or share a heart event once you're close friends.
    private func knockOnVilla() {
        let pp = player.position
        guard let villa = world.buildings.filter({ $0.kind == .villa }).min(by: { hypot($0.door.x - pp.x, $0.door.y - pp.y) < hypot($1.door.x - pp.x, $1.door.y - pp.y) }),
              let id = TownLife.villaOwner[villa.variant], let v = Villager.byID[id], let n = npcs.first(where: { $0.villager.id == id }) else {
            toast("NOBODY'S HOME."); return
        }
        let save = Game.shared.save
        guard n.mode == .home && n.isHidden && save.spouse != id else {
            toast("\(v.name.uppercased()) ISN'T HOME." + (n.mode == .work ? "\nTRY \(TownLife.workName(id))." : "\nTHEY'RE OUT IN TOWN."))
            return
        }
        let hearts = save.hearts(id)
        if let e = TownLife.events.filter({ $0.villager == id && $0.hearts <= hearts && !save.heartEvents.contains($0.key) }).min(by: { $0.hearts < $1.hearts }) {
            Game.shared.save.heartEvents.append(e.key)
            Game.shared.save.friendship[id, default: 0] += 3
            eventLines = e.lines
            eventGift = e.gift
            if id == "gus" && e.hearts == 2, let car = save.activeCar { Game.shared.save.fuel[car.id] = 1 }
            eventOpen = true
            dialogName.text = v.name.uppercased() + "  ·  \(hearts) HEARTS"
            showEventLine()
            Sound.play("Glass", volume: 0.4)
        } else {
            toast("\(v.name.uppercased()): " + ["OH, HELLO! IT'S LATE - SEE YOU TOMORROW.", "COME BY THE SHOP SOMETIME!", "GOODNIGHT, NEIGHBOUR."].randomElement()!)
        }
    }

    private func showEventLine() {
        guard !eventLines.isEmpty else { closeEvent(); return }
        dialogText.text = PixelFont.wrap(eventLines.removeFirst(), maxWidth: 500)
        dialogHint.text = eventLines.isEmpty ? "SPACE: THANK YOU!" : "SPACE: ..."
        dialog.isHidden = false
    }

    private func closeEvent() {
        eventOpen = false
        dialog.isHidden = true
        if let (id, n) = eventGift {
            Game.shared.save.add(id, n)
            let lost = SaveData.takeOverflow()
            toast("RECEIVED \(n) \((Good.byID[id]?.name ?? id).uppercased())!" + (lost > 0 ? "\n(YOUR BAG WAS FULL)" : ""))
        }
        eventGift = nil
        Game.shared.save.persist()
    }

    // MARK: Crab pots

    private func potReady(_ key: String) -> Bool { (Game.shared.save.crabPots[key] ?? Int.max) < Game.shared.save.day }

    private func potPoint(_ key: String) -> CGPoint {
        let p = key.split(separator: ",").compactMap { Int($0) }
        return world.center(p[0], p[1])
    }

    private func refreshPots() {
        for (key, _) in Game.shared.save.crabPots where potSprites[key] == nil {
            let s = SKSpriteNode()
            s.position = potPoint(key)
            s.zPosition = 3
            s.run(.repeatForever(.sequence([.moveBy(x: 0, y: 3, duration: 0.8), .moveBy(x: 0, y: -3, duration: 0.8)])))
            addChild(s)
            potSprites[key] = s
        }
        for (key, s) in potSprites { s.setPixelTexture(PropArt.crabPot(ready: potReady(key)), scale: 2) }
    }

    private func setCrabPot() {
        let game = Game.shared
        guard facingHabitat != nil else { toast("FACE THE WATER TO SET A CRAB POT"); return }
        let c = world.tileCoord(facingPoint)
        guard case .water(let ph) = world[c.0, c.1] else { toast("FACE THE WATER TO SET A CRAB POT"); return }
        if protectedBlock(ph) { return }
        let key = "\(c.0),\(c.1)"
        guard game.save.crabPots[key] == nil else { toast("THERE'S ALREADY A POT HERE"); return }
        guard game.save.take("tool.crabpot") else { toast("BUY CRAB POTS AT BAIT & TACKLE"); return }
        game.save.crabPots[key] = game.save.day
        refreshPots()
        toast("CRAB POT SET! CHECK IT TOMORROW.")
        Sound.play("Bottle", volume: 0.35)
    }

    private func emptyPot(_ key: String) {
        let game = Game.shared
        guard potReady(key) else { toast("NOTHING YET - CHECK BACK TOMORROW"); return }
        let c = key.split(separator: ",").compactMap { Int($0) }
        guard case .water(let h) = world[c[0], c[1]] else { return }
        let id = Shellfish.roll(h)
        guard game.save.bagRoom(id) >= 1 else { toast("YOUR BAG IS FULL!"); Sound.play("Funk", volume: 0.3); return }
        game.save.add(id)
        game.save.crabPots[key] = game.save.day
        refreshPots()
        toast("+1 \((Good.byID[id]?.name ?? id).uppercased())!")
        Sound.play("Purr", volume: 0.4)
    }

    private func pickUpPot(_ key: String) {
        let game = Game.shared
        guard game.save.bagRoom("tool.crabpot") >= 1 else { toast("YOUR BAG IS FULL!"); return }
        if potReady(key) { emptyPot(key) }
        game.save.crabPots[key] = nil
        game.save.add("tool.crabpot")
        potSprites[key]?.removeFromParent()
        potSprites[key] = nil
        toast("PICKED UP THE CRAB POT")
    }

    // MARK: Foraging

    /// Each morning a fresh set of seasonal finds is scattered around the valley and the islands.
    private func refreshForage() {
        let s = Game.shared.save
        guard forageBuiltDay != s.day, !forageTiles.isEmpty else { return }
        forageBuiltDay = s.day
        if s.foragedDay != s.day { Game.shared.save.foraged = []; Game.shared.save.foragedDay = s.day }
        for (_, f) in forageNodes { f.node.removeFromParent() }
        forageNodes = [:]
        var rng = SeededRNG(seed: UInt64(s.day * 7_717 + 3))
        for _ in 0..<22 {   // a handful of finds a day, spread over the whole valley
            let (x, y) = forageTiles[Int.random(in: 0..<forageTiles.count, using: &rng)]
            let roll = Double.random(in: 0..<1, using: &rng)
            let key = "\(x),\(y)"
            guard forageNodes[key] == nil, !Game.shared.save.foraged.contains(key) else { continue }
            let id = Forage.item(season: s.season, onSand: world[x, y] == .sand, island: world.island(x, y), roll: roll)
            let n = pixelSprite(GoodArt.icon(id), scale: 1.25)
            n.position = world.center(x, y)
            n.zPosition = depth(n.position.y)
            addChild(n)
            forageNodes[key] = (n, id)
        }
        placeMeteorite()
    }

    /// The morning after a meteor shower, a meteorite lies near the farm.
    private func placeMeteorite() {
        let s = Game.shared.save
        guard WorldEvent.on(day: s.day - 1) == .meteorShower else { return }
        let key = "meteor.\(s.day)"
        guard forageNodes[key] == nil, !s.foraged.contains(key) else { return }
        let n = pixelSprite(GoodArt.icon("forage.meteorite"), scale: 1.25)
        n.position = world.center(world.farmRect.x + world.farmRect.w + 3, world.farmRect.y + 4)
        n.zPosition = depth(n.position.y)
        n.run(.repeatForever(.sequence([.fadeAlpha(to: 0.6, duration: 0.5), .fadeAlpha(to: 1, duration: 0.5)])))
        addChild(n)
        forageNodes[key] = (n, "forage.meteorite")
    }

    private func pickForage(_ key: String) {
        let game = Game.shared
        guard let f = forageNodes[key] else { return }
        guard game.save.bagRoom(f.id) >= 1 else { toast("YOUR BAG IS FULL!"); Sound.play("Funk", volume: 0.3); return }
        game.save.add(f.id)
        game.save.foraged.append(key)
        f.node.run(.sequence([.group([.moveBy(x: 0, y: 20, duration: 0.25), .fadeOut(withDuration: 0.25)]), .removeFromParent()]))
        forageNodes[key] = nil
        toast("+1 \((Good.byID[f.id]?.name ?? f.id).uppercased())")
        Sound.play("Pop", volume: 0.35)
    }

    // MARK: Music

    private var musicClock = 0.0

    /// Chooses the tune for where you are: cold or warm seas, the fair in town, otherwise the season.
    private func updateMusic(_ dt: Double) {
        musicClock -= dt
        guard musicClock <= 0 else { return }
        musicClock = 1
        let s = Game.shared.save
        let here = inBoat ? (boatNode?.position ?? player.position) : (driving ? (carNode?.position ?? player.position) : player.position)
        let (x, y) = world.tileCoord(here)
        let track: Track
        if world.tile(at: here).habitat == .northSea || world.island(x, y) == "frost" { track = .coldSea }
        else if [.southSea, .atoll].contains(world.tile(at: here).habitat) || ["cay", "paradise"].contains(world.island(x, y) ?? "") { track = .warmSea }
        else if let f = Festival.on(day: s.day), f.isFair, world.inPlaza(here) { track = .fair }
        else { track = [Track.spring, .summer, .fall, .winter][s.season.rawValue] }
        Music.shared.play(track)
    }

    // MARK: Trolling

    /// Trolling speed zone for the current boat: steady cruising, not idling and not full throttle.
    private func trollSpeed() -> (speed: CGFloat, ok: Bool, label: String) {
        guard let b = Game.shared.save.boat else { return (0, false, "") }
        let sp = hypot(boatVel.dx, boatVel.dy), maxSp = CGFloat(b.speed * Game.shared.save.boatSpeedFactor) * 1.2
        if sp < maxSp * 0.2 { return (sp, false, "TOO SLOW") }
        if sp > maxSp * 0.7 { return (sp, false, "TOO FAST") }
        return (sp, true, "GOOD SPEED")
    }

    private func toggleTrolling() {
        guard inBoat, let b = Game.shared.save.boat else { return }
        guard b.motorized else { toast("YOU NEED A MOTORBOAT TO TROLL"); return }
        trolling.toggle()
        trollClock = 0
        if trolling {
            toast("TROLLING LINES OUT!\nBAIT: \(FishSpecies.depthNames[Game.shared.save.baitDepth]) (1/2/3) · CRUISE AT A STEADY SPEED")
        } else {
            toast("LINES REELED IN")
        }
        Sound.play("Tink", volume: 0.4)
    }

    private func troll(_ dt: Double) {
        guard trolling else { return }
        guard inBoat, let node = boatNode, let boat = Game.shared.save.boat, bigMap.isHidden, talking == nil, !wardenOpen else {
            if !inBoat { trolling = false }
            return
        }
        guard let h = world.tile(at: node.position).habitat, trollSpeed().ok, !WorldEvent.closed(h, day: Game.shared.save.day), !Habitat.protected.contains(h) || Game.shared.save.rangerRank >= Ranger.protectedRank else { return }
        trollClock += dt
        guard trollClock >= 1 else { return }
        trollClock = 0
        let s = Game.shared.save
        let chance = (1.0 / 14) * (school(near: node.position, within: 140) != nil ? 2.5 : 1) * (s.boatUpgrades.contains("holders") ? 1.5 : 1)
        guard Double.random(in: 0..<1) < chance else { return }
        if s.coolerFull { toast("COOLER FULL! LINES REELED IN."); trolling = false; return }
        if !s.hasLicense(.fishing) && Double.random(in: 0..<1) < Warden.fishChance * 2 { showWarden(.fishing); return }
        guard Game.shared.save.spend(Energy.cast) else { tired(); trolling = false; return }
        let luck = s.rodStats(h).luck + s.bonuses(habitat: h, onBoat: true).luck
        let fish = FishSpecies.pick(for: h, luck: luck, minutes: s.minutes, weather: s.weather, day: s.day, saltRod: s.hasSaltRod, depth: s.baitDepth)
        boatVel = .zero
        Sound.play("Ping", volume: 0.5)
        let scene = FishingScene(habitat: h, boat: boat, school: false)
        scene.trollStrike = fish
        Game.shared.fishingReturn = nil
        Game.shared.presentScene(scene)
    }

    // MARK: Game warden

    /// Every 10 seconds of driving a car or motorboat without the right license, the warden might pull you over.
    private func patrol(_ dt: Double) {
        wardenCooldown = max(0, wardenCooldown - dt)
        let s = Game.shared.save
        var need: License?
        if inBoat, s.boat?.motorized == true, hypot(boatVel.dx, boatVel.dy) > 30 { need = .boating }
        else if driving, hypot(carVel.dx, carVel.dy) > 30 { need = .driving }
        guard let l = need, !s.hasLicense(l), !wardenOpen, talking == nil, wardenCooldown <= 0 else { return }
        wardenClock += dt
        guard wardenClock >= 10 else { return }
        wardenClock = 0
        if Double.random(in: 0..<1) < Warden.vehicleChance { showWarden(l) }
    }

    private var wardenNode: SKSpriteNode?
    static let rangerOutfit = Outfit(hatStyle: .straw, hat: 0xA8844A, hatBand: 0x3A5A2A, shirt: 0x6A7A3A, shirt2: 0x4A5A2A, pattern: .plain,
                                     pants: 0x8A7A5A, pants2: 0x6A5A3A, shorts: false, hair: 0x4A3020, skin: 0xD8A070)

    /// The ranger strides in from off-screen and stops beside you.
    /// Walking pace shared by villagers and the ranger (points per second).
    static let walkSpeed: CGFloat = 70

    /// Returns how long the ranger takes to reach you.
    @discardableResult
    private func wardenArrives() -> TimeInterval {
        wardenNode?.removeFromParent()
        let here = inBoat ? (boatNode?.position ?? player.position) : (driving ? (carNode?.position ?? player.position) : player.position)
        let side: CGFloat = here.x > WorldMap.size.width / 2 ? -1 : 1
        let w = SKSpriteNode()
        w.anchorPoint = CGPoint(x: 0.5, y: 0)
        w.setPixelTexture(PlayerArt.texture(side > 0 ? .left : .right, frame: 0, outfit: Self.rangerOutfit), scale: 2)
        let stop = CGPoint(x: here.x + side * 56, y: here.y)
        let start: CGFloat = 180
        w.position = CGPoint(x: here.x + side * start, y: here.y)
        let walkTime = TimeInterval((start - 56) / Self.walkSpeed)
        w.zPosition = depth(here.y) + 0.01
        addChild(w)
        let dir: Dir = side > 0 ? .left : .right
        let frames = [1, 0, 2, 0].map { PlayerArt.texture(dir, frame: $0, outfit: Self.rangerOutfit) }
        w.run(.repeatForever(.animate(with: frames, timePerFrame: 0.12)), withKey: "walk")
        w.run(.sequence([.move(to: stop, duration: walkTime), .run { w.removeAction(forKey: "walk"); w.texture = PlayerArt.texture(.down, frame: 0, outfit: Self.rangerOutfit) }]))
        let badge = PixelLabel("RANGER", scale: 1.5, color: PColor(0xFFD23A))
        badge.position = CGPoint(x: 0, y: -8)
        w.addChild(badge)
        wardenNode = w
        return walkTime
    }

    func showWarden(_ l: License) {
        let game = Game.shared
        let walkTime = wardenArrives()
        wardenOpen = true
        wardenCooldown = 90
        carVel = .zero
        boatVel = .zero
        let expired = game.save.licenses[l.rawValue] != nil
        let what = ["FISHING", "DRIVING THAT BOAT", "DRIVING"][License.allCases.firstIndex(of: l)!]
        var line = "HOLD IT RIGHT THERE! YOU'RE \(what) WITHOUT A VALID \(l.name.uppercased())" + (expired ? " - YOURS HAS EXPIRED." : ".")
        let honorary = game.save.rangerRank >= 3
        let warnChance = game.save.rangerRank >= 1 ? 0.5 : Warden.warningChance  // local anglers get the benefit of the doubt
        if honorary || Double.random(in: 0..<1) < warnChance {
            game.save.rangerTrust = max(0, game.save.rangerTrust - 2)
            line += " I'LL LET YOU OFF WITH A WARNING THIS TIME. GET ONE AT THE TOWN HALL!"
            dialogHint.text = "SPACE: THANK YOU, OFFICER"
            Sound.play("Tink", volume: 0.4)
        } else {
            game.save.rangerTrust = max(0, game.save.rangerTrust - 5)
            let paid = game.save.payFine(l.fine)
            line += paid < l.fine ? " THAT'S A \(l.fine)G FINE... YOU ONLY HAVE \(paid)G? I'LL TAKE THAT." : " THAT'S A \(l.fine)G FINE."
            line += " THE TOWN HALL SELLS LICENSES."
            dialogHint.text = "SPACE: PAY \(paid)G"
            Sound.play("Funk", volume: 0.5)
            game.save.persist()
        }
        dialogName.text = "GAME WARDEN"
        dialogText.text = PixelFont.wrap(line, maxWidth: 500)
        // He speaks once he has walked up to you.
        run(.sequence([.wait(forDuration: walkTime), .run { [weak self] in if self?.wardenOpen == true { self?.dialog.isHidden = false } }]), withKey: "wardenTalk")
        setPrompt(nil)
        refreshHUD()
    }

    private func closeWarden() {
        removeAction(forKey: "wardenTalk")
        wardenOpen = false
        dialog.isHidden = true
        if let w = wardenNode {
            wardenNode = nil
            w.run(.sequence([.wait(forDuration: 0.3), .fadeOut(withDuration: 0.6), .removeFromParent()]))
        }
    }

    private func toggleCar() {
        guard let node = carNode else {
            toast(Game.shared.save.carsOwned.isEmpty ? "BUY A CAR AT THE AUTO SHOP IN TOWN!" : "PICK A CAR AT THE AUTO SHOP")
            return
        }
        if driving {
            driving = false
            for off in [CGPoint(x: 0, y: -34), CGPoint(x: 34, y: 0), CGPoint(x: -34, y: 0), CGPoint(x: 0, y: 40)] {
                let p = CGPoint(x: node.position.x + off.x, y: node.position.y + off.y)
                if canStand(p) { player.position = p; break }
            }
            player.isHidden = false
            Sound.play("Pop", volume: 0.3)
        } else if hypot(node.position.x - player.position.x, node.position.y - player.position.y) < 70 {
            driving = true
            player.isHidden = true
            carVel = .zero
            Sound.play("Purr", volume: 0.3)
        } else {
            toast("WALK TO YOUR CAR TO DRIVE IT")
        }
    }

    private func canStand(_ p: CGPoint) -> Bool {
        for (ox, oy) in [(-8.0, 0.0), (8.0, 0.0), (-8.0, 8.0), (8.0, 8.0)] {
            if !world.tile(at: CGPoint(x: p.x + ox, y: p.y + oy)).walkable { return false }
        }
        return true
    }

    private func dirVector(_ d: Dir) -> CGVector {
        switch d {
        case .up: return CGVector(dx: 0, dy: 1)
        case .down: return CGVector(dx: 0, dy: -1)
        case .left: return CGVector(dx: -1, dy: 0)
        case .right: return CGVector(dx: 1, dy: 0)
        }
    }

    /// Shortest walk between two points over the town's walkable tiles (streets, grass, paths).
    private func townRoute(from a: CGPoint, to b: CGPoint) -> [CGPoint] {
        let r = world.plazaRect
        let x0 = r.x - 3, x1 = r.x + r.w + 2, y0 = r.y - 3, y1 = r.y + r.h + 2
        let w = x1 - x0 + 1
        let s = world.tileCoord(a), g = world.tileCoord(b)
        func inside(_ x: Int, _ y: Int) -> Bool { x >= x0 && x <= x1 && y >= y0 && y <= y1 }
        guard inside(s.0, s.1), inside(g.0, g.1) else { return [b] }
        var parent = [Int](repeating: -1, count: w * (y1 - y0 + 1))
        let si = (s.1 - y0) * w + (s.0 - x0), gi = (g.1 - y0) * w + (g.0 - x0)
        parent[si] = si
        var queue = [si], head = 0
        while head < queue.count {
            let i = queue[head]; head += 1
            if i == gi { break }
            let x = i % w + x0, y = i / w + y0
            for (nx, ny) in [(x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)] where inside(nx, ny) && world[nx, ny].walkable {
                let ni = (ny - y0) * w + (nx - x0)
                if parent[ni] == -1 { parent[ni] = i; queue.append(ni) }
            }
        }
        guard parent[gi] != -1 else { return [b] }
        var pts: [CGPoint] = [], i = gi
        while i != si { pts.append(world.center(i % w + x0, i / w + y0)); i = parent[i] }
        return pts.reversed() + [b]
    }

    /// Villagers keep a daily routine: home at night, at work by day, strolling in the evening.
    private func updateNPCs(_ dt: Double) {
        let save = Game.shared.save
        let hour = Clock.hour(save.minutes)
        for n in npcs {
            let id = n.villager.id
            let spouse = save.spouse == id
            let mode = TownLife.mode(hour: hour, spouse: spouse)
            if mode != n.mode {
                let leavingHome = n.mode == .home || n.mode == nil
                n.mode = mode
                if leavingHome && mode != .home && !spouse { n.position = CGPoint(x: TownLife.home(of: id, in: world).x, y: TownLife.home(of: id, in: world).y - 20) }
                if spouse && mode == .work { n.position = randomPlazaPoint() }
                n.isHidden = false
                let goal = mode == .home ? TownLife.home(of: id, in: world) : (mode == .work ? TownLife.work(of: id, in: world) : randomPlazaPoint())
                n.path = (spouse && mode == .home) ? [] : townRoute(from: n.position, to: CGPoint(x: goal.x, y: goal.y - (mode == .home ? 4 : 22)))
                n.pause = 0
            }
            if spouse && mode == .home { n.isHidden = true; continue }
            n.nameTag.isHidden = n.isHidden || hypot(n.position.x - player.position.x, n.position.y - player.position.y) > 150
            if n === talking || n.isHidden { continue }
            if n.pause > 0 { n.pause -= dt; n.texture = PlayerArt.texture(n.dir, frame: 0, outfit: n.villager.outfit); continue }
            guard let next = n.path.first else {
                switch mode {
                case .home: n.isHidden = true                      // went inside for the night
                case .work: n.pause = Double.random(in: 3...8)     // minding the shop
                    if Double.random(in: 0..<1) < 0.4 { let w = TownLife.work(of: id, in: world); n.path = [CGPoint(x: w.x + CGFloat.random(in: -40...40), y: w.y - 22 - CGFloat.random(in: 0...20))] }
                case .roam: n.pause = Double.random(in: 1.5...5); n.path = townRoute(from: n.position, to: randomPlazaPoint())
                }
                continue
            }
            let dx = next.x - n.position.x, dy = next.y - n.position.y
            let dist = hypot(dx, dy)
            if dist < 4 { n.path.removeFirst(); continue }
            let step = min(dist, Self.walkSpeed * CGFloat(dt))
            n.position = CGPoint(x: n.position.x + dx / dist * step, y: n.position.y + dy / dist * step)
            n.dir = abs(dx) > abs(dy) ? (dx < 0 ? .left : .right) : (dy < 0 ? .down : .up)
            n.walk += dt * 7
            n.texture = PlayerArt.texture(n.dir, frame: [1, 0, 2, 0][Int(n.walk) % 4], outfit: n.villager.outfit)
            n.zPosition = depth(n.position.y)
        }
    }

    // MARK: Boat

    private func makeBoat(_ boat: Boat, at p: CGPoint) -> BoatNode {
        let n = BoatNode(kind: boat.kind)
        n.position = p
        n.zPosition = depth(p.y)
        addChild(n)
        return n
    }

    private func boatFits(_ p: CGPoint, _ boat: Boat) -> Bool {
        for (ox, oy) in [(-12.0, -8.0), (12.0, -8.0), (-12.0, 8.0), (12.0, 8.0)] {
            if !world.navigable(CGPoint(x: p.x + ox, y: p.y + oy), boat: boat) { return false }
        }
        return true
    }

    private func launchBoat() {
        let save = Game.shared.save
        if let problem = save.towProblem { toast(problem); Sound.play("Funk", volume: 0.3); return }
        guard driving else { toast("DRIVE YOUR CAR (C) TO THE WATER TO LAUNCH YOUR BOAT"); return }
        guard boatNode == nil else { toast("YOUR BOAT IS STILL IN THE WATER!\nDRIVE UP TO IT AND PRESS E TO LOAD IT"); Sound.play("Funk", volume: 0.3); return }
        guard let boat = save.boat, let h = facingHabitat else { return }
        guard boat.waters.contains(h) else {
            toast("YOUR \(boat.name.uppercased()) CAN'T HANDLE THE \(h.displayName.uppercased())!")
            Sound.play("Funk", volume: 0.3)
            return
        }
        let c = world.tileCoord(facingPoint)
        var spot = world.center(c.0, c.1)
        let v = dirVector(carNode?.dir ?? playerDir)
        if !boatFits(spot, boat) {
            let further = CGPoint(x: spot.x + v.dx * WorldMap.ts, y: spot.y + v.dy * WorldMap.ts)
            guard boatFits(further, boat) else { toast("TOO NARROW TO LAUNCH HERE"); return }
            spot = further
        }
        inBoat = true
        driving = false
        moored = false
        player.isHidden = true
        boatNode?.removeFromParent()
        boatNode = makeBoat(boat, at: spot)
        boatNode?.setDir(carNode?.dir ?? playerDir, force: true)
        boatVel = .zero
        syncTrailer()
        Sound.play("Bottle", volume: 0.35)
    }

    /// Where a car waits: in front of the garage once it's built, otherwise by the boat shed.
    private var parkingSpot: CGPoint {
        let d = world.building(Game.shared.save.garageBuilt ? .garage : .boatShed).door
        return CGPoint(x: d.x, y: d.y - 40)
    }

    private func refreshGarage() {
        let built = Game.shared.save.garageBuilt
        guard let s = garageSprite else { return }
        s.setPixelTexture(built ? PropArt.building(.garage) : PropArt.garageLot(), scale: 2)
        garageLabel?.text = built ? "GARAGE" : "GARAGE LOT"
        garageLabel?.position.y = s.position.y + s.size.height + 14
    }

    private func buildGarage() {
        let game = Game.shared
        let c = GarageCost.self
        guard game.save.coins >= c.coins, game.save.count("timber") >= c.timber, game.save.count("stone") >= c.stone else {
            toast("A GARAGE NEEDS \(c.coins)G, \(c.timber) TIMBER AND \(c.stone) STONE.\nYOU HAVE \(game.save.coins)G, \(game.save.count("timber")) TIMBER, \(game.save.count("stone")) STONE.")
            Sound.play("Funk", volume: 0.3)
            return
        }
        game.save.coins -= c.coins
        _ = game.save.take("timber", c.timber)
        _ = game.save.take("stone", c.stone)
        game.save.garageBuilt = true
        game.save.persist()
        refreshGarage()
        toast("YOU BUILT A GARAGE!\nPICK WHICH CAR TO DRIVE INSIDE.")
        Sound.play("Hero", volume: 0.5)
        refreshHUD()
    }

    /// The trailer only carries the boat while the boat isn't out in the water.
    private func syncTrailer() { carNode?.boatLoaded = boatNode == nil }

    private var nearMooredBoat: Bool {
        guard driving, moored, !inBoat, let b = boatNode, let c = carNode else { return false }
        return hypot(b.position.x - c.position.x, b.position.y - c.position.y) < 160
    }

    /// Winches the moored boat back onto the trailer.
    private func loadBoat() {
        guard nearMooredBoat, let b = boatNode else { return }
        if let problem = Game.shared.save.towProblem { toast(problem); return }
        b.run(.sequence([.fadeOut(withDuration: 0.25), .removeFromParent()]))
        boatNode = nil
        moored = false
        syncTrailer()
        toast("BOAT LOADED ON THE TRAILER!")
        Sound.play("Bottle", volume: 0.35)
    }

    private func goAshore() {
        guard let st = shoreTarget else { return }
        inBoat = false
        // The boat stays moored here so you can sail back (e.g. from Paradise Isle).
        moored = true
        player.isHidden = false
        player.position = st.0
        playerDir = st.1
        Sound.play("Pop", volume: 0.3)
    }

    private func updateBoat(_ dt: Double, _ ix: CGFloat, _ iy: CGFloat) {
        guard let node = boatNode, let boat = Game.shared.save.boat else { return }
        let t = CGFloat(dt)
        let len = max(1, sqrt(ix * ix + iy * iy))
        boatVel.dx += ix / len * 600 * t
        boatVel.dy += iy / len * 600 * t
        let drag = 1 - min(1, 1.8 * t)
        boatVel.dx *= drag
        boatVel.dy *= drag
        let sp = sqrt(boatVel.dx * boatVel.dx + boatVel.dy * boatVel.dy)
        let empty = boat.motorized && Game.shared.save.fuelLevel(boat.id) <= 0
        let maxSp = CGFloat(boat.speed * Game.shared.save.boatSpeedFactor) * 1.2 * (empty ? 0.2 : 1)
        let start = node.position
        if sp > maxSp { boatVel.dx *= maxSp / sp; boatVel.dy *= maxSp / sp }
        let nx = node.position.x + boatVel.dx * t
        if boatFits(CGPoint(x: nx, y: node.position.y), boat) { node.position.x = nx } else { boatVel.dx *= -0.3 }
        let ny = node.position.y + boatVel.dy * t
        if boatFits(CGPoint(x: node.position.x, y: ny), boat) { node.position.y = ny } else { boatVel.dy *= -0.3 }
        if sp > 25 {
            if abs(boatVel.dx) > abs(boatVel.dy) * 1.2 { node.setDir(boatVel.dx < 0 ? .left : .right) }
            else if abs(boatVel.dy) > abs(boatVel.dx) * 1.2 { node.setDir(boatVel.dy < 0 ? .down : .up) }
        }
        node.zPosition = depth(node.position.y - 10)
        lantern.position = node.position
        if boat.motorized { useFuel(boat.id, name: boat.name, from: start, to: node.position, range: Game.shared.save.boatRange(boat)) }
        wakeTimer -= dt
        if sp > 60 && wakeTimer <= 0 {
            wakeTimer = 0.07
            let w = pixelSprite(PropArt.ripple(frame: 0), scale: 2)
            let back = CGVector(dx: -boatVel.dx / sp, dy: -boatVel.dy / sp)
            w.position = CGPoint(x: node.position.x + back.dx * 30 + CGFloat.random(in: -4...4), y: node.position.y + back.dy * 22 - 6 + CGFloat.random(in: -3...3))
            w.zPosition = 3
            addChild(w)
            w.run(.sequence([.group([.scale(to: 2, duration: 0.7), .fadeOut(withDuration: 0.7)]), .removeFromParent()]))
        }
    }

    private func updateCamera() {
        let W = WorldMap.size.width, H = WorldMap.size.height
        let focus = inBoat ? (boatNode?.position ?? player.position) : (driving ? (carNode?.position ?? player.position) : player.position)
        cam.position = CGPoint(x: min(max(focus.x, 640), W - 640), y: min(max(focus.y, 400), H - 400))
        miniDot.position = miniPoint(focus)
    }

    // MARK: Schools

    private func updateSchools(_ dt: Double) {
        schoolTimer -= dt
        guard schoolTimer <= 0 else { return }
        schoolTimer = Double.random(in: 2...4)
        schools.removeAll { $0.parent == nil }
        // Schools are common but not guaranteed: when a water's last school swims off,
        // it stays quiet for a while before new fish gather (feeding frenzies never go quiet).
        let counts = Dictionary(grouping: schools, by: { $0.name ?? "" }).mapValues(\.count)
        if quietUntil.isEmpty {
            for h in schoolSpotsByWater.keys where Double.random(in: 0..<1) < 0.35 { quietUntil[h] = clock + Double.random(in: 10...60) }
        }
        let frenzy = WorldEvent.frenzyWater(day: Game.shared.save.day)
        for h in schoolSpotsByWater.keys where (lastSchoolCounts[h.rawValue] ?? 0) > 0 && (counts[h.rawValue] ?? 0) == 0 && h != frenzy {
            quietUntil[h] = clock + Double.random(in: 20...90)
        }
        lastSchoolCounts = counts
        let short = schoolSpotsByWater.keys.filter { (counts[$0.rawValue] ?? 0) < schoolTarget($0) && ($0 == frenzy || (quietUntil[$0] ?? 0) <= clock) }
        guard let h = short.min(by: { (counts[$0.rawValue] ?? 0) < (counts[$1.rawValue] ?? 0) }),
              let c = schoolSpotsByWater[h]?.randomElement() else { return }
        if short.count > 1 { schoolTimer = 0.25 }  // stock every water quickly, then settle down
        let s = SKSpriteNode()
        s.name = h.rawValue
        s.setPixelTexture(PropArt.school(frame: 0), scale: 2)
        s.position = world.center(c.0, c.1)
        s.zPosition = 3
        s.alpha = 0
        addChild(s)
        s.run(.repeatForever(.animate(with: (0..<4).map { PropArt.school(frame: $0) }, timePerFrame: 0.18)))
        s.run(.sequence([.fadeIn(withDuration: 1), .wait(forDuration: Double.random(in: 60...110)), .fadeOut(withDuration: 1.5), .removeFromParent()]))
        schools.append(s)
    }

    // MARK: Fish finder

    private func buildFinder(above mini: CGPoint, mapHeight mh: CGFloat) {
        finder.position = CGPoint(x: mini.x, y: mini.y + mh / 2 + 12 + 10 + 122)
        finder.isHidden = true
        hud.addChild(finder)
        finder.addChild(panelSprite(204, 244, scale: 2, style: .dark))
        let title = PixelLabel("FISH FINDER", scale: 2, color: .gold)
        title.position = CGPoint(x: 0, y: 104)
        finder.addChild(title)
        let screen = pixelSprite(Tex.get("finder.screen") {
            let n = 80, c = 40.0
            let b = PixelBuffer(n, n)
            b.ellipse(c, c, 40, 40, PColor(0x3A4A44))
            b.ellipse(c, c, 38, 38, PColor(0x082A18))
            let ring = PColor(0x1E6A3A)
            for r in [12.7, 25.3] {
                for k in 0..<160 {
                    let a = Double(k) / 160 * 2 * .pi
                    b.set(Int(c + cos(a) * r), Int(c + sin(a) * r), ring)
                }
            }
            for i in 4..<76 where i % 2 == 0 { b.set(i, 40, ring); b.set(40, i, ring) }
            return b
        }, scale: 2)
        screen.position = CGPoint(x: 0, y: 12)
        finder.addChild(screen)
        finderSweep.color = PColor(0x5AF28A, 150).ns
        finderSweep.size = CGSize(width: finderRadius - 2, height: 2)
        finderSweep.anchorPoint = CGPoint(x: 0, y: 0.5)
        finderSweep.position = screen.position
        finder.addChild(finderSweep)
        let you = SKSpriteNode(color: .white, size: CGSize(width: 6, height: 6))
        you.position = screen.position
        finder.addChild(you)
        finderLabel.position = CGPoint(x: 0, y: -96)
        finder.addChild(finderLabel)
    }

    private func updateFinder(_ dt: Double) {
        let save = Game.shared.save
        guard save.fishFinder, inBoat, bigMap.isHidden, let boatPos = boatNode?.position else { finder.isHidden = true; return }
        finder.isHidden = false
        finderSweep.zRotation -= CGFloat(dt) * 2.6
        let sweep = finderSweep.zRotation
        let live = schools.filter { $0.parent != nil }
        while finderBlips.count < live.count + 1 {
            let b = SKSpriteNode(color: .white, size: CGSize(width: 6, height: 6))
            finder.addChild(b)
            finderBlips.append(b)
        }
        finderBlips.forEach { $0.isHidden = true }

        var nearest: (d: CGFloat, dx: CGFloat, dy: CGFloat)?
        var anyReachable = false
        for (i, s) in live.enumerated() {
            let dx = s.position.x - boatPos.x, dy = s.position.y - boatPos.y
            let d = hypot(dx, dy)
            var reachable = true
            if case .water(let h) = world.tile(at: s.position), let boat = save.boat { reachable = boat.waters.contains(h) }
            if reachable {
                anyReachable = true
                if nearest == nil || d < nearest!.d { nearest = (d, dx, dy) }
            }
            guard d <= finderRange else { continue }
            let blip = finderBlips[i]
            blip.isHidden = false
            blip.position = CGPoint(x: snap(dx / finderRange * finderRadius, 2), y: 12 + snap(dy / finderRange * finderRadius, 2))
            blip.color = (reachable ? PColor(0xFFE05A) : PColor(0x6A7A70)).ns
            // Blips flare as the sweep passes, then fade.
            var behind = (sweep - atan2(dy, dx)).truncatingRemainder(dividingBy: 2 * .pi)
            if behind < 0 { behind += 2 * .pi }
            blip.alpha = max(0.35, 1 - (2 * .pi - behind) / (2 * .pi) * 1.3)
        }
        // Schools beyond range show as a dim marker on the rim.
        if let n = nearest, n.d > finderRange {
            let edge = finderBlips[live.count]
            edge.isHidden = false
            edge.color = PColor(0xFFE05A).ns
            edge.alpha = 0.55
            edge.position = CGPoint(x: snap(n.dx / n.d * (finderRadius - 4), 2), y: 12 + snap(n.dy / n.d * (finderRadius - 4), 2))
        }
        if let n = nearest {
            let dirs = ["E", "NE", "N", "NW", "W", "SW", "S", "SE"]
            var a = atan2(n.dy, n.dx); if a < 0 { a += 2 * .pi }
            let dir = dirs[Int((a / (.pi / 4)).rounded()) % 8]
            let m = Int(n.d / WorldMap.ts)
            finderLabel.text = m < 3 ? "SCHOOL HERE!" : "SCHOOL \(m)M \(dir)"
        } else {
            finderLabel.text = live.isEmpty || !anyReachable ? "NO SCHOOLS" : ""
        }
    }

    private func school(near p: CGPoint, within r: CGFloat) -> SKSpriteNode? {
        schools.first { $0.parent != nil && hypot($0.position.x - p.x, $0.position.y - p.y) < r }
    }

    // MARK: Farm & trees

    private func plotKey(_ x: Int, _ y: Int) -> String { "\(x),\(y)" }

    private func refreshPlot(_ key: String) {
        let parts = key.split(separator: ",").compactMap { Int($0) }
        guard parts.count == 2 else { return }
        let (x, y) = (parts[0], parts[1])
        let p = Game.shared.save.plots[key]
        if plotNodes[key] == nil {
            let soil = SKSpriteNode(), crop = SKSpriteNode()
            soil.position = world.center(x, y)
            soil.zPosition = 1
            crop.anchorPoint = CGPoint(x: 0.5, y: 0)
            crop.position = CGPoint(x: world.center(x, y).x, y: CGFloat(y) * WorldMap.ts + 2)
            crop.zPosition = depth(crop.position.y)
            addChild(soil)
            addChild(crop)
            plotNodes[key] = (soil, crop)
        }
        let (soil, crop) = plotNodes[key]!
        guard let p, p.tilled else { soil.isHidden = true; crop.isHidden = true; return }
        soil.isHidden = false
        soil.setPixelTexture(FarmArt.soil(watered: p.wateredDay == Game.shared.save.day), scale: 2)
        if let cid = p.crop, let c = Crop.byID[cid] {
            crop.isHidden = false
            crop.setPixelTexture(FarmArt.crop(c, stage: p.stage, dead: p.dead), scale: 2)
        } else {
            crop.isHidden = true
        }
    }

    private func farmPrompt(_ key: String) -> String {
        let s = Game.shared.save
        guard let p = s.plots[key], p.tilled else {
            let h = Tools.level(.hoe, s)
            return "SPACE: TILL SOIL" + (Tools.tillArea(h) > 1 ? " ×\(Tools.tillArea(h))" : "") + "  (-\(Tools.tillEnergy(h)) ENERGY)"
        }
        guard let cid = p.crop, let c = Crop.byID[cid] else {
            if let seed = s.selectedSeed { return "SPACE: PLANT \(seed.name.uppercased())" + (seed.seasons.contains(s.season) ? "" : " (OUT OF SEASON!)") + "   Q: CHANGE SEED" }
            return "NO SEEDS - BUY SOME AT THE MARKET"
        }
        if p.dead { return "SPACE: CLEAR WITHERED \(c.name.uppercased())" }
        if p.mature { return "SPACE: HARVEST \(c.name.uppercased())" }
        if p.wateredDay != s.day { return "SPACE: WATER \(c.name.uppercased())  (\(c.days - p.growth) DAYS LEFT)" }
        return "\(c.name.uppercased()): WATERED  ·  \(c.days - p.growth) DAYS LEFT"
    }

    private func doFarm(_ key: String) {
        let game = Game.shared
        var p = game.save.plots[key] ?? Plot(tilled: false)
        if !p.tilled {
            let hoe = Tools.level(.hoe, game.save)
            guard game.save.spend(Tools.tillEnergy(hoe)) else { tired(); return }
            p = Plot()
            if game.save.weather.isWet { p.wateredDay = game.save.day }
            Sound.play("Pop", volume: 0.25)
            // Better hoes till extra tiles in the facing direction
            let parts = key.split(separator: ",").compactMap { Int($0) }
            let v = dirVector(playerDir)
            for i in 1..<Tools.tillArea(hoe) {
                let (x, y) = (parts[0] + Int(v.dx) * i, parts[1] + Int(v.dy) * i)
                let k2 = plotKey(x, y)
                guard world[x, y] == .soil, game.save.plots[k2]?.tilled != true else { continue }
                var extra = Plot()
                if game.save.weather.isWet { extra.wateredDay = game.save.day }
                game.save.plots[k2] = extra
                refreshPlot(k2)
            }
        } else if let cid = p.crop, let c = Crop.byID[cid] {
            if p.dead {
                p.crop = nil; p.dead = false; p.growth = 0
            } else if p.mature {
                let n = Double.random(in: 0...1) < 0.2 ? 2 : 1
                guard game.save.bagRoom(c.produceID) >= n else { toast("YOUR BAG IS FULL!\nSTORE THINGS IN A CHEST OR SELL THEM."); Sound.play("Funk", volume: 0.3); return }
                game.save.add(c.produceID, n)
                p.crop = nil; p.growth = 0
                toast("+\(n) \(c.name.uppercased())")
                Sound.play("Purr", volume: 0.35)
            } else if p.wateredDay != game.save.day {
                guard game.save.spend(Energy.water) else { tired(); return }
                p.wateredDay = game.save.day
                Sound.play("Bottle", volume: 0.2)
                if let sp = plotNodes[key]?.0 { splashAt(sp.position) }
            } else { return }
        } else {
            guard let seed = game.save.selectedSeed else { toast("NO SEEDS! BUY SOME AT THE MARKET"); return }
            game.save.take(seed.seedID)
            p.crop = seed.id
            p.growth = 0
            p.dead = !seed.seasons.contains(game.save.season)
            Sound.play("Tink", volume: 0.3)
        }
        game.save.plots[key] = p
        refreshPlot(key)
        refreshHUD()
    }

    private func splashAt(_ p: CGPoint) {
        for _ in 0..<5 {
            let d = SKSpriteNode(color: PColor(0x8AC8F2).ns, size: CGSize(width: 4, height: 4))
            d.position = p
            d.zPosition = 30
            addChild(d)
            d.run(.sequence([.moveBy(x: CGFloat.random(in: -14...14), y: CGFloat.random(in: 4...16), duration: 0.25), .fadeOut(withDuration: 0.15), .removeFromParent()]))
        }
    }

    private func chop(_ key: String) {
        guard let entry = treeSprites[key] else { return }
        let (sprite, t) = entry
        let axe = Tools.level(.axe, Game.shared.save)
        guard Game.shared.save.spend(Tools.chopEnergy(axe)) else { tired(); return }
        let hits = (chopHits[key] ?? 0) + 1
        chopHits[key] = hits
        Sound.play("Pop", volume: 0.3)
        sprite.run(.sequence([.moveBy(x: 4, y: 0, duration: 0.04), .moveBy(x: -8, y: 0, duration: 0.06), .moveBy(x: 4, y: 0, duration: 0.04)]))
        let needed = t.kind == .bush ? 1 : Tools.chopHits(axe)
        guard hits >= needed else { return }
        let gain: Int
        switch t.kind {
        case .oak: gain = Int.random(in: 3...5)
        case .pine: gain = Int.random(in: 3...4)
        case .palm: gain = 2
        case .dead, .bush: gain = 1
        }
        Game.shared.save.add("timber", gain + axe)
        let left = SaveData.takeOverflow()
        if left > 0 {
            dropItem("timber", left, at: CGPoint(x: (CGFloat(t.x) + 0.5) * WorldMap.ts, y: CGFloat(t.y) * WorldMap.ts + 6))
            toast("YOUR BAG IS FULL!\n\(left) TIMBER DROPPED - MAKE ROOM AND WALK OVER IT.")
        }
        Game.shared.save.removedTrees[key] = Game.shared.save.day
        world.setTile(t.x, t.y, .grass)
        treeSprites[key] = nil
        chopHits[key] = nil
        sprite.run(.sequence([.group([.rotate(byAngle: playerDir == .left ? 1.4 : -1.4, duration: 0.4), .fadeOut(withDuration: 0.5)]), .removeFromParent()]))
        toast("+\(gain + axe) TIMBER")
        Sound.play("Frog", volume: 0.3)
        refreshHUD()
    }

    // MARK: Interaction

    private func updateInteraction() {
        let save = Game.shared.save
        facingHabitat = nil
        shoreTarget = nil
        action = .none
        guard talking == nil, !wardenOpen, !eventOpen else { setPrompt(nil); return }

        if inBoat, let node = boatNode {
            let here = world.tile(at: node.position)
            facingHabitat = here.habitat ?? (here == .bridge ? .river : nil)
            facingPoint = node.position
            for d in [node.dir, .up, .down, .left, .right] {
                let v = dirVector(d)
                let p = CGPoint(x: node.position.x + v.dx * 34, y: node.position.y + v.dy * 30 - 8)
                let c = world.tileCoord(p)
                if world[c.0, c.1].walkable && world[c.0, c.1] != .bridge {
                    let target = world.center(c.0, c.1)
                    if canStand(CGPoint(x: target.x, y: target.y - 8)) { shoreTarget = (CGPoint(x: target.x, y: target.y - 8), d); break }
                }
            }
            var parts: [String] = []
            if let h = facingHabitat {
                action = .fish(h)
                parts.append("SPACE: FISH FROM BOAT")
                parts.append("BITES: \(FishSpecies.activityLabel(FishSpecies.activity(h, minutes: save.minutes, weather: save.weather, day: save.day, saltRod: save.hasSaltRod)).0)")
            }
            if trolling { parts.insert("TROLLING · \(FishSpecies.depthNames[save.baitDepth]) BAIT (1/2/3) · \(trollSpeed().label) · T: REEL IN", at: 0) }
            else if save.boat?.motorized == true { parts.append("T: TROLL") }
            if shoreTarget != nil { parts.append("E: GO ASHORE") }
            if nearFuelDock {
                let g = save.gasNeeded.boat
                parts.append(g > 0.01 ? "F: FUEL DOCK (\(gasCost(g))G)" : "F: FUEL DOCK (FULL)")
            }
            if school(near: node.position, within: 90) != nil { parts.append("* FISH SCHOOL! *") }
            setPrompt(parts.isEmpty ? nil : parts.joined(separator: "    "))
            return
        }

        if driving, let node = carNode {
            let v = dirVector(node.dir)
            var parts = ["C: GET OUT"]
            if nearGasPumps {
                action = .gas
                let need = save.gasNeeded
                let g = need.car + need.boat
                parts.append(g > 0.01 ? "SPACE: FILL UP\(need.boat > 0.01 ? " CAR + BOAT" : "") (\(gasCost(g))G)" : "TANKS FULL")
            }
            if nearMooredBoat, let b = save.boat { parts.append("E: LOAD \(b.name.uppercased()) ON TRAILER") }
            for dist in [44.0, 64.0] as [CGFloat] {
                let p = CGPoint(x: node.position.x + v.dx * dist, y: node.position.y + 10 + v.dy * dist)
                if let h = world.tile(at: p).habitat {
                    facingHabitat = h
                    facingPoint = p
                    if let problem = save.towProblem { parts.append(problem) }
                    else if boatNode != nil { if !nearMooredBoat { parts.append("(YOUR BOAT IS STILL IN THE WATER)") } }
                    else if let b = save.boat { parts.append(b.waters.contains(h) ? "E: LAUNCH \(b.name.uppercased())" : "(\(b.name.uppercased()) CAN'T GO ON THE \(h.displayName.uppercased()))") }
                    break
                }
            }
            setPrompt(parts.joined(separator: "    "))
            return
        }

        let pp = player.position
        if let (key, s) = potSprites.min(by: { hypot($0.value.position.x - pp.x, $0.value.position.y - pp.y) < hypot($1.value.position.x - pp.x, $1.value.position.y - pp.y) }),
           hypot(s.position.x - pp.x, s.position.y - pp.y) < 60 {
            action = .pot(key)
            setPrompt(potReady(key) ? "SPACE: EMPTY CRAB POT   X: PICK IT UP" : "CRAB POT (CHECK IT TOMORROW)   X: PICK IT UP")
            return
        }
        if let (key, f) = forageNodes.first(where: { hypot($0.value.node.position.x - pp.x, $0.value.node.position.y - pp.y) < 34 }) {
            action = .forage(key)
            setPrompt("SPACE: PICK UP \((Good.byID[f.id]?.name ?? "").uppercased())")
            return
        }
        if let b = boatNode, moored, hypot(b.position.x - pp.x, b.position.y - pp.y) < 90 {
            setPrompt("E: BOARD YOUR MOORED BOAT")
            return
        }
        let doorNames: [BuildingKind: String] = [.tackle: "ENTER BAIT & TACKLE (FISHING)", .general: "ENTER HARDWARE (TOOLS)", .cottageA: "ENTER BOUTIQUE (CLOTHES)",
                                                 .cottageB: "ENTER MARKET (SEEDS & FOOD)", .cottageC: "ENTER HOME GOODS (FURNITURE)",
                                                 .boatShed: "BOAT SHED (CHOOSE BOAT TO TOW)", .autos: "ENTER AUTO SHOP (CARS & TRAILERS)", .townHall: "ENTER TOWN HALL (LICENSES)", .gas: "GAS STATION (DRIVE UP TO FILL UP)", .villa: "KNOCK ON THE DOOR", .house: "ENTER HOME", .mine: "ENTER THE MINE", .shed: "USE WORKSHOP (WELDING)"]
        for b in world.buildings {
            let garageName = save.garageBuilt ? "ENTER GARAGE (CHOOSE YOUR CAR)" : "BUILD A GARAGE (\(GarageCost.coins)G · \(GarageCost.timber) TIMBER · \(GarageCost.stone) STONE)"
            let smokeName = save.smokehouseBuilt ? "USE THE SMOKEHOUSE" + (save.smokerReady ? " (FISH READY!)" : "") : "BUILD A SMOKEHOUSE (1500G · 30 TIMBER · 15 STONE)"
            guard let name = b.kind == .garage ? garageName : (b.kind == .smokehouse ? smokeName : doorNames[b.kind]), hypot(b.door.x - pp.x, b.door.y - pp.y) < 56 else { continue }
            action = .door(b.kind)
            setPrompt("SPACE: \(name)")
            return
        }
        if let f = Festival.on(day: save.day), f.isFair,
           let i = fairTents.indices.first(where: { hypot(fairTents[$0].x - pp.x, fairTents[$0].y - pp.y) < 56 }) {
            let h = Clock.hour(save.minutes)
            let open = h >= 9 && h < 18
            action = open ? .fair(i) : .none
            setPrompt(open ? "SPACE: \(FairScene.boothTitles[i]) (\(FairScene.boothCosts[i]))  ·  \(save.fairTokens) STAR TOKENS" : "THE \(f.name.uppercased()) OPENS 9 AM - 6 PM")
            return
        }
        if !dogNode.isHidden && hypot(dogNode.position.x - pp.x, dogNode.position.y - pp.y) < 40 {
            action = .dog
            setPrompt(save.dogAdopted ? (save.dogPetDay == save.day ? "BISCUIT IS HAPPY" : "SPACE: PET BISCUIT") : "SPACE: ADOPT THE PUPPY")
            return
        }
        for spot in IslandSpot.allCases {
            let c = world.center(spot.tile.0, spot.tile.1)
            let at = CGPoint(x: c.x, y: c.y - (spot.solid ? WorldMap.ts : 0))
            guard hypot(at.x - pp.x, at.y - pp.y) < 50 else { continue }
            if spot == .bottle && bottleSprite?.isHidden == true { continue }
            action = .island(spot)
            setPrompt(["SPACE: TALK TO KEEPER MAE (LIGHTHOUSE)", "SPACE: ENTER THE OLD WHALER'S CABIN", "SPACE: DIG AT THE X", "SPACE: OPEN THE MESSAGE IN A BOTTLE"][IslandSpot.allCases.firstIndex(of: spot)!])
            return
        }
        if hypot(world.mailboxSpot.x - pp.x, world.mailboxSpot.y - pp.y) < 46 {
            action = .mail
            setPrompt("SPACE: READ THE MORNING PAPER" + (save.paperReadDay < save.day ? " (NEW!)" : ""))
            return
        }
        if hypot(world.boardSpot.x - pp.x, world.boardSpot.y - pp.y) < 50 {
            action = .board
            setPrompt("SPACE: TOWN BOARD (CONTESTS & HELP WANTED)")
            return
        }
        if let n = npcs.first(where: { !$0.isHidden && hypot($0.position.x - pp.x, $0.position.y - pp.y) < 48 }) {
            action = .talk(n)
            setPrompt("SPACE: TALK TO \(n.villager.name.uppercased())" + (n.bubble.isHidden ? "" : "  (HAS A REQUEST!)"))
            return
        }

        let v = dirVector(playerDir)
        for dist in [20.0, 36.0] as [CGFloat] {
            let p = CGPoint(x: pp.x + v.dx * dist, y: pp.y + 6 + v.dy * dist)
            let (tx, ty) = world.tileCoord(p)
            switch world[tx, ty] {
            case .water(let h):
                facingHabitat = h
                facingPoint = p
                action = .fish(h)
                let act = FishSpecies.activity(h, minutes: save.minutes, weather: save.weather, day: save.day, saltRod: save.hasSaltRod)
                var parts = ["SPACE: FISH (\(h.displayName.uppercased()))", "BITES: \(FishSpecies.activityLabel(act).0)"]
                if let boat = save.boat, save.towProblem == nil, boat.waters.contains(h) { parts.append("(DRIVE HERE TO LAUNCH \(boat.name.uppercased()))") }
                if school(near: p, within: 100) != nil { parts.append("* SCHOOL! *") }
                setPrompt(parts.joined(separator: "    "))
                return
            case .tree(let k):
                let key = plotKey(tx, ty)
                guard treeSprites[key] != nil else { continue }
                action = .chop(key)
                let names: [TreeKind: String] = [.oak: "OAK", .pine: "PINE", .palm: "PALM", .dead: "DEAD TREE", .bush: "BUSH"]
                setPrompt("SPACE: CHOP \(names[k]!)  (-\(Tools.chopEnergy(Tools.level(.axe, save))) ENERGY)")
                return
            case .soil where dist == 20:
                let key = plotKey(tx, ty)
                action = .farm(key)
                setPrompt(farmPrompt(key))
                return
            default:
                continue
            }
        }
        setPrompt(nil)
    }

    /// Mirror Lake is protected: only trusted anglers may fish it.
    private func protectedBlock(_ h: Habitat) -> Bool {
        if WorldEvent.closed(h, day: Game.shared.save.day) {
            toast("RED TIDE! \(h.spotName.uppercased()) IS CLOSED TO FISHING TODAY.")
            Sound.play("Funk", volume: 0.3)
            return true
        }
        guard Habitat.protected.contains(h), Game.shared.save.rangerRank < Ranger.protectedRank else { return false }
        toast("\(h.spotName.uppercased()) IS A PROTECTED WATER.\nRANGER RANK \(Ranger.names[Ranger.protectedRank]) NEEDED (SEE THE TOWN HALL).")
        Sound.play("Funk", volume: 0.3)
        return true
    }

    private func startFishing(_ h: Habitat) {
        if protectedBlock(h) { return }
        let save = Game.shared.save
        let charterOK = inBoat && save.boat?.charter == true && save.charter?.water == h
        if save.coolerFull && !charterOK { toast("COOLER FULL! SELL OR STORE YOUR FISH"); Sound.play("Funk", volume: 0.3); return }
        let origin = inBoat ? (boatNode?.position ?? facingPoint) : facingPoint
        let sch = school(near: origin, within: inBoat ? 90 : 100)
        sch?.run(.sequence([.fadeOut(withDuration: 0.3), .removeFromParent()]))
        Sound.play("Pop")
        Game.shared.fishingReturn = nil
        Game.shared.showFishing(h, boat: inBoat ? save.boat : nil, school: sch != nil)
    }

    // MARK: Dialogue

    private func openDialog(_ n: NPCNode) {
        if let e = TownLife.talkEvent(for: n.villager.id, save: Game.shared.save) {
            Game.shared.save.heartEvents.append(e.key)
            Game.shared.save.friendship[n.villager.id, default: 0] += 3
            eventLines = e.lines
            eventGift = e.gift
            eventOpen = true
            dialogName.text = n.villager.name.uppercased() + "  ·  \(Game.shared.save.hearts(n.villager.id)) HEARTS"
            showEventLine()
            Sound.play("Glass", volume: 0.4)
            return
        }
        talking = n
        let dx = player.position.x - n.position.x, dy = player.position.y - n.position.y
        n.dir = abs(dx) > abs(dy) ? (dx < 0 ? .left : .right) : (dy < 0 ? .down : .up)
        n.texture = PlayerArt.texture(n.dir, frame: 0, outfit: n.villager.outfit)
        let s = Game.shared.save
        let v = n.villager
        let hearts = s.hearts(v.id)
        let status = s.spouse == v.id ? "  ·  YOUR SPOUSE" : (s.engaged == v.id ? "  ·  ENGAGED!" : "")
        dialogName.text = v.name.uppercased() + "  ·  HEARTS \(hearts)/10" + status
        var extra = "   G: GIFT" + (s.giftedDay[v.id] == s.day ? " (DONE TODAY)" : "")
        if v.female && s.spouse == nil && s.engaged == nil {
            extra += hearts >= Romance.proposeHearts ? (s.count(Romance.pendant) > 0 ? "   P: PROPOSE!" : "   (BUY A PROMISE PENDANT AT THE BOUTIQUE)") : ""
        }
        if let r = s.requests.first(where: { $0.npc == n.villager.id }) {
            let have = r.isFish ? s.fishCount(r.item) : s.count(r.item)
            dialogText.text = PixelFont.wrap("COULD YOU BRING ME \(r.qty) \(r.itemName.uppercased()) BY \(GameCalendar.label(r.due))? I'LL PAY \(r.reward)G - WAY MORE THAN THE STORE!", maxWidth: 500)
            dialogHint.text = (have >= r.qty ? "SPACE: GIVE \(r.qty) \(r.itemName.uppercased()) (+\(r.reward)G)" : "YOU HAVE \(have)/\(r.qty)") + extra + "   ESC: CLOSE"
        } else {
            var line = v.lines.randomElement()!.uppercased()
            if s.spouse == v.id {
                line = ["HI HONEY! WORK AT THE \(v.job.uppercased()) WAS BUSY TODAY.", "DON'T FORGET TO KEEP THE FRIDGE STOCKED!",
                        "THE KIDS LOVE YOUR FISH STORIES.", "I'M SO HAPPY WE GOT MARRIED."].randomElement()!.uppercased()
            } else if hearts >= 6 && v.female {
                line = ["I ALWAYS LOOK FORWARD TO SEEING YOU.", "YOU'RE SWEET, YOU KNOW THAT?", "WANT TO WATCH THE SUNSET SOMETIME?"].randomElement()!
            }
            dialogText.text = PixelFont.wrap(line, maxWidth: 500)
            dialogHint.text = "SPACE: CLOSE" + extra
        }
        dialog.isHidden = false
        Sound.play("Tink", volume: 0.3)
    }

    private func propose(_ n: NPCNode) {
        let game = Game.shared
        let v = n.villager
        guard v.female, game.save.spouse == nil, game.save.engaged == nil else { return }
        guard game.save.hearts(v.id) >= Romance.proposeHearts else { toast("YOU NEED \(Romance.proposeHearts) HEARTS TO PROPOSE"); return }
        guard game.save.take(Romance.pendant) else { toast("YOU NEED A PROMISE PENDANT (BOUTIQUE)"); return }
        game.save.engaged = v.id
        game.save.weddingDay = game.save.day + 1
        game.save.persist()
        closeDialog()
        Sound.play("Hero", volume: 0.5)
        toast("\(v.name.uppercased()): YES! YES!\nTHE WEDDING IS TOMORROW MORNING!")
    }

    /// Full-screen labelled map.
    private func toggleBigMap() {
        guard bigMap.isHidden, let tex = mapTexture else { bigMap.isHidden = true; return }
        bigMap.removeAllChildren()
        // Parchment sheet with a wooden-framed map, like a hand-drawn valley map.
        bigMap.addChild(panelSprite(1240, 780, scale: 4))
        let title = inkLabel("VALLEY MAP", scale: 4)
        title.position = CGPoint(x: -100, y: 340)
        bigMap.addChild(title)
        let mw: CGFloat = 940, mh: CGFloat = 940 * WorldMap.size.height / WorldMap.size.width
        let k = mw / WorldMap.size.width
        let mapX: CGFloat = -110, mapY: CGFloat = -18
        let frame = panelSprite(mw + 28, mh + 28, scale: 2, style: .wood)
        frame.position = CGPoint(x: mapX, y: mapY)
        bigMap.addChild(frame)
        let map = SKSpriteNode(texture: tex, size: CGSize(width: mw, height: mh))
        map.position = CGPoint(x: mapX, y: mapY)
        bigMap.addChild(map)
        func pt(_ p: CGPoint) -> CGPoint { CGPoint(x: mapX - mw / 2 + p.x * k, y: mapY - mh / 2 + p.y * k) }

        // Labels sit on little dark plates and shuffle around so none overlap.
        var taken: [CGRect] = []
        let labels = SKNode()
        func label(_ text: String, _ p: CGPoint, _ color: PColor, dot: Bool = true) {
            let at = pt(p)
            if dot {
                let d = SKSpriteNode(color: color.ns, size: CGSize(width: 8, height: 8))
                d.position = at
                bigMap.addChild(d)
            }
            let l = PixelLabel(text, scale: 2, color: color)
            let w = l.size.width + 14, h: CGFloat = 24
            let tries: [CGPoint] = [(0, 18), (0, -18), (0, 36), (0, -36), (w / 2 + 8, 0), (-w / 2 - 8, 0), (w / 2 + 8, 22), (-w / 2 - 8, 22),
                                    (w / 2 + 8, -22), (-w / 2 - 8, -22), (0, 54), (0, -54), (0, 72), (0, -72), (w / 2 + 8, 44), (-w / 2 - 8, -44)]
                .map { CGPoint(x: at.x + $0.0, y: at.y + $0.1) }
            let spot = tries.first { c in !taken.contains { $0.intersects(CGRect(x: c.x - w / 2, y: c.y - h / 2, width: w, height: h)) } } ?? tries[0]
            taken.append(CGRect(x: spot.x - w / 2, y: spot.y - h / 2, width: w, height: h))
            let plate = SKSpriteNode(color: PColor(0x1E1A2E, 200).ns, size: CGSize(width: w, height: h))
            plate.position = spot
            labels.addChild(plate)
            l.position = spot
            labels.addChild(l)
        }
        let r = world.plazaRect
        label("TOWN", world.center(r.x + r.w / 2, r.y + r.h / 2), .gold, dot: false)
        for s in world.signs { label(s.habitat.spotName.uppercased(), world.center(s.waterTile.0, s.waterTile.1), PColor(0x8AE8FF)) }
        var names: [BuildingKind: String] = [.house: "HOME", .mine: "MINE", .boatShed: "BOAT SHED", .shed: "WORKSHOP"]
        if Game.shared.save.garageBuilt { names[.garage] = "GARAGE" }
        for b in world.buildings { if let n = names[b.kind] { label(n, b.door, b.kind == .house ? PColor(0x8AFF8A) : .gold) } }
        for (name, p) in world.zones { label(name, p, PColor(0xFF9AE8)) }
        label("FARM", world.center(world.farmRect.x + world.farmRect.w / 2, world.farmRect.y + world.farmRect.h / 2), PColor(0x8AFF8A), dot: false)

        // Town stores: numbered pins on the map, names in the legend.
        let stores: [(BuildingKind, String)] = [(.tackle, "BAIT & TACKLE"), (.cottageA, "BOUTIQUE"), (.cottageB, "MARKET"), (.general, "HARDWARE"),
                                                (.cottageC, "HOME GOODS"), (.autos, "AUTO SHOP"), (.townHall, "TOWN HALL"), (.gas, "GAS STATION")]
        let legend = SKNode()
        legend.position = CGPoint(x: 488, y: 120)
        bigMap.addChild(legend)
        let lp = panelSprite(220, 440, scale: 2, style: .slot)
        legend.addChild(lp)
        let lt = inkLabel("TOWN STORES", scale: 2)
        lt.position = CGPoint(x: 0, y: 196)
        legend.addChild(lt)
        for (i, (kind, name)) in stores.enumerated() {
            let b = world.building(kind)
            let d = SKSpriteNode(color: PColor(0xFFD23A).ns, size: CGSize(width: 6, height: 6))
            d.position = pt(b.door)
            bigMap.addChild(d)
            let l = inkLabel("· \(name)", scale: 2, align: .left)
            l.position = CGPoint(x: -96, y: 162 - CGFloat(i) * 30)
            legend.addChild(l)
        }
        let key = inkLabel("KEY", scale: 2)
        key.position = CGPoint(x: 0, y: -100)
        legend.addChild(key)
        for (i, (c, t)) in [(PColor(0x8AE8FF), "FISHING SPOT"), (PColor(0xFF9AE8), "OFFSHORE"), (PColor(0xFF3B3B), "YOU")].enumerated() {
            let d = SKSpriteNode(color: c.ns, size: CGSize(width: 10, height: 10))
            d.position = CGPoint(x: -88, y: -128 - CGFloat(i) * 26)
            legend.addChild(d)
            let l = inkLabel(t, scale: 2, align: .left)
            l.position = CGPoint(x: -72, y: -128 - CGFloat(i) * 26)
            legend.addChild(l)
        }

        let focus = inBoat ? (boatNode?.position ?? player.position) : (driving ? (carNode?.position ?? player.position) : player.position)
        bigMapDot = SKSpriteNode(color: PColor(0xFF3B3B).ns, size: CGSize(width: 12, height: 12))
        bigMapDot.position = pt(focus)
        bigMapDot.run(.repeatForever(.sequence([.fadeAlpha(to: 0.2, duration: 0.3), .fadeAlpha(to: 1, duration: 0.3)])))
        bigMap.addChild(bigMapDot)
        bigMap.addChild(labels)
        let help = inkLabel("M / ESC: CLOSE MAP", scale: 2, color: PColor(0x9A6A3A))
        help.position = CGPoint(x: 500, y: -340)
        bigMap.addChild(help)
        bigMap.isHidden = false
        Sound.play("Tink", volume: 0.3)
    }

    private func closeDialog() {
        talking = nil
        dialog.isHidden = true
    }

    private func dialogSpace() {
        guard let n = talking else { return }
        let game = Game.shared
        if let i = game.save.requests.firstIndex(where: { $0.npc == n.villager.id }) {
            let r = game.save.requests[i]
            let ok = r.isFish ? game.save.takeFish(r.item, r.qty) : game.save.take(r.item, r.qty)
            if ok {
                game.save.coins += r.reward
                game.save.friendship[r.npc, default: 0] += 1
                game.save.requests.remove(at: i)
                game.save.persist()
                Sound.play("Hero", volume: 0.4)
                closeDialog()
                toast("\(n.villager.name.uppercased()): THANK YOU!\n+\(r.reward)G")
                refreshHUD()
                return
            }
        }
        closeDialog()
    }

    // MARK: Atmosphere

    private func updateAtmosphere(_ dt: Double) {
        let save = Game.shared.save
        let (c, a) = Clock.lighting(save.minutes, weather: save.weather)
        darkness.color = c.ns
        darkness.alpha = CGFloat(a)
        let night = CGFloat(max(0, min(1, (a - 0.12) / 0.43)))
        for (g, k) in glows { g.alpha = night * k }
        lantern.alpha = night * 0.3
        if shownWeather != save.weather { buildWeather(save.weather) }
        if shownSeason != save.season { applySeason(save.season) }
        let t = CGFloat(dt)
        let snowing = save.weather == .snow
        for d in drops {
            d.position.x -= (snowing ? 40 + sin(CGFloat(clock) * 2 + d.position.y * 0.02) * 30 : (save.weather == .storm ? 320 : 180)) * t
            d.position.y -= (snowing ? 110 : (save.weather == .storm ? 1100 : 800)) * t
            if d.position.y < -420 { d.position.y += 860; d.position.x = CGFloat.random(in: -660...760) }
        }
        if save.weather == .storm {
            lightningTimer -= dt
            if lightningTimer <= 0 {
                lightningTimer = Double.random(in: 6...14)
                flash.removeAllActions()
                flash.run(.sequence([.fadeAlpha(to: 0.7, duration: 0.05), .fadeAlpha(to: 0.1, duration: 0.1),
                                     .fadeAlpha(to: 0.5, duration: 0.05), .fadeOut(withDuration: 0.4)]))
                run(.sequence([.wait(forDuration: 0.6), .run { Sound.play("Submarine", volume: 0.25) }]))
            }
        }
    }

    private func applySeason(_ season: Season) {
        shownSeason = season
        bgSprite.color = PColor(0xE8B070).ns
        bgSprite.colorBlendFactor = season == .fall ? 0.18 : 0
        frost.alpha = season == .winter ? 0.32 : 0
        for (s, t) in treeSprites.values {
            switch (season, t.kind) {
            case (.fall, .oak), (.fall, .bush):
                s.color = [PColor(0xE8823A), PColor(0xD8A83A), PColor(0xC8482A)][abs(t.x + t.y) % 3].ns
                s.colorBlendFactor = 0.55
            case (.winter, .oak), (.winter, .bush), (.winter, .pine):
                s.color = PColor(0xB8C8D8).ns
                s.colorBlendFactor = t.kind == .pine ? 0.35 : 0.6
            default:
                s.colorBlendFactor = 0
            }
        }
    }

    private func buildWeather(_ w: Weather) {
        shownWeather = w
        weatherLayer.removeAllChildren()
        drops.removeAll()
        switch w {
        case .rain, .storm:
            for _ in 0..<(w == .storm ? 170 : 100) {
                let d = SKSpriteNode(color: PColor(0xA8C8F0, 170).ns, size: CGSize(width: 3, height: 15))
                d.zRotation = 0.25
                d.position = CGPoint(x: CGFloat.random(in: -660...760), y: CGFloat.random(in: -420...440))
                weatherLayer.addChild(d)
                drops.append(d)
            }
        case .snow:
            for _ in 0..<140 {
                let d = SKSpriteNode(color: PColor(0xFFFFFF, 230).ns, size: CGSize(width: 6, height: 6))
                d.position = CGPoint(x: CGFloat.random(in: -660...760), y: CGFloat.random(in: -420...440))
                weatherLayer.addChild(d)
                drops.append(d)
            }
        case .fog:
            let veil = SKSpriteNode(color: PColor(0xDDE2E8).ns, size: CGSize(width: 1400, height: 900))
            veil.alpha = 0.3
            weatherLayer.addChild(veil)
            for i in 0..<6 {
                let f = SKSpriteNode(texture: Tex.glow())
                f.size = CGSize(width: 700, height: 360)
                f.alpha = 0.35
                f.position = CGPoint(x: CGFloat(i) * 300 - 750, y: CGFloat.random(in: -300...300))
                weatherLayer.addChild(f)
                f.run(.repeatForever(.sequence([.moveBy(x: 260, y: 0, duration: 14), .moveBy(x: -260, y: 0, duration: 14)])))
            }
        case .cloudy:
            for i in 0..<4 {
                let s = SKSpriteNode(texture: Tex.glow())
                s.size = CGSize(width: 800, height: 420)
                s.color = .black
                s.colorBlendFactor = 1
                s.alpha = 0.16
                s.position = CGPoint(x: CGFloat(i) * 500 - 900, y: CGFloat.random(in: -250...250))
                weatherLayer.addChild(s)
                s.run(.repeatForever(.sequence([.moveBy(x: 1800, y: 0, duration: 60), .moveBy(x: -1800, y: 0, duration: 0)])))
            }
        case .sunny:
            break
        }
    }

    // MARK: - Input

    override func keyPressed(_ key: UInt16) {
        if !bigMap.isHidden {
            if key == Key.m || key == Key.esc || key == Key.space { bigMap.isHidden = true }
            return
        }
        if let n = talking {
            if key == Key.space || key == Key.ret || key == Key.enter { dialogSpace() }
            if key == Key.esc { closeDialog() }
            if key == Key.g {
                if Game.shared.save.giftedDay[n.villager.id] == Game.shared.save.day { toast("YOU ALREADY GAVE A GIFT TODAY"); return }
                closeDialog()
                Game.shared.presentScene(GiftScene(npc: n.villager.id))
            }
            if key == Key.p { propose(n) }
            return
        }
        if wardenOpen {
            if key == Key.space || key == Key.ret || key == Key.enter || key == Key.esc { closeWarden() }
            return
        }
        if eventOpen {
            if key == Key.space || key == Key.ret || key == Key.enter { showEventLine() }
            return
        }
        switch key {
        case Key.space, Key.ret, Key.enter:
            switch action {
            case .fish(let h):
                if driving { return }
                guard Game.shared.save.energy >= Energy.cast else { tired(); return }
                startFishing(h)
            case .chop(let k): chop(k)
            case .farm(let k): doFarm(k)
            case .door(let b):
                Sound.play("Pop")
                switch b {
                case .tackle: Game.shared.showShop(.tackle)
                case .general: Game.shared.showShop(.hardware)
                case .cottageA: Game.shared.showShop(.boutique)
                case .cottageB: Game.shared.showShop(.market)
                case .cottageC: Game.shared.showShop(.homeGoods)
                case .boatShed: Game.shared.presentScene(BoatShedScene(size: Game.sceneSize))
                case .autos: Game.shared.showShop(.autos)
                case .townHall: Game.shared.showShop(.townHall)
                case .smokehouse:
                    if Game.shared.save.smokehouseBuilt { Game.shared.presentScene(SmokehouseScene(size: Game.sceneSize)) } else { buildSmokehouse() }
                case .garage:
                    if Game.shared.save.garageBuilt { Game.shared.presentScene(GarageScene(size: Game.sceneSize)) } else { buildGarage() }
                case .gas: toast("DRIVE YOUR CAR UP TO THE PUMPS TO FILL UP.\nBOATS: USE THE FUEL DOCK AT THE PIER.")
                case .villa: knockOnVilla()
                case .house: Game.shared.showHouse()
                case .mine: Game.shared.enterMine()
                case .shed:
                    if Game.shared.save.hasWelder { Game.shared.showCraft(.welder) }
                    else { toast("AN EMPTY WORKSHOP SHED.\nBUY A WELDING MACHINE AT HARDWARE!") }
                default: break
                }
            case .board: Sound.play("Pop"); Game.shared.showBoard()
            case .gas: fillUp(car: true, boat: true)
            case .mail: Sound.play("Pop"); Game.shared.presentScene(NewspaperScene(size: Game.sceneSize))
            case .pot(let key): emptyPot(key)
            case .island(let spot): useIsland(spot)
            case .dog: petDog()
            case .fair(let i): Sound.play("Pop", volume: 0.3); Game.shared.presentScene(FairScene.booth(i))
            case .forage(let key): pickForage(key)
            case .talk(let n): openDialog(n)
            case .none: break
            }
        case Key.e:
            if inBoat { goAshore() }
            else if let b = boatNode, moored, !driving, hypot(b.position.x - player.position.x, b.position.y - player.position.y) < 90 {
                inBoat = true
                moored = false
                player.isHidden = true
                boatVel = .zero
                Sound.play("Bottle", volume: 0.35)
            }
            else if nearMooredBoat { loadBoat() }
            else if facingHabitat != nil { launchBoat() }
        case Key.c:
            if !inBoat { toggleCar() }
        case Key.f:
            if nearFuelDock { fillUp(car: false, boat: true) }
        case Key.t:
            if inBoat { toggleTrolling() }
        case Key.h:
            Game.shared.presentScene(HelpScene(returnTo: self))
        case Key.n:
            Music.shared.toggle()
            toast(Music.shared.enabled ? "MUSIC ON" : "MUSIC OFF")
        case Key.p:
            if !inBoat && !driving { setCrabPot() }
        case Key.x:
            if case .pot(let key) = action { pickUpPot(key) }
        case Key.one, Key.two, Key.three:
            if inBoat {
                Game.shared.save.baitDepth = [Key.one, Key.two, Key.three].firstIndex(of: key)!
                toast("BAIT DEPTH: \(FishSpecies.depthNames[Game.shared.save.baitDepth])")
            }
        case Key.q:
            let s = Game.shared.save.ownedSeeds
            if s.isEmpty { toast("NO SEEDS - BUY SOME AT THE MARKET") } else { Game.shared.save.seedIdx = (Game.shared.save.seedIdx + 1) % s.count }
            Sound.play("Tink", volume: 0.25)
            refreshHUD()
        case Key.i: Game.shared.showInventory()
        case Key.j: Game.shared.showJournal()
        case Key.g: Game.shared.showGear(.lure)
        case Key.m: toggleBigMap()
        case Key.esc: Game.shared.showTitle()
        default: break
        }
    }

    // MARK: - Placement helpers

    func placeAt(_ door: CGPoint) { debugWalk(to: CGPoint(x: door.x, y: door.y - 24), facing: .down) }
    func placeAtHome() { placeAt(world.houseDoor) }

    func debugWalk(to p: CGPoint, facing d: Dir) {
        inBoat = false
        boatNode?.removeFromParent()
        boatNode = nil
        moored = false
        syncTrailer()
        driving = false
        player.isHidden = false
        player.position = p
        playerDir = d
        refreshSeasonArt(); refreshForage(); refreshFestival(); refreshPots()
        updateCamera()
    }

    /// Snapshot helper: sit in the car at a point (optionally with the boat moored nearby).
    func debugDrive(at p: CGPoint, facing d: Dir, mooredBoatAt b: CGPoint? = nil) {
        syncCar()
        guard let node = carNode else { return }
        debugWalk(to: p, facing: d)
        node.position = p
        node.setDir(d, force: true)
        driving = true
        player.isHidden = true
        if let b, let boat = Game.shared.save.boat {
            boatNode = makeBoat(boat, at: b)
            moored = true
            syncTrailer()
        }
        updateCamera()
    }

    /// Snapshot helper: run the school spawner until every water is stocked; returns schools per water.
    func debugStockSchools() -> [String: Int] {
        quietUntil = [Habitat.lake: .infinity]   // keep the snapshot deterministic: fill everything but one water
        for _ in 0..<200 { schoolTimer = 0; updateSchools(0) }
        return Dictionary(grouping: schools.filter { $0.parent != nil }, by: { $0.name ?? "?" }).mapValues(\.count)
    }

    /// Snapshot helper: fill the water around the boat with schools.
    func debugSchoolsNearBoat() {
        guard let b = boatNode?.position else { return }
        let near = schoolSpots.filter { hypot(world.center($0.0, $0.1).x - b.x, world.center($0.0, $0.1).y - b.y) < finderRange * 0.9 }.shuffled().prefix(5)
        for c in near {
            let s = SKSpriteNode()
            s.setPixelTexture(PropArt.school(frame: 0), scale: 2)
            s.position = world.center(c.0, c.1)
            s.zPosition = 3
            addChild(s)
            schools.append(s)
        }
        schoolTimer = 999
    }

    func debugBoard(_ h: Habitat) {
        guard let boat = Game.shared.save.boat else { return }
        for (x, y) in schoolSpots where world[x, y] == .water(h) {
            let p = world.center(x, y)
            guard boatFits(p, boat) else { continue }
            inBoat = true
            player.isHidden = true
            boatNode?.removeFromParent()
            boatNode = makeBoat(boat, at: p)
            boatNode?.setDir(.right, force: true)
            updateCamera()
            return
        }
    }
}

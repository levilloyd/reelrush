import SpriteKit

/// Version shown on the title screen and the help pages.
let gameVersion = "V1.0"

/// "How to Play": controls, getting started, where things are, and the valley's calendar.
final class HelpScene: BaseScene {
    private let returnTo: SKScene?
    private var page = 0
    private var built = false
    private let content = SKNode()

    init(returnTo: SKScene?) {
        self.returnTo = returnTo
        super.init(size: Game.sceneSize)
    }
    required init?(coder: NSCoder) { fatalError() }

    private static let pages: [(title: String, lines: [String])] = [
        ("CONTROLS", [
            "ARROWS / WASD - WALK, DRIVE AND STEER YOUR BOAT",
            "SPACE - DO THE OBVIOUS THING: FISH, CHOP, FARM, OPEN DOORS, TALK, BUY",
            "E - LAUNCH, BOARD OR LEAVE A BOAT · LOAD THE BOAT ON YOUR TRAILER",
            "C - GET IN OR OUT OF YOUR CAR",
            "1 / 2 / 3 - BAIT DEPTH: SHALLOW, MID, DEEP (BEFORE CASTING OR WHILE BOATING)",
            "T - TROLL FROM A MOTORBOAT · TAKE BOOKS FROM THE BOOKSHELF",
            "P - SET A CRAB POT (FACE WATER) · X - PICK A CRAB POT UP",
            "F - FUEL DOCK AT THE PIER (IN A BOAT)",
            "Q - CHOOSE SEEDS · I - BACKPACK · G - GEAR · J - FISH JOURNAL",
            "M - VALLEY MAP · N - MUSIC ON/OFF · H - THIS HELP · ESC - BACK / MENU",
        ]),
        ("GETTING STARTED", [
            "1. WALK TO THE WATER AND PRESS SPACE TO CAST. STOP THE BAR IN THE GOLD ZONE.",
            "2. WHEN THE BOBBER DIPS, PRESS SPACE, THEN KEEP THE FISH IN YOUR GREEN ZONE.",
            "3. SELL FISH AT BAIT & TACKLE IN TOWN. CHECK THE NEWSPAPER IN YOUR MAILBOX",
            "   EACH MORNING FOR PRICES, WEATHER AND WHAT THE TOWN WANTS.",
            "4. YOUR FIRST FISHING LICENSE IS FREE FOR 2 WEEKS - RENEW IT AT THE TOWN HALL.",
            "   NO LICENSE? THE GAME WARDEN MIGHT SEE YOU AND FINE YOU.",
            "5. WORKING COSTS ENERGY. EAT FOOD (I) OR SLEEP AT HOME TO RECOVER.",
            "6. BUY BETTER RODS, LURES AND BAIT, THEN A CAR, A TRAILER AND A BOAT.",
            "7. COOK AT THE STOVE AT HOME - EACH RECIPE NEEDS ITS OWN FISH SPECIES.",
        ]),
        ("WHERE THINGS ARE", [
            "HOME (WEST): HOUSE, MAILBOX, FARM, GARAGE, BOAT SHED, WORKSHOP, SMOKEHOUSE",
            "TOWN: BAIT & TACKLE, HARDWARE, BOUTIQUE, MARKET, HOME GOODS, AUTO SHOP,",
            "   TOWN HALL (LICENSES & RANGER RANK), GAS STATION, TOWN BOARD (CONTESTS)",
            "NORTH: THE MINE, GLACIER TARN, MISTY FALLS, EMBER SPRINGS, MIRROR LAKE",
            "EAST: CORAL BAY, THE DEEP SEA PIER, THEN THE OPEN SEA BY BOAT:",
            "   KELP FOREST, ABYSSAL TRENCH, PARADISE ISLE (TRAWLER OR YACHT)",
            "FAR EAST: FROSTHOLM ISLE (COLD), GULL ROCK (TEMPERATE), TURTLE COVE (WARM)",
            "   - EACH WITH ITS OWN SEA, ISLAND WATER AND A SECRET TO FIND",
            "PRESS M ANY TIME FOR THE FULL VALLEY MAP.",
        ]),
        ("SEASONS & EVENTS", [
            "EACH SEASON IS 14 DAYS. FISH, CROPS AND FORAGE CHANGE WITH THE SEASON.",
            "SPRING & HARVEST FAIRS (DAY 10 OF SPRING AND FALL): GAME TENTS AROUND TOWN.",
            "MIDSUMMER FISHING DERBY AND ICE FISHING FESTIVAL: ENTER AT THE TOWN BOARD.",
            "RARE EVENTS: RED TIDES, WHALES OFF THE PIER, METEOR SHOWERS, FEEDING FRENZIES.",
            "FISH LEGALLY TO RAISE YOUR RANGER RANK AND UNLOCK PROTECTED MIRROR LAKE.",
            "MAKE FRIENDS: TALK, GIVE GIFTS, AND VISIT NEIGHBOURS AT 2, 5 AND 8 HEARTS.",
            "BISCUIT THE PUPPY WAITS BY YOUR MAILBOX - SHE'D LOVE A HOME.",
        ]),
    ]

    override func sceneDidAppear() {
        guard !built else { return }
        built = true
        backgroundColor = PColor(0x2A1408).ns
        let paper = panelSprite(1264, 788, scale: 4)
        paper.position = CGPoint(x: 640, y: 400)
        addChild(paper)
        addChild(content)
        draw()
    }

    private func draw() {
        content.removeAllChildren()
        let p = Self.pages[page]
        let t = inkLabel("HOW TO PLAY · \(p.title)", scale: 5)
        t.position = CGPoint(x: 640, y: 730)
        content.addChild(t)
        for (i, line) in p.lines.enumerated() {
            let l = inkLabel(line, scale: 2, align: .left)
            l.position = CGPoint(x: 90, y: 640 - CGFloat(i) * 52)
            content.addChild(l)
        }
        let help = inkLabel("←→: PAGE \(page + 1)/\(Self.pages.count)   ESC: BACK   ·   REEL RUSH \(gameVersion)", scale: 2, color: PColor(0x9A6A3A))
        help.position = CGPoint(x: 640, y: 44)
        content.addChild(help)
    }

    override func keyPressed(_ key: UInt16) {
        switch key {
        case Key.left, Key.a: page = max(0, page - 1); draw()
        case Key.right, Key.d, Key.space: page = min(Self.pages.count - 1, page + 1); draw()
        case Key.esc, Key.h:
            if let r = returnTo { Game.shared.presentScene(r) } else { Game.shared.showTitle() }
        default: break
        }
    }
}

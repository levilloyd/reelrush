import SpriteKit

/// Where each villager lives and works, and the little scenes they share as friendship grows.
enum TownLife {
    enum Mode { case home, work, roam }

    /// Villa (by variant) each villager calls home; Amelie lives above the Market, Pete in the back of Bait & Tackle.
    static let villaOwner: [Int: String] = [0: "marina", 1: "lars", 2: "rosa", 3: "gus", 4: "ivy"]
    static func home(of id: String, in w: WorldMap) -> CGPoint {
        if let (v, _) = villaOwner.first(where: { $0.value == id }), let b = w.buildings.first(where: { $0.kind == .villa && $0.variant == v }) { return b.door }
        return w.building(id == "amelie" ? .cottageB : .tackle).door
    }
    static func work(of id: String, in w: WorldMap) -> CGPoint {
        switch id {
        case "marina": return w.building(.tackle).door
        case "rosa", "amelie": return w.building(.cottageB).door
        case "ivy": return w.building(.cottageA).door
        case "lars": return w.building(.general).door
        case "gus": return w.building(.autos).door
        default: return CGPoint(x: (126.5) * WorldMap.ts, y: 80.5 * WorldMap.ts)  // Old Pete's bench in the square
        }
    }
    static func workName(_ id: String) -> String {
        ["marina": "BAIT & TACKLE", "rosa": "THE MARKET", "amelie": "THE MARKET KITCHEN", "ivy": "THE BOUTIQUE", "lars": "HARDWARE", "gus": "THE AUTO SHOP", "pete": "THE TOWN SQUARE"][id] ?? "TOWN"
    }

    /// Home overnight, at work through the day, out and about in the evening.
    static func mode(hour: Double, spouse: Bool) -> Mode {
        if spouse { return hour >= 8 && hour < 18 ? .work : .home }
        if hour < 8 || hour >= 21 { return .home }
        return hour < 17 ? .work : .roam
    }

    struct HeartEvent {
        let villager: String
        let hearts: Int
        let lines: [String]
        let gift: (String, Int)?
        var key: String { "\(villager).\(hearts)" }
    }

    static let events: [HeartEvent] = [
        HeartEvent(villager: "marina", hearts: 2, lines: [
            "OH! HI! COME IN - MIND THE TACKLE BOXES.",
            "I TIE MY OWN FLIES AT NIGHT. THE SHOP ONES ARE FINE, BUT MINE CATCH MORE TROUT.",
            "HERE, HAVE A COFFEE. YOU LOOK LIKE YOU'VE BEEN UP SINCE DAWN."], gift: ("food.coffee", 1)),
        HeartEvent(villager: "marina", hearts: 5, lines: [
            "MY DAD FISHED THE FROST SEA FOR THIRTY YEARS.",
            "HE SWORE THE GREENLAND SHARK ONLY RISES ON WINTER NIGHTS, AND ONLY FOR A SALT-WATER ROD.",
            "I NEVER SAW ONE. MAYBE YOU WILL."], gift: ("dish.chowder", 1)),
        HeartEvent(villager: "marina", hearts: 8, lines: [
            "I'VE BEEN SAVING SOMETHING FOR YOU.",
            "IT'S A HONEY CAKE FROM MY DAD'S OLD RECIPE. HE ALWAYS BAKED ONE BEFORE A BIG TRIP.",
            "GO CATCH SOMETHING LEGENDARY, OKAY?"], gift: ("food.cake", 1)),
        HeartEvent(villager: "lars", hearts: 2, lines: [
            "COME ON IN. EXCUSE THE SAWDUST.",
            "THESE ARE THE PLANS FOR MY CABIN UP BY MIRROR LAKE. ONE DAY.",
            "TAKE SOME OF THIS TIMBER - I CUT TOO MUCH AGAIN."], gift: ("timber", 10)),
        HeartEvent(villager: "lars", hearts: 5, lines: [
            "THERE USED TO BE A SAWMILL ON WILLOW RIVER WHEN I WAS A BOY.",
            "THE OLD IRON FROM IT STILL TURNS UP. I SMELTED A COUPLE OF BARS FOR YOU."], gift: ("ironbar", 2)),
        HeartEvent(villager: "lars", hearts: 8, lines: [
            "I CARVED YOUR NAME INTO THE TOWN BENCH. HOPE THAT'S ALRIGHT.",
            "YOU'RE PART OF THIS VALLEY NOW, FRIEND."], gift: ("food.cake", 1)),
        HeartEvent(villager: "rosa", hearts: 2, lines: [
            "PERFECT TIMING - THE KETTLE JUST BOILED.",
            "I GROW MY OWN MINT ON THE WINDOWSILL. TAKE A SALAD FOR THE ROAD."], gift: ("food.salad", 1)),
        HeartEvent(villager: "rosa", hearts: 5, lines: [
            "MY GRANDMOTHER FARMED YOUR LAND, YOU KNOW. LONG BEFORE YOU CAME.",
            "SHE SAID THE SOIL THERE REMEMBERS WHO LOOKS AFTER IT.",
            "I'M GLAD IT'S YOU."], gift: ("food.bread", 2)),
        HeartEvent(villager: "rosa", hearts: 8, lines: [
            "THE WHOLE MARKET TALKS ABOUT YOUR FISH, YOU KNOW.",
            "I BAKED THIS FOR YOU. YOU'RE FAMILY HERE."], gift: ("food.cake", 1)),
        HeartEvent(villager: "gus", hearts: 2, lines: [
            "HEY! COME IN, DON'T TRIP ON THE CARBURETOR.",
            "I TOPPED UP YOUR TANK ON THE WAY HOME. DON'T MENTION IT."], gift: nil),
        HeartEvent(villager: "gus", hearts: 5, lines: [
            "WANT A SECRET? BELOW LEVEL FIFTEEN THE MINE WALLS TURN PURPLE.",
            "THAT'S WHERE THE RUBIES AND DIAMONDS HIDE. BRING COAL - YOU'LL NEED IT."], gift: ("coal", 10)),
        HeartEvent(villager: "gus", hearts: 8, lines: [
            "I FOUND THIS IN AN OLD ENGINE BLOCK. PURE GOLD.",
            "BEST CUSTOMER I'VE EVER HAD - TAKE IT."], gift: ("goldbar", 1)),
        HeartEvent(villager: "ivy", hearts: 2, lines: [
            "OH, VISITORS! SORRY, PINS EVERYWHERE.",
            "I'M SEWING A COAT FOR THE SPRING FAIR. HAVE A COFFEE WHILE I FINISH THIS HEM."], gift: ("food.coffee", 1)),
        HeartEvent(villager: "ivy", hearts: 5, lines: [
            "LOOK - GEM BUTTONS! THE AMETHYST ONES ARE MY FAVOURITE.",
            "I HAVE A SPARE. MAYBE YOU'LL FIND A USE FOR IT."], gift: ("amethyst", 1)),
        HeartEvent(villager: "ivy", hearts: 8, lines: [
            "I MADE YOU SOMETHING... WELL, I WAS GOING TO SEW IT ONTO A SCARF.",
            "BUT IT SUITS YOU BETTER AS IT IS."], gift: ("emerald", 1)),
    ]
}

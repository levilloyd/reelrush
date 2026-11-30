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
        var key: String { "\(villager).\(hearts)" }  // spouse events: "spouse.<days married>"
    }

    /// Heart events that happen in conversation: Amelie and Old Pete (who live above their shops) and your spouse.
    static func talkEvent(for id: String, save s: SaveData) -> HeartEvent? {
        if s.spouse == id {
            let days = s.day - s.marriedDay
            return spouseEvents(id).first { days >= $0.hearts && !s.heartEvents.contains($0.key) }
        }
        guard id == "amelie" || id == "pete" else { return nil }
        let hearts = s.hearts(id)
        return events.filter { $0.villager == id && $0.hearts <= hearts && !s.heartEvents.contains($0.key) }.min { $0.hearts < $1.hearts }
    }

    /// Married-life moments, unlocked by days married (stored in `hearts`).
    static func spouseEvents(_ id: String) -> [HeartEvent] {
        let name = Villager.byID[id]?.name.uppercased() ?? "LOVE"
        return [
            HeartEvent(villager: "spouse", hearts: 3, lines: [
                "I MADE YOU LUNCH FOR THE BOAT. DON'T SKIP IT LIKE LAST TIME!",
                "\(name) TUCKS A WARM PIE INTO YOUR COOLER."], gift: ("dish.pie", 1)),
            HeartEvent(villager: "spouse", hearts: 10, lines: [
                "SOMETIMES I WATCH YOU HEAD OUT AT DAWN AND THINK...",
                "THIS VALLEY FEELS LIKE HOME BECAUSE YOU'RE IN IT."], gift: ("food.cake", 1)),
            HeartEvent(villager: "spouse", hearts: 25, lines: [
                "I FRAMED THE PHOTO FROM OUR WEDDING DAY. IT'S ON THE MANTEL.",
                "HERE'S TO MANY MORE SEASONS TOGETHER."], gift: ("diamond", 1)),
        ]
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
        HeartEvent(villager: "amelie", hearts: 2, lines: [
            "OH, IT'S YOU! TASTE THIS - TELL ME HONESTLY.",
            "TOO MUCH SALT? NO? WONDERFUL. TAKE THE BOWL, I MADE TOO MUCH."], gift: ("dish.chowder", 1)),
        HeartEvent(villager: "amelie", hearts: 5, lines: [
            "I TRAINED IN THE CITY, YOU KNOW. FANCY KITCHENS, ANGRY CHEFS.",
            "BUT NOTHING BEATS COOKING A FISH THAT WAS SWIMMING THIS MORNING.",
            "HERE'S MY SECRET CURRY RECIPE... WELL, A BOWL OF IT, ANYWAY."], gift: ("dish.curry", 1)),
        HeartEvent(villager: "amelie", hearts: 8, lines: [
            "I'M NAMING A DISH AFTER YOU ON THE MARKET MENU.",
            "THE FIRST ONE IS ON THE HOUSE. ALWAYS."], gift: ("dish.lobsterroll", 1)),
        HeartEvent(villager: "pete", hearts: 2, lines: [
            "SIT DOWN, SIT DOWN. MY KNEES DON'T LIKE THE PIER ANY MORE.",
            "IN MY DAY WE FISHED WITH A BENT NAIL AND A PRAYER. HAVE SOME BAIT MONEY."], gift: ("food.coffee", 1)),
        HeartEvent(villager: "pete", hearts: 5, lines: [
            "I ONCE HOOKED SOMETHING IN PINECREST LAKE THAT PULLED MY BOAT IN A CIRCLE.",
            "BLUE CATFISH, I RECKON. BIG AS A DOOR. COMES OUT ON RAINY FALL NIGHTS.",
            "DON'T TELL MARINA I TOLD YOU."], gift: ("shell.crayfish", 3)),
        HeartEvent(villager: "pete", hearts: 8, lines: [
            "I WANT YOU TO HAVE MY OLD LUCKY CAP. WELL - I SOLD IT. HAVE A CAKE INSTEAD.",
            "YOU'RE THE BEST ANGLER THIS VALLEY'S SEEN SINCE ME. MAYBE BETTER."], gift: ("food.cake", 2)),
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

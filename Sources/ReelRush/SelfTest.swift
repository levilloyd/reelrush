import Foundation

/// `ReelRush --selftest` checks the game's rules without opening a window and exits non-zero on failure.
/// Covers fish odds, the backpack, licenses, gas, saves and the world map.
func runSelfTests() -> Int32 {
    SaveData.persistenceEnabled = false
    var failures = 0, checks = 0
    func expect(_ ok: Bool, _ what: @autoclosure () -> String) {
        checks += 1
        if !ok { failures += 1; print("FAIL:", what()) }
    }

    // Fish species
    let ids = FishSpecies.all.map(\.id)
    expect(Set(ids).count == ids.count, "fish ids are unique")
    for h in Habitat.allCases {
        let fish = FishSpecies.inHabitat(h)
        expect(fish.count >= 5, "\(h) has at least 5 species (has \(fish.count))")
        expect(fish.contains { $0.rarity == .legendary }, "\(h) has a legendary")
    }

    // Odds: chances sum to 1 and legendaries never pass their cap
    for h in Habitat.allCases {
        for day in [1, 20, 33, 50] {
            for w in Weather.allCases {
                for hour in stride(from: 0, to: 24, by: 3) {
                    for luck in [0.0, 0.4, 0.9] {
                        for salt in [false, true] {
                          for depth in 0...2 {
                            let c = FishSpecies.chances(h, luck: luck, minutes: Double(hour * 60), weather: w, day: day, saltRod: salt, depth: depth)
                            let total = c.reduce(0) { $0 + $1.1 }
                            guard total > 0 else { continue }
                            expect(abs(total - 1) < 1e-6, "\(h) odds sum to 1 (got \(total))")
                            let leg = c.filter { $0.0.rarity == .legendary }.reduce(0) { $0 + $1.1 }
                            let cap = w == .storm ? FishSpecies.legendaryStormCap : FishSpecies.legendaryCap
                            expect(leg <= cap + 1e-9, "\(h) legendary share \(leg) <= \(cap) [\(w) \(hour)h luck \(luck) depth \(depth)]")
                          }
                        }
                    }
                }
            }
        }
    }

    // Bait depth favours fish that feed at that depth
    let lakeShallow = FishSpecies.chances(.lake, luck: 0, minutes: 720, weather: .cloudy, day: 3, depth: 0)
    let lakeDeep = FishSpecies.chances(.lake, luck: 0, minutes: 720, weather: .cloudy, day: 3, depth: 2)
    func share(_ c: [(FishSpecies, Double)], _ d: Int) -> Double { c.filter { $0.0.depth == d }.reduce(0) { $0 + $1.1 } }
    expect(share(lakeDeep, 2) > share(lakeShallow, 2), "deep bait catches more bottom feeders")

    // Calendar: two fairs a year, festival contests exist, fish of the day is sellable and boosted
    let year = (1...56).compactMap { Festival.on(day: $0) }
    expect(year.filter(\.isFair).count == 2, "the fair comes twice a year")
    expect(Competition.on(day: 14 + 10) != nil && Competition.on(day: 42 + 10) != nil, "derby and ice fishing are contests")
    for d in [1, 15, 29, 43] {
        let f = Market.fishOfDay(d)
        expect(f.rarity != .legendary && f.seasons.contains(GameCalendar.season(d)), "fish of the day \(f.id) is in season and not legendary")
    }
    expect(Ranger.rank(0) == 0 && Ranger.rank(15) == Ranger.protectedRank && Ranger.rank(99) == 3, "ranger ranks")
    for h in Habitat.allCases { expect(!Shellfish.table(h).isEmpty && Good.byID[Shellfish.roll(h)] != nil, "\(h) crab pots catch real goods") }
    for s in Season.allCases { for r in [0.0, 0.5, 0.99] { expect(Good.byID[Forage.item(season: s, onSand: false, island: nil, roll: r)] != nil, "forage item exists") } }

    // Specialist rods beat the Legendary Rod in their own waters
    let legendary = Rod.all.first { $0.name == "Legendary Rod" }!
    for rod in Rod.all where rod.specialty != nil {
        for h in rod.specialty! {
            let a = rod.stats(h, season: .spring), l = legendary.stats(h, season: .spring)
            expect(a.bar > l.bar && a.reel > l.reel && a.luck > l.luck, "\(rod.name) beats the Legendary Rod at \(h)")
        }
        if rod.winter, let h = Habitat.allCases.first(where: { !rod.specialty!.contains($0) }) {
            let a = rod.stats(h, season: .winter), l = legendary.stats(h, season: .winter)
            expect(a.bar > l.bar && a.reel > l.reel && a.luck > l.luck, "\(rod.name) beats the Legendary Rod in winter")
        }
    }

    // Music: every tune renders, and its bass/harmony loop evenly inside the melody
    for t in Track.allCases {
        let song = Music.song(t), lead = Music.beats(song.lead)
        for (name, line) in [("bass", song.bass), ("harmony", song.harmony ?? "")] where !line.isEmpty {
            let b = Music.beats(line)
            expect(b > 0 && abs((lead / b).rounded() - lead / b) < 1e-9, "\(t) \(name) (\(b) beats) fits the melody (\(lead) beats)")
        }
        let r = Music.shared.debugRender(t)
        expect(r.frames > 22_050 * 8 && r.peak > 0.2 && r.finite, "\(t) renders a clean loop (\(r.frames) frames, peak \(r.peak))")
    }

    // Recipes name real ingredients: fish species, goods or crops
    for r in Recipe.all where r.toolUpgrade == nil {
        expect(Good.byID[r.output] != nil, "\(r.name) makes a real good")
        for (id, n) in r.inputs { expect(n > 0 && (FishSpecies.byID[id] != nil || Good.byID[id] != nil), "\(r.name) ingredient \(id) exists") }
    }

    // Rare world events: right seasons, real waters, and genuinely rare
    var eventDays = 0
    for d in 1...224 {
        guard let e = WorldEvent.on(day: d) else { continue }
        eventDays += 1
        switch e {
        case .meteorShower: expect(GameCalendar.season(d) == .winter, "meteor showers only in winter (day \(d))")
        case .redTide: expect([.summer, .fall].contains(GameCalendar.season(d)), "red tides only in summer/fall (day \(d))")
        case .frenzy(let h): expect(!Habitat.protected.contains(h) && h != .cavern, "frenzy at a public water")
        case .whale: break
        }
    }
    expect(eventDays > 10 && eventDays < 224 / 3, "world events are rare but happen (\(eventDays) in 4 years)")

    // Smoked fish keep and pay more
    let fresh = CaughtFish(id: "cod", size: 60, value: 18)
    var smoked = fresh; smoked.smoked = true
    expect(smoked.aged(0.5, floor: 0.4).freshness == 1, "smoked fish don't spoil")
    expect(Market.price(smoked, day: 5, sellBonus: 0) > Market.price(fresh, day: 5, sellBonus: 0), "smoked fish sell for more")

    // Backpack
    var s = SaveData()
    s.items = [:]; s.bagBooks = []; s.bagSlots = 3
    expect(SaveData.slots(0) == 0 && SaveData.slots(1) == 1 && SaveData.slots(99) == 1 && SaveData.slots(100) == 2, "stack slot maths")
    expect(s.add("timber", 150) == 150, "150 timber fits in 3 slots")
    expect(s.bagUsed == 2, "150 timber uses 2 slots (used \(s.bagUsed))")
    expect(s.bagRoom("timber") == 48 + 99, "room for timber = rest of stack + 1 free slot")
    expect(s.add("stone", 5) == 5, "stone takes the last slot")
    expect(s.add("coal", 1) == 0 && SaveData.takeOverflow() == 1, "a full bag refuses new items")
    expect(s.add("timber", 100) == 48, "only the rest of the timber stack fits")
    _ = SaveData.takeOverflow()

    // Licenses
    s = SaveData(); s.day = 10; s.licenses = [:]
    expect(!s.hasLicense(.boating), "no boating license at first")
    s.buyLicense(.boating)
    expect(s.hasLicense(.boating) && s.licenseDaysLeft(.boating) == License.boating.days, "boating license lasts \(License.boating.days) days")
    s.day += License.boating.days
    expect(!s.hasLicense(.boating), "license expires after its days")
    s.buyLicense(.fishing); s.buyLicense(.fishing)
    expect(s.licenseDaysLeft(.fishing) == 2 * License.fishing.days, "early renewal stacks")
    expect(SaveData().hasLicense(.fishing), "new games start with a fishing license")

    // Gas
    s = SaveData(); s.carsOwned = ["car.pickup"]; s.car = "car.pickup"
    s.burnFuel("car.pickup", tiles: 350, range: 700)
    expect(abs(s.fuelLevel("car.pickup") - 0.5) < 1e-9, "half a tank after half the range")
    expect(abs(s.gasNeeded.car - 8) < 1e-9, "8 gallons to refill a 16 gal pickup from half")

    // Save round trip, including old saves
    s = SaveData(); s.freezers = 3; s.bagBooks = ["lake"]; s.chestBoxes[1].items = ["iron": 4]; s.garageBuilt = true
    if let d = try? JSONEncoder().encode(s), let back = try? JSONDecoder().decode(SaveData.self, from: d) {
        expect(back.freezers == 3 && back.bagBooks == ["lake"] && back.chestBoxes[1].items["iron"] == 4 && back.chestBoxes[0].items.isEmpty && back.garageBuilt, "save round trip keeps new fields")
    } else { expect(false, "save encodes and decodes") }
    let legacy = #"{"coins":5,"hasFreezer":true,"day":30}"#.data(using: .utf8)!
    if let old = try? JSONDecoder().decode(SaveData.self, from: legacy) {
        expect(old.freezers == 1, "old hasFreezer save becomes 1 freezer")
        expect(old.hasLicense(.fishing), "old saves get a starter fishing license")
    } else { expect(false, "old save decodes") }
    // Old saves had one shared chest pile: it's shared out across the chests, nothing lost
    let fishJSON = (0..<50).map { _ in #"{"id":"cod","size":50,"value":18,"fresh":1}"# }.joined(separator: ",")
    let shared = #"{"chests":3,"chest":["# + fishJSON + #"],"chestItems":{"timber":150,"iron":5}}"#
    if let old = try? JSONDecoder().decode(SaveData.self, from: shared.data(using: .utf8)!) {
        expect(old.chestBoxes.count == 3 && old.chest.count == 50, "shared chest fish split across chests (\(old.chestBoxes.map(\.used)))")
        expect(old.chestBoxes.reduce(0) { $0 + ($1.items["timber"] ?? 0) } == 150 && old.chestBoxes.reduce(0) { $0 + ($1.items["iron"] ?? 0) } == 5, "shared chest items kept")
        expect(old.chestBoxes.allSatisfy { $0.used <= SaveData.chestSize }, "no chest is over-full after splitting")
    } else { expect(false, "shared-chest save decodes") }

    // World: every door, sign and the board can be reached on foot from home
    let w = WorldMap()
    let start = w.building(.house).doorTile
    var seen = Set([start.1 * WorldMap.cols + start.0]), queue = [start]
    while let (x, y) = queue.popLast() {
        for (nx, ny) in [(x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)] where w[nx, ny].walkable {
            let k = ny * WorldMap.cols + nx
            if seen.insert(k).inserted { queue.append((nx, ny)) }
        }
    }
    func reachable(_ t: (Int, Int)) -> Bool { seen.contains(t.1 * WorldMap.cols + t.0) }
    for b in w.buildings where b.kind != .fountain && b.kind != .house {
        expect(w[b.doorTile.0, b.doorTile.1].walkable && reachable(b.doorTile), "\(b.kind) door is reachable")
    }
    for sign in w.signs where !Habitat.offshore.contains(sign.habitat) && !Habitat.islandOnly.contains(sign.habitat) {
        expect(reachable(sign.standTile), "\(sign.habitat) fishing spot is reachable on foot")
    }
    let islandOf: [IslandSpot: String] = [.lighthouse: "gull", .cabin: "frost", .treasure: "cay", .bottle: "paradise"]
    for spot in IslandSpot.allCases {
        let (x, y) = spot.tile, stand = spot.solid ? (x, y - 1) : (x, y)
        expect(w.island(x, y) == islandOf[spot], "\(spot) is on \(islandOf[spot]!)")
        expect(w[stand.0, stand.1].walkable, "\(spot) can be reached on foot")
    }
    let spots = w.schoolSpotsByHabitat()
    for h in Habitat.allCases where h != .cavern { expect(!(spots[h] ?? []).isEmpty, "\(h) has room for fish schools") }

    print(failures == 0 ? "SELFTEST OK: \(checks) checks passed" : "SELFTEST FAILED: \(failures) of \(checks) checks")
    return failures == 0 ? 0 : 1
}

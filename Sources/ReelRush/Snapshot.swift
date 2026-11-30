import SpriteKit

/// Debug helper: `REELRUSH_SNAPSHOT=/some/dir ReelRush` renders each screen to PNG and quits.
/// Progress is not saved in this mode.
func runSnapshots(view: SKView, dir: String) {
    SaveData.persistenceEnabled = false
    Music.disabled = true
    let game = Game.shared
    game.save = SaveData()
    game.slotChosen = false
    var steps: [(String, () -> Void)] = []

    func shot(_ name: String) {
        guard let scene = view.scene, let tex = view.texture(from: scene) else { return }
        let rep = NSBitmapImageRep(cgImage: tex.cgImage())
        try? rep.representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: "\(dir)/\(name).png"))
    }
    func present(_ s: SKScene) { s.scaleMode = .aspectFit; view.presentScene(s) }
    func setTime(_ hour: Double, _ w: Weather) { game.save.minutes = hour * 60; game.save.weather = w }

    steps.append(("20_title", { present(TitleScene(size: Game.sceneSize)) }))
    steps.append(("21_island", {
        setTime(10, .sunny)
        game.save.boatsOwned = ["yacht"]; game.save.hitched = "yacht"
        present(game.mapScene)
        let w = game.mapScene.world
        game.mapScene.debugWalk(to: w.center(236, 92), facing: .up)
    }))
    steps.append(("22_bigmap", { (view.scene as? MapScene)?.keyPressed(Key.m) }))
    steps.append(("23_highlands", {
        (view.scene as? MapScene)?.keyPressed(Key.m)
        let w = game.mapScene.world
        game.mapScene.debugWalk(to: w.center(137, 164), facing: .up)
    }))
    steps.append(("24_fish_kelp", { present(FishingScene(habitat: .kelp, boat: Boat.byID["yacht"], school: false)) }))
    steps.append(("25_fish_trench", { setTime(22, .sunny); present(FishingScene(habitat: .trench, boat: Boat.byID["yacht"], school: false)) }))
    steps.append(("26_fish_atoll", { setTime(9, .sunny); present(FishingScene(habitat: .atoll, boat: nil, school: false)) }))
    steps.append(("27_fish_waterfall", { present(FishingScene(habitat: .waterfall, boat: nil, school: false)) }))
    steps.append(("28_fish_hotspring", { setTime(16, .snow); present(FishingScene(habitat: .hotspring, boat: nil, school: false)) }))
    steps.append(("29_books", { present(BookScene(size: Game.sceneSize)) }))
    steps.append(("30_journal_sharks", {
        for sp in FishSpecies.all where Habitat.salt.contains(sp.habitat) && sp.id != "tigershark" { game.save.records[sp.id] = FishRecord(count: 1, best: sp.maxSize) }
        let j = JournalScene(size: Game.sceneSize); present(j); j.keyPressed(Key.right)
    }))
    steps.append(("31_journal_deep", { (view.scene as? JournalScene)?.keyPressed(Key.right); (view.scene as? JournalScene)?.keyPressed(Key.right) }))
    steps.append(("34_fish_finder", {
        setTime(10, .sunny); game.save.fishFinder = true
        game.save.boatsOwned = ["yacht"]; game.save.hitched = "yacht"
        present(game.mapScene); game.mapScene.debugBoard(.ocean); game.mapScene.debugSchoolsNearBoat()
    }))
    steps.append(("32_shark_hooked", {
        setTime(7, .sunny); game.save.rodsOwned = [0, 7]; game.save.rodLevel = 7
        let f = FishingScene(habitat: .deepSea, boat: Boat.byID["yacht"], school: false); present(f)
        f.debugForceReel(rarity: .legendary, species: "greatwhite")
    }))
    steps.append(("33_shark_caught", {
        let f = FishingScene(habitat: .atoll, boat: nil, school: false); present(f)
        f.debugForceReel(rarity: .rare, species: "tigershark"); f.debugForceCatch()
    }))

    steps.append(("40_town_new_buildings", {
        setTime(11, .sunny)
        game.save = SaveData(); game.save.coins = 900
        game.save.carsOwned = ["car.pickup"]; game.save.car = "car.pickup"
        game.save.trailers = ["trailer.small"]; game.save.boatsOwned = ["skiff"]; game.save.hitched = "skiff"
        present(game.mapScene)
        let w = game.mapScene.world
        game.mapScene.debugWalk(to: w.center(128, 85), facing: .down)
    }))
    steps.append(("41_gas_pumps", {
        game.save.fuel = ["car.pickup": 0.15, "skiff": 0.4]
        let w = game.mapScene.world
        let door = w.building(.gas).door
        game.mapScene.debugDrive(at: CGPoint(x: door.x, y: door.y - 40), facing: .right)
    }))
    steps.append(("42_license_shop", { present(ShopScene(kind: .townHall)) }))
    steps.append(("43_warden", {
        present(game.mapScene)
        game.mapScene.showWarden(.driving)
    }))
    steps.append(("44_empty_trailer", {
        (view.scene as? MapScene)?.keyPressed(Key.space)
        let w = game.mapScene.world
        guard let sign = w.signs.first(where: { $0.habitat == .lake }) else { return }
        let stand = w.center(sign.standTile.0, sign.standTile.1), water = w.center(sign.waterTile.0, sign.waterTile.1)
        game.mapScene.debugDrive(at: stand, facing: .right, mooredBoatAt: water)
    }))

    steps.append(("45_garage_lot", {
        present(game.mapScene)
        let w = game.mapScene.world
        game.mapScene.placeAt(w.building(.garage).door)
    }))
    steps.append(("46_garage_built", {
        game.save.garageBuilt = true
        game.save.carsOwned = ["car.pickup", "car.coupe", "car.truck"]
        present(BoatShedScene(size: Game.sceneSize))
        present(game.mapScene)
        let w = game.mapScene.world
        game.mapScene.parkAtGarage = true
        game.mapScene.placeAt(w.building(.garage).door)
    }))
    steps.append(("47_garage_scene", { game.save.fuel["car.coupe"] = 0.1; present(GarageScene(size: Game.sceneSize)) }))
    steps.append(("48_freezers", { game.save.coins = 5000; game.save.freezers = 2; present(ShopScene(kind: .homeGoods)) }))

    steps.append(("50_bag_books", {
        game.save.items = ["timber": 150, "stone": 40, "coal": 12, "copper": 9, "crop.potato": 6]
        game.save.bagBooks = ["lake", "stream"]
        print("SCHOOLS:", game.mapScene.debugStockSchools().sorted { $0.key < $1.key })
        print("BAG:", game.save.bagUsed, "/", game.save.bagSlots, "room timber:", game.save.bagRoom("timber"))
        present(InventoryScene(returnTo: nil))
    }))
    steps.append(("51_book_from_bag", { present(BookScene.carried(open: "stream", returnTo: nil)) }))
    steps.append(("52_chest_items", { game.save.chestBoxes[1].items = ["iron": 20, "timber": 99]; present(StorageScene(kind: .chest, chest: 1)) }))
    steps.append(("53_hardware_backpack", { present(ShopScene(kind: .hardware)); (view.scene as? ShopScene)?.keyPressed(Key.two) }))
    steps.append(("54_town_south", {
        present(game.mapScene)
        let w = game.mapScene.world
        game.mapScene.debugWalk(to: w.center(128, 77), facing: .down)
    }))

    steps.append(("60_newspaper", { game.save.day = 10; present(NewspaperScene(size: Game.sceneSize)) }))
    steps.append(("61_fair_town", {
        game.save.day = 10; setTime(11, .sunny)
        present(game.mapScene)
        game.mapScene.debugWalk(to: game.mapScene.world.center(129, 86), facing: .up)
    }))
    steps.append(("62_fair_strength_tent", { game.save.coins = 5000; present(FairScene.booth(0)) }))
    steps.append(("62b_fair_strength_swing", { (view.scene as? FairScene)?.keyPressed(Key.space) }))
    steps.append(("62c_fair_pond", { present(FairScene.booth(1)) }))
    steps.append(("62d_fair_rings", { present(FairScene.booth(2)) }))
    steps.append(("62e_fair_wheel", { game.save.fairTokens = 80; present(FairScene.booth(3)) }))
    steps.append(("62f_fair_judging", {
        game.save.cooler = [CaughtFish(id: "tigermuskie", size: 140, value: 900)]
        present(FairScene.booth(4))
    }))
    steps.append(("62g_fair_prizes", { present(FairScene.booth(5)) }))
    steps.append(("63_aquarium", {
        for sp in FishSpecies.all.prefix(40) { game.save.records[sp.id] = FishRecord(count: 1, best: sp.maxSize) }
        present(AquariumScene(size: Game.sceneSize))
    }))
    steps.append(("64_winter_home", {
        game.save.day = 45; setTime(12, .snow)
        present(game.mapScene)
        game.mapScene.placeAtHome()
    }))
    steps.append(("65_frost_isle", {
        game.save.day = 45; setTime(12, .cloudy)
        present(game.mapScene)
        game.mapScene.debugWalk(to: game.mapScene.world.center(320, 168), facing: .down)
    }))
    steps.append(("66_fall_forage", {
        game.save.day = 30; setTime(10, .sunny)
        present(game.mapScene)
        game.mapScene.debugWalk(to: game.mapScene.world.center(138, 128), facing: .up)
    }))
    steps.append(("67_fish_frost_sea", { setTime(9, .snow); present(FishingScene(habitat: .northSea, boat: nil, school: false)) }))
    steps.append(("68_fish_gull_rock", { setTime(9, .sunny); present(FishingScene(habitat: .midSea, boat: nil, school: false)) }))
    steps.append(("69_town_evening", {
        game.save.day = 3; setTime(19, .sunny)
        present(game.mapScene)
        game.mapScene.debugWalk(to: game.mapScene.world.center(128, 85), facing: .down)
    }))

    steps.append(("70_gull_rock_lighthouse", {
        game.save.day = 20; setTime(15, .sunny)
        present(game.mapScene)
        game.mapScene.debugWalk(to: game.mapScene.world.center(322, 97), facing: .up)
    }))
    steps.append(("71_turtle_cove", { game.mapScene.debugWalk(to: game.mapScene.world.center(312, 28), facing: .left) }))
    steps.append(("72_frost_cabin", { game.save.day = 45; game.mapScene.debugWalk(to: game.mapScene.world.center(321, 169), facing: .up) }))

    steps.append(("73_home_dog_smokehouse", {
        game.save.day = 8; setTime(10, .sunny); game.save.dogAdopted = true; game.save.smokehouseBuilt = true
        present(game.mapScene); game.mapScene.placeAtHome()
    }))
    steps.append(("74_smokehouse", { game.save.cooler = [CaughtFish(id: "cod", size: 60, value: 18), CaughtFish(id: "salmon", size: 90, value: 95)]; present(SmokehouseScene(size: Game.sceneSize)) }))
    steps.append(("75_stove_recipes", { game.save.stoveLit = true; present(CraftScene(station: .stove)) }))

    steps.append(("76_help_controls", { present(HelpScene(returnTo: nil)) }))
    steps.append(("77_help_start", { (view.scene as? HelpScene)?.keyPressed(Key.right) }))
    steps.append(("78_frostholm_pool", {
        game.save.day = 45; setTime(11, .snow)
        present(game.mapScene)
        game.mapScene.debugWalk(to: game.mapScene.world.center(314, 158), facing: .up)
    }))
    steps.append(("79_gull_rock_pools", { game.save.day = 20; setTime(11, .sunny); game.mapScene.debugWalk(to: game.mapScene.world.center(326, 92), facing: .right) }))
    steps.append(("80_turtle_cove_mangroves", { game.mapScene.debugWalk(to: game.mapScene.world.center(324, 27), facing: .right) }))
    steps.append(("81_fish_mangrove", { present(FishingScene(habitat: .mangrove, boat: nil, school: false)) }))
    steps.append(("82_bigmap_islands", { present(game.mapScene); game.mapScene.keyPressed(Key.m) }))

    func run(_ i: Int) {
        guard i < steps.count else { NSApp.terminate(nil); return }
        steps[i].1()
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.6) {
            shot(steps[i].0)
            run(i + 1)
        }
    }
    run(0)
}

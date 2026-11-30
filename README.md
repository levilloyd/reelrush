# 🎣 Reel Rush

A pixel-art arcade fishing game for macOS, built with Swift + SpriteKit. No Xcode needed.

## Build & run
```bash
./build.sh
open build/ReelRush.app
```

## Sharing with friends
`./build.sh` also makes `build/ReelRush-v1.1.zip` and a disk image, `build/ReelRush-v1.1.dmg` (the one attached to GitHub releases). Send either file. Your friend unzips it, then **right-click → Open** the app the first time (it isn't signed with a paid Apple developer certificate, so macOS asks once). After that it opens normally. Needs macOS 13 or newer.

## Self-test
`build/ReelRush --selftest` checks the game's rules (fish odds, bag, licenses, gas, saves, rods, recipes, music, events and the map) without opening a window.

## How to play
**Title screen:** three save slots ("excursions"). Pick one, or start a new excursion and type your name. Press X twice to delete one.

A huge Stardew-style world (280×190 tiles): your **home, farm, boat shed and workshop** in the west, a busy **town** (shops, cottages, a fountain and townsfolk) in the middle-east, mountains with a **mine** and **Glacier Tarn** to the north-west, and the sea to the east. Press **M** for a full-screen labelled map.

- **SPACE does the obvious thing** for whatever you're facing: fish, chop, till/plant/water/harvest, enter a door, talk.
- **Energy:** working costs energy, 1.5× after 8 PM and 2× after midnight. Sleep or eat (backpack **I**) to recover.
- **Fishing:** 175 species in 22 places.
  - Fish bite at realistic times, in their seasons and weather. Bigger fish fight harder. Fish slowly lose freshness unless refrigerated or frozen.
  - **Rods:** all-rounders (Twig → Legendary) plus specialists (Fly, Surf Caster, Deep Sea, Bayou Baitcaster, Ice) that are great in their waters and weaker elsewhere. Switch rods with **G** → ROD.
  - **Sharks:** eight sharks (Blacktip, Lemon, Leopard, Mako, Goblin, Whitetip, Tiger and the legendary Great White) roam the salt waters, but they only bite when a salt-water rod (Surf Caster or Deep Sea Rod) is equipped.
  - **Fish Finder (1200G, Bait & Tackle → Boats):** sonar fitted to all your boats. While you're out on the water it shows fish schools around you (yellow = water your boat can reach) and the distance and direction to the nearest one.
  - **Books:** buy the bookshelf (Home Goods). Each book lists a water's fish with your live % chance of catching each one, and reading it gives a permanent fishing bonus.
- **Boats, cars & trailers:**
  - Buy boats at Bait & Tackle: Kayak, Rowboat, Skiff, Bass Boat, Pontoon, Trawler, Luxury Yacht. They're kept in your **Boat Shed**, where you choose which one to hitch.
  - Buy a car and trailer at the **Auto Shop**. Small boats need any car that tows plus a small trailer; big boats need the Big Truck and the big trailer.
  - Press **C** near your car to drive, drive to the water, and press **E** to launch.
- **Licenses (Town Hall):** fishing (150G, 28 days), boating (400G, 56 days) and driver's (300G, 112 days). New games get a free 2-week fishing license. Fish, drive or run a motorboat without one and the **game warden** may stop you: usually a fine, sometimes a warning. Kayaks and rowboats need no license.
- **Gas:** cars and motorboats burn fuel as they move (gauge top-left). Drive up to the **gas station** in town to fill the car and the hitched boat, or press **F** at the pier's fuel dock while boating. An empty tank crawls along on fumes.
- **Trailers:** a launched boat leaves the trailer empty. Drive back to the moored boat and press **E** to load it.
- **Garage:** build one next to the boat shed (2500G, 40 timber, 20 stone) and pick which car to drive inside.
- **Backpack:** 24 slots (each holds 99 of one thing; carried books use one each). Bigger backpacks at Hardware. Take fishing books from the bookshelf with **T** and read them anywhere from the bag. Each storage chest is separate, with its own 40 slots - walk up to the one you want. Chests hold timber, ore, food and anything else, as well as fish. Home Goods sells up to 4 freezers.
- **Bait depth & trolling:** press **1 / 2 / 3** before casting for shallow, mid or deep bait - fish feed at their own depth (the books show it). In a motorboat press **T** to troll: cruise at a steady speed and strikes drop you straight into the fight.
- **Crab pots:** buy at Bait & Tackle, face water and press **P**. Check them the next day for crayfish, crabs, shrimp and lobsters (each water has its own catch). **X** picks a pot up.
- **Foraging:** seasonal finds appear around the valley each morning (morels, berries, chanterelles, hazelnuts, rose hips...), shells and sea glass on beaches, coconuts on Turtle Cove and cloudberries on Frostholm Isle.
- **Newspaper:** the Valley Gazette arrives in your mailbox every morning: weather, what townsfolk want, fish in high and low demand, contests and festivals. Bait & Tackle also has a daily **fish of the day** that sells for triple.
- **Ranger rank:** buying licenses and fishing legally earns trust. Ranks: Visitor, Local Angler (more warnings, fewer fines), Trusted Angler (may fish protected **Mirror Lake**), Honorary Ranger (20% off licenses, never fined).
- **Town life:** villagers live in the back-lane homes, work in the shops from 8 to 5 and stroll in the evening. Knock on their doors at 2, 5 and 8 hearts for heart events.
- **Festivals:** Spring Fair and Harvest Fair (twice a year, day 10 of spring and fall) with a Strength Test, Fishing Pond, Ring Toss, Lucky Wheel, Best Catch judging and a prize booth for star tokens. Midsummer Fishing Derby and Ice Fishing Festival are festival contests.
- **Seasons:** the valley changes colour - spring blossom, deep summer green, autumn leaves and winter snow.
- **Music:** original chiptune tunes for each season, the fair, the cold sea and the warm seas, crossfading as you travel. **N** turns music on or off.
- **Island secrets:** Keeper Mae at the Gull Rock lighthouse shares where legendary fish are stirring; the old whaler's cabin on Frostholm Isle warms you up (+energy daily) and its captain's journal gives luck in the Frost Sea; dig the X on Turtle Cove once a season for treasure (and say hi to the sea turtles); a message in a bottle washes up on Paradise Isle about once a week.
- **Cooking:** at the stove in your house (light it once with Flint & Steel and timber). Every recipe calls for a specific fish species - Grilled Trout needs a Rainbow Trout, Fish & Chips an Atlantic Cod, Sushi a Bluefin Tuna and a Chinook Salmon - plus dishes from crab-pot catches and forage (Crab Cakes, Lobster Roll, Crayfish Boil, Wild Berry Pie...).
- **Smokehouse:** build it beside your house (1500G, 30 timber, 15 stone). Load fish (1 timber each) and collect them the next morning: smoked fish never spoil and sell for 50% more.
- **Biscuit the dog:** a puppy waits by your mailbox. Adopt her and she follows you around, loves a daily pet, and sometimes digs things up by the house.
- **Boat upgrades (Bait & Tackle):** Big Fuel Tank (+50% range), Tuned Engine (+20% speed) and Trolling Rod Holders (more strikes) - fitted to every boat.
- **Rare events:** red tides close Coral Bay, whales off the pier bring luck, winter meteor showers leave a meteorite by your farm, and feeding frenzies fill a water with fish. The newspaper reports them.
- **Fish schools** are common but come and go - some waters go quiet for a while.
- **Fish tank:** buy one at Home Goods and look inside to see your rarest catches swimming.
- **Charters:** with a Pontoon, Trawler or Yacht, take clients out from the CHARTERS tab at Bait & Tackle. They pay per fish plus a big bonus, but keep every fish.
- **Farming, timber, mining, cooking:** same as before.
  - New: at the **Workshop** you can weld bars onto timber to forge Copper/Iron/Gold axes, pickaxes and hoes.
- **Romance & family:**
  - Gift townsfolk once a day (talk, then **G**). Cooked dishes are loved most.
  - With 8+ hearts, propose to Marina, Rosa, Chef Amelie or Ivy using a **Promise Pendant** (Boutique): talk, then **P**. The wedding is the next morning.
  - Your spouse keeps a job in town and brings home a daily wage, and is home in the evenings.
  - After a few days of marriage, bedtime may ask about having a baby (Y/N). A yes means a child arrives the next morning.
  - Each child needs a bed: buy **House Expansions** at Home Goods for a kids' room.
  - Every family member eats one meal each morning (dishes, store food or produce from the fridge, then your backpack). If anyone goes hungry, nobody works that day.
  - Kids become teens after 21 days and earn money too.
- **Town stores:** Bait & Tackle · Boutique · Market · Hardware · Home Goods · Auto Shop. Villagers with a **!** pay extra for things they need (also on the Town Board's HELP WANTED tab).
- **Keys:** arrows/WASD move · SPACE act · E boat · C car · Q seed · I backpack · G gear · J journal · M map · ESC back

## Fishing places (175 species)
- **Land spots:** Mossy Pond · Pinecrest Lake · Willow River · Frostpeak Stream · Murky Marsh · Coral Bay · Sunset Lagoon · Glacier Tarn · **Misty Falls** (waterfall pool) and **Ember Springs** (hot spring) in the northern highlands · Crystal Cavern (in the mine).
- **Deep-sea spots:** Deep Sea Pier (from the end of the pier) · **Kelp Forest** and **Abyssal Trench** far offshore (boat only, needs a Trawler or Yacht).
- **Islands:** Frostholm Isle has the cold Frostholm Pool, Gull Rock has tide pools, and Turtle Cove has a mangrove lagoon - each with its own real species.
- **Far seas (Trawler or Yacht):** cold **Frost Sea** around snowy Frostholm Isle in the north, temperate **Driftwood Banks** around Gull Rock in the middle, and the warm **Turquoise Shallows** around Turtle Cove in the south - each with its own real fish species.
- **Paradise Isle:** a tropical island far out to sea.
  - Sail there (Trawler or Yacht), press **E** at the shore to go ashore, explore the palms and fish the **Coral Atoll** lagoon for rare fish only.
  - Your boat stays moored at the shore; walk back to it and press **E** to sail home.

## Code
- `Pixel.swift`: pixel buffer engine, 5×7 bitmap font, Stardew-style panels, icons, input, sound
- `Sprites.swift`: pixel fish, player (4 directions, walk frames), boats, trees, buildings
- `World.swift`: generates the map (terrain, paths, trees) and renders the tiles
- `MapScene.swift`: walking, boat driving, schools, day/night lighting, weather, HUD
- `FishingScene.swift`: painted backgrounds, cast/bite/reel mini-game, catch rewards
- `Screens.swift`: title, journal, shop (sell, rods, boats, lures, bait, clothes, home)
- `Economy.swift`: crops, goods, recipes, tools, decor, villagers & requests
- `MineScene.swift`: the mine
- `Crafting.swift`: stove/welder crafting and the backpack
- `Family.swift`: gifts, boat shed, kids' room, books
- `HomeScreens.swift`: house interior, chest storage, gear/wardrobe, competition board and results
- `GameData.swift`: habitats, fish, rods, boats, clock, weather, save data
- `Snapshot.swift`: `REELRUSH_SNAPSHOT=dir` renders every screen to PNG (for testing; doesn't save)

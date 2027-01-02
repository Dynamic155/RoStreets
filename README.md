# Slipstream Streets

An endless driving game for Roblox: a road that builds itself, live traffic in both directions, and points for distance, speed and near misses.

**Now:** sixteen cars and seven trailers on an endless road through city, country, highway, mountains, tunnels and harbours, with live traffic in both directions, crashes that dent, scratch and wreck, scored runs and deliveries that pay cash. Alone, or in rooms of up to eight.
**Next:** the list in [docs/LAUNCH.md](docs/LAUNCH.md), then the public.

## Play it

Open `SlipstreamStreets.rbxlx` in Roblox Studio and press Play.

| Key | Action |
|---|---|
| W / S | Drive / brake, then reverse |
| A / D | Steer |
| Space | Handbrake |
| W + S from a stop | Burnout |
| Shift | Nitrous, once a bottle is fitted |
| F | Horn |
| P | Admin menu, for admins only |
| L | Headlights |
| Q / E / X | Left, right and hazard lights |
| 1 / 2 | Left and right door |
| 3 / 4 | Hood / boot, or the tailgate |
| C | Camera, including the driver's seat |
| G | Telemetry: load, slip, angle, pressure and heat of every tire |
| V | Traffic: normal, heavy, off, light |
| N | Time of day, or let it pass; the night pays a tenth more |
| O | Photo mode, when driving alone |
| J | Take the delivery that is offered, with a trailer on |
| R | A new run, with a fresh car |
| M | Garage |
| T | Driving assists on or off |
| H | Hide the key list |

Gamepad and touch also work. Everything else is in the game under Play > How to play, and in [docs/HOW_TO_PLAY.md](docs/HOW_TO_PLAY.md).

## Build it

With [Rojo](https://rojo.space) 7.5 or newer:

```sh
./build.sh
```

When syncing with `rojo serve` instead, copy the settings listed in `build.sh` once in Studio.

**Before publishing:** go through [docs/LAUNCH.md](docs/LAUNCH.md). Above all, turn on Experience Settings > Security > Allow Mesh / Image APIs. The car's meshes are built in code and need it.

The coupe is modelled by a script. To change its shape, edit `tools/car_model.py` and run `python3 tools/car_model.py`. Add a folder name to get pictures of it, and `SHOTS=cockpit,dash,rear` to pick which. Parts that can be fitted are made inside `with option("spoiler.gt"):`; list them in `FIT=` to see them in the pictures. Wraps are drawn by `tools/livery.py` into `src/shared/Wraps`, and words by `tools/lettering.py` from two free typefaces in `tools/fonts`. Colours of the other materials are in `LOOKS` in `src/client/CarBody.luau`.

## Cars

`Shared/Garage/Cars.luau` lists every car with its sizes, places and price. `Shared/Garage/Catalog.luau` has a book for each with its parts, pages and wraps. A player has one garage for every car owned; the colour mixer and the finishes are bought once for all of them. To add a car: a mesh folder, an entry in each of those two, its springs and engine in `Vehicle/Settings.luau`, its doors and lids in `Vehicle/Panels.luau` and its menu cameras in `client/Menu.luau`.

The pickup is modelled by `tools/truck_model.py` and `tools/truck_parts.py`, which also make what can be loaded. Its wraps come from `tools/truck_livery.py`.

**The other six** (hatch, muscle car, supercar, off-roader, minivan, lorry) come from one kit: `tools/fleet.py <car>` builds the shape in `fleet_specs.py` with the parts in `fleet_parts.py`, `fleet_facts.py` writes their sizes to `Garage/Fleet.luau`, `fleet_livery.py` draws their wraps and `fleet_render.py` takes pictures. Their shelves are in `Garage/FleetBooks.luau`, how they drive in `Vehicle/FleetSettings.luau`, and their menu cameras work themselves out in `client/Views.luau`. They borrow wheels, engines and seats from the first two.

**The load.** `Vehicle/Cargo.luau` moves every barrel, crate, rock and log as a body of its own in the truck's frame, 240 times a second. What they press the bed with goes back into the truck: it sits lower at the back, leans further out, pulls away more slowly, and things slide and fall out. A full load pays up to a fifth more, and less as it falls off.

**Trailers.** `Garage/Trailers.luau` lists them: four on the tow ball for the pickup, minivan, hatch, off-roader and muscle car, bought once for all of those, and three for the lorry. `Vehicle/Towing.luau` is the physics: a body of its own that turns about the coupling, with tires that hold sideways and slide when asked for too much. It pushes and pulls the car, and the nose rests on its rear springs. A hidden hand keeps it from folding up at speed; in reverse it goes the other way, as they do. `client/TrailerView.luau` draws it, `tools/trailers.py` models it. Points are worth 12 to 30 per cent more with one on.

**Deliveries.** After a few seconds with a trailer on, somebody offers a job of 2 to 6 km. Hard bends, kerbs and knocks cost some of the load, and what is left of it decides the pay. The rules are in `Scoring/Jobs.luau`, `server/Jobs.luau` hands them out and pays, `client/Deliveries.luau` is the tape on the screen. Not in races.

**Underneath.** `client/Underbody.luau` draws the anti-roll bars, steering rack, differential, shafts and the pickup's solid axle, all from where the wheels are. "Show forces" in the admin menu draws the forces the physics works with.

## Multiplayer

A room has a code of five letters, up to eight players, and a host who decides about the mode, contact, traffic, light, driving side and riding along. Quick join finds an open room, on this server or another; there contact is always off.

- **A party moves together.** The host sets off and everybody goes along; the host goes in and everybody comes back. A guest can go to the garage by themselves at any time, work on their car or take another, and join the others again from the lobby. Leaving the party is a button there. Whoever joins one that is out drives straight in behind the others, or looks on from another car until the next race if a race is running.
- **An open room** has no such host: one comes straight onto the road, always a free cruise, and leaves by going in.

- **The road** is never sent. Everyone builds it from the same number, and somebody who comes later starts from the exit a little way behind the others.
- **Cars** are run by their own player's device, which tells the others about 20 times a second (`Shared/Net/Wire.luau`). `client/Remote.luau` draws a friend's car where it must be by now, and makes it solid when it is near and contact is on.
- **Traffic is one pool.** Every car is driven by the device of whoever is nearest, and the others follow what they hear. It changes hands when somebody else gets clearly nearer, hits it, or its driver leaves. New cars appear only where nobody is looking, and go when nobody is near. See the parts about guests in `Traffic/Traffic.luau`.
- **The server** (`server/Rooms.luau`) keeps the rooms, passes messages on to whoever is close enough, counts, pays, and checks that what it is told could be true. Rules, prizes and goals are in `Shared/Net/Rules.luau`.
- **Free cruise:** come and go. **Race:** a new road, everyone lined up, first over the distance wins, and a wreck costs 2.5 seconds. **Last one driving:** a wreck puts you out, and so does being furthest behind when the time is up. **Team score:** everybody's points fill one goal, which pays everyone and then grows.
- **Riding along:** asked for in the room before setting off. A passenger sees the friend's car from outside or from the next seat, and gets half of what the driver's runs pay.
- `client/Party.luau` is the room on the player's side, `client/LobbyRoom.luau` and `client/PartyHud.luau` its screens.

## Weather, days and what there is to do

- **Weather** (`Shared/Day/Weather.luau`) and the **passing day** (`Shared/Day/Clock.luau`) are worked out from the server's clock, so a room sees the same sky without a message. A wet road holds up to 22% less. `client/Rain.luau` draws it, `client/World.luau` makes the asphalt shine and lays the puddles, `client/Sky.luau` greys the light.
- **Rewards** (`server/Rewards.luau`): 16 badges (`Scoring/Badges.luau`), three jobs a day and a gift for coming back (`Scoring/Daily.luau`). Putting the badges on Roblox: `docs/BADGES.md`.
- **Bug reports** (`server/Reports.luau`, `client/Bugs.luau`): what players write goes through Roblox's filter into the data store `Reports`; the newest 300 are kept and only admins can read them.
- **Meeting the owner** (`client/Meeting.luau`): who that is stands in `Scoring/Owner.luau`.
- **What is new** is one list, `shared/Updates`. Put a new update on top; with a `number` one higher than the last, everybody sees the opening film again and then a card with the changes in the main menu (`client/UpdateCard`). Without a number it is only there to be read under Settings, Help.
- **The opening film** is played by the game itself, once for every player, after every big update, and from Settings, Help. Its numbers are in `shared/Film/Config` (length, detail, shaking, whether it plays by itself). `shared/Film/Track` lays the road by hand from the usual pieces, `Cast` says who drives where at any moment, `Shots` moves the camera, `City` makes the towers and `Timeline` is the clock under all of them; none of those call Roblox, so `lune run tests/film` can go through it frame by frame. `client/Film/` puts it on the screen: `Set`, `Actors`, `Light`, `Fx`, `Title`, and `Film`, which keeps the time and hands over to the menu.
- **The tutorial** is `client/FirstDrive.luau`, nine steps on the road, for new players and from the menu. `client/Demo.luau` plays each trick in the card, and `client/Coach.luau` shows it on the road itself: a ghost car that drives the move, chevrons that fill with the slipstream, and an arrow over whoever to follow. Then there is the book `client/GuideRoom.luau` with the pages in `Scoring/Guide.luau`. After changing those run `lune run tools/guide`.
- **`client/Extras.luau`** ties the weather, lesson, photo mode, picture quality and rumble to the drive, so that `Main` stays readable.
- **Numbers** about players go to Roblox's own Analytics page: how far new players get, where cash comes from and goes. See `server/Metrics.luau`.

## Kinds of runs

- **Alone** (`Scoring/Modes.luau`, on the road by `client/Modes.luau`): endless; time attack, with a gate every 800 m; and the police chase. `Traffic/Chase.luau` drives the police: they follow the trail the player has left, not a lane, and are knocked about by the same physics as everybody else.
- **Drift and gymkhana** (`Road/Courses.luau` plans both places, `client/Course.luau` stands in for the road there, `client/CourseBuild.luau` puts them up). The rules are in `Scoring/Drift.luau` and `Scoring/Gymkhana.luau`: two laps for points, or fourteen tasks against the clock.
- **Other racers** (`Scoring/Racers.luau`, on the road by `client/Racers.luau`, driven by `Story/Rival.luau`): up to two at a time on Endless and Highway. Near one, the horn starts a race to a gate 1.5 to 2.2 km on. The server pays for it with the run, if there was time for it.
- **The money truck and the runaway** (`Scoring/EventDress.luau` for what they look like, `client/Events.luau` and `client/Blast.luau` for what happens to them).
- **In a room**, next to cruise, race and team score: last one driving. A wreck is the end, and from the first minute on whoever is furthest behind goes too. `server/Rooms.luau` decides.
- **The crash moment** (`client/Replay.luau`) keeps the last three seconds of the car and the traffic near it, mends the car, and bends it again at the same moments while the camera watches from the roadside. Only when driving alone.

## Records

`server/Boards.luau` keeps four boards over all servers in ordered data stores, and `Scoring/Records.luau` lists what is shown. Runs in which an admin has switched off damage or switched on endless nitrous do not count.

## What is sold for Robux

Passes and products are listed in `Shared/Garage/Offers.luau`. How to put them on sale: `docs/PASSES.md`.

## While it loads

`src/first/Loading.client.luau` covers the screen until the road, the car, the garage and the sounds are there. `client/Progress.luau` tells it how far things are.

## How the car works

The car is its own chassis, not a Roblox constraint car and not a box on four rays. It runs 600 small steps a second and hands Roblox one force and one torque per physics step.

- **Wheels** have their own weight and move between two springs: the tire below, the coil spring, damper and rubber stops above. The tire touches the road over an arc, so it rolls over a kerb edge instead of jumping onto it.
- **Tires** build force from slip ratio and slip angle together. Heavier load brings less grip per kilo. Sliding heats them, heat raises the pressure, and pressure changes stiffness and grip.
- **Banks:** ground too steep to drive on is a wall to the body and nothing to the wheels (`Vehicle/Banks.luau`), so the side of a mountain stops the car.
- **Body** gets its weight transfer from the springs. Air drag, downforce front and rear, and anti-roll bars act on it.
- **Gearbox:** by itself, or by hand (`Drive.change`). It refuses a gear that would over-rev the engine.
- **Wear:** sliding wears the tread (`Tire.wear`), and knocks and the limiter take the engine's health (`Drive.health`), which costs grip and power. A fresh car is whole again.
- **Engine parts** (`Vehicle/Tune.luau`) add torque and revs, make the gears longer to suit, and bring boost with its own lag.
- **Assists** (T turns them off): anti-lock brakes, traction control, stability control, a steering limit and an active rear differential that helps the car turn in.

To tune it, start with `springRate`, `rebound`, `antiRollRate`, `pressure` and `frontDownforce` / `rearDownforce` in `Settings.luau`.

## How traffic works

Every car has a driver with their own patience, hurry and nerve, who looks ahead ten times a second.

- **Lanes:** `Traffic/Lanes.luau` lays one-way lanes over the road, with every turn, merge and exit.
- **Following:** drivers match the car in front, slow for bends and limits, and change lanes to overtake or to reach a turn. Trucks keep to the slow lane.
- **Crossings:** they stop for red, wait in the middle to turn across oncoming cars, and give way at stop signs.
- **You:** they brake for you, pull out round you when you stand still, make room when you indicate, and flash and lean away when you come head on.
- **Temper:** some are nervous, pushy or slow (`Kinds.driver`). They honk, flash, take fright, slow down to look at a wreck, and move over for a horn.
- **Hits:** a car follows its lane until something is about to touch it. Then it becomes a real physics object with its own weight. After a light touch the driver carries on.

`Config.traffic` sets how busy the road is when the game starts.

## Sights along the road

Now and then the road leads somewhere: over a big bridge, through a tunnel, along the sea, up a mountain pass with hairpins, or past factories and a harbour. `Road/Scenes.luau` says what each is made of and how often it comes, `Road/Lays.luau` how the land lies there, `Road/TileScenes.luau` builds it, and `Road/Scenery.luau` puts the diners, motels, petrol stations, lighthouse, stadium, cranes and ships beside it. `tools/places.py` models those.

## How runs work

A run begins when the car sets off and ends with a wreck, with R for a new one, or with M for the garage. Points come from distance, speed, near misses, the oncoming lane and drifting. Tricks raise a combo of up to x8 that fades with time, faster when slow, and is lost with any knock. Ten points are worth a dollar.

- `Scoring/Score.luau` holds every rule and number, `Scoring/Passes.luau` finds the near misses.
- `client/Runs.luau` runs the show, `client/ScoreHud.luau` draws it, `client/Swipe.luau` is the sweep between screens.
- `server/Runs.luau` checks that a score is possible and pays, `server/Save.luau` keeps cash and records. Saving needs a published place, with "Enable Studio Access to API Services" turned on to try it in Studio.

## How slipstreaming works

`Scoring/Draft.luau` holds the rules. Close behind another car, up to 24 m or 36 m behind something big, drag drops by up to half and a charge builds. Pull out to the side with the foot down and the charge becomes a slingshot: extra torque for up to 2.6 seconds, points, half a step of combo and a little nitrous. Touching anything loses the charge.

## Admins

`src/server/Admin.luau` lists the user IDs of the admins and checks every request against them. The menu (P, or the button at the top) changes cash, parts and records of anyone in the server, and has switches for testing.

## How the garage works

The menus float over sets built from plain parts, high above the road. The car in them is the real one, shown on a stage.

- `Garage/Catalog.luau` is the price list: every part, finish, wrap and colour, and the rules for what may be fitted. A new part needs a model in `tools/car_model.py` and a line here.
- `Garage/Options.luau` lists the settings.
- `server/Shop.luau` takes the money and decides, `client/Stock.luau` asks it, `client/Menu.luau` is what the player sees.
- `client/Garage.luau` builds the rooms, `client/Style.luau` holds the look: colours, typeface and the accent that players choose in the settings.
- `client/Kit.luau` has the building blocks of every screen (titles, tabs, lists, buttons, the bar with the keys), and `client/Shapes.luau` the slants, cut corners and icons they are cut from. Those come from one small picture, `tools/ui_atlas.py` draws it. The cars and wraps on the cards are from `tools/ui_cars.py` and `tools/ui_wraps.py`. A new wrap needs a line in the last one, or its card shows an icon.
- `client/Motion.luau` is how things move: steel plates that slide in from the side they are mounted on, stop hard and leave quicker than they came. `client/Swipe.luau` has the shutter between garage and road, and the dash between two rooms. Sounds belong to the moment something lands.
- Every screen has its own file (`CarsRoom`, `TuneRoom`, `SettingsRoom` and so on). `ABOVE` and `GROUPS` in `Menu.luau` say where Back leads and which screens share a title.
- `Vehicle/Nitro.luau` is the nitrous tank.

## How it sounds

Every sound is our own, made by `tools/sounds.py`, `tools/engines.py` and `tools/more_sounds.py`. The music was made with Suno. See [docs/SOUNDS.md](docs/SOUNDS.md).

- `Sounds/Engines.luau` says which of ten engines each car has, its tone and its horn, and what everybody in traffic sounds like. `client/EngineVoice.luau` mixes one from eight recordings by revs and throttle.
- `client/CarSounds.luau` does the rest of the car: tires, wind and road from what the wheels feel, brakes, switches, and the place it is in.
- `client/Film/Sound.luau` is the sound of the opening film, from its clock like everything in it.
- `client/Radio.luau` plays the menu theme and the stations of the car radio, which run by the server's clock, so that friends hear the same song. The songs are in `Sounds/Songs.luau`.
- `client/TrafficSounds.luau` gives the nearest cars an engine, tires and a horn, with the pitch falling as they pass.
- `client/Sounds.luau` plays anything by name, `Sounds/Finds.luau` says what to look for in the library.

## How it looks

- `client/Sky.luau` holds the light of the four times of day and of the workshop. Change a look there.
- `client/SpeedEffects.luau` draws the streaks, dust and dark edges at speed. `client/ChaseCamera.luau` leans, falls back and shakes with the car.
- Buildings come from `tools/city.py`, trees from `tools/plants.py`, street furniture from `tools/props.py`. Shade is baked into their corners. Materials that end in `+` are small things that only show from close by.
- Phones get shorter views, fewer cars, lamps and voices, and thinner smoke by themselves.

## How damage works

- **Feeling it:** `Damage/Impact.luau` compares how the car moves with how its own forces should have moved it. What is left over is a hit, and the spin it caused tells where. So a wall, a car, a pole and the road all count, with no list of things to hit.
- **Bending it:** `Damage/Dent.luau` presses the real mesh in, squeezes what lies behind it and folds the edges. The ends crumple, the cabin holds.
- **Marking it:** `Damage/Paintwork.luau` draws scratches, chips, the other car's paint and dirt on a picture wrapped round the body.
- **Showing it:** `CarDamage.luau` rebuilds the bent parts in the background. `Crash.luau` adds sparks, shaking, sprung lids, broken lamps, bent wheels and, after too much, the wreck.
- **Repairing it:** `CarDamage` keeps a clean copy of every part. A reset swaps those back at once, and work begun before the reset is thrown away.
- **Losing things:** `Damage/Loose.luau` finds the lamps, plates and mirrors in the mesh of any vehicle. A hit close by, or many small ones, knocks them off as physics objects. `HOLD` sets how firmly each kind sits.
- **Broken latches:** a hard hit bends a door, the hood or the boot so that it never shuts again. It then swings with every turn, brake and gust (`Vehicle/Panels.luau`).

`WRECK` and `TOUGHNESS` in `Crash.luau` set how much the car takes. `CRUSH` in `Dent.luau` sets how deep dents go.

## Layout

| Path | What it holds |
|---|---|
| `src/shared/Vehicle` | The car physics. Plain Luau in SI units, no Roblox calls |
| `src/shared/Vehicle/Settings.luau` | Every tuning value |
| `src/shared/RobloxBody.luau` | Connects the physics to Roblox parts, units and axes |
| `src/shared/Config.luau` | Map, road seed and driving side |
| `src/shared/Road` | Plans the road from a seed: route, surface, meshes and everything beside it. No Roblox calls |
| `src/shared/Traffic` | Lanes, traffic lights, vehicles and drivers. No Roblox calls |
| `src/shared/Garage` | What is for sale, and the settings. No Roblox calls |
| `src/shared/Net` | Rooms: their rules and what is sent. No Roblox calls |
| `src/shared/Sounds` | Where each sound lies, its upload number and its stand-in |
| `sounds` | Our sound files, ready to upload |
| `src/shared/Garage/CustomWraps.luau` | Liveries of your own, which are uploaded pictures. How to make them: `docs/LIVERIES.md` |
| `src/client/Sky.luau`, `Lamps.luau`, `Tunnel.luau` | The light: four times of day, street lamps with shadows for the nearest few, and the eye that gets used to a tunnel |
| `docs/CHECKLIST.md` | What is left to do |
| `src/art` | Liveries in full colour that come with the game, written by `tools/livery_pack.py`. They stay on the server, and `server/Art` sends one to whoever needs it |
| `art/liveries` | Templates to draw them on, written by `tools/livery_kit.py` |
| `src/shared/Scoring` | The rules of a run. No Roblox calls |
| `src/shared/Damage` | Hits, dents and paint. No Roblox calls |
| `src/shared/TrafficMesh` | The vehicles in traffic, written by `tools/traffic.py` |
| `src/shared/PropMesh` | Buildings, trees, signs and debris, written by `tools/props.py`, `tools/city.py` and `tools/plants.py` |
| `src/shared/RoadMarks` | Potholes, cracks and stains, written by `tools/textures.py` |
| `src/client/TrafficView.luau` | Draws traffic and hands cars to physics when they are hit |
| `src/client/World.luau` | Builds the road ahead and clears it behind |
| `src/shared/CarMesh` | The coupe's meshes, written by `tools/car_model.py`; the other cars have a folder each |
| `src/shared/TrailerMesh` | The trailers, written by `tools/trailers.py` |
| `src/server` | Saves, the shop, purchases, leaderboards, rooms and the test track |
| `src/client` | Input, camera, HUD, car body, lights, smoke and tire marks |
| `tests` | Scripted test drives |

## Test it

```sh
luau tests/drive.luau        # 0 to 100, braking, cornering, drift, burnout, hill, ice
luau -O2 --codegen tests/counter.luau   # slides on keys alone, with and without the counter-steering helper
luau tests/stress.luau       # kerbs, potholes, hills, landings, sliding into a kerb, steering response
luau tests/panels.luau       # doors, hood and boot
luau tests/road.luau         # the road plan: joints, overlaps, repeatability
luau tests/tiles.luau        # road meshes against the surface the wheels feel
luau tests/dressing.luau     # nothing solid stands on the road
luau -O2 --codegen tests/traffic.luau   # hours of traffic: crashes, red lights, jams, a parked or reckless player
luau -O2 --codegen tests/pool.luau      # several players sharing one traffic over a bad line
luau -O2 --codegen tests/fleet.luau     # the six later cars: speed, brakes, bends, kerbs
luau -O2 --codegen tests/banks.luau     # into the sides of mountains, on their own and along real roads
luau -O2 --codegen tests/towing.luau    # trailers: pulling, stopping, bends, hills and reversing
luau tests/score.luau         # what earns points, and the combo
lune run tests/garage        # buying, painting and fitting, through the real menu and server
lune run tests/motion       # how the screens move, and that nobody has to wait for it
lune run tests/admin        # who may use the admin menu, and what it does
lune run tests/cars          # buying, changing and taking apart every car
lune run tests/main          # the main script itself, with every car and with trailers
lune run tests/jobs          # deliveries: the sums, the server and the screen
lune run tests/runs          # whole runs, with the screens and the server
lune run tests/racers        # the racers on the road: meeting one, and a race won and lost
lune run tests/courses       # the drift track and the yard: how they are laid out, and a run on each
lune run tests/rooms         # codes, hosts, races, goals, passengers and other servers
lune run tests/online        # two players on one server, in real time, with the real main script
lune run tests/damage        # hits felt, metal bent, paint scratched, and a wreck
lune run tests/trafficview   # traffic drawn on a streamed road, and rammed
lune run tests/world         # 54 km through the streaming code
lune run tests/meshes        # the mesh data of every vehicle
lune run tests/factory       # meshes on a device that is short of memory
lune run tests/adapter       # units, axes and signs on the Roblox side
lune run tests/sounds        # every sound exists, and the car makes the right one
```

## Credits

Car physics based on [Vehicle Fundamentals](https://vehicle-fundamentals.prototypeeverything.com) by Prototype Everything.

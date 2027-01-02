# Checklist to a finished game

Written on 27 December 2026. In the order that makes sense: first what can break the game, then what makes people stay, then the nice things. How to do the launch itself, click by click, is in `LAUNCH.md`.

## Issues to fix

- [x] **Traffic jumps sideways.** A car that makes room slides up to 0.9 m in 0.3 s without turning its nose. `Traffic.move`: `slide` is a flat 3 m/s, and `place` gives the front and the rear the same `dodge`. On Highway (`makeRoom`), and anywhere when driving against traffic (head on in `think`). Done: eases over and steers.
- [x] **Traffic hops forward.** `startChange` carries `s` over as a share of the lane's length, which is up to 0.23 m out. Done.
- [ ] **Traffic in rooms.** Not measured: `Traffic.hear` may put a friend's car straight into another lane.
- [x] **Opening film: road inside the garage.** `Film/Set.luau`, the apron reaches from 19.1 to 25.1 m past the crossing, and the door is at 19.6. Look at the slab under the first garage too. Done.
- [x] **New car prices, agreed on 1 January 2027.** Twice as long for all cars; pay and part prices stay. Kei 4,000, van 8,000, taxi 10,000, hatch 14,000, roadster 18,000, pickup 20,000, sedan 28,000, off-roader 36,000, muscle 50,000, wagon 60,000, rally 70,000, lorry 90,000, supercar 170,000. Players keep the cars, parts and cash they have. Done.
- [ ] **Effects that look cheap.** Done: light trails, wind lines, streaks, longer sparks. Drawn and wired up: nitrous flame, tire smoke, glow (`tools/effects.py`). Uploaded too. Left: crash dust. The red lines behind the car at night and the wind lines (`Fx.luau`, `trail`) are `Trail`s without a picture or a `WidthScale`, and change in four steps. Also the streaks on the screen (`SpeedEffects`), the nitrous flame and tire smoke (`CarVisuals`), and sparks and dust (`CrashEffects`). All but the lines and streaks use the pictures Roblox brings along. Needs our own set: glow, smoke, flame, spark.
- [ ] **Cinematic lighting.** Done: colours and the golden hour. Also done: blurred background and motion blur (`Lens.luau`). Left: beams. Stronger colours for each time of day, a longer golden hour, beams in rain and fog, and a blurred background in the menu, the garage and the crash moment. Traffic must stay easy to see, and weak phones get less.
- [ ] **Money.** Compare `BALANCE.md` with real players. The biggest trailers pay less now, at most $620 a km; repeating a Night Shift job pays 24% of its price; parts and trailers ($53,000) are not counted.
- [x] **Done on 2 January 2027:** no more steam on the road, the mouse is free after a wreck, 24 players a server, manual gearbox, keys that can be changed, tire wear, engine damage, drivers with a temper.
- [x] **Also done on 2 January 2027:** tire types, gearboxes and steering kits, paid repairs or a free used set, clearer lesson cars, a new money truck and runaway, racers on the road, a drift track, gymkhana.

## 1. Must work before anybody else plays

- [ ] **Play the newest version in Studio, alone.** All 16 cars, all 7 trailers, a delivery, a crash, the garage and back. The last three updates have only been through automatic tests.
- [ ] **Look at the new light.** Day, sunset, night and morning, in and out of a tunnel, under street lamps at night.
- [ ] **Look at the three liveries on the coupe.** Sakura, Hazard and Neko, also dented and dirty.
- [ ] **Drive into mountains and walls on purpose.** This is where cars used to flip and fall through the map.
- [ ] **Play with 2 or 3 people.** Host, code, race, team, ride along, and the host leaving halfway.
- [ ] **Play on a real phone for ten minutes.** Heat, stutters, buttons that are too small.
- [ ] **Buy one pass and one cash pack** with a second account, leave, come back, and check that both are still there.
- [ ] **Check that cash and cars are saved** after leaving in the middle of a run.
- [ ] **Create the badges** and put their numbers in, see `BADGES.md`. 10 of 16 done.
- [ ] **Try time attack, a police chase, last one driving with 2 or 3 people, and the crash replay.** Only tested automatically.
- [ ] **Look at rain, a passing day, the lesson and photo mode.** All new and only tested automatically.
- [ ] **Drive the highway.** Lane splits, how much the others move over, and the walls: slide along one, and hit one hard.
- [ ] **Race somebody.** Endless or Highway, drive for a minute, catch a racer and honk. Are they too fast or too slow, do they get through the traffic, and can you turn off the route by mistake?
- [ ] **Drift and gymkhana.** Is the track wide enough, are the medals fair (5,000, 14,000 and 26,000 points; 150, 115 and 90 seconds), does a wreck put you back in a good place, and how does it run on a phone?
- [ ] **Feel the counter-steer help.** Settings, Assists. Drift with only the keys, with it on, half and off. `CATCH_LIMIT` in `src/shared/Vehicle/Vehicle.luau` is how far a slide may go (40 degrees).
- [ ] **Break an engine.** With Engine damage on, crash a few times and press Drive again: the question, the repair and the free fix, also on a phone.
- [ ] **Do the events.** Admin menu > Money truck starts one at once. Look at the letters over the road, the bar over the truck, and the money.
- [ ] **Work the Night Shift.** All six jobs. Are the hearts fair, is Slash too fast or too slow, does his car look right, and can the chats be read on a phone?
- [ ] **Look at the two new cars and the new parts.** Sit in the cruiser and the concept, open every door, crash them. Try toys, lashes, stickers and tire stripes on a few cars, and coloured lamps, flames, smoke and underglow at night.
- [ ] **Look at the six newest cars.** Kei car, old taxi, roadster, 90s sedan, wagon and rally hatch. Sit in each, open every door, crash them, and drive the roadster in the rain. Scroll the list of cars on a phone. Take a Night Shift job in the taxi: it pays 20% more.
- [ ] **Look at the new wraps.** On every car, in the garage and on the road: is a face cut off by a door or a wheel, does the colour behind it change cleanly, and how long does a wrap take to appear the first time (the server sends it)? On the taxi the checkers should go when a wrap goes on.
- [ ] **Look at the new effects.** Wind round the car in a slipstream, light behind it at night, rings, paper at gates, leaves, fireflies and sparks. Too much, too little, and does a phone keep up?
- [ ] **Meshes and memory.** Crash hard a few times in heavy traffic on a phone. Every dent should show, and the console (F9, or /console) should not fill up with "memory budget" warnings.
- [ ] **Change the colour behind a livery.** Wraps, Colour behind it, on each of the eight, also with a pearl or metal finish.
- [ ] **Watch the opening film.** Settings, Help, Watch the intro. On the best picture and on a phone: that it runs smoothly in the busy street and over the bridge, how bright the garage at the beginning, the reflections, the wind and the smoke are, that the title and the car do not jump when the menu comes, and that Skip works at any moment. Once with a long car.
- [ ] **Read what's new.** After the opening film the main menu shows a card with the changes, once. Got it, Enter and B close it; the arrows go to older updates. Settings, Help, What's new brings it back. Look at it on a phone.
- [ ] **Listen.** Drive five cars after each other (kei car, sedan, muscle car, supercar, lorry): does each have a voice of its own, and does it stay clean from idle to the red line? The opening film with sound. The radio with Z, all four stations, and the song's name over the dials. How loud the music is against the engine. A long drive with the sound on.
- [ ] **Take the driving lesson.** Settings, Help, How to play, Teach me. Look at the ghost car and the arrows on the road (size, brightness, day and night), the speed of the truck you follow, the sounds, and where the card sits on a phone.
- [ ] **Go through the new menu.** Every screen with the mouse, only with the keys, with a controller, and on a phone. Are there gaps or missing shapes, do the cards in Customize show their parts, and does another menu colour reach everything?
- [ ] **Watch the menu move.** Go through the rooms quickly and slowly: is the dash through the dark too much, does the shutter look like one, do the sounds come when things land? Then Settings, Picture, Menu movement off.
- [ ] **Meet the owner once more.** Admin menu > Meet me. The card, the picture, and Continue by mouse, Enter, pad and touch.
- [ ] **Turn the dials in Tuning.** Lowest, highest, and brakes all to the rear with anti-lock off.
- [ ] **Look at the livelier world.** Stalls and signs in town, the skyline by day and at night, bins and boxes that fly, trucks that lose their load. Watch the frame rate, on a phone above all.
- [ ] **Feel the quicker steering at 150 to 200 km/h.** `BITE` in `src/shared/Vehicle/Vehicle.luau` sets how much (0.6 now, less is calmer).
- [ ] **Allow the six sound files for this game** in the Creator Hub.
- [ ] **Be sure of the livery art.** Yours, or made with a tool or by an artist that allows use in a game that earns money.

## 2. Should be there at launch

- [x] **First drive.** Nine steps on the road, each with a moving picture, by day and in the dry, then $1,000. Also a "How to play" book in the menu, which can start the lesson again.
- [x] **A clear next goal on screen.** Under the score while driving and under the cash in the menu.
- [ ] **Balance the money.** Worked out, not yet timed with real players. See `BALANCE.md`.
- [x] **Numbers about players.** How far new players get, how runs go, where cash comes from and goes. Look under Analytics in the Creator Hub.
- [x] **Badges.** 16 in the game, with pictures. They still have to be created on Roblox, see `BADGES.md`.
- [x] **Bug reports.** Settings > Help > Report a bug, or B on the road. Read them in the admin menu > Bugs.
- [x] **Meeting the owner.** A badge and an animation for whoever is on the same server as you.
- [x] **A reason to come back tomorrow.** Three small jobs a day, and a gift that grows for seven days.
- [x] **Picture quality setting.** Automatic, Best and Fast.
- [x] **Low-end phone pass.** Automatic takes away traffic, scenery, drops and lamps when it stutters. Try it on a real phone.
- [x] **Icon and thumbnails with the new cars and liveries.** Drawn, with speed and blur: one icon and five thumbnails in `art/`. Upload them on the game page.
- [ ] **Server size.** Stands at 50 on Roblox, should be 24. The content questionnaire (rated Minimal) and the ID check are done.

## 3. Polish

- [ ] **Liveries for the other seven cars.** Only the coupe has full colour ones, seven of them. The templates are ready.
- [x] **All sounds uploaded.** Eight files and thirteen songs, in the group that owns the game.
- [ ] **Music or a radio.** There is none. It has to be music that is free to use on Roblox.
- [x] **Rain and wet roads.** Comes and goes by itself, less grip, 15% more pay.
- [x] **A day that passes.** 21 minutes for a whole day. The four fixed times are still there.
- [x] **Photo mode.** Key O, or the Photo button.
- [ ] **Controller.** Vibration is in. Trying every menu with only a pad is still to do.
- [ ] **Clean up liveries by hand.** Rough stripes near the headlights and window line of Hazard and Neko.
- [x] **Crash moment.** The big crash once more from the side of the road, slowly. Any key skips it, and it can be switched off in Settings.
- [x] **More kinds of runs.** Time attack and police chase alone, last one driving in rooms.
- [ ] **Other languages.** Portuguese and Spanish first, there are many players in both.

## 4. Around the launch

- [ ] **Closed test with a few friends for a week.** Fix what they trip over before anything new is added.
- [ ] **A community (group) and a place for bug reports.**
- [ ] **A short video of a good run** for the game page and for social media.
- [ ] **Look at the error report every day of the first week.**
- [ ] **Have the first update ready** before the launch, for the second or third week.

## Done

Driving, damage, traffic, endless road with city, highway, coast, mountains, bridges, tunnels and harbour. 16 cars, 7 trailers, deliveries, garage with parts, paint and wraps. Runs, cash, shop, passes, leaderboards, admin menu. Parties of up to 8 with races and team runs. Loading screen, sounds, settings, phone controls. Light for four times of day.

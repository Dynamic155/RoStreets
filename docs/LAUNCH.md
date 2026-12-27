# Before the game goes public

How to put the game out, step by step. What is left to build is in `CHECKLIST.md`. Roblox's rules were looked up on 26 December 2026 and change now and then; the
Audience page of the Creator Hub always shows what is missing.

## 1. Try it in Studio

- [ ] **One player.** Test > Play. Garage, all the cars, a run, a wreck, back to the garage.
  - Each new car: drive it, open its doors, put parts, paint and a wrap on it.
  - A trailer on the pickup and one on the lorry: pull away, brake, take a city corner, reverse, hit a car with the trailer. Press J when a delivery is offered and bring it there.
  - Drive until you have seen a tunnel, a bridge, the coast, a mountain pass and the harbour.
- [ ] **Two or more players.** Test > Clients and Servers, 2 or 3 players. One hosts a room, the others type in the code.
  - Free cruise: you see each other, the same traffic, dents and lamps. Lean on each other with contact on, then off.
  - Both hit the same car in traffic. It should move once, and not jump back.
  - The host presses Start driving: everybody goes. The host presses M: everybody comes back. A guest presses M twice: only they leave.
  - One with a trailer on: the others see it follow.
  - Ride along: ask for the seat in the room, look about with C, take your own car with R.
  - Join by code while the others drive, and while they race.
  - Race: start, countdown, somebody wrecks, somebody wins, "Race again".
  - Team: reach a goal, everyone is paid.
  - The host leaves in the middle of each of these.
- [ ] Watch the Output window for red lines the whole time.

## 2. Settings of the game (Creator Hub, or Game Settings in Studio)

- [ ] **Security > Allow Mesh / Image APIs: on.** Without it there are no cars and no road. The owner has to be ID-verified for it.
- [ ] **Security > Enable Studio Access to API Services: on**, to try saving in Studio.
- [ ] **Server size: 24.** Rooms hold 8, so that is three full rooms. Try 16 if servers get slow.
- [ ] **Devices:** computer, phone and tablet. Leave console off until somebody has played a whole evening on a pad.
- [ ] **Avatars** do not matter; nobody has a body here.
- [ ] Private servers: free or off, as you like. Codes work there too, but only for those on that server.

## 3. On real devices

- [ ] A phone, in a room, for ten minutes. Watch for heat, crashes and stutters. If it struggles: `most` in `client/TrafficView.luau`, `AHEAD` in `client/World.luau`.
- [ ] A slow line: Studio > Settings > Network > Incoming Replication Lag 0.1 to 0.2.
- [ ] Two accounts on two servers: host on one, type the code on the other. This only works in the published game, not in Studio.
- [ ] Invite a friend with the Invite button.
- [ ] Buy one pass and one product with a second account, and check that both are there after coming back.

## 4. Sounds

- [ ] The six sound files must be allowed for this game: Creator Hub > Creations > Development Items > Audio > each file > Permissions.
- [ ] Optional: upload `sounds/rostreets_boost.ogg` and put its number behind `boost` in `Shared/Sounds/Ids.luau`. Until then turbos borrow a sound.
- [ ] The same with `sounds/rostreets_weather.ogg`, behind `weather`: rain, thunder and wet tires.
- [ ] And with `sounds/rostreets_chase.ogg`, behind `chase`: the siren.

## 5. The page

- [ ] Badges: five a day are free, so start early. See `docs/BADGES.md`.
- [ ] Icon and thumbnails from `art/`, name and description from `docs/STORE.md`.
- [ ] **Content questionnaire.** Answer for what is in the game: cars crash and get dented, nobody is hurt and there is no blood. No gambling, no paid random items. Passes and products are sold. Players can write on their number plate, and Roblox's filter checks it. There is no chat of our own.
- [ ] A community or group link, if you have one.

## 6. Who may play

| Who | What Roblox asks for |
|---|---|
| Ages 16 and up, and trusted friends | An account in good standing that is at least 2 days old, an age check, and the first question of the questionnaire |
| Everyone, with the under-16s | All of that, ID (18 and older), two-step verification, the whole questionnaire with a rating up to Moderate, Roblox Plus or Premium for two months in a row or a refundable 1,000 Robux, and passing Roblox's own evaluation |

- [ ] Start with **Limited** and a few friends for a week.
- [ ] Then **Public** for 16 and up. The rest follows from there: the evaluation looks at how many people really play.

## 7. Once it is out

- [ ] Look at Creator Hub > Monitoring > Error Report every day of the first week.
- [ ] Analytics: how long the first visit lasts, and how many come back the next day.
- [ ] When Roblox writes that somebody wants their data erased, run this in the command bar with their number:

```lua
local id = 0 -- the user ID from the message
local stores = game:GetService("DataStoreService")
stores:GetDataStore("Players", "v1"):RemoveAsync("Player_" .. id)
for _, board in require(game.ReplicatedStorage.Shared.Scoring.Records).boards do
	stores:GetOrderedDataStore("Board_" .. board.key, "v1"):RemoveAsync(tostring(id))
end
```

## What was fixed for this

- Cars used to be on the server, where strangers on the same server could run into each other's invisible cars. Now each device builds the cars it shows.
- The first test in Studio lost the cars at the start of a race: Roblox gives an anchored car an infinite mass, and that went into the physics. It now uses the mass of the car itself, and a car that is ever lost is put back on the road.
- Progress can be written by one server at a time. Hopping between servers can no longer bring old cash back or lose new cash.
- Everything a device sends in a room is checked and limited on the server: sizes, rates, distances, points and places.

## Ideas for later

Badges, daily rewards, a "last one driving" mode, console.

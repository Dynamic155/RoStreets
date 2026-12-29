# Sounds

All sounds of the game are our own. `tools/sounds.py` makes them from nothing, so there is no licence to worry about.
They sit in eight files in `sounds/`, because Roblox limits how many audio files an account may upload in a month. All
eight are uploaded, and their numbers are in `src/shared/Sounds/Ids.luau`.

Should one of them go missing (its number set to 0), the game makes do: with sounds from the other files, or with free ones
from Roblox's own library, which it looks for when a server starts.

## Engines

`tools/engines.py` builds ten engines from how each really fires: a four, a tiny three, a hot four, a boxer, a straight six,
a V6, a V8, a flat-plane V8 and a diesel, and one from next Thursday. Which car has which, how high it is tuned, its tone and
its horn are in `src/shared/Sounds/Engines.luau`; traffic is in there too. A louder exhaust opens the tone up.

## Music

The menu theme and the radio's stations are in `src/shared/Sounds/Songs.luau`, with the number and the length in seconds of
each song. To add one: upload it on the Creator Dashboard to the group that owns the game, then add a line. The songs were
made with Suno on a paid plan, which is what allows them in a public game. Do not add songs made on a free plan.

## Upload ours in Studio

1. Open the place and publish it once (File > Publish to Roblox).
2. Open the Asset Manager, press Import, and pick the `rostreets_*.ogg` files that changed.
3. Once Roblox has checked them, right-click each one and copy its asset ID.
4. In the Explorer open ReplicatedStorage > Shared > Sounds > Ids and put each number behind its name:
   `rostreets_engine` goes behind `engine`, and so on.
5. Press Play. Files with a number are ours, the rest are still borrowed.

If a sound stays silent, open it on the Creator Dashboard and check under Permissions that this experience may use it.

## Or with one command

Make an API key at create.roblox.com > Credentials with the Assets API (read and write), then in this folder:

    ROBLOX_API_KEY=... python3 tools/upload_sounds.py YOUR_USER_ID

It uploads the files and writes the numbers into `src/shared/Sounds/Ids.luau`. Never put the key in the repository.

## Changing a sound

Edit `tools/sounds.py` and run it from the repository's root. It writes the files again and also
`src/shared/Sounds/Pack.luau`, which says where in which file each sound lies. Then upload the files that changed.

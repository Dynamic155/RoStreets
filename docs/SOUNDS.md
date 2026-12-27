# Sounds

All sounds of the game are our own. `tools/sounds.py` makes them from nothing, so there is no licence to worry about.
They sit in nine files in `sounds/`, because Roblox limits how many audio files an account may upload in a month.

Until those files are uploaded, the game looks for free sounds in Roblox's own library when a server starts and plays
those instead. The Output window says how many it found.

`boost` (turbo whistle, blow-off valve, supercharger) and `weather` (rain, rain on the roof, tires on a wet road, thunder)
and `chase` (the siren) are the newest. While their numbers are 0, the game makes do with sounds from the other files.

## Upload ours in Studio

1. Open the place and publish it once (File > Publish to Roblox).
2. Open the Asset Manager, press Import, and pick the nine `rostreets_*.ogg` files.
3. Once Roblox has checked them, right-click each one and copy its asset ID.
4. In the Explorer open ReplicatedStorage > Shared > Sounds > Ids and put each number behind its name:
   `rostreets_engine` goes behind `engine`, and so on.
5. Press Play. Files with a number are ours, the rest are still borrowed.

If a sound stays silent, open it on the Creator Dashboard and check under Permissions that this experience may use it.

## Or with one command

Make an API key at create.roblox.com > Credentials with the Assets API (read and write), then in this folder:

    ROBLOX_API_KEY=... python3 tools/upload_sounds.py YOUR_USER_ID

It uploads the nine files and writes the numbers into `src/shared/Sounds/Ids.luau`. Never put the key in the repository.

## Changing a sound

Edit `tools/sounds.py` and run it from the repository's root. It writes the files again and also
`src/shared/Sounds/Pack.luau`, which says where in which file each sound lies. Then upload the files that changed.

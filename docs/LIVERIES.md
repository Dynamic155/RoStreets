# Making your own liveries

A livery is one picture, 1024 x 1024, with the five sides of a car on it: left, right, top, front and back. Every side is drawn the way you see it from outside, so words read normally everywhere. What you leave clear shows the car's own colour.

## 1. Draw it

There is a template for every car in `art/liveries`:

- `layered_templates.zip` has layered files (.psd) for Photoshop, Photopea, Krita, Clip Studio and most other art programs. Paint on the layer called YOUR ART GOES HERE.
- The .png files are the same templates in one flat picture.

On a template:

- Clear areas show your art.
- Striped areas are painted from another side. The hood, for example, takes its paint from the top view, not from the front.
- Dark grey is glass, lamps and tires.

Tips:

- Keep a face or anything with detail on one side, away from the striped edges and the gap round the door.
- The templates are 2048 x 2048 so that there is room to draw. In the game a side of the coupe is about 820 x 210 pixels, so go for bold shapes and clean outlines. Tiny details are lost.
- The lorry has the least detail, because it is so tall.
- A thin white or black edge round a character makes it look like a real vinyl sticker.
- To put the same character on both sides, mirror it if it should face the nose on both. Do not mirror words.

## 2. Save it

Hide the car colour, guide and label layers. Export a PNG with a clear background, scaled to 1024 x 1024.

If the template's lines ended up in the picture itself, `python3 tools/livery_clean.py <car> <picture> <sheet.png>` takes them out. It also puts the five sides back in their place if the picture came out squeezed or shifted. For dark art with bright edges along those lines, add `trims`. If the striped parts and the mirrors were left unpainted, add `stripes`. Finished sheets are kept in `art/liveries/finished`.

No art yet? `python3 tools/shard_livery.py <car> <sheet.png> [word]` draws a sharp blue, navy and white base for any car, to put a character of your own on.

## 3. Put it on Roblox

1. Upload the PNG as an **image** to the account (or group) that owns the game. The Asset Manager in Studio does this.
2. Wait until it has been through moderation.
3. Copy its asset ID. It has to be the ID of the image. A decal has a number of its own, and that one does not work here.

## 4. Look at it in the game

Press P for the admin menu, type the ID in "Try livery: image ID" and press Enter. It goes on the car you are in, on your screen only. Empty the box and press Enter to take it off.

## 5. Sell it in the garage

Add a line to `src/shared/Garage/CustomWraps.luau` (in Studio: ReplicatedStorage, Shared, Garage, CustomWraps):

```lua
{ car = "coupe", id = "NightGirl", name = "Night girl", price = 2500, note = "Drawn by Vixiie", image = 1234567890 },
```

- `car` is coupe, truck, hatch, muscle, super, offroad, van, lorry, cruiser, neon, kei, wagon, rally, sedan, roadster or taxi. A livery fits one car.
- `id` is letters and digits only. Never change it after people have bought the livery, or they lose it.
- `image` is the number from step 3.

It shows up on the Wraps page of that car, right after "No wrap". Scratches, dirt, dents and finishes go over it like any other paint, and other players see it too.

## Or build it into the game

A livery can also go into the game itself, so that there is nothing to upload and nothing to wait for. All the wraps that come with the game are done like that. Their sheets are in `art/liveries/finished` (`python3 tools/livery_pack.py HatchRally art/liveries/finished/wraps/HatchRally.webp hatch`).

The wraps of the update of 29 December 2026 were made with an image generator over the flat templates, then cleaned with `livery_clean.py <car> <picture> <sheet.png> trims stripes`. What to ask it for: keep the template exactly as it is, a pure black base, no text or brands, an original character if there is one, and that one only on the two sides.

1. Run `python3 tools/livery_pack.py <Name> <sheet.png> <car>`. It writes the picture to `src/art`. The server keeps those and sends one when somebody needs it.
2. In `src/shared/Garage/Catalog.luau`, add an `item("wrap.Name", ...)` to the wraps of the car and the name to `Catalog.printed`.

The big black areas of a built-in livery are see-through, and the player picks their colour on the Wraps page under "Colour behind it". It starts out black. Which black counts as background is set in `tools/livery_open.py`: `USUAL` fits most. For another setting add the livery's name to `HOW`, and boxes around faces, lettering and anything else that must stay black to `KEEP`. To see it in another colour before packing: `python3 tools/livery_open.py <Name> <sheet.png> <preview.png> 178,26,26`.

Each one makes the place file up to about half a megabyte larger.

## Whose art

Only use art you drew, paid for, or have written permission to use in a game that earns money. Characters from a real show, game or comic belong to somebody, also when a fan drew the picture. Roblox can take the picture or the whole game down for it. An artist can draw you an original character in the same style. Agree beforehand that it may be used in a commercial game.

## If it does not show up

The output window says which picture did not load. Usually it is one of these:

- It is a decal ID instead of an image ID.
- The image belongs to another account than the game.
- It is still being moderated.
- Mesh and image APIs are switched off in the game settings (see LAUNCH.md).

## New templates

After changing the shape of a car, run `python3 tools/livery_kit.py <folder>` for new templates.

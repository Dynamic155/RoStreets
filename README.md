# RoStreets

An endless driving game for Roblox: a road that builds itself, live traffic in both directions, and points for distance, speed and near misses.

**Now:** the coupe on an endless road through city, country and highway, with crossings, hills and exits you can take.
**Next:** traffic, then crashes with scratches and dirt, scoring and polish.

## Play it

Open `RoStreets.rbxlx` in Roblox Studio and press Play.

| Key | Action |
|---|---|
| W / S | Drive / brake, then reverse |
| A / D | Steer |
| Space | Handbrake |
| W + S from a stop | Burnout |
| L | Headlights |
| Q / E / X | Left, right and hazard lights |
| 1 / 2 | Left and right door |
| 3 / 4 | Hood / boot |
| C | Camera, including the driver's seat |
| N | Time of day |
| R | Back onto the road |
| T | Driving assists on or off |
| H | Hide the key list |

Gamepad and touch also work.

## Build it

With [Rojo](https://rojo.space) 7.5 or newer:

```sh
./build.sh
```

When syncing with `rojo serve` instead, copy the settings listed in `build.sh` once in Studio.

**Before publishing:** turn on Experience Settings > Security > Allow Mesh / Image APIs. The car's meshes are built in code and need it.

The car is modelled by a script. To change its shape, edit `tools/car_model.py` and run `python3 tools/car_model.py`.

## Layout

| Path | What it holds |
|---|---|
| `src/shared/Vehicle` | The car physics. Plain Luau in SI units, no Roblox calls |
| `src/shared/Vehicle/Settings.luau` | Every tuning value |
| `src/shared/RobloxBody.luau` | Connects the physics to Roblox parts, units and axes |
| `src/shared/Config.luau` | Map, road seed and driving side |
| `src/shared/Road` | Plans the road from a seed: route, surface, meshes and everything beside it. No Roblox calls |
| `src/shared/PropMesh` | Buildings, trees, signs and debris, written by `tools/props.py` |
| `src/shared/RoadMarks` | Potholes, cracks and stains, written by `tools/textures.py` |
| `src/client/World.luau` | Builds the road ahead and clears it behind |
| `src/shared/CarMesh` | The car's meshes, written by `tools/car_model.py` |
| `src/server` | Builds the car's physics body and the test track |
| `src/client` | Input, camera, HUD, car body, lights, smoke and tire marks |
| `tests` | Scripted test drives |

## Test it

```sh
luau tests/drive.luau        # 0 to 100, braking, cornering, drift, burnout, hill, ice
luau tests/panels.luau       # doors, hood and boot
luau tests/road.luau         # the road plan: joints, overlaps, repeatability
luau tests/tiles.luau        # road meshes against the surface the wheels feel
luau tests/dressing.luau     # nothing solid stands on the road
lune run tests/world         # 54 km through the streaming code
lune run tests/meshes        # the car's mesh data
lune run tests/adapter       # units, axes and signs on the Roblox side
```

## Credits

Car physics based on [Vehicle Fundamentals](https://vehicle-fundamentals.prototypeeverything.com) by Prototype Everything.

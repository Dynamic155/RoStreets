# RoStreets

An endless driving game for Roblox: a road that builds itself, live traffic in both directions, and points for distance, speed and near misses.

**Now:** stage 1, a drivable car on a test track.
**Next:** the modelled car with working doors, hood and boot, then the endless road, traffic, scoring and polish.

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
| C | Camera |
| R | Reset |
| T | Driving assists on or off |
| H | Hide the key list |

Gamepad and touch also work.

## Build it

With [Rojo](https://rojo.space) 7.5 or newer:

```sh
./build.sh
```

When syncing with `rojo serve` instead, set `Workspace.UseFixedSimulation` to Enabled once in Studio.

## Layout

| Path | What it holds |
|---|---|
| `src/shared/Vehicle` | The car physics. Plain Luau in SI units, no Roblox calls |
| `src/shared/Vehicle/Settings.luau` | Every tuning value |
| `src/shared/RobloxBody.luau` | Connects the physics to Roblox parts, units and axes |
| `src/server` | Builds the car and the test track |
| `src/client` | Input, camera, HUD, wheels, lights, smoke and tire marks |
| `tests` | Scripted test drives |

## Test it

```sh
luau tests/drive.luau        # 0 to 100, braking, cornering, drift, burnout, hill, ice
lune run tests/adapter       # units, axes and signs on the Roblox side
```

## Credits

Car physics based on [Vehicle Fundamentals](https://vehicle-fundamentals.prototypeeverything.com) by Prototype Everything.

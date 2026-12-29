-- The light outside: the looks of the day, the eye in a tunnel, and the lamps along the road.
-- Run from the repo root: lune run tests/lamps
local fake = require("./fake")
local load, roblox = fake.load, fake.roblox
local v = roblox.Vector3.new

local function check(name, ok, value)
	print((if ok then "ok   " else "FAIL ") .. name, if value == nil then "" else value)
	assert(ok, name)
end

local Lighting = fake.Lighting
local clouds = { Cover = 0 }
fake.workspace_.Terrain = { FindFirstChildOfClass = function() return clouds end }
Lighting.FindFirstChildOfClass = function() return nil end
local Sky = load("src/client/Sky")
local seen = {}
for time in Sky.names do
	Sky.set(time)
	check(Sky.names[time] .. " has its own light and clouds", (time == 4 or not seen[Lighting.ClockTime] and not seen[clouds.Cover]) and Lighting.ShadowSoftness > 0, Lighting.ClockTime)
	if time < 4 then seen[Lighting.ClockTime], seen[clouds.Cover] = true, true end
end

-- A passing day: round once, without a jump.
local Clock = load("src/shared/Day/Clock")
Sky.set(4)
local last, jump, phases = Lighting.ExposureCompensation, 0, {}
for t = 1, 1260 * 2 do
	fake.now = t / 2
	Sky.update(0.5, false)
	jump = math.max(jump, math.abs(Lighting.ExposureCompensation - last))
	last = Lighting.ExposureCompensation
	phases[Sky.time] = true
end
check("a passing day never jumps", jump < 0.03, jump)
check("and goes through all four", phases[0] and phases[1] and phases[2] and phases[3])
-- Rain: greyer and softer, and gone again without a trace.
fake.now = 0
Sky.set(0)
local sun, cover = Lighting.Brightness, clouds.Cover
Sky.update(1, false) Sky.weather(1, 1) Sky.update(1, false)
check("rain takes the sun away", Lighting.Brightness < sun * 0.75 and clouds.Cover > cover, Lighting.Brightness)
Sky.weather(0, 0) Sky.update(1, false)
check("and gives it back", math.abs(Lighting.Brightness - sun) < 1e-6 and math.abs(clouds.Cover - cover) < 1e-6)
fake.now = nil

local function run(seconds, isUnder) for _ = 1, seconds * 60 do Sky.update(1 / 60, isUnder) end return Lighting.ExposureCompensation end
Sky.set(0)
local day = Lighting.ExposureCompensation
local soon, later = run(0.2, true), run(8, true)
check("the eye opens slowly in a tunnel", soon < day + 0.2 and later > day + 0.55 and later < day + 0.65, later)
local out = run(0.1, false)
check("and the day glares when it ends", out > day + 0.35, out)
check("until it is as before", math.abs(run(8, false) - day) < 1e-6)
Sky.set(Sky.NIGHT)
local night = Lighting.ExposureCompensation
check("nothing changes at night", run(5, true) == night)
Sky.set(0) run(5, true) Sky.indoors(true)
check("the workshop has light of its own", Lighting.ExposureCompensation == 0 and run(1, true) == 0)
Sky.indoors(false)
check("and outside it starts afresh", Lighting.ExposureCompensation == day)

local Lamps = load("src/client/Lamps")
local lights = {}
for i = 1, 60 do
	lights[i] = {}
	Lamps.add(lights[i], { CFrame = { Position = v(i * 100, 28, 0) } })
end
local function count(key) local n = 0 for _, l in lights do if l[key] then n += 1 end end return n end
local function drive(seconds, x, fps) for _ = 1, seconds * fps do Lamps.update(1 / fps, v(x, 0, 0)) end end
drive(1, 1000, 60)
check("lamps near the car are lit, the rest is not", count("Enabled") > 8 and count("Enabled") < 16, count("Enabled"))
check("the nearest three throw shadows", count("Shadows") == 3 and lights[10].Shadows)
drive(1, 3010, 60)
check("and it goes along with the car", lights[30].Shadows and not lights[10].Enabled and count("Shadows") == 3)
drive(12, 3010, 30)
check("a slow device does without the shadows", count("Shadows") == 0 and count("Enabled") > 8)
drive(20, 3010, 60)
check("and does not try again at once", count("Shadows") == 0)
drive(60, 3010, 60)
check("but later it does", count("Shadows") == 3)
for _, l in lights do Lamps.remove(l) end
local ok = pcall(drive, 1, 0, 60)
check("lamps can go away", ok)
print("all checks passed")

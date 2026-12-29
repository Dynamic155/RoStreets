-- Every sound that is asked for exists, engines fade evenly, and the car makes the right noise for what it does.
-- Run from the repo root: lune run tests/sounds
local fs = require("@lune/fs")
local fake = require("./fake")
local load, Instance, Vector3 = fake.load, fake.roblox.Instance, fake.roblox.Vector3
local Pack, Finds, Ids, Mix = load("src/shared/Sounds/Pack"), load("src/shared/Sounds/Finds"), load("src/shared/Sounds/Ids"), load("src/shared/Sounds/Mix")
local function check(name, ok, value)
	print((if ok then "ok   " else "FAIL ") .. name, if value == nil then "" else value)
	assert(ok, name)
end

for name, own in Pack do
	assert(Ids[own.file], name .. " is in a file without a number")
	assert(own.to > own.from + 0.05, name)
end
for name in Finds.list do assert(Pack[name], name .. " is looked for but not ours") end
for name, other in Finds.same do assert(Pack[name] and Finds.list[other], name .. " has no stand-in") end
local asked = 0
for _, file in fs.readDir("src/client") do
	if not fs.isFile("src/client/" .. file) then continue end
	local text = fs.readFile("src/client/" .. file)
	for name in text:gmatch('Sounds%.%a+%("(%w+)"') do asked += 1 assert(Pack[name], `{file} asks for {name}`) end
end
check("every sound that is asked for is ours", asked > 15, asked)
local uncovered = 0
for name in Pack do if not (Finds.made[name] or Finds.list[name] or Finds.same[name] or name:match("^o[nf]")) then uncovered += 1 print("     no stand-in: " .. name) end end
check("and has a stand-in", uncovered == 0)

local function sum(bands, rpm, has)
	local out, power, most = {}, 0, 0
	Mix.engine(bands, rpm, has, out, 1)
	for _, o in out do power += o.volume ^ 2 most = math.max(most, if o.volume > 0.05 then o.speed else 0) end
	return power, most
end
for rpm = 700, 7600, 50 do
	local power, speed = sum(Mix.on, rpm, function() return true end)
	assert(math.abs(power - 1) < 1e-6 and speed < 2.4, `uneven at {rpm}`)
	assert(math.abs(sum(Mix.on, rpm, function(n) return n == "on3" end) - 1) < 1e-6)
	assert(sum(Mix.on, rpm, function() return false end) == 0)
end
check("the engine is equally loud between its recordings", true)
check("what comes nearer sounds higher", Mix.doppler(30) > 1.1 and Mix.doppler(-30) < 0.93 and Mix.doppler(0) == 1)
local find = Finds.list.horn1
local best = Mix.choose({ { Title = "Car Horn Song (Phonk)", Duration = 2, Id = 1 }, { Title = "Horn", Duration = 40, Id = 2 }, { Title = "Car Horn Honk", Duration = 1.2, Id = 3, IsEndorsed = true }, { Title = "Car Horn", Duration = 1, Id = 4 } }, find)
check("the library's best is picked by name and length", best and best.Id == 3)
check("and nothing rather than rubbish", Mix.choose({ { Title = "Horn", Duration = 400, Id = 2 } }, find) == nil)

-- A made-up car.
local wheels = {}
for i = 1, 4 do wheels[i] = { isGrounded = true, surfaceRolling = 0, slip = 0.2, springLength = 0.25, rub = 0, slide = function(self) return self.rub end } end
local vehicle = { settings = { engine = { maxRpm = 7200 } }, drive = { boost = 0, cut = 0, rpm = 1000, gear = 1, isAtLimiter = false }, input = { throttle = 0 }, speedForward = 0, nitro = 0, wake = 0, sling = 0, wheels = wheels }
local panels = { list = { Hood = { isLatched = true } } }
local CarSounds = load("src/client/CarSounds")
local ears, bangs = CarSounds.new(vehicle, panels), 0
ears.onPop = function() bangs += 1 end
local function run(seconds, inside, where, night) for _ = 1, seconds * 60 do ears:update(1 / 60, inside == true, where or "Rural", night == true) end end
run(1)
check("idles", ears.engine.off1.volume > 0.1 and ears.engine.on5.volume == 0 and ears.loops.wind.volume < 0.01)
vehicle.drive.rpm, vehicle.input.throttle, vehicle.speedForward = 6400, 1, 40
run(1)
check("pulls", ears.engine.on5.volume > 0.4 and ears.engine.off1.volume < 0.05 and ears.loops.wind.volume > 0.1, ears.engine.on5.volume)
vehicle.drive.charger = { kind = "turbo", gain = 0.5 }
vehicle.drive.boost = 1
run(1)
check("a turbo whistles", ears.loops.spool.volume > 0.05 and ears.loops.whine.volume == 0, ears.loops.spool.volume)
vehicle.drive.cut = 0.1
vehicle.drive.boost = 0.6
run(0.1)
check("flutters between gears", (fake.heard.flutter or 0) + (fake.heard.gust or 0) >= 1)
vehicle.drive.cut, vehicle.drive.boost = 0, 1
run(1)
vehicle.drive.boost = 0.1
run(0.2)
check("and lets go once", fake.heard.blowoff == 1)
vehicle.drive.charger = nil
run(1)
check("without one there is nothing to hear", ears.loops.spool.volume < 0.02)
vehicle.drive.gear = 2
run(0.5)
check("shifts with a bang", fake.heard.shift == 1 and bangs == 1)
vehicle.input.throttle = 0
run(1.5)
check("crackles on lifting off", bangs >= 2)
wheels[3].rub, wheels[3].slip = 1, 3
run(0.4)
check("tires cry", ears.loops.screech.volume > 0.4)
for _, w in wheels do w.surfaceRolling = 0.03 end
run(1)
check("but not on grass", ears.loops.screech.volume < 0.02 and ears.loops.dirt.volume > 0.3 and ears.loops.road.volume < 0.02)
panels.list.Hood.isLatched = false
wheels[1].springLength = 0.15
run(0.1)
check("lids and kerbs are heard", fake.heard.unlatch == 1 and (fake.heard.bump or 0) >= 1)
run(3, false, "City", false)
local city = ears.loops.city.volume
run(6, false, "Rural", true)
check("places change", city > 0.1 and ears.loops.city.volume < 0.02 and ears.loops.night.volume > 0.1)
ears:crash(0.9)
check("big crashes break glass", fake.heard.crash4 == 1 and fake.heard.glass == 1)
ears:die()
run(0.2)
check("a dead engine is silent", ears.engine.off1.volume == 0 and fake.heard.die == 1)
ears:idle(1 / 60)
check("so is the car in the garage", ears.loops.wind.volume == 0)

-- Traffic: the nearest get a voice.
local TrafficSounds = load("src/client/TrafficSounds")
fake.services.Workspace = nil
local others = TrafficSounds.new()
local cars = {}
for i = 1, 20 do cars[i] = { x = i * 6, y = 0, z = 0, h = 0, v = 15, vx = 0, vz = 15, a = 0, kind = { length = 4 + i / 100, isBig = i == 2 } } end
local me = { x = 0, z = 0, vx = 0, vz = 0 }
for _ = 1, 60 do others:update(1 / 60, { cars = cars }, me, { originX = 0, originZ = 0 }) end
local n, big = 0, false
for _, voice in others.voices do if voice.car then n += 1 assert(voice.car.x <= 42.1) big = big or voice.truck.volume > 0.1 end end
check("the seven nearest cars are heard, the truck as a truck", n == 7 and big, n)
others:honk(cars[2])
others:update(1 / 60, { cars = cars }, me, { originX = 0, originZ = 0 })
local honks = 0
for _, voice in others.voices do honks += if voice.horn3.volume > 0 then 1 else 0 end
check("trucks have truck horns", honks == 1)
for i, car in cars do car.x += 500 end
for _ = 1, 120 do others:update(1 / 60, { cars = cars }, me, { originX = 0, originZ = 0 }) end
for _, voice in others.voices do assert(voice.car == nil) end
check("and nobody is heard from far away", true)
print("all checks passed")

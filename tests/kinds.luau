-- Other kinds of runs: against the clock, and away from the police on a real road with traffic. And the replay.
-- Run from the repo root: lune run tests/kinds
local fake = require("./fake")
local load, task, roblox = fake.load, fake.task, fake.roblox
local CFrame, Vector3 = roblox.CFrame, roblox.Vector3
local Shapes, Route = load("src/shared/Road/Shapes"), load("src/shared/Road/Route")
local M, DT = 0.28, 1 / 60

local function check(name, ok, value)
	print((if ok then "ok   " else "FAIL ") .. name, if value == nil then "" else value)
	assert(ok, name)
end

-- ---------------------------------------------------------------- The clock
local Modes = load("src/shared/Scoring/Modes")
local function clocked(speed)
	local clock, at, time = Modes.clock(500), 500, 0
	while not clock.isOver and time < 2000 do
		at += speed * DT
		time += DT
		clock:step(DT, at)
	end
	return clock.gates, time, clock
end
local slow, slowTime = clocked(60 / 3.6)
local fair, fairTime = clocked(130 / 3.6)
local quick, quickTime = clocked(200 / 3.6)
check("at 60 km/h the time runs out at once", slow == 0 and math.abs(slowTime - 40) < 0.1, slowTime)
check("at 130 one gets some way", fair >= 5 and fair <= 16, `{fair} gates, {fairTime // 1} s`)
check("and further when quick, but not for ever", quick > fair + 3 and quickTime < 900, `{quick} gates, {quickTime // 1} s`)
local clock = Modes.clock(0)
clock:add(500)
check("nobody can hoard time", clock.left == 60)
clock:step(DT, 790) clock:step(DT, 100)
check("going back does not lose what was driven", clock.far == 790)
local given, points = clock:step(DT, 801)
check("a gate gives time and points", given == 26 and points == 250)

-- ---------------------------------------------------------------- The police
local World, TrafficView, Chase = load("src/client/World"), load("src/client/TrafficView"), load("src/shared/Traffic/Chase")
local world, view, chase, me, node, s, time
local function begin(seed, density)
	if view then view:destroy() world:destroy() end
	world = World.new(seed, true)
	world:update(-1.7, 12)
	while not world:isReady() do task.wait() end
	view = TrafficView.new(world, seed, density)
	while not view.isReady do task.wait() end
	me = { x = -1.7, y = 0, z = 12, h = 0, v = 0, vx = 0, vz = 0, half = 2.24, width = 1.78, signal = 0, isPlayer = true }
	chase = Chase.new(view.traffic, function(x, z) local y, _, r = world:ground(x - world.originX, z - world.originZ) return y, r > 0.005 end, 4)
	node, s, time = world.root, 12, 0
end
local bad = 0
local function frame(speed)
	time += DT
	s += speed * DT
	if s >= node.piece.path.length then
		s -= node.piece.path.length
		node = world:child(node, 1)
	end
	local x, y, z, h = Shapes.at(node.piece.path, s, -1.7)
	local p = Route.toWorld(node.piece.frame, x, y, z, h)
	me.x, me.y, me.z, me.h = p.x, p.y, p.z, p.heading
	me.v, me.vx, me.vz = speed, math.sin(p.heading) * speed, math.cos(p.heading) * speed
	local move = world:shift(p.x - world.originX, p.z - world.originZ)
	if move then view:shift(move) end
	world:update(p.x - world.originX, p.z - world.originZ)
	chase:step(DT, me)
	for _, unit in chase.units do
		local car = unit.car
		assert(car.x == car.x and car.y == car.y and car.h == car.h and car.v == car.v, "a police car is nowhere")
		if car.state == "Chase" then
			if car.v > 3 then view:ram(car, DT * 2) end
			local ground, _, rolling = world:ground(car.x - world.originX, car.z - world.originZ)
			local isNear = (car.x - me.x) ^ 2 + (car.z - me.z) ^ 2 < 90 * 90 -- the road further back is not known in detail
			if isNear and math.abs(ground - car.y) > 0.4 or isNear and rolling > 0.005 then bad += 1 end
		end
	end
	-- What physics would do with those that were hit: they slide on and stop.
	for _, look in view.looks do
		local hull = look.hull
		if hull then
			hull.AssemblyAngularVelocity = Vector3.zero
			hull.CFrame += hull.AssemblyLinearVelocity * DT
			hull.AssemblyLinearVelocity *= 0.98
		end
	end
	local eye = CFrame.new((p.x - world.originX) / M, 9, -(p.z - world.originZ) / M) * CFrame.Angles(0, -p.heading, 0)
	view:update(DT, time, me, eye, false)
end
local seen = {}
local function run(seconds, speed, each)
	for i = 1, seconds * 60 do
		frame(speed)
		for _, event in chase.events do seen[event.kind] = (seen[event.kind] or 0) + 1 end
		table.clear(chase.events)
		if each then each() end
		if i % 6 == 0 then task.wait() end
	end
end
begin(4000, 0)
run(4, 28)
check("nobody at first", chase.heat == 0 and #chase.units == 0)
run(5, 28)
check("then one turns up behind", chase.heat == 1 and #chase.units == 1 and seen.Police == 1)
local least = math.huge
run(14, 28, function() least = math.min(least, chase.nearest) end)
check("and catches up", least < 9, least)
check("on the road", bad < 60, bad)
local car = chase.units[1].car
local look = view.looks[car]
check("in a car that looks the part", look and #look.lights.LampRed == 1 and #look.lights.LampBlue == 1 and car.kind.name == "Police")
-- Rammed lightly it comes back, hard it does not.
car.state, car.hitAt, car.loose, car.isUp = "Loose", 4, 1, true
chase:step(DT, me)
check("a nudge does not stop it", #chase.units == 1 and car.isBack and view.traffic:recover(car) and car.state == "Chase")
car.state, car.hitAt, car.loose = "Loose", 14, 0
me.x, me.z = car.x + 6, car.z
chase:step(DT, me)
check("a real hit does", #chase.units == 0 and chase.taken == 1 and not car.isPolice and chase.events[1].kind == "Takedown")
table.clear(chase.events)
run(14, 28, function() chase.spare = 0 if chase.heat > 0 and #chase.units > 0 and not chase.isCaught then for _, unit in chase.units do unit.car.x += 900 end end end)
check("with nobody left one is away", seen["Got away"] == 1 and chase.away == 1 and chase.heat == 0)
run(12, 28)
check("until the next wave, which is worse", chase.wave == 2 and chase.heat >= 2 and #chase.units >= 1, chase.heat)
run(20, 20)
seen.Busted = nil
for _ = 1, 60 * 12 do frame(0) for _, event in chase.events do seen[event.kind] = true end if chase.isCaught then break end end
check("standing still means busted", chase.isCaught and seen.Busted)

-- In thick traffic, for a while.
bad = 0
begin(812, 1)
local crashes, most, blocks, loose = 0, 0, 0, 0
seen = {}
local start = os.clock()
run(110, 30, function()
	most = math.max(most, #chase.units)
	for _, unit in chase.units do
		blocks = math.max(blocks, if unit.role == "Block" then 1 else 0)
		loose += if unit.car.state == "Loose" then 1 else 0
	end
end)
print(`     stars {chase.heat}, most at once {most}, taken out {seen.Takedown or 0} of {chase.taken}, got away {seen["Got away"] or 0}, off the road {bad} of {110 * 60}, loose {loose}, {(os.clock() - start) // 1} s`)
check("it gets worse with time", chase.wave > 1 or chase.heat > 1, most)
check("they stay on the road in traffic", bad < 110 * 60 * 0.12, bad)
-- Road blocks, on an open road.
begin(4000, 0)
blocks = 0
chase.wave = 2
run(75, 30, function() for _, unit in chase.units do if unit.role == "Block" then blocks = math.max(blocks, unit.age) end end end)
check("from the third star on they block the road", chase.heat >= 3 and blocks > 3, blocks)
local place, wide = world:along(world:progress(me.x - world.originX, me.z - world.originZ))
check("the gate would stand across the road", place and wide > 8 and wide < 40 and (place.Position - Vector3.new((me.x - world.originX) / M, me.y / M, -(me.z - world.originZ) / M)).Magnitude < wide / M, wide)
chase:clear()
local left = 0
for _, other in view.traffic.cars do left += if other.isPolice then 1 else 0 end
check("gone when the run is over", left == 0 and #chase.units == 0)

-- ---------------------------------------------------------------- The crash moment
do
	local screens = roblox.Instance.new("Folder")
	fake.services.TweenService = { Create = function(_, target, _, goal) return { Play = function() for k, v in goal do target[k] = v end end } end }
	fake.services.Players = { LocalPlayer = { WaitForChild = function() return screens end } }
	load("src/client/Style").fit = function() end
	local camera: any = { CFrame = CFrame.new(0, 10, 20), FieldOfView = 70 }
	fake.world_ = { CurrentCamera = camera, Raycast = function() return nil end }
	local did, crashes, swept = {}, 0, 0
	local damage = { options = { color = roblox.Color3.new() }, restore = function() table.insert(did, "whole") end, hit = function(_, _, _, speed) table.insert(did, speed) end, scrape = function() table.insert(did, "scrape") end, update = function() end }
	local wheels = {} for i = 1, 4 do wheels[i] = { springLength = 0.2, steerAngle = 0, shownAngularVelocity = 50 } end
	local rig = { vehicle = { wheels = wheels }, panels = { list = { Hood = { angle = 0 } } }, visuals = { origin = CFrame.new(), body = { damage = damage }, clearMarks = function() end, update = function() end } }
	local chassis: any = { CFrame = CFrame.new(), Anchored = false }
	local other = {}
	local traffic = { looks = { [other] = { base = CFrame.new(0, 0, -300) } }, note = function() return { [other] = CFrame.new(0, 0, -300) } end, freeze = function(self, on) self.frozen = on end, mend = function() table.insert(did, "mended") end, dentAgain = function(_, car) assert(car == other) table.insert(did, "dent") end, show = function(self, places) self.places = places end }
	local Replay = load("src/client/Replay")
	local replay = Replay.new({ chassis = chassis, effects = { sweep = function() swept += 1 end, crash = function() crashes += 1 end } })
	local at = vector.create(0, 0.5, -2)
	local function drive(seconds) for _ = 1, seconds * 60 do chassis.CFrame *= CFrame.new(0, 0, -100 / 60) replay:record(DT, rig, traffic) end end
	drive(1)
	replay:mark("hit", Vector3.zero, at, at, 3, 0.5, nil) replay:mark("scrape", Vector3.zero, at, at, at, 0.07, 1, nil)
	drive(8)
	check("only the last seconds are kept", #replay.frames < 240 and not replay:canPlay(), #replay.frames)
	replay:mark("hit", Vector3.zero, at, at, 16, 0.5, nil) replay:dent(other, Vector3.zero, at, at, 9)
	replay:crash()
	rig.panels.list.Hood.angle = 1
	drive(3)
	local last = chassis.CFrame
	check("after a big one there is something to show", replay:canPlay())
	replay:shift(Vector3.new(0, 0, 50))
	local begun, isDone = 0, false
	task.spawn(function() replay:play(rig, traffic, function() return 0 end) isDone = true end)
	check("the car is whole again, but for what came before", replay.isOn and swept == 1 and did[1] == "whole" and did[2] == 3 and did[3] == "scrape" and did[4] == "mended" and #did == 4 and traffic.frozen and chassis.Anchored)
	while replay.isOn and begun < 20 do replay:update(DT) begun += DT assert(camera.CFrame.Position.Magnitude < 5000) end
	task.wait(0.1)
	check("it lasts a few seconds", isDone and begun > 3 and begun < 7, begun)
	check("with the same blows at the same moment", did[5] == 16 and did[6] == "dent" and #did == 6 and crashes == 1)
	check("and all is left as it was", chassis.CFrame == last and not chassis.Anchored and not traffic.frozen and not replay:canPlay())
	replay:clear() drive(2) replay:mark("hit", Vector3.zero, at, at, 20, 0.5, nil) replay:crash() drive(1.2)
	table.clear(did)
	task.spawn(function() replay:play(rig, traffic, function() return 0 end) end)
	replay:update(DT) replay:stop()
	check("skipped, the car still shows what happened", did[#did] == 20 and not replay.isOn and not chassis.Anchored)
	replay.isWanted = false replay:clear() drive(2) replay:crash() drive(1.2)
	check("whoever does not want it is left alone", not replay:canPlay() and #replay.frames == 0)
end
print("all checks passed")

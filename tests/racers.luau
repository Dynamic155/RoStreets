-- The other racers on the road: who turns up, how they get through the traffic, and a race won, lost and broken off.
-- With the real road, traffic and rules; only their cars are not built. Run from the repo root: lune run tests/racers
local fake = require("./fake")
local load, task, roblox = fake.load, fake.task, fake.roblox
local CFrame, Vector3, Instance = roblox.CFrame, roblox.Vector3, roblox.Instance
pcall(roblox.implementMethod, "ParticleEmitter", "Emit", function() end)
pcall(roblox.implementProperty, "Part", "Destroying", function() return { Once = function() end } end)
pcall(roblox.implementMethod, "Frame", "GetPropertyChangedSignal", function() return { Connect = function() end } end)
pcall(roblox.implementProperty, "TextButton", "Activated", function() return { Connect = function() end } end)
fake.services.TweenService = { Create = function(_, target, _, goal) return { Play = function() for k, v in goal do target[k] = v end end } end }
local screens = Instance.new("Folder")
fake.services.Players = { LocalPlayer = { WaitForChild = function() return screens end } }
load("src/client/Style").fit = function() end
local M, DT = 0.28, 1 / 60
local function check(name, ok, value)
	print((if ok then "ok   " else "FAIL ") .. name, value or "")
	assert(ok, name)
end

-- The rules, by themselves.
local Rules, Cars, Catalog = load("src/shared/Scoring/Racers"), load("src/shared/Garage/Cars"), load("src/shared/Garage/Catalog")
do
	for _, racer in Rules.list do
		assert(Cars.exists(racer.car), racer.car)
		assert(Catalog.books[racer.car].items[racer.wrap], racer.wrap)
		assert(#racer.plate <= 8 and #racer.meet <= 34 and #racer.won <= 40)
	end
	check("everybody has a car and a wrap that exist", true, #Rules.list)
	for best = 40, 240, 5 do
		local who = Rules.pick(best, 0.99, {})
		assert(who and who.pace <= math.max(best * 1.2 + 6, 118), best)
	end
	check("slow drivers meet slow racers", Rules.pick(70, 0.9, {}).id == "Pip" and Rules.pick(200, 0.99, {}).id == "Vesper" and Rules.pick(200, 0.99, { Vesper = true }).id == "Koa")
	local cash, count = Rules.pay({ "Pip", "Koa" }, 100, 4000)
	check("two wins pay for both", cash == 1050 and count == 2)
	check("but not in no time, nor over no distance, nor against nobody", not Rules.pay({ "Pip", "Koa" }, 40, 4000) and not Rules.pay({ "Koa" }, 100, 100) and not Rules.pay({ "Me" }, 100, 4000) and not Rules.pay("Koa", 100, 4000) and not Rules.pay({ [1] = {} }, 100, 4000) and Rules.pay(nil, 1, 1) == 0)
	local race = Rules.race(100, 1000)
	for _ = 1, 60 * 2 do race:step(DT, 150, 160) end
	check("the gate waits for the flag", race.goal == 1150 and race.count > 0)
	for _ = 1, 70 do race:step(DT, 160, 170) end
	check("first over the line", race:step(DT, 1170, 1162) == "Won" and race:step(DT, 1170, 9999) == "Won")
	local other = Rules.race(0, 1000) other.count = 0
	check("left standing", other:step(DT, 100, 400) == "Lost")
end

local World, TrafficView = load("src/client/World"), load("src/client/TrafficView")
local Route, Shapes, Score = load("src/shared/Road/Route"), load("src/shared/Road/Shapes"), load("src/shared/Scoring/Score")
local Remote, built = {}, {}
fake.preset("src/client/Remote", Remote)
local Racers = load("src/client/Racers")
Remote.new = function(member)
	local one = { member = member, body = { x = 0, y = 0, z = 0, h = 0, v = 0, vx = 0, vz = 0, half = 2.2, width = 1.8, signal = 0, isPlayer = true, serial = member.serial } }
	function one:hear(s) self.state = s end
	function one:update() local b, s = self.body, self.state b.x, b.y, b.z, b.vx, b.vz, b.v, b.h = s.x, s.y, s.z, s.vx, s.vz, math.sqrt(s.vx ^ 2 + s.vz ^ 2), math.atan2(s.vx, s.vz) end
	function one:isHere() return self.state ~= nil and not self.isGone end
	function one:destroy() self.isGone = true end
	function one:shift() end
	function one:push() end
	table.insert(built, one)
	return one
end

for _, only in { "Highway", false } do
	local w = World.new(4100, true, nil, only or nil)
	w:update(-1.7, 12)
	while not w:isReady() do task.wait() end
	local view = TrafficView.new(w, 4100, 1)
	while not view.isReady do task.wait() end
	local said, booms, cheers = {}, 0, 0
	local score = Score.new()
	local runs = { state = "Driving", score = score, board = { isMph = false }, beaten = {} }
	local modes = { stand = function(self, _, at) self.at = at end, quit = function(self) self.at = nil end, boom = function() booms += 1 end }
	local racers = Racers.new({ hud = { say = function(_, text) table.insert(said, text) end }, runs = runs, modes = modes, cheer = function() cheers += 1 end })
	local me = { x = 0, y = 0, z = 0, h = 0, v = 0, vx = 0, vz = 0, half = 2.24, width = 1.78, signal = 0, isPlayer = true }
	local piece, s, clock, horn, touched, last = w.root.piece, 12, 0, false, 0, {}
	local far = 12
	local lanes = if only then -(1.2 + 3.7 * 1.5) else -1.8
	local function drive(seconds, speed, done)
		for i = 1, seconds * 60 do
			clock += DT s += speed * DT far += speed * DT
			while s >= piece.path.length do s -= piece.path.length piece = Route.next(piece.exits[1], true) end
			local x, y, z, h = Shapes.at(piece.path, s, lanes)
			local p = Route.toWorld(piece.frame, x, y, z, h)
			me.x, me.y, me.z, me.h, me.v, me.vx, me.vz = p.x, p.y, p.z, p.heading, speed, math.sin(p.heading) * speed, math.cos(p.heading) * speed
			score.seconds += DT score.top = math.max(score.top, speed)
			local move = w:shift(p.x - w.originX, p.z - w.originZ)
			if move then view:shift(move) end
			if i % 6 == 0 then w:update(p.x - w.originX, p.z - w.originZ) task.wait() end
			for _, car in view.traffic:touching(me, DT) do view.traffic:remove(car) end
			table.clear(view.traffic.others)
			local way = w:progress(me.x - w.originX, me.z - w.originZ)
			assert(math.abs(way - far) < 30, way - far)
			racers:update(DT, w, view, me, way, true, false, false, horn)
			racers:bodies(view.traffic.others)
			view:update(DT, clock, me, CFrame.new((p.x - w.originX) / M, 10, -(p.z - w.originZ) / M) * CFrame.Angles(0, -p.heading, 0), false)
			for _, other in view.traffic.others do for _, car in view.traffic:touching(other, 0) do if not last[car] then last[car] = true touched += 1 end end end
			if done and done() then return true end
		end
		return false
	end
	print(if only then "--- on the highway" else "--- on the endless road")
	drive(10, 30)
	check("nobody at first", #racers.cars == 0)
	check("then somebody comes along", drive(40, 30, function() return #racers.cars > 0 end), racers.cars[1] and racers.cars[1].who.name)
	check("and we meet", drive(60, 33, function() return racers.screen.isOffering end), string.format("after %.0f s", clock))
	local stays = 0
	drive(10, 30, function() stays += if racers.screen.isOffering then DT else 0 return false end)
	check("they stay for a while", stays > 4, stays)
	-- Spun round at speed: going backwards.
	local was = racers.cars[1]
	for _ = 1, 30 do
		me.v = -35
		racers:update(DT, w, view, me, w:progress(me.x - w.originX, me.z - w.originZ), true, false, false, false)
	end
	me.v = 30
	check("somebody who slides backwards upsets nobody", racers.cars[1] == was and was.rival.pace >= 15, was and was.rival.pace)
	if not racers.near then drive(40, 30, function() return racers.near ~= nil end) end
	horn = true drive(0.1, 30) horn = false
	check("a honk, and it is on", racers:isRacing() and not racers.screen.isOffering)
	local who = racers.other.who
	drive(4, 32)
	check("under way, with a gate at the end", racers.race.count <= 0 and modes.at == racers.race.goal and racers.screen.board.Visible, racers.screen.gap.Text)
	local top, aside = 0, 0
	local rival = racers.other.rival
	local isOver = drive(120, who.pace / 3.6 * 1.25, function() top = math.max(top, rival.v) aside = math.max(aside, math.abs(rival.sideways)) return not racers:isRacing() end)
	check("the faster one wins", isOver and runs.beaten[1] == who.id and booms == 1 and cheers == 1 and score.events[#score.events].kind == `Beat {who.name}`, string.format("they did %.0f km/h and moved %.1f m/s sideways, %s", top * 3.6, aside, said[#said]))
	check("the gate is gone and nobody can ask them again", modes.at == nil and not racers.screen.isOffering)
	check("nothing was hit on the way", touched <= 3, touched)
	-- One that is lost.
	horn = false
	local got = drive(150, 30, function() return racers.near ~= nil end)
	check("another one", got and not racers.near.done)
	horn = true drive(0.1, 30) horn = false
	check("is on as well", racers:isRacing())
	isOver = drive(200, 17, function() return not racers:isRacing() end)
	check("the slower one does not", isOver and #runs.beaten == 1, said[#said])
	-- The end of the run, and a new one.
	runs.state = "Over"
	drive(0.2, 5)
	runs.score, runs.state = Score.new(), "Driving" score = runs.score
	drive(0.1, 30)
	check("a new run begins with an empty road", #racers.cars == 0)
	check("and whoever left is gone for good", (function() for _, one in built do if not one.isGone then return false end end return true end)(), #built)
	racers:quit() view:destroy() w:destroy()
end
print("all checks passed")

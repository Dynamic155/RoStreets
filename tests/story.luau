-- Night Shift: the jobs, the moods, the stars, the roads they are on, and the rival. With the real road and traffic.
-- Run from the repo root: lune run tests/story
local fake = require("./fake")
local load, task, roblox = fake.load, fake.task, fake.roblox
local CFrame, Vector3 = roblox.CFrame, roblox.Vector3
pcall(roblox.implementMethod, "ParticleEmitter", "Emit", function() end)
local Jobs, People, Shift, Way, Rival = load("src/shared/Story/Jobs"), load("src/shared/Story/People"), load("src/shared/Story/Shift"), load("src/shared/Story/Way"), load("src/shared/Story/Rival")
local Route, Shapes, Catalog = load("src/shared/Road/Route"), load("src/shared/Road/Shapes"), load("src/shared/Garage/Catalog")
local M, DT = 0.28, 1 / 60
local function check(name, ok, value)
	print((if ok then "ok   " else "FAIL ") .. name, value or "")
	assert(ok, name)
end

do
	local texts, longest = 0, 0
	for i, job in Jobs.list do
		assert(People[job.who] and #job.bye == 3 and #job.lost > 0 and (job.likes ~= nil) == (job.kind ~= "Race"), job.id)
		assert(not job.gift or Catalog.book("coupe").items[job.gift], job.id)
		assert(job.needs <= (i - 1) * 3 and (i == 1 or job.needs >= Jobs.list[i - 1].needs), job.id .. " can be reached")
		local function text(t, most) texts += 1 longest = math.max(longest, #t) assert(#t <= most and not t:find("\u{2014}") and not t:find("[\128-\255]"), t) end
		for _, line in job.chat do assert((line.who == "you" or People[line.who]) and (line.text or line.face), job.id) if line.text then text(line.text, 110) end end
		text(job.begin, 72) text(job.lost, 72)
		for k, line in job.way do assert(line[1] > 0 and line[1] < 1 and (k == 1 or line[1] > job.way[k - 1][1])) text(line[2], 72) end
		for _, lines in job.says do for _, line in lines do text(line, 72) end end
		for _, line in job.bye do text(line, 72) end
	end
	check("every job is complete", #Jobs.list == 6, `{texts} lines, the longest {longest}`)
	check("they come in one after the other", Jobs.isOpen({}, "wind") and not Jobs.isOpen({}, "cake") and Jobs.isOpen({ wind = 1 }, "cake") and not Jobs.isOpen({ wind = 1, cake = 1 }, "nap") and Jobs.isOpen({ wind = 1, cake = 2 }, "nap") and not Jobs.isOpen({ wind = 3 }, "nap"))
	local read = Jobs.read({ wind = 7, cake = 2.7, nap = "3", gone = 3, sea = 0 })
	check("saves are read carefully", read.wind == nil and read.cake == 2 and read.nap == nil and read.sea == nil and next(Jobs.read(nil)) == nil)
	local job = Jobs.find("wind")
	check("new stars pay, old ones only a little", Jobs.pay(job, 0, 3) == 900 and Jobs.pay(job, 1, 3) == 600 + 216 and Jobs.pay(job, 3, 3) == 216)
end

-- drive: speed in km/h by share of the way, and what happens at some shares.
local function ride(id, kmh, options)
	options = options or {}
	local job = Jobs.find(id)
	local shift, at, v, said = Shift.new(job, 100, job.metres), 100, 0, {}
	local done = {}
	while not shift.isOver and shift.seconds < 900 do
		local share = (at - 100) / job.metres
		local want = (if type(kmh) == "function" then kmh(share, shift.seconds) else kmh) / 3.6
		local a = math.clamp((want - v) * 3, -(options.brake or 9), 5)
		v += a * DT at += v * DT
		shift:step(DT, { speed = v, along = a, side = options.side or 0, isHorn = options.horn == true, at = at })
		for k, event in options.events or {} do if not done[k] and share >= event[1] then done[k] = true shift[event[2]](shift, event[3]) end end
		for _, line in shift.said do table.insert(said, line) end table.clear(shift.said)
	end
	return shift, said
end
local fast, said = ride("wind", 150)
check("the ghost loves speed", fast:stars() == 3 and #said >= 4, `{#said} remarks, mood {fast.mood}`)
local slow = ride("wind", 60)
check("and leaves when it is dull", slow.isLost and slow:stars() == 0)
check("in between is in between", ride("wind", 95):stars() == 1 or ride("wind", 95):stars() == 2)
check("the cake arrives", ride("cake", 70):stars() == 3)
local hard = ride("cake", function(_, t) return if t % 12 < 9 then 100 else 20 end)
check("stamping on the brake costs roses", hard:stars() < 3 and not hard.isLost or hard.isLost, hard.mood)
check("so does a crash", ride("cake", 70, { events = { { 0.5, "knock", 0.8 } } }):stars() == 2)
local ruined = ride("cake", 70, { events = { { 0.3, "wreck" }, { 0.5, "wreck" }, { 0.6, "knock", 1 }, { 0.7, "knock", 1 }, { 0.8, "knock", 1 } } })
check("and soup is soup", ruined.isLost)
check("she sleeps through a smooth ride", ride("nap", 80, { brake = 3 }):stars() == 3)
check("not through a horn", ride("nap", 80, { brake = 3, horn = true }).isLost)
check("the sea is reached", ride("sea", 90):stars() == 3)
local plain, bold = ride("gran", 90), ride("gran", 100, { events = { { 0.1, "near" }, { 0.3, "near" }, { 0.5, "near" }, { 0.7, "near" }, { 0.9, "near" } } })
check("granny wants to see something", plain:stars() == 1 and bold:stars() == 3, `{plain.mood} {bold.mood}`)
local one = ride("wind", 150, { events = { { 0.6, "wreck" } } })
check("one wreck is forgiven", not one.isLost and one.wrecks == 1 and one:stars() >= 2, one.mood)
do
	local job = Jobs.find("slash")
	local shift = Shift.new(job, 0, 100)
	for _ = 1, 5 do shift:near() end
	shift.isWon = true shift:step(DT, { speed = 30, along = 0, side = 0, isHorn = false, at = 100 })
	check("a race has goals of its own", shift:stars() == 3 and #shift:goals() == 3 and shift:goals()[3].isDone)
	local other = Shift.new(job, 0, 100)
	other.isWon = false other:step(DT, { speed = 30, along = 0, side = 0, isHorn = false, at = 100 })
	check("and can be lost", other.isLost and other:stars() == 0)
end

-- The road to the sea.
do
	local took = os.clock()
	local off = 0
	for k = 1, 12 do
		local seed, metres = Way.find("Rural", "Coast", 3000, k % 2 == 0, k * 7717)
		local piece, way, there = Route.start(seed, "Rural"), 0, nil
		while way < metres do
			assert(piece.profile == "Rural" and piece.kind == "Road", piece.kind)
			if way + piece.path.length >= metres then there = piece.scene end
			way += piece.path.length
			piece = Route.next(piece.exits[1], k % 2 == 0)
		end
		off = math.max(off, math.abs(metres - 3000))
		assert(there == "Coast", "no sea there")
	end
	check("the road to the sea ends at the sea", off < 1300, string.format("%.0f m off at most, %.0f ms each", off, (os.clock() - took) / 12 * 1000))
	local seed, metres = Way.find("City", nil, 2000, true, 5)
	check("any road will do for the others", seed == 5 and metres == 2000)
end

-- The rival, on a real road with real traffic.
local World, TrafficView = load("src/client/World"), load("src/client/TrafficView")
for round, set in { { 4001, 0.45 }, { 77, 1 }, { 910, 0.45 } } do
	local left = round ~= 2
	local w = World.new(set[1], left, nil, "City")
	w:update(-1.7, 12)
	while not w:isReady() do task.wait() end
	local view = TrafficView.new(w, set[1], set[2])
	while not view.isReady do task.wait() end
	local rival = Rival.new(w.root.piece, left, 128 / 3.6, 12)
	local body = { x = 0, y = 0, z = 0, h = 0, v = 0, vx = 0, vz = 0, half = 2.3, width = 1.8, signal = 0, isPlayer = true, serial = 9 }
	local me = { x = 0, y = 0, z = 0, h = 0, v = 0, vx = 0, vz = 0, half = 2.24, width = 1.78, signal = 0, isPlayer = true }
	local touched, clock, off, shifts, last = 0, 0, 0, 0, {}
	while rival.way < 3400 and clock < 240 do
		clock += DT
		local cars = table.clone(view.traffic.cars)
		rival:step(DT, 0, cars)
		body.x, body.y, body.z, body.h, body.v = rival.x, rival.y, rival.z, rival.h, rival.v
		body.vx, body.vz = math.sin(rival.h) * rival.v, math.cos(rival.h) * rival.v
		-- The player tags along a little way behind.
		me.x, me.z, me.h, me.v, me.vx, me.vz = rival.x - math.sin(rival.h) * 16, rival.z - math.cos(rival.h) * 16, rival.h, rival.v, body.vx, body.vz
		table.clear(view.traffic.others) table.insert(view.traffic.others, body)
		local move = w:shift(me.x - w.originX, me.z - w.originZ)
		if move then view:shift(move) shifts += 1 end
		if math.floor(clock * 60) % 6 == 0 then w:update(me.x - w.originX, me.z - w.originZ) task.wait() end
		view:update(DT, clock, me, CFrame.new((me.x - w.originX) / M, 9, -(me.z - w.originZ) / M) * CFrame.Angles(0, -me.h, 0), false)
		for _, car in view.traffic:touching(body, 0) do if not last[car] then last[car] = true touched += 1 end end
		local up, _, rolling = w:ground(rival.x - w.originX, rival.z - w.originZ)
		off = math.max(off, math.abs(up - rival.y), if rolling > 0.005 then 9 else 0)
		assert(math.abs(rival.yaw) < 2.5)
	end
	check("the rival gets there", rival.way >= 3400, string.format("in %.0f s, %.0f km/h on average, brushed %d of %d cars, %.2f m off the road, %d shifts", clock, 3388 / clock * 3.6, touched, #view.traffic.cars, off, shifts))
	assert(touched <= 5 and off < 0.4 and clock < 130)
	view:destroy() w:destroy()
end
do
	local a, b = Rival.new(Route.start(3, "City"), true, 35, 0), Rival.new(Route.start(3, "City"), true, 35, 0)
	for _ = 1, 60 * 30 do a:step(DT, 200, {}) b:step(DT, -200, {}) end
	check("hurries when behind, waits when ahead", a.v > 41 and b.v < 29, `{a.v * 3.6} and {b.v * 3.6} km/h`)
end
-- The server: who may take what, what it pays, and what stays.
do
	local handler
	local Save = load("src/server/Save")
	fake.services.ReplicatedStorage = fake.services.ReplicatedStorage
	local player = { UserId = 5 }
	local record = { cash = 100, earned = 0, story = {}, garage = { passes = {} }, garages = { coupe = { owned = {} } } }
	Save.get = function(p) return if p == player then record else nil end
	Save.change = function(_, fn) fn(record) end
	local Server = load("src/server/Story")
	local actions = Server.actions
	local told = 0
	Server.onDone = function() told += 1 end
	check("a job has to ring first", actions.take(player, "slash") == nil and actions.take(player, "wind") == true and actions.take(player, 3) == nil)
	check("nobody is there at once", actions.done(player, "wind", 3) == nil and record.cash == 100)
	local clock = os.clock
	local late = 0
	Server.now = function() return clock() + late end
	actions.take(player, "wind") late += 60
	check("nor with four stars, or another job", actions.done(player, "wind", 4) == nil and actions.done(player, "wind", 3) == nil)
	actions.take(player, "wind") late += 60
	local answer = actions.done(player, "wind", 2)
	check("two stars", answer.earned == 600 and record.cash == 700 and record.story.wind == 2 and answer.isNew and told == 1 and actions.done(player, "wind", 2) == nil, answer.earned)
	actions.take(player, "wind") late += 60
	check("fewer the next time changes nothing", actions.done(player, "wind", 1).earned == 72 and record.story.wind == 2)
	record.story = { wind = 3, cake = 3, nap = 2, sea = 1, gran = 1 }
	actions.take(player, "slash") late += 90
	local prize = actions.done(player, "slash", 1)
	check("the taxi earns a fifth more", Jobs.bonus("taxi") == 1.2 and Jobs.bonus("coupe") == 1 and Jobs.bonus(nil) == 1)
	check("Slash gives his design away", prize.gift == "wrap.Slash" and record.garages.coupe.owned["wrap.Slash"], prize.earned)
	record.story.slash = nil
	actions.take(player, "slash") late += 90
	local other = actions.done(player, "slash", 1)
	check("or money, if one has it", other.gift == nil and other.earned == prize.earned + 1200)
end
print("all checks passed")

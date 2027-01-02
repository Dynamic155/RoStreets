-- The drift track and the yard for gymkhana: how they are laid out, the rules of both, and a run on each through the
-- client's own code. Run from the repo root: lune run tests/courses
local fake = require("./fake")
local load, task, roblox = fake.load, fake.task, fake.roblox
local CFrame, Vector3, Instance = roblox.CFrame, roblox.Vector3, roblox.Instance
local M, DT = 0.28, 1 / 60
local function check(name, ok, value)
	print((if ok then "ok   " else "FAIL ") .. name, value or "")
	assert(ok, name)
end
pcall(roblox.implementMethod, "Frame", "GetPropertyChangedSignal", function() return { Connect = function() end } end)
fake.services.TweenService = { Create = function(_, target, _, goal) return { Play = function() for k, v in goal do target[k] = v end end } end }
local screens = Instance.new("Folder")
fake.services.Players = { LocalPlayer = { WaitForChild = function() return screens end } }
load("src/client/Style").fit = function() end
local Courses, Drift, Gymkhana, Kit = load("src/shared/Road/Courses"), load("src/shared/Scoring/Drift"), load("src/shared/Scoring/Gymkhana"), load("src/shared/Road/Kit")

local loop, yard = Courses.get("Drift"), Courses.get("Gymkhana")
-- The track: closed, wide enough, never into itself, and nothing stands on it.
do
	local n, tight, near = #loop.xs, math.huge, math.huge
	for i = 1, n do
		local a, b = loop.hs[i], loop.hs[i % n + 1]
		local turn = math.abs((b - a + math.pi) % (2 * math.pi) - math.pi)
		if turn > 1e-6 then tight = math.min(tight, loop.step / turn) end
		for k = i + 20, n do
			if n - k + i > 20 then near = math.min(near, math.sqrt((loop.xs[i] - loop.xs[k]) ^ 2 + (loop.zs[i] - loop.zs[k]) ^ 2)) end
		end
		local s, d = Courses.project(loop, loop.xs[i], loop.zs[i])
		assert(math.abs(s - (i - 1) * loop.step) < 0.1 and math.abs(d) < 0.01)
		for _, off in { -12, -5, 5, 12 } do
			local x, z = Courses.at(loop, (i - 1) * loop.step, off)
			local s2, d2 = Courses.project(loop, x, z)
			assert(math.abs(d2 - off) < 0.6 or math.abs(d2) < math.abs(off), `{i} {off} {d2}`)
		end
	end
	check("a loop one can drift", loop.length > 900 and loop.length < 1300 and tight > 16 and near > 30 and #loop.corners >= 8, string.format("%.0f m, tightest %.0f m, %d corners, %.0f m between its parts", loop.length, tight, #loop.corners, near))
	local left = 0 for _, c in loop.corners do left += if c.side < 0 then 1 else 0 end
	check("to both sides", left >= 4 and #loop.corners - left >= 4, left)
	for _, w in loop.walls do
		for _, by in { -0.5, 0, 0.5 } do
			local _, d = Courses.project(loop, w.x + math.cos(w.h) * w.long * by, w.z - math.sin(w.h) * w.long * by)
			assert(math.abs(d) > loop.half + 4, `a wall {d} m from the middle`)
		end
	end
	for _, t in loop.things do local _, d = Courses.project(loop, t.x, t.z) assert(math.abs(d) > loop.half + 0.9, `{t.name} {d}`) assert(Kit.props[t.name] and Kit.breaks[t.name], t.name) end
	for _, l in loop.lamps do local _, d = Courses.project(loop, l.x, l.z) assert(math.abs(d) > loop.half + 7) end
	check("with room before the walls", true, `{#loop.walls} walls, {#loop.things} things`)
	local _, grip, drag, isOn = Courses.ground(loop, 0, 50)
	local _, grass, mud, isOff = Courses.ground(loop, 14, 50)
	check("asphalt and grass", grip == 1 and drag == 0 and isOn and grass == 0.6 and mud > 0 and not isOff)
end
-- The yard: every task can be got at.
do
	for _, t in yard.tasks do
		local room = if t.kind == "Donut" then 9 elseif t.kind == "Smash" then 0 else 1.2
		for _, w in yard.walls do
			local dx, dz = t.x - w.x, t.z - w.z
			local along, aside = math.abs(dx * math.cos(w.h) - dz * math.sin(w.h)), math.abs(dx * math.sin(w.h) + dz * math.cos(w.h))
			local gap = math.max(along - w.long / 2, aside - w.deep / 2)
			assert(gap > room or t.kind == "Donut" and w.kind == "Tires", `{t.text}: {gap} m to a {w.kind}`)
		end
		assert(#t.text <= 30)
	end
	check("room for every task", true, #yard.tasks)
	local crates = 0 for _, t in yard.things do assert(Kit.props[t.name], t.name) crates += if t.name == "CrateStack" or t.name == "PalletStack" then 1 else 0 end
	check("more crates than are needed", crates >= 7, crates)
end

-- Two laps, sideways most of the way, with a knock on the second.
local function laps(angle, speed, knocks, line)
	local run = Drift.new(loop.length, loop.half, loop.corners)
	local s, n, told = 0, 0, {}
	while not run.isOver and n < 60 * 600 do
		n += 1
		s += speed * DT
		local isCorner, side = false, 0
		for _, c in loop.corners do if math.abs((s - c.s + loop.length / 2) % loop.length - loop.length / 2) < 24 then isCorner, side = true, c.side end end
		run:step(DT, { s = s % loop.length, d = if line then side * 5 else 0, slide = if isCorner then angle else 3, speed = speed, isOn = true })
		if knocks and n % (60 * 9) == 0 then run:lose() end
		for _, news in run.news do told[news.kind] = (told[news.kind] or 0) + 1 end
		table.clear(run.news)
	end
	return run, told
end
do
	local calm = laps(8, 14)
	local shy = laps(20, 11, true)
	local good, told = laps(38, 16, false, true)
	check("no angle, no points", calm.total == 0 and Drift.medal(calm.total) == 0 and calm.isOver)
	for _, set in { { 25, 12 }, { 28, 13, true }, { 32, 14 }, { 35, 15, false, true }, { 38, 16, true, true } } do local r = laps(set[1], set[2], set[3], set[4]) print("    ", set[1], set[2], set[3], set[4], r.total // 1, r.seconds // 1) end
	check("a careful go gets something", Drift.medal(shy.total) <= 1 and shy.total > 800, shy.total // 1)
	check("a good one gets gold", Drift.medal(good.total) == 3 and told.Lap == 2 and told.Clip >= #loop.corners, `{good.total // 1} in {good.seconds // 1} s, chains {told.Banked}, best {good.best // 1}`)
	check("all of them possible", Drift.isPlausible(good.total, good.seconds) and not Drift.isPlausible(1e6, 100) and not Drift.isPlausible(5000, 20))
	local run = Drift.new(loop.length, loop.half, loop.corners)
	for i = 1, 120 do run:step(DT, { s = i * 0.25, d = 0, slide = 35, speed = 15, isOn = true }) end
	assert(run.chain > 50)
	run:step(DT, { s = 30, d = 0, slide = 150, speed = 10, isOn = true })
	check("a spin takes the multiplier", run.chain == 0 and run.total > 50 and run.total < 400 and run.news[#run.news].kind == "Lost")
	-- Forwards and backwards over the line is no lap.
	local cheat = Drift.new(loop.length, loop.half, loop.corners)
	for _ = 1, 20 do for _, s in { 5, 1, loop.length - 3, 1 } do cheat:step(DT, { s = s, d = 0, slide = 0, speed = 5, isOn = true }) end end
	check("the line alone is no lap", cheat.laps == 0)
end

-- Gymkhana, done by somebody who can: straight to each place, and then what is asked.
local function perform(tasks, run, drive, smash)
	run = run or Gymkhana.new(tasks)
	smash = smash or function() run:smash("CrateStack") end
	local x, z, n = yard.start.x, yard.start.z, 0
	local function step(nx, nz, slide, speed) n += 1 local h = math.atan2(nx - x, nz - z) x, z = nx, nz if drive then drive(x, z, h, slide, speed) else run:step(DT, { x = x, z = z, slide = slide, speed = speed }) end end
	local function go(tx, tz)
		while math.sqrt((tx - x) ^ 2 + (tz - z) ^ 2) > 0.2 and not run.isOver do
			local d = math.sqrt((tx - x) ^ 2 + (tz - z) ^ 2)
			local by = math.min(d, 13 * DT)
			step(x + (tx - x) / d * by, z + (tz - z) / d * by, 2, 13)
		end
	end
	while not run.isOver and n < 60 * 400 do
		local t, at = run:task(), run.at
		local s, c = math.sin(t.h), math.cos(t.h)
		if t.kind == "Gate" then
			go(t.x - s * 4, t.z - c * 4) go(t.x + s * 4, t.z + c * 4)
		elseif t.kind == "Donut" then
			local a = 0
			go(t.x, t.z + 7)
			while run.at == at and not run.isOver do a += 8 / 7 * DT step(t.x + math.sin(a) * 7, t.z + math.cos(a) * 7, 50, 8) end
		elseif t.kind == "Slide" then
			go(t.x - s * 20, t.z - c * 20)
			local k = 0
			while run.at == at and not run.isOver do k += DT step(t.x + s * (k * 11 - 20), t.z + c * (k * 11 - 20), 35, 11) end
		elseif t.kind == "Smash" then
			go(t.x, t.z)
			for _ = 1, 5 do go(t.x + n % 7, t.z + n % 5) smash() end
		else
			go(t.x, t.z)
			for _ = 1, 40 do if not run.isOver then step(x, z, 0, 0) end end
		end
		assert(run.at > at, t.text)
	end
	return run
end
do
	local run = perform(yard.tasks)
	check("it can be done, and for gold", run.isOver and not run.isLate and Gymkhana.medal(run:time()) == 3, string.format("%.0f s", run:time()))
	run = Gymkhana.new(yard.tasks)
	run:smash("CourseCone") run:smash("CourseCone")
	check("cones cost time", run:time() == 4 and run.cones == 2)
	check("crates count when it is their turn", (function() run:smash("CrateStack") return run.done == 0 end)())
	for _ = 1, 60 * 301 do run:step(DT, { x = 0, z = 0, slide = 0, speed = 0 }) end
	check("and there is an end to it", run.isOver and run.isLate)
	check("times that could be true", Gymkhana.isPlausible(85, 90) and not Gymkhana.isPlausible(5, 90) and not Gymkhana.isPlausible(80, 20) and not Gymkhana.isPlausible(0 / 0, 90))
end

-- And on the screen.
local Course, Modes, Rules, Score, Quiet = load("src/client/Course"), load("src/client/Modes"), load("src/shared/Scoring/Modes"), load("src/shared/Scoring/Score"), load("src/client/Quiet")
for _, id in { "Drift", "Gymkhana" } do
	print(`--- {id}`)
	local world = Course.new(id, true)
	while not world:isReady() do task.wait() end
	check("it is there", world.problem == nil and world:share() == 1, `{#world.folder:GetChildren()} parts, {world.problem or ""}`)
	local start = world:start()
	check("the car faces the right way", (start.LookVector - Vector3.new(0, 0, -1)).Magnitude < 0.3, start.LookVector)
	world:update(0, 0) world.isNight = true world:updateNight()
	check("lamps at night", #world.current.lights == #world.plan.lamps and #world.current.lights > 3, #world.current.lights)
	world.isNight = false world:updateNight()
	check("and not by day", #world.current.lights == 0)
	local runs: any = { state = "Waiting", score = Score.new(), board = { isMph = false } }
	function runs:over(title) self.title, self.state, self.isEnded = title, "Over", true end
	local cheers = 0
	local modes = Modes.new({ hud = { say = function() end }, runs = runs })
	modes.onCheer = function() cheers += 1 end
	modes:set(id)
	local view = Quiet.new()
	local me = { x = 0, y = 0, z = 0, h = 0, v = 0, vx = 0, vz = 0 }
	local function put(x, z, h, slide, speed)
		me.x, me.z = x, z
		me.vx, me.vz = math.sin(h) * speed, math.cos(h) * speed
		me.h, me.v = h + math.rad(slide), speed
		modes:update(DT, world, view, me, 0)
	end
	put(0, 5, 0, 0, 0)
	check("it waits for the car", modes.course ~= nil and modes.course.seconds == 0 and modes.courseBoard.gui.Enabled)
	runs.state = "Driving"
	if id == "Drift" then
		local s = 0
		for i = 1, 60 * 400 do
			s += 15 * DT
			local x, z, h = Courses.at(loop, s, 0)
			put(x, z, h, if s % 90 < 55 then 32 else 0, 15)
			if runs.state == "Over" then break end
		end
		check("two laps and a medal", runs.state == "Over" and runs.title:find("points") and runs.mark > 6000 and cheers == 1, `{runs.title}, {runs.score.total // 1} points for the run`)
	else
		local things = #world.current.breaks
		table.remove(world.current.breaks, 1) world:tidy()
		check("what was knocked over is put up again", #world.current.breaks == things, things)
		perform(yard.tasks, modes.course, put, function() modes:smashed("CrateStack") end)
		check("to the end, with a time and a medal", runs.state == "Over" and runs.mark > 40 and cheers == 1, `{runs.title}`)
	end
	check("the board is gone", not modes.courseBoard.gui.Enabled)
	world:destroy()
end
print("all checks passed")

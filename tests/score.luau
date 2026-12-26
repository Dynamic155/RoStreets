-- The rules of a run. Run from the repo root: luau tests/score.luau
local Score = require("../src/shared/Scoring/Score")
local Passes = require("../src/shared/Scoring/Passes")
local DT = 1 / 60
local failures = 0
local function check(name, value, low, high)
	local ok = value >= low and value <= high
	if not ok then failures += 1 end
	print(string.format("%-4s %-58s %10.2f (expected %g to %g)", if ok then "ok" else "FAIL", name, value, low, high))
end

local function drive(score, seconds, speed, options)
	options = options or {}
	for _ = 1, seconds * 60 do
		score.at = (score.at or 0) + speed * DT * (options.way or 1)
		score:step(DT, { speed = speed, slide = options.slide or 0, isGrounded = true, isOncoming = options.oncoming == true, x = 0, z = score.at, pay = options.pay or 1 })
	end
end
local function last(score) return score.events[#score.events] end

local s = Score.new()
drive(s, 60, 20)
check("a calm minute pays a point a metre", s.total, 1190, 1210)
local calm = s.total
s = Score.new()
drive(s, 60, 50)
check("a fast minute pays much more", s.total / calm, 4, 8)
s = Score.new()
drive(s, 10, 0)
check("standing still pays nothing", s.total, 0, 0)

s = Score.new()
drive(s, 5, 30)
s:near(0.8, 30, 1)
check("a near miss raises the combo", s.combo, 1.5, 1.5)
s:near(0.2, 30, 1)
check("a very close one raises it more", s.combo, 2.5, 2.5)
assert(last(s).kind == "Very close")
drive(s, 5, 30)
check("it holds for a while", s.combo, 2.5, 2.5)
drive(s, 12, 30)
check("then fades away", s.combo, 1, 1)
for _ = 1, 40 do s:near(0.2, 30, 1) end
check("and has a limit", s.combo, 8, 8)
drive(s, 3, 5)
check("which slowing down eats into", s.combo, 1, 7.5)
local kept = s.total
s:bump()
check("a bump ends the combo", s.combo, 1, 1)
check("but keeps the points", s.total - kept, 0, 0)
assert(last(s).kind == "Combo lost")

s = Score.new()
drive(s, 5, 25, { slide = 35 })
drive(s, 0.1, 25)
assert(last(s).kind == "Drift")
check("five seconds of drift, points shown", last(s).points, 250, 700)
check("and the combo", s.combo, 2, 2)
s = Score.new()
drive(s, 60, 15, { slide = 35, way = 0 })
check("donuts on the spot are worth little, points a second", s.total / 60, 0, 30)
s = Score.new()
drive(s, 9, 30, { oncoming = true })
drive(s, 0.1, 30)
assert(last(s).kind == "Oncoming")
check("oncoming lane adds to the combo too", s.combo, 2, 2)
s = Score.new()
drive(s, 3, 30, { slide = 30 })
s:finish()
assert(last(s).kind == "Drift")
local sum = 0
for _, p in s.parts do sum += p end
check("the parts add up to the total", math.abs(sum - s.total), 0, 1e-6)
check("cash", Score.cash(12345), 1234, 1234)
assert(Score.isPlausible(s.total, s.metres, s.seconds) and not Score.isPlausible(1e9, 100, 60) and not Score.isPlausible(0 / 0, 0, 1) and not Score.isPlausible(100, 1e6, 60))

-- Slipstreaming.
local Draft = require("../src/shared/Scoring/Draft")
s = Score.new()
for _ = 1, 180 do s:step(DT, { speed = 30, slide = 0, isGrounded = true, isOncoming = false, x = 0, z = s.metres, pay = 1, draft = 1 }) end
check("a tow pays", s.parts.draft, 130, 160)
s:sling(1, 1)
check("and pulling out raises the combo", s.combo, 1.5, 1.5)
assert(s.events[1].kind == "Slipstream" and s.events[2].kind == "Slingshot")
-- Follows for a while, then does something else. Returns the draft and the charge of its slingshot.
local function tow(room, seconds, after, options)
	options = options or {}
	local d, slung = Draft.new(), nil
	local speed = options.speed or 28
	local car = { x = 5, z = 0, h = options.h or 0, v = speed, half = 2.2, width = options.width or 1.8, state = "Drive" }
	local mine = { x = 5 + (options.off or 0), z = -(room + 4.44), h = 0, v = speed, half = 2.24, width = 1.78 }
	for i = 1, (seconds + 1) * 60 do
		if i > seconds * 60 then after(mine, car, d) end
		slung = d:step(DT, mine, { car }, not options.lift) or slung
	end
	return d, slung
end
local function stay() end
local function swerve(mine) mine.x = math.min(mine.x + 0.08, 8.5) end
check("right behind, sheltered", tow(4, 3, stay).wake, 0.95, 1)
check("and charged after a while", tow(4, 3, stay).charge, 1, 1)
check("further back, less of both", tow(16, 1, stay).charge, 0.1, 0.7)
check("too far back, nothing", tow(30, 3, stay).charge, 0, 0)
check("a truck reaches further", tow(30, 3, stay, { width = 2.5 }).charge, 0.05, 1)
check("nothing in the next lane", tow(6, 3, stay, { off = 3.2 }).charge, 0, 0)
check("nor behind one coming the other way", tow(6, 3, stay, { h = math.pi }).charge, 0, 0)
check("nor at walking pace", tow(6, 3, stay, { speed = 9 }).charge, 0, 0)
local _, slung = tow(4, 3, swerve)
check("pulling out throws it all in", slung or 0, 1, 1)
check("which pushes", tow(4, 3, swerve).sling, 0.9, 1)
check("not without the gas", select(2, tow(4, 3, swerve, { lift = true })) or 0, 0, 0)
check("nor when the other one just drives off", select(2, tow(4, 3, function(_, car) car.z += 1.2 end)) or 0, 0, 0)
local broken = tow(4, 3, stay)
broken:clear()
check("a knock loses it", broken.charge + broken.wake + broken.sling, 0, 0)

-- Passing cars.
local function pass(gap, mine, theirs, facing, hit)
	local p, count, least = Passes.new(), 0, 0
	local me = { x = 0, z = 0, h = 0, half = 2.24, width = 1.78, vx = 0, vz = mine }
	local car = { x = 1.78 / 2 + 1.8 / 2 + gap, z = 60, h = if facing then math.pi else 0, half = 2.2, width = 1.8, vx = 0, vz = theirs, state = "Drive" }
	for _ = 1, 60 * 12 do
		me.z += mine * DT
		car.z += theirs * DT
		if hit and math.abs(car.z - me.z) < 1 then car.state = "Loose" end
		p:step(DT, me, { car }, function(g) count += 1 least = g end)
	end
	return count, least
end
local n, room = pass(0.6, 30, -15, true)
check("a car the other way, 0.6 m of room", n, 1, 1)
check("  and the room is measured, m", room, 0.55, 0.65)
check("overtaking closely", (pass(0.5, 30, 14)), 1, 1)
check("normal lanes do not count", (pass(1.7, 30, -15, true)), 0, 0)
check("creeping past a queue does not", (pass(0.6, 6, 0)), 0, 0)
check("hitting it does not", (pass(0.3, 30, -15, true, true)), 0, 0)
if failures > 0 then error(`{failures} checks failed`) end
print("all checks passed")

-- Swings the doors, hood and boot. Run from the repo root: luau tests/panels.luau
local Panels = require("../src/shared/Vehicle/Panels")
local G, DT = 9.81, 1 / 60

-- Driving at a speed, having turned to a heading, while turning at a yaw rate.
local function level(speed: number, yaw: number?, heading: number)
	local s, c = math.sin(heading), math.cos(heading)
	return {
		position = vector.zero, right = vector.create(c, 0, -s), up = vector.create(0, 1, 0), forward = vector.create(s, 0, c),
		velocity = vector.create(s, 0, c) * speed, angularVelocity = vector.create(0, yaw or 0, 0),
	}
end
local function run(panels, seconds, speedAt, yaw)
	for i = 1, seconds * 60 do
		panels:simulate(level(speedAt(i * DT), yaw, (yaw or 0) * i * DT), G, DT)
	end
end
local function still() return 0 end
local function check(name, ok, value)
	print(string.format("%-4s %-52s %s", if ok then "ok" else "FAIL", name, value))
	assert(ok, name)
end
local function degrees(p) return math.floor(math.deg(p.angle) * 10) / 10 end

local p = Panels.new()
for _, name in { "DoorLeft", "DoorRight", "Hood", "Boot" } do
	p:toggle(name)
end
run(p, 4, still)
for _, name in { "DoorLeft", "DoorRight", "Hood", "Boot" } do
	local panel = p.list[name]
	check(name .. " opens and stays open", panel.angle > 0.8 * panel.spec.open and math.abs(panel.speed) < 0.02, degrees(panel) .. " deg")
	p:toggle(name)
end
run(p, 4, still)
for _, name in { "DoorLeft", "DoorRight", "Hood", "Boot" } do
	check(name .. " closes and latches", p.list[name].isLatched, degrees(p.list[name]) .. " deg")
end

p = Panels.new()
p:toggle("DoorRight")
run(p, 3, still)
run(p, 6, function(t) return math.min(t * 6, 25) end)
check("pulling away swings an open door shut", p.list.DoorRight.angle < math.rad(12), degrees(p.list.DoorRight) .. " deg")

p = Panels.new()
p:toggle("Hood")
run(p, 0.5, function() return 30 end)
run(p, 2, function() return 30 end)
check("at 108 km/h the wind throws the hood up", p.list.Hood.angle > 0.95 * p.list.Hood.spec.open, degrees(p.list.Hood) .. " deg")

-- A right turn throws the left door open and the right door shut.
p = Panels.new()
p:toggle("DoorLeft")
p:toggle("DoorRight")
run(p, 0.35, function() return 6 end)
run(p, 1.2, function() return 6 end, 1.4)
check("a right turn opens the left door further", p.list.DoorLeft.angle > p.list.DoorRight.angle, `{degrees(p.list.DoorLeft)} and {degrees(p.list.DoorRight)} deg`)

p = Panels.new()
run(p, 3, function(t) return 60 - t * 15 end)
check("latched panels never move", p.list.Boot.isLatched and p.list.DoorLeft.angle == 0, "0 deg")

-- After a crash.
local function watch(panels, name, seconds, speedAt, yaw)
	local low, high, turns, was = math.huge, 0, 0, 0
	for i = 1, seconds * 60 do
		panels:simulate(level(speedAt(i * DT), yaw, (yaw or 0) * i * DT), G, DT)
		local panel = panels.list[name]
		if i > 60 then
			low, high = math.min(low, panel.angle), math.max(high, panel.angle)
			if panel.speed * was < 0 then turns += 1 end
			was = panel.speed
		end
	end
	return math.deg(low), math.deg(high), turns
end
for _, name in { "DoorLeft", "DoorRight", "Hood", "Boot" } do
	p = Panels.new()
	p:burst(name, 3, true)
	run(p, 2, still)
	p:toggle(name)
	p:toggle(name)
	run(p, 5, still)
	check(name .. " with a broken latch cannot be shut", not p.list[name].isLatched, degrees(p.list[name]) .. " deg")
end
p = Panels.new()
p:burst("Hood", 2, true)
run(p, 3, still)
check("standing still a loose hood lies down again", p.list.Hood.angle < math.rad(2), degrees(p.list.Hood) .. " deg")
local low, high, turns = watch(p, "Hood", 8, function() return 19 end)
check("at 68 km/h it flaps", high - low > 3 and turns > 8, string.format("%.0f to %.0f deg, %d swings", low, high, turns))
low, high = watch(p, "Hood", 6, function() return 36 end)
check("at 130 km/h it flies up", high > 40, string.format("%.0f to %.0f deg", low, high))
p = Panels.new()
p:burst("DoorLeft", 3, true)
low, high = watch(p, "DoorLeft", 8, function(t) return 14 + 9 * math.sin(t * 2) end)
check("a loose door swings as you speed up and slow down", high - low > 12, string.format("%.0f to %.0f deg", low, high))
p:reset()
check("a fresh car has whole latches", not p.list.DoorLeft.isBroken and p.list.DoorLeft.isLatched, "")
print("all checks passed")

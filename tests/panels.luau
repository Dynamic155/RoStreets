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
print("all checks passed")

-- Hits the car and looks at what happens to its speed, its metal and its paint.
-- Run from the repo root: lune run tests/damage
local fs = require("@lune/fs")
local fake = require("./fake")
local decode = require("./base64")
local Rig = require("./rig")
local Settings = require("../src/shared/Vehicle/Settings")
local load, task, roblox = fake.load, fake.task, fake.roblox
local Impact, Dent, Shape, Paintwork = load("src/shared/Damage/Impact"), load("src/shared/Damage/Dent"), load("src/shared/Damage/Shape"), load("src/shared/Damage/Paintwork")
local v = vector.create
local Loose = load("src/shared/Damage/Loose")

local function check(name, ok, value)
	print((if ok then "ok   " else "FAIL ") .. name, value or "")
	assert(ok, name)
end

-- ---------------------------------------------------------------- Feeling a hit
local settings = Settings.coupe()
local mass, box, com = Settings.sprungMass(settings), settings.inertiaBox, settings.centerOfMass
local inertia = v(box.y ^ 2 + box.z ^ 2, box.x ^ 2 + box.z ^ 2, box.x ^ 2 + box.y ^ 2) / 12
local function sensor(car)
	local impact = Impact.new(box, com, v(0.88, 0.5, 2.24), v(0, 0.66, 0.1), 0.09)
	return function()
		local b = car.b
		local t = b.torque / mass
		local twist = b.right * (vector.dot(t, b.right) / inertia.x) + b.up * (vector.dot(t, b.up) / inertia.y) + b.forward * (vector.dot(t, b.forward) / inertia.z)
		return impact:step(b, b.velocity, b.omega, b.force / mass - v(0, 9.81, 0), twist, 1 / 60)
	end
end

local false_ = 0
for _, ground in {
	function() return 0 end,
	function(_, z) return if z > 40 and z % 25 < 6 then 0.13 else 0 end, -- kerbs
	function(x, z) return 0.06 * math.sin(z * 1.3) + 0.03 * math.sin(x * 3) end,
} do
	local car = Rig.car(60, { ground = ground })
	local feel = sensor(car)
	car.setSpeed(90)
	feel()
	for i = 1, 60 * 12 do
		car.v.input.steer = math.sin(i / 25)
		car.v.input.throttle = if i % 200 < 120 then 1 else 0
		car.v.input.brake = if i % 200 > 150 then 1 else 0
		car.v.input.handbrake = if i % 330 > 300 then 1 else 0
		car.step()
		local hit, touch = feel()
		if hit or touch then false_ += 1 end
	end
end
check("driving hard, over kerbs and bumps, never counts as a hit", false_ == 0, false_)

local worst, slowest = 0, 0
for _, case in {
	{ v(0.5, 0.6, 2.34), v(0, 0, -1), 12 }, { v(-0.88, 0.5, 0.8), v(1, 0, 0), 5 }, { v(0.88, 0.7, -1.5), vector.normalize(v(-1, 0, 0.4)), 7 },
	{ v(-0.4, 0.5, -2.14), v(0, 0, 1), 9 }, { v(0.2, 1.16, -0.3), v(0, -1, 0), 4 },
} do
	local at, push, speed = case[1], case[2], case[3]
	local car = Rig.car(60, {})
	local feel = sensor(car)
	car.setSpeed(60)
	feel()
	local found
	for i = 1, 30 do
		car.step()
		if i > 5 and i <= 8 then
			-- The blow is spread over three steps, as physics engines do.
			local b = car.b
			local function out(p) return b.right * p.x + b.up * p.y + b.forward * p.z end
			local j = push * (speed / 3)
			b.velocity += out(j)
			b.omega += out(vector.cross(at - com, j) / inertia)
		end
		found = found or feel()
	end
	assert(found, "a hit went unnoticed")
	worst = math.max(worst, vector.magnitude(found.point - at))
	slowest = math.max(slowest, math.abs(found.speed - speed) / speed)
	assert(vector.dot(found.push, push) > 0.97, "pushed the wrong way")
end
check("it finds where it was hit, m off", worst < 0.16, worst)
check("and how hard, share off", slowest < 0.06, slowest)

-- ---------------------------------------------------------------- Bending metal
local function read(folder, name, material)
	local text = fs.readFile(`src/shared/{folder}/{name}.luau`)
	return Shape.decode(decode((text:match(if material then material .. ' = "(.-)"' else '"(.-)"'))))
end
local function area(p, f) return vector.cross(p[f[2]] - p[f[1]], p[f[3]] - p[f[1]]) end
local flipped, all, deepest, cabin, bad = 0, 0, 0, 0, 0
local meshes = { read("TrafficMesh", "Sedan", "Paint"), read("TrafficMesh", "Bus", "Paint"), read("TrafficMesh", "Truck", "Cargo") }
for _, folder in { "CarMesh", "TruckMesh" } do
	for _, file in fs.readDir("src/shared/" .. folder) do
		if file:find("Paint") then table.insert(meshes, read(folder, (file:gsub("%.luau", "")))) end
	end
end
for i, raw in meshes do
	local shape = Shape.refine(raw, if i <= 3 then 0.17 else 0.12, 15000)
	local before, after = vector.zero, vector.zero
	local total0, total1 = 0, 0
	for _, f in raw.faces do total0 += vector.magnitude(area(raw.positions, f)) end
	for _, f in shape.faces do total1 += vector.magnitude(area(shape.positions, f)) end
	assert(math.abs(total0 - total1) < total0 * 1e-3, "splitting triangles changed the surface")
	local p, n = table.clone(shape.positions), table.clone(shape.normals)
	local half = math.max(shape.high.z, -shape.low.z, 2.25)
	for seed, d in { { v(0.3, 0.6, -half), v(0, 0, 1), 14 }, { v(-0.9, 0.6, 0.2), v(1, 0, 0), 9 }, { v(0.6, 0.6, half), v(0, 0, -1), 10 }, { v(0.3, 0.6, -half), v(0, 0, 1), 15 } } do
		Dent.apply({ point = d[1], push = d[2], depth = Dent.depthFor(d[3]), width = 0.5, seed = seed * 7 }, p, n, shape.positions, half)
	end
	for k, x in p do
		local moved = vector.magnitude(x - shape.positions[k])
		deepest = math.max(deepest, moved)
		if math.abs(shape.positions[k].z) < 0.8 then cabin = math.max(cabin, moved) end
		if not (x.x == x.x and n[k].x == n[k].x) or math.abs(vector.magnitude(n[k]) - 1) > 1e-3 then bad += 1 end
	end
	for _, f in shape.faces do
		local a = area(p, f)
		all += vector.magnitude(a)
		if vector.dot(a, n[f[1]] + n[f[2]] + n[f[3]]) < 0 then flipped += vector.magnitude(a) end
	end
end
check("every point and normal is still sound", bad == 0, bad)
check("surface left facing the wrong way, %", flipped / all * 100 < 4, flipped / all * 100)
check("the ends crumple, m", deepest > 0.3 and deepest < 0.5, deepest)
check("the cabin holds, m", cabin < 0.2, cabin)
check("a light tap leaves the metal alone", Dent.depthFor(1) == 0)

-- ---------------------------------------------------------------- Paint
local livery
for _, file in fs.readDir("src/shared/Wraps") do
	local wrap = load("src/shared/Wraps/" .. (file:gsub("%.luau$", "")))
	livery = { size = wrap.size, palette = wrap.palette, runs = decode(wrap.data), inks = { { 30, 28, 34 }, { 226, 132, 176 }, { 240, 190, 215 } } }
	local count = 0
	for i = 0, buffer.len(livery.runs) - 3, 3 do
		count += buffer.readu16(livery.runs, i + 1)
		assert(buffer.readu8(livery.runs, i) * 4 < #wrap.palette, file .. " uses a shade it does not have")
	end
	assert(count == 1024 * 1024, file .. " does not fill the picture")
end
local paint = Paintwork.new(1024, v(-1.04, 0.10, -2.40), v(1.04, 1.30, 2.21), { 226, 222, 230 }, { -1.51, 1.26 }, 1, livery)
local pixels = 0
for i = 0, buffer.len(livery.runs) - 3, 3 do pixels += buffer.readu16(livery.runs, i + 1) end
check("the livery fills the picture exactly", pixels == 1024 * 1024, pixels)
local new = buffer.tostring(paint.base)
paint.changed = {}
for i = 4, #meshes do
	local uvs = paint:wrap(meshes[i].positions, meshes[i].normals, meshes[i].faces)
	for _, uv in uvs do assert(uv.x >= 0 and uv.x <= 1 and uv.y >= 0 and uv.y <= 1, "off the picture") end
end
local function painted()
	local count = 0
	for i = 0, 1024 * 1024 - 1 do
		if buffer.readu32(paint.base, i * 4) ~= buffer.readu32(paint.fresh, i * 4) then count += 1 end
	end
	return count
end
check("a new car has clean paint", painted() == 0)
paint:scrape(v(0.88, 0.6, 0.5), v(1, 0, 0), v(0, 0, 0.8), 0.06, 0.7, { 200, 200, 200 })
paint:batter(v(-0.5, 0.6, -2.3), v(0, 0, -1), 0.5, 0.8)
check("hits leave marks, pixels", painted() > 800, painted())
local rects = 0
for _, r in paint.changed do rects += (r.x1 - r.x0 + 1) * (r.y1 - r.y0 + 1) end
check("only the touched areas are redrawn, share", rects < 1024 * 1024 * 0.25, rects / 1024 / 1024)
paint:clean()
check("a fresh car is clean again, livery and all", painted() == 0 and buffer.tostring(paint.base) == new)
local begun = os.clock()
paint:paint({ 28, 72, 160 }, livery, { flake = 0.5, pearl = { 200, 120, 220 } })
check("the slowest paint job takes, s", os.clock() - begun < 1.5, os.clock() - begun)
local pearl = buffer.tostring(paint.base)
paint:scrape(v(0.88, 0.6, 0.5), v(1, 0, 0), v(0, 0, 0.8), 0.06, 0.7)
paint:clean()
check("pearl with a wrap comes clean as well", buffer.tostring(paint.base) == pearl and pearl ~= new)
do -- A finished picture is drawn as each side is seen, so three of them have to be turned round.
	local pixels = buffer.create(1024 * 1024 * 4)
	for _, view in paint.views do for y = 0, 9 do for x = 0, 19 do buffer.writeu32(pixels, ((view.v + y) * 1024 + view.u + x) * 4, if x < 10 then 0xFF00FF00 else 0x8000FF00) end end end
	paint:paint({ 100, 100, 100 }, { size = 1024, pixels = pixels, palette = {}, runs = buffer.create(0), inks = {} }, { flake = 0 })
	local function green(view, x, y) return buffer.readu8(paint.base, ((view.v + y) * 1024 + view.u + x) * 4 + 1) end
	local at = {}
	for i, view in paint.views do
		local x, y, half = if i == 2 or i == 4 then view.w - 1 else 0, if i == 3 then view.h - 1 else 0, if i == 2 or i == 4 then view.w - 15 else 14
		assert(green(view, x, y) == 255 and green(view, half, y) == 178, i)
		at[i] = green(view, view.w // 2, view.h // 2)
	end
	check("a finished picture lands the right way round", at[1] == 100 and at[3] == 100)
end
paint:paint({ 20, 20, 22 }, nil, { flake = 0 })
check("plain paint is one colour everywhere", buffer.tostring(paint.base) == string.rep("\20\20\22\255", 1024 * 1024) and paint.fresh == nil)
local plain = Paintwork.new(512, v(-1, 0, -2), v(1, 1.4, 2), { 168, 20, 28 }, { 0 }, 1)
plain:chip(v(0, 0.6, -2), v(0, 0, -1), 0.4, 1)
plain:clean()
check("cars without a livery wash clean too", buffer.tostring(plain.base) == string.rep("\168\20\28\255", 512 * 512))

-- ---------------------------------------------------------------- What can fall off
local function names(parts)
	local out = {}
	for _, part in parts do out[part.name] = part end
	return out
end
for kind, half in { Hatch = 0.87, Sedan = 0.905, Suv = 0.94, Pickup = 0.94, Van = 0.98, Truck = 1.18, Bus = 1.25, BusRight = 1.25 } do
	local sources = {}
	for material, text in fs.readFile(`src/shared/TrafficMesh/{kind}.luau`):gmatch('(%w+) = "(.-)"') do
		table.insert(sources, { material = material, group = kind, shape = Shape.refine(Shape.decode(decode(text)), 0.17, 15000) })
	end
	local found = Loose.find(sources, half)
	local by = names(found)
	for _, name in { "Mirror Left", "Mirror Right", "Plate Front", "Plate Back", "Headlight Left Front", "Headlight Right Front", "TailLight Left Back", "TailLight Right Back", "IndicatorLeft Left Front" } do
		assert(by[name], `{kind} has no {name}`)
	end
	assert(#by["Mirror Left"].lumps == 2 and by["Mirror Left"].center.x < 0 and by["Mirror Left"].center.z < 0, kind .. " mirror")
	assert(#found == 12, `{kind} has {#found} loose parts`)
end
check("every vehicle has its lamps, plates and mirrors to lose", true)

-- ---------------------------------------------------------------- The whole chain, as the game runs it
local CarDamage, Crash = load("src/client/CarDamage"), load("src/client/Crash")
local Color3, CFrame, Vector3 = roblox.Color3, roblox.CFrame, roblox.Vector3
local damage = CarDamage.new({ low = v(-1.04, 0.10, -2.40), high = v(1.04, 1.30, 2.21), wide = 0.87, axles = { -1.51, 1.26 }, picture = 1024, color = Color3.fromRGB(226, 222, 230), rank = 1, seed = 1, livery = livery })
local lettered: any = nil
local FITTED = { ["wheels.stock"] = true, ["panel.whole"] = true, ["diffuser.race"] = true, ["bumper.front"] = true, ["spoiler.gt"] = true, ["skirts.street"] = true }
for name, material, rest in fs.readFile("src/shared/CarMesh/Manifest.luau"):gmatch('name = "([%w_]+)", group = "%w+", material = "(%w+)"([^\n]*)') do
	local option = rest:match('option = "([%w%.]+)"')
	if option and not FITTED[option] then continue end
	if name:find("^Body") or name:find("^Hood") or name:find("^Door") or name:find("^Boot") or name:find("^Pop") then
		damage:add(roblox.Instance.new("MeshPart"), material, (fs.readFile(`src/shared/CarMesh/{name}.luau`):match('"(.-)"')) :: any, (name:match("^%a+")))
	end
end
roblox.implementMethod("ParticleEmitter", "Emit", function() end)
roblox.implementProperty("Part", "Destroying", function() return { Once = function() end } end)
fake.workspace_.GetPartBoundsInRadius = function() return {} end
-- Lune's parts have no texture; keep it on the side.
CarDamage.dress = function(_, piece) piece.isDressed = true end
damage:prime()
-- In the game this happens while the player is still in the garage.
while not damage:isReady() do task.wait() end
do
	local sources = {}
	for i, piece in damage.pieces do sources[i] = { material = piece.material, group = piece.group, shape = fake.shape(piece.text) } end
	local by, count = names(Loose.find(sources, 0.87)), 0
	for name in by do count += 1 end
	for _, name in { "Mirror Left", "Mirror Right", "Plate Front", "Plate Back", "PopLeft", "PopRight", "TailLight Left Back", "TailLight Right Back" } do
		assert(by[name], "the player's car has no " .. name)
	end
	check("the player's car has its own parts to lose", count >= 10 and count <= 28, count)
end
local car = Rig.car(60, {})
local chassis = roblox.Instance.new("Part")
chassis.Parent = roblox.Instance.new("Model")
chassis.AssemblyLinearVelocity = Vector3.new(0, 0, -60)
local panels = load("src/shared/Vehicle/Panels").new()
local said
local crash = Crash.new({
	car = load("src/shared/Garage/Cars").find("coupe"), vehicle = car.v, chassis = chassis,
	visuals = { body = { damage = damage, copyLetters = function(_, plate) lettered = plate end }, broken = {}, origin = CFrame.new(), left = false, right = false }, panels = panels,
	camera = { jolt = function() end }, hud = { say = function(_, text) said = text end },
})
local wrecks, bumps = 0, 0
crash.onWreck = function() wrecks += 1 end
crash.onBump = function() bumps += 1 end
crash.nearby = function() return Color3.fromRGB(200, 200, 200) end
car.setSpeed(80)
local function drive(steps, blow, at)
	for i = 1, steps do
		car.step()
		if i == 3 and blow then
			local b = car.b
			b.velocity += blow
			b.omega += vector.cross(at - com, blow) / inertia
		end
		crash:step(1 / 60)
		crash:update(1 / 60)
		task.wait()
	end
end
drive(5)
check("nothing is bent before the first hit", fake.bends.bent == 0 and crash.harm == 0)
drive(40, v(0, 0, -9), v(-0.5, 0.6, 2.3))
check("a hit at 32 km/h dents the front", crash.harm > 0.2 and not crash.isWrecked, crash.harm)
check("the hood springs open and a lamp breaks", not panels.list.Hood.isLatched and crash.visuals.broken.PopLeft == true)
check("small parts near the blow came off, others did not", damage.fallen["Plate Front"] and not damage.fallen["Plate Back"] and not damage.fallen["TailLight Left Back"])
check("and lie on the road as objects", #crash.effects.parts > 0 and fake.bends.cut >= #crash.effects.parts, #crash.effects.parts)
check("the wheel is knocked out of line, degrees", math.abs(car.v.axles[1].left.bent) <= 2.5, car.v.axles[1].left.bent)
drive(40, v(0, 0, -17), v(0.2, 0.6, 2.3))
check("a hit at 61 km/h wrecks it", crash.isWrecked and wrecks == 1, wrecks)
check("every knock is reported, for the combo", bumps >= 2, bumps)
local bent = 0
for _, piece in damage.pieces do if piece.isBent then bent += 1 end end
check("parts that bent", bent > 10, bent)
while not damage:isReady() do task.wait() end
check("meshes left open stay within the limit", fake.bends.open <= 16, fake.bends.open)
crash:repair()
for _ = 1, 200 do crash:update(1 / 60) task.wait() end
while not damage:isReady() do task.wait() end
bent = 0
for _, piece in damage.pieces do if piece.isBent or piece.isStale then bent += 1 end end
check("and has everything back", next(damage.fallen) == nil)
check("a fresh car is straight again", bent == 0 and crash.harm == 0 and not crash.isWrecked)
local function marked()
	local count = 0
	for _, piece in damage.pieces do
		if piece.part:GetAttribute("Shape") ~= piece.original:GetAttribute("Shape") or piece.live then count += 1 end
	end
	return count
end
check("every part wears its first mesh again", marked() == 0)

-- A repair at every possible moment of a crash: nothing from before may reach the fresh car.
local leftover, thrown = 0, 0
local throw = CarDamage.throw
local isFresh = false
CarDamage.throw = function(parts, ...)
	if isFresh then thrown += #parts end
	return throw(parts, ...)
end
for wait_ = 0, 24 do
	isFresh = false
	for _, blow in { { v(0.3, 0.6, -2.3), v(0, 0, 1) }, { v(-0.88, 0.6, 0.3), v(1, 0, 0) }, { v(0.5, 0.6, 2.1), v(0, 0, -1) } } do
		damage:hit(blow[1], blow[2], 14, 0.5)
	end
	for _ = 1, wait_ do damage:update() task.wait() end
	damage:restore()
	isFresh = true
	for _ = 1, 60 do damage:update() task.wait() end
	leftover += marked()
	for _, piece in damage.pieces do if piece.isBent or piece.isStale or next(piece.hidden) then leftover += 1 end end
	if next(damage.fallen) then leftover += 1 end
end
check("a reset in the middle of a crash leaves nothing behind", leftover == 0, leftover)
check("and nothing falls off the fresh car", thrown == 0, thrown)
check("no meshes stay open", fake.bends.open == 0, fake.bends.open)

-- Out of memory for a while: the shape must still arrive in the end.
fake.bends.failing = 6
damage:hit(v(0.3, 0.6, -2.3), v(0, 0, 1), 14, 0.5)
local until_ = os.clock() + 6
while os.clock() < until_ and not (fake.bends.failing == 0 and damage:isReady()) do task.wait() end
task.wait(1)
local lost = 0
for _, piece in damage.pieces do if piece.isStale then lost += 1 end end
check("a part that could not be bent is tried again", lost == 0, lost)
print("all checks passed")

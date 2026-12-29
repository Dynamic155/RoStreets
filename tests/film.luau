-- The opening film: every moment of it is the same every time, nobody touches anybody, the camera goes through nothing, and
-- it ends exactly where the main menu begins. Run from the repo root: lune run tests/film
local fake = require("./fake")
local roblox, task, load = fake.roblox, fake.task, fake.load
local Instance, Vector3, CFrame = roblox.Instance, roblox.Vector3, roblox.CFrame
local V, M = vector.create, 0.28
local function check(name, ok, value) print((if ok then "ok   " else "FAIL ") .. name, value or "") assert(ok, name) end

local Track, Cast, Shots, Timeline, City, Config, Kinds = load("src/shared/Film/Track"), load("src/shared/Film/Cast"), load("src/shared/Film/Shots"), load("src/shared/Film/Timeline"), load("src/shared/Film/City"), load("src/shared/Film/Config"), load("src/shared/Traffic/Kinds")

-- ---------------------------------------------------------------- The clock
do
	local line = Timeline.line({ { 1, 10 }, { 2, 20 }, { 4, 0, "linear" } })
	check("a line stands still before and after", line(0) == 10 and line(9) == 0)
	check("and goes from key to key", math.abs(line(1.5) - 15) < 1e-9 and math.abs(line(3) - 10) < 1e-9)
	local flow = Timeline.flow({ { 0, 0, 0 }, { 1, 5 }, { 2, 10, 0 } })
	check("a flow passes through its keys", flow(1) == 5 and flow(2) == 10)
	local cues, ran = Timeline.cues(), {}
	cues:on(2, function() table.insert(ran, "b") end)
	cues:on(1, function() table.insert(ran, "a") end)
	cues:reach(0.5) cues:reach(2.5) cues:reach(3)
	check("things happen once and in order", table.concat(ran) == "ab")
end

-- ---------------------------------------------------------------- The road and the cars
local track = Track.new({ x = 1.15, z = -0.75, turn = 201 }, true)
local goal = track:way(track:goal(), -5.1)
check("the way ends where the menu shows the car", math.abs(goal.x - 1.15) < 0.01 and math.abs(goal.z - 0.75) < 0.01 and math.abs((goal.h + math.rad(201) + math.pi) % (2 * math.pi) - math.pi) < 0.02, math.deg(goal.h))
local door = nil
for s = track.bend, track:goal(), 0.02 do local p = track:way(s, -5.1) if not door and p.z < Track.DOOR and math.abs(p.x) < 4 then door = p end end
check("and comes in through the middle of the door", door ~= nil and math.abs(door.x - Track.DOOR_X) < 0.35, door and door.x)
do
	-- Every road joins the next without a step.
	local worst = 0
	for s = 0, track.length - 1, 0.5 do local a, b = track:at(s, 0), track:at(s + 0.5, 0) worst = math.max(worst, math.abs(math.sqrt((a.x - b.x) ^ 2 + (a.z - b.z) ^ 2) - 0.5)) end
	check("the road has no gaps", worst < 0.02, worst)
end

local size = {}
for _, k in Kinds.list do size[k.name] = k end
local function corners(x, z, h, l, w)
	local s, c = math.sin(h), math.cos(h)
	local o = {}
	for _, a in { { l, w }, { l, -w }, { -l, -w }, { -l, w } } do table.insert(o, { x + s * a[1] + c * a[2], z + c * a[1] - s * a[2] }) end
	return o
end
local function apart(A, B)
	local best = -math.huge
	for _, P in { A, B } do for i = 1, 2 do
		local a, b = P[i], P[i + 1]
		local nx, nz = b[1] - a[1], b[2] - a[2]
		local l = math.sqrt(nx * nx + nz * nz)
		nx /= l nz /= l
		local a0, a1, b0, b1 = math.huge, -math.huge, math.huge, -math.huge
		for _, p in A do local v = p[1] * nx + p[2] * nz a0 = math.min(a0, v) a1 = math.max(a1, v) end
		for _, p in B do local v = p[1] * nx + p[2] * nz b0 = math.min(b0, v) b1 = math.max(b1, v) end
		best = math.max(best, b0 - a1, a0 - b1)
	end end
	return best
end

local cast = Cast.new(track, 2.24)
local shots = Shots.new(cast, { eye = V(-1.9, 1.35, -4.5), look = V(-0.75, 0.95, 1.2), lens = 50 }, 2.24, 0.88, 1.24, { shake = 1, lag = 1 })
do
	local again = Cast.new(track, 2.24)
	local a, b = cast:hero(9.37), again:hero(9.37)
	check("the same moment is always the same", a.x == b.x and a.h == b.h and a.pitch == b.pitch)
	check("it leaves the mountain at 11.8 s sharp", math.abs(cast:hero(cast:clock(11.8)).s - track.out) < 0.4, cast:hero(cast:clock(11.8)).s - track.out)
	check("time only slows for the drift", cast:rate(14) == 1 and cast:rate(14.8) < 0.5 and cast:rate(15.4) == 1)
	local close, who, seen, near = math.huge, "", math.huge, ""
	local fast, brakes, hardest, blind, longest = 0, 0, 0, 0, 0
	local last, lastV
	for i = 0, 17.3 * 60 do
		local t = i / 60
		local u = cast:clock(t)
		local eye, look, lens, lean = shots:at(t)
		local list = {}
		local h = cast:hero(u)
		fast = math.max(fast, h.v) brakes = math.min(brakes, h.a)
		table.insert(list, { "the car", h.x, h.z, h.h, 2.24, 0.88, 1.24 })
		for k = 1, 2 do local r = cast:rival(k, u) if r.isShown then table.insert(list, { "rival " .. k, r.x, r.z, r.h, 2.3, 0.92, 1.4 }) end end
		cast:each(u, function(n, one, x, z, hh) local k = size[one.kind] table.insert(list, { n .. " " .. one.kind, x, z, hh, k.length / 2, k.width / 2, k.height }) end)
		for a = 1, #list do for b = a + 1, #list do
			local A, B = list[a], list[b]
			if (A[2] - B[2]) ^ 2 + (A[3] - B[3]) ^ 2 < 200 then
				local g = apart(corners(A[2], A[3], A[4], A[5], A[6]), corners(B[2], B[3], B[4], B[5], B[6]))
				if g < close then close, who = g, `{A[1]} and {B[1]} at {u}` end
			end
		end end
		local isBlind = false
		for _, c in list do
			local s, co = math.sin(c[4]), math.cos(c[4])
			local dx, dz = eye.x - c[2], eye.z - c[3]
			local g = math.max(math.abs(dx * s + dz * co) - c[5], math.abs(dx * co - dz * s) - c[6], eye.y - c[7])
			if g < seen then seen, near = g, `{c[1]} at {t}` end
			-- Something between the camera and the car?
			if c[1] ~= "the car" then
				for q = 0.05, 0.9, 0.05 do
					local x, y, z = eye.x + (h.x - eye.x) * q - c[2], eye.y + (0.8 - eye.y) * q, eye.z + (h.z - eye.z) * q - c[3]
					if math.abs(x * s + z * co) < c[5] and math.abs(x * co - z * s) < c[6] and y < c[7] then isBlind = true break end
				end
			end
		end
		blind = if isBlind then blind + 1 / 60 else 0
		longest = math.max(longest, blind)
		if last then
			local v = (eye - last) * 60
			if lastV then hardest = math.max(hardest, vector.magnitude(v - lastV) * 60) end
			lastV = v
		end
		last = eye
		assert(eye.y > 0.12 and lens > 25 and lens < 100 and math.abs(lean) < 0.1, t)
	end
	check("nobody touches anybody", close > 0.12, `{close}: {who}`)
	check("the camera goes through no car", seen > 0.2, `{seen}: {near}`)
	check("nobody hides the car for more than a moment", longest < 0.5, longest)
	check("the camera has weight", hardest < 480, hardest)
	check("fast, but it can stop", fast > 55 and brakes > -45, `{fast * 3.6} km/h, {brakes} m/s2`)
	local who1, much1 = cast:wake(5.4)
	local who2, much2 = cast:wake(9.4)
	check("two slipstreams, the second one stronger", who1 ~= nil and who2 ~= nil and who1 ~= who2 and much2 > much1, `{much1} {much2}`)
	local _, _, torn = cast:wake(5.95)
	check("which tear when it pulls out", torn > 0.5)
	local eye, look, lens = shots:at(17.3)
	check("the last picture is the one of the menu", vector.magnitude(eye - V(-1.9, 1.35, -4.5)) < 0.01 and vector.magnitude(look - V(-0.75, 0.95, 1.2)) < 0.01 and math.abs(lens - 50) < 0.01)
	local h = cast:hero(cast:clock(17.3))
	check("and the car has settled", h.v < 0.01 and math.abs(h.pitch) < 0.002 and math.abs(h.roll) < 0.001 and math.abs(h.steer - Cast.SHOWN) < 0.001 and not h.isLit and not h.isBraking, h.pitch)
end
for _, k in { { 1.63, 0.83, 1.7 }, { 2.75, 1.0, 1.9 }, { 4.1, 1.2, 2.9 } } do
	-- A short one, a long one and the lorry.
	local c = Cast.new(track, k[1])
	local s = Shots.new(c, { eye = V(-1.9, 1.5, -6.1), look = V(-0.75, 0.95, 1.2), lens = 50 }, k[1], k[2], k[3], { shake = 0, lag = 1 })
	local seen, at = math.huge, 0
	for i = 0, 17.3 * 30 do
		local t = i / 30
		local h, eye = c:hero(c:clock(t)), s:at(t)
		local sin, cos = math.sin(h.h), math.cos(h.h)
		local dx, dz = eye.x - h.x, eye.z - h.z
		local g = math.max(math.abs(dx * sin + dz * cos) - k[1], math.abs(dx * cos - dz * sin) - k[2], eye.y - k[3])
		if g < seen then seen, at = g, t end
	end
	check(`it works for a car of {k[1] * 2} m`, seen > 0.15, `{seen} at {at}`)
end

-- ---------------------------------------------------------------- The city
do
	local blocks, beacons = City.build(track, 1)
	local faces, most, wide = 0, 0, 0
	for _, b in blocks do
		faces += #b.mesh.faces most = math.max(most, #b.mesh.faces)
		local lo, hi = vector.one * math.huge, vector.one * -math.huge
		for _, p in b.mesh.positions do lo = vector.min(lo, p) hi = vector.max(hi, p) end
		wide = math.max(wide, hi.x - lo.x, hi.z - lo.z)
	end
	check("the city is a handful of meshes that Roblox can take", #blocks < 60 and most < 20000 and wide < 573, `{#blocks} meshes, {faces} faces, {wide} m wide`)
	local small = City.build(track, Config.light.city)
	local less = 0
	for _, b in small do less += #b.mesh.faces end
	check("and there is less of it on a phone", less < faces * 0.6 and #beacons > 3, less)
end

-- ---------------------------------------------------------------- All of it, with fake services
local storage = setmetatable({}, { __index = function(_, k) if k == "Shared" then return fake.node("src/shared") end return nil end })
rawset(storage, "WaitForChild", function(self, n) return if n == "Shared" then self.Shared else fake.art end)
fake.services.ReplicatedStorage = storage
for _, m in { { "ParticleEmitter", "Emit" }, { "ParticleEmitter", "Clear" }, { "Trail", "Clear" } } do pcall(roblox.implementMethod, m[1], m[2], function() end) end
for _, class in { "Frame", "ScreenGui" } do pcall(roblox.implementMethod, class, "GetPropertyChangedSignal", function() return { Connect = function() end } end) end
local pressed = {}
for _, n in { "Activated", "MouseEnter", "MouseLeave" } do pcall(roblox.implementProperty, "TextButton", n, function(self) return { Connect = function(_, fn) pressed[n] = fn end } end) end
local places = {}
pcall(roblox.implementProperty, "Attachment", "WorldCFrame", function(self) return self:GetAttribute("At") end, function(self, v) self:SetAttribute("At", v) end)
local screens = Instance.new("Folder")
fake.services.Players = { LocalPlayer = { WaitForChild = function() return screens end } }
local core = {}
fake.services.StarterGui = { GetCoreGuiEnabled = function(_, k) return core[k.Name] ~= false end, SetCoreGuiEnabled = function(_, k, v) core[k.Name] = v end }
fake.services.TweenService = { Create = function(_, target, _, to) return { Play = function() for k, v in to do target[k] = v end end, Cancel = function() end } end }
rawset(fake.Lighting, "FindFirstChildOfClass", function() return nil end)
local view = { CFrame = CFrame.new(), FieldOfView = 70, ViewportSize = roblox.Vector2.new(1280, 720) }
fake.world_ = { CurrentCamera = view, FindFirstChild = function(_, n) return fake.root:FindFirstChild(n) end }
load("src/client/Style").fit = function(_, target) local s = Instance.new("UIScale") s.Scale = 1 s.Parent = target return s end
local CarsList, Catalog, CarBuilder, Vehicle, Settings, Setup, Panels = load("src/shared/Garage/Cars"), load("src/shared/Garage/Catalog"), load("src/shared/CarBuilder"), load("src/shared/Vehicle/Vehicle"), load("src/shared/Vehicle/Settings"), load("src/shared/Garage/Setup"), load("src/shared/Vehicle/Panels")
local function rigOf(id)
	local spec, garage = CarsList.find(id), Catalog.new(id)
	local model = CarBuilder.build(spec)
	local vehicle, panels = Vehicle.new(nil, Setup.apply(spec.settings(garage.parts), garage.setup), Settings.fullAssists()), Panels.new(id)
	local visuals = load("src/client/CarVisuals").new(model, spec, vehicle, panels, garage)
	return { chassis = model.PrimaryPart, visuals = visuals, vehicle = vehicle, panels = panels, spec = spec }
end
local Film, Garage = load("src/client/Film/Film"), load("src/client/Garage")
check("it is due once", Film.isDue(0) and not Film.isDue(Film.version))
local rig = rigOf("coupe")
rig.chassis.CFrame = CFrame.new(3, 4, 5)
local before = fake.root:GetChildren()
local ended, reports = nil, 0
local camera = { shaking = 1, push = 0.4, drift = 9, sway = roblox.Vector2.new(1, 1) }
local start = os.clock()
local film = Film.new(rig, camera, function(isCut) ended = isCut end, function(share) assert(share >= reports - 1e-6 and share <= 1) reports = share end)
check("the whole set stands", reports == 1 and #film.actors.rivals == 2, os.clock() - start)
local parts = 0
for _, p in fake.root:GetDescendants() do if p:IsA("BasePart") then parts += 1 end end
print("     parts", parts, "glints", #film.set.glints)
check("nothing has touched the car yet", rig.chassis.CFrame.Position == Vector3.new(3, 4, 5))
film:start()
check("the clock waits until the picture is there", film.isOn and film.time == 0 and core.Chat == false)
film:play()
local lowest, most, windy, dark = math.huge, 0, 0, 0
local slow = false
for i = 1, 19.5 * 60 do
	if not film.isOn then break end
	local c = os.clock()
	film:update(1 / 60)
	if film.time > 1 then most = math.max(most, os.clock() - c) end
	local p = view.CFrame.Position
	assert(p == p and p.Y > 3200, film.time)
	lowest = math.min(lowest, p.Y)
	if film.fx.isWindy then windy += 1 / 60 end
	for _, e in film.fx.emitters do local ok, scale = pcall(function() return e.TimeScale end) if ok and scale < 0.5 then slow = true end end
	if i % 60 == 0 then task.wait() end
end
check("it plays to the end by itself", ended == false and math.abs(film.time - 18.5) < 0.05, film.time)
check("there was wind, for a while", windy > 1 and windy < 5, windy)
check("the smoke slowed down with the rest", slow)
local frame = Garage.shot("Main", nil, nil, rig.spec.far)
check("the camera stands where the menu has it", (view.CFrame.Position - frame.Position).Magnitude < 1e-3 and view.CFrame.LookVector:Dot(frame.LookVector) > 0.99999)
check("the car is as it was", rig.chassis.CFrame.Position == Vector3.new(3, 4, 5) and rawget(rig.vehicle.wheels[1], "slide") == nil and rig.visuals.headlights == false)
check("and the camera of the menu begins from rest", camera.push == 0 and camera.drift == 0 and camera.sway.X == 0 and core.Chat == true)
for _ = 1, 200 do task.wait() end
check("nothing is left behind", fake.root:FindFirstChild("Film") == nil and fake.root:FindFirstChild("FilmCars") == nil and fake.root:FindFirstChild("FilmFx") == nil and fake.root:FindFirstChild("Copy") == nil and fake.root:FindFirstChild("Road") == nil and #fake.root:GetChildren() <= #before + 1, #fake.root:GetChildren())
check("the door is nearly shut again", math.abs(Garage.main().door.open - Garage.AJAR) < 1e-6 and Garage.main().dusk.Transparency == 0)

-- Skipped, in the middle, with one of the others' cars.
ended = nil
film = Film.new(rigOf("lorry"), camera, function(isCut) ended = isCut end)
film:start() film:play()
for _ = 1, 400 do film:update(1 / 60) end
pressed.Activated()
check("a press on the button ends it at once", ended == true and not film.isOn)
film:skip() film:update(1 / 60)
check("and only once", ended == true)
print("all checks passed")

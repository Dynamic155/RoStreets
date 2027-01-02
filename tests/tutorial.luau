-- The driving lesson, the book, photo mode, the picture quality and the rumble.
-- Run from the repo root: lune run tests/tutorial
local fake = require("./fake")
local load, roblox, task = fake.load, fake.roblox, fake.task
local Instance, Vector3, Key = roblox.Instance, roblox.Vector3, roblox.Enum.KeyCode

local function check(name, ok, value)
	print((if ok then "ok   " else "FAIL ") .. name, if value == nil then "" else value)
	assert(ok, name)
end
for _, name in { "Activated", "MouseEnter", "MouseLeave" } do pcall(roblox.implementProperty, "TextButton", name, function() return { Connect = function() end } end) end
local screens = Instance.new("Folder")
fake.services.TweenService = { Create = function(_, target, _, goal) return { Play = function() for k, v in goal do target[k] = v end end, Completed = { Wait = function() end } } end }
fake.services.Players = { LocalPlayer = { WaitForChild = function() return screens end } }
local held, lastInput = {}, roblox.Enum.UserInputType.Keyboard
local function none() return { Connect = function() end } end
local ui = { TouchEnabled = false, KeyboardEnabled = true, InputChanged = none(), InputBegan = none(), InputEnded = none(),
	IsKeyDown = function(_, key) return held[key.Name] == true end, IsMouseButtonPressed = function() return false end, GetMouseDelta = function() return roblox.Vector2.zero end,
	GetGamepadState = function() return {} end, GetLastInputType = function() return lastInput end }
fake.services.UserInputService = ui
local Style = load("src/client/Style")
Style.fit = function() end

-- ---------------------------------------------------------------- The lesson
local FirstDrive = load("src/client/FirstDrive")
local told = {}
local function lesson() table.clear(told) return FirstDrive.new(function(step) table.insert(told, step) end) end
local function score() return { misses = 0, slings = 0, total = 0, sideways = 0, against = 0 } end
local one, s = lesson(), score()
local function run(seconds, speed, wake, charge) one.charge = charge for _ = 1, seconds * 60 do one:update(1 / 60, speed, s, wake or 0) end end
run(1.5, 0)
check("it begins with the gas", one.at == 1 and one.gui.Enabled and one.buttons.gas.label.Text == "W" and one.title.Text == "Get going")
held.W = true run(0.1, 0)
check("a button lights up when it is really pressed", one.buttons.gas.cap.BackgroundColor3 == Style.chalk and one.buttons.left.cap.BackgroundColor3 ~= Style.chalk)
held.W = nil run(5, 0)
check("and waits until one moves", one.at == 1)
run(0.5, 25)
check("something done gets a plate over the card", one.done.Visible and told[1] == "Set off")
run(1.2, 25)
check("then the brake", one.at == 2 and not one.done.Visible, one.title.Text)
run(1.6, 5)
check("then a close pass", one.at == 3, one.title.Text)
s.misses += 1 run(1.6, 25)
check("then hiding in a slipstream", one.at == 4 and told[2] == "Close pass", one.title.Text)
run(3.8, 25, 0.8, 0.5)
check("which is not done with following alone", one.at == 4 and #told == 2 and one.fill.Size.X.Scale > 0.6)
run(0.3, 25, 0.8, 0.8)
check("a full bar leads straight on to pulling out", one.at == 5 and one.title.Text == "Now pull out!" and #told == 2)
run(4, 25, 0, 0)
check("which nobody can skip by driving on", one.at == 5 and one.note.Text:find("run out") ~= nil, one.note.Text)
s.slings += 1 run(0.5, 25)
check("a slingshot is what counts", told[3] == "Slipstream" and one.cheer.Text == "SLINGSHOT!")
run(1.2, 25)
check("then a drift", one.at == 6, one.title.Text)
s.sideways += 1 run(1.6, 25)
s.against += 3 run(1.6, 25)
check("then the combo", one.at == 8, one.title.Text)
s = score() run(1, 25)
check("a new run in between does not upset it", one.at == 8)
s.total = 2000 run(1.6, 25)
check("and last how to cash in", one.at == 9, one.title.Text)
run(9, 25)
check("then it is over, and the server knows", one.isOver and told[#told] == "First drive done" and #told == 4 and screens:FindFirstChild("FirstDrive") == nil)
run(1, 25)
check("for good", #told == 4)
one, s = lesson(), score()
run(9 * 62 + 80, 0)
check("whoever cannot do a trick gets on all the same", one.isOver and told[#told] == "First drive done" and #told == 1, one.at)
ui.TouchEnabled, ui.KeyboardEnabled = true, false
one = lesson() run(1.5, 0)
check("a phone is told of its own buttons", one.buttons.gas.label.Text == "Gas")
one:finish("Skipped")
ui.TouchEnabled, ui.KeyboardEnabled = false, true
-- Every picture, from beginning to end: nothing is drawn far off, and every button in it is one the card shows.
do
	local Demo = load("src/client/Demo")
	local isOk = 0
	for i, step in FirstDrive.steps do
		local scene = assert(Demo.scenes[step.scene], step.scene)
		for t = 0, scene.seconds, 0.02 do
			local f = scene.at(t)
			assert(f.me.y > 10 and f.me.y < 106 and f.me.x == f.me.x and (f.bar or 0) <= 1.0001 and (f.bar or 0) >= 0, step.scene)
			for name, isDown in f.keys do assert(not isDown or #step.buttons == 0 or table.find(step.buttons, name) or name == "gas", step.scene .. " " .. name) end
		end
		isOk += 1
	end
	check("every trick has a picture of its own", isOk == 9)
end

-- ---------------------------------------------------------------- On the road, with the real traffic and the real slipstream
do
	local World, TrafficView, Draft = load("src/client/World"), load("src/client/TrafficView"), load("src/shared/Scoring/Draft")
	local w = World.new(4711, true)
	w:update(-1.7, 12)
	while not w:isReady() do task.wait() end
	local view = TrafficView.new(w, 3, 0)
	view.isReady = true
	local Coach = load("src/client/Coach")
	local coach, draft = Coach.new(), Draft.new()
	local hud = { touch = {}, wants = nil }
	one, s = FirstDrive.new(function(step) table.insert(told, step) end, { hud = hud, coach = coach }), score()
	table.clear(told)
	one.at, one.rest = 3, 0.01 -- on to the truck
	local Traffic = view.traffic
	-- Somebody who does exactly what the arrows say.
	local me = { x = -1.7, y = 0, z = 40, h = 0, v = 20, vx = 0, vz = 20, half = 2.1, width = 1.74, yaw = 0, signal = 0, isPlayer = true }
	local lane = nil
	local sawTruck, sawFollow, sawOut, sawUrgent, farthest, wrong = false, false, false, 0, 0, 0
	local over, seconds = 0, 0
	for i = 1, 60 * 80 do
		local dt = 1 / 60
		seconds += dt
		w:update(me.x, me.z)
		if i % 30 == 0 then task.wait() end
		Traffic:step(dt, seconds, me, { x = me.x, z = me.z, dx = math.sin(me.h), dz = math.cos(me.h) })
		local truck = one.truck
		if truck then
			sawTruck = true
			local gap = math.sqrt((truck.x - me.x) ^ 2 + (truck.z - me.z) ^ 2) - truck.half - me.half
			local isOut = one.way ~= 0 or over ~= 0
			if one.way ~= 0 then over = one.way end
			me.v += math.clamp((truck.v + (if isOut then 8 else (gap - 9) * 0.35)) - me.v, -6 * dt, 5 * dt)
			-- Along the truck's own way, beside it once told to.
			local want = truck.h
			me.h += math.clamp((want - me.h + math.pi) % (2 * math.pi) - math.pi, -0.8 * dt, 0.8 * dt)
			local cos, sin = math.cos(truck.h), math.sin(truck.h)
			local off = (me.x - truck.x) * cos - (me.z - truck.z) * sin
			local goal = if isOut then over * 3.5 else 0
			local push = math.clamp((goal - off) * 1.5, -3.5, 3.5) * dt
			me.x += cos * push me.z -= sin * push
		end
		me.x += math.sin(me.h) * me.v * dt me.z += math.cos(me.h) * me.v * dt
		me.vx, me.vz = math.sin(me.h) * me.v, math.cos(me.h) * me.v
		local charge = draft:step(dt, me, Traffic.cars, true)
		if charge then s.slings += 1 end
		one:update(dt, me.v, s, draft.wake, { me = me, traffic = view, draft = draft, world = w })
		local on = coach.last
		if on and coach.shown > 0.5 then
			sawFollow = sawFollow or on.mode == "Follow"
			sawOut = sawOut or on.mode == "Out"
			if on.isUrgent then sawUrgent += dt end
			for _, arm in coach.frames do farthest = math.max(farthest, math.sqrt((arm.Position.X * 0.28 + w.originX - me.x) ^ 2 + (-arm.Position.Z * 0.28 + w.originZ - me.z) ^ 2)) end
			if hud.wants and one.way ~= 0 then wrong += if hud.wants[if one.way < 0 then "right" else "left"] then 1 else 0 end
		end
		if told[1] then break end
	end
	check("a truck comes to be followed", sawTruck)
	check("arrows lead behind it, then out beside it", sawFollow and sawOut and wrong == 0, sawUrgent)
	check("and whoever follows them gets a slingshot", told[1] == "Slipstream" and one.at == 5, seconds)
	check("the arrows lie on the road ahead, not anywhere", farthest < 220, farthest)
	one:finish("Skipped")
	check("afterwards the truck is one of many, and the road is empty", one.truck == nil and coach.folder.Parent == nil and hud.wants == nil)
end

-- ---------------------------------------------------------------- The book
local Guide = load("src/shared/Scoring/Guide")
for _, chapter in Guide do
	assert(#chapter.lines <= 6, chapter.name .. " is too long for its page")
	for _, line in chapter.lines do assert(#line.text <= 125, line.name .. ": " .. #line.text) end
end
check("every chapter fits its page", #Guide == 10)

-- ---------------------------------------------------------------- Photo mode
local camera: any = { CFrame = roblox.CFrame.new(0, 10, 0), FieldOfView = 70 }
fake.world_ = { CurrentCamera = camera }
local shots, saved, done = 0, 0, 0
fake.services.CaptureService = { CaptureScreenshot = function(_, back) shots += 1 back("id") end, PromptSaveCapturesToGallery = function() saved += 1 end }
local Photo = load("src/client/Photo")
Photo.start(Vector3.new(0, 4, 0), function() done += 1 end)
check("photo mode starts where the camera was", Photo.isOn and Photo.isOn == true)
held.W, held.LeftShift = true, true
for _ = 1, 600 do Photo.update(1 / 60) end
check("the camera flies, but not away", camera.CFrame.Position.Z < -80 and (camera.CFrame.Position - Vector3.new(0, 4, 0)).Magnitude < 121, camera.CFrame.Position)
held = { Q = true }
for _ = 1, 600 do Photo.update(1 / 60) end
check("nor under the road", camera.CFrame.Position.Y >= 2.79, camera.CFrame.Position.Y)
Photo.key(Key.Return)
task.wait(2)
check("a picture is taken and offered to keep", shots == 1 and saved == 1)
Photo.key(Key.O)
check("and the drive goes on", not Photo.isOn and done == 1)

-- ---------------------------------------------------------------- Rumble
local motors = {}
fake.services.HapticService = { SetMotor = function(_, _, motor, value) motors[motor.Name] = value end }
local Rumble = load("src/client/Rumble")
Rumble.hit(1) Rumble.update(0.06, 0, 0, 30, 0)
check("nothing shakes at a keyboard", next(motors) == nil)
lastInput = roblox.Enum.UserInputType.Gamepad1
Rumble.hit(1) Rumble.update(0.06, 0, 0, 30, 0)
check("a pad feels a crash", motors.Large > 0.5)
for _ = 1, 60 do Rumble.update(0.06, 0, 0, 30, 0) end
check("which fades", motors.Large == 0)
Rumble.update(0.06, 1, 1, 30, 0) Rumble.stop()
check("and is still in the garage", motors.Large == 0 and motors.Small == 0)

-- ---------------------------------------------------------------- Picture quality
local Quality = load("src/client/Quality")
local changes = 0
Quality.onChange = function() changes += 1 end
Quality.set(Quality.FAST)
check("fast shows less", Quality.share < 0.5 and changes == 1, Quality.share)
Quality.set(Quality.BEST)
for _ = 1, 600 do Quality.update(1 / 15) end
check("best stays best, however slow", Quality.share == 1)
Quality.set(Quality.AUTO)
for _ = 1, 900 do Quality.update(1 / 20) end
check("automatic gives in on a slow device", Quality.share < 0.5, Quality.share)
print("all checks passed")

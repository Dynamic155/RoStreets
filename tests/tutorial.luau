-- The driving lesson, the book, photo mode, the picture quality and the rumble.
-- Run from the repo root: lune run tests/tutorial
local fake = require("./fake")
local load, roblox, task = fake.load, fake.roblox, fake.task
local Instance, Vector3, Key = roblox.Instance, roblox.Vector3, roblox.Enum.KeyCode

local function check(name, ok, value)
	print((if ok then "ok   " else "FAIL ") .. name, if value == nil then "" else value)
	assert(ok, name)
end
for _, name in { "Activated", "MouseEnter" } do pcall(roblox.implementProperty, "TextButton", name, function() return { Connect = function() end } end) end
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
local function run(seconds, speed, wake) for _ = 1, seconds * 60 do one:update(1 / 60, speed, s, wake or 0) end end
run(1.5, 0)
check("it begins with the gas", one.at == 1 and one.gui.Enabled and one.note.Text:find("W is the gas"))
run(5, 0)
check("and waits until one moves", one.at == 1)
run(1.6, 25)
check("then the brake", one.at == 2 and told[1] == "Set off", one.title.Text)
run(1.6, 5)
check("then a close pass", one.at == 3, one.title.Text)
s.misses += 1 run(1.6, 25)
check("then the slipstream", one.at == 4 and told[2] == "Close pass", one.title.Text)
run(3.8, 25, 0.8)
check("then a drift", one.at == 5 and told[3] == "Slipstream", one.title.Text)
s.sideways += 1 run(1.6, 25)
s.against += 3 run(1.6, 25)
check("then the combo", one.at == 7, one.title.Text)
s = score() run(1, 25)
check("a new run in between does not upset it", one.at == 7)
s.total = 2000 run(1.6, 25)
check("and last how to cash in", one.at == 8, one.title.Text)
run(9, 25)
check("then it is over, and the server knows", one.isOver and told[#told] == "First drive done" and #told == 4 and screens:FindFirstChild("FirstDrive") == nil)
run(1, 25)
check("for good", #told == 4)
one, s = lesson(), score()
run(8 * 62 + 10, 0)
check("whoever cannot do a trick gets on all the same", one.isOver and told[#told] == "First drive done" and #told == 1)
ui.TouchEnabled, ui.KeyboardEnabled = true, false
one = lesson() run(1.5, 0)
check("a phone is told of its own buttons", one.note.Text:find("Hold Gas") ~= nil)
one:finish("Skipped")
ui.TouchEnabled, ui.KeyboardEnabled = false, true

-- ---------------------------------------------------------------- The book
local Guide = load("src/shared/Scoring/Guide")
for _, chapter in Guide do
	assert(#chapter.lines <= 6, chapter.name .. " is too long for its page")
	for _, line in chapter.lines do assert(#line.text <= 125, line.name .. ": " .. #line.text) end
end
check("every chapter fits its page", #Guide == 9)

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
task.wait(0.5)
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

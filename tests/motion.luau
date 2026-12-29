-- How the screens move: everything ends where it belongs, a new movement takes over from the old one, and nobody waits.
-- Run from the repo root: lune run tests/motion
local fake = require("./fake")
local load, task, roblox = fake.load, fake.task, fake.roblox
local Instance, UDim2, Vector2 = roblox.Instance, roblox.UDim2, roblox.Vector2
local function check(name, ok, value) print((if ok then "ok   " else "FAIL ") .. name, if value == nil then "" else value) assert(ok, name) end

for _, name in { "Activated", "MouseEnter", "MouseLeave" } do roblox.implementProperty("TextButton", name, function() return { Connect = function() end } end) end
-- Tweens that take their time, and where the newest one on something wins, as in Roblox.
local newest, moved = {}, 0
fake.services.TweenService = { Create = function(_, target, info, goal)
	local id = target:GetAttribute("Id")
	if not id then id = #newest + 1 newest[id] = 0 target:SetAttribute("Id", id) end
	local isOver = false
	return { Play = function()
		moved += 1
		newest[id] += 1
		local mine = newest[id]
		task.delay(0.05, function() if newest[id] == mine then for k, v in goal do target[k] = v end end isOver = true end)
	end, Completed = { Wait = function() while not isOver do task.wait() end end } }
end }
local Lighting = Instance.new("Folder")
fake.services.Lighting = Lighting
local screens = Instance.new("Folder")
fake.services.Players = { LocalPlayer = { WaitForChild = function() return screens end } }
fake.services.UserInputService = { TouchEnabled = false, KeyboardEnabled = true }
local Style = load("src/client/Style")
Style.fit = function(_, target) local scale = Instance.new("UIScale") scale.Scale = 0.5 scale.Parent = target return scale end
local Motion, Swipe = load("src/client/Motion"), load("src/client/Swipe")

-- ---------------------------------------------------------------- Panels and rows
local gui = Instance.new("ScreenGui")
local root = Instance.new("Frame")
local function corner(ax, ay) local c = Style.corner(gui, ax, ay, 400, 300) c.Parent = root return c end
local on = { root = root, top = corner(0, 0), group = {} }
local left, right, low = corner(0, 0), corner(1, 1), corner(0.5, 1)
local function areHome() return on.top.Position == UDim2.fromScale(0, 0) and left.Position == UDim2.fromScale(0, 0) and right.Position == UDim2.fromScale(1, 1) and low.Position == UDim2.fromScale(0.5, 1) end
Motion.arrive(on)
check("panels start outside, on the side they hang on", left.Position.X.Offset == -200 and right.Position.X.Offset == 200 and low.Position.Y.Offset == 150)
task.wait(0.1)
check("and come home", areHome())
Motion.leave(on)
Motion.arrive(on)
task.wait(0.15)
check("also when they are called back halfway out", areHome())
local before = moved
Motion.leave(on, true)
task.wait(0.1)
check("the title stays while only the tab changes", on.top.Position == UDim2.fromScale(0, 0) and left.Position.X.Offset == -200 and moved == before + 3)
Motion.arrive(on, true)
task.wait(0.1)
local rows = {}
for i = 1, 20 do local press = Instance.new("Frame") press.Position, press.Size, press.Parent = UDim2.fromOffset(1, i * 50), UDim2.fromOffset(300, 44), root rows[i] = { press = press } end
Motion.deal(rows)
check("only the rows in sight are dealt", rows[1].press.Position.X.Offset < -300 and rows[20].press.Position.X.Offset == 1)
for _ = 1, 3 do Motion.deal(rows) Motion.click(rows[2].press) Motion.bolt(rows[3].press) end
task.wait(0.15)
local isStraight = true
for i, row in rows do isStraight = isStraight and row.press.Position == UDim2.fromOffset(1, i * 50) end
check("however often, every row ends in its place", isStraight)

-- ---------------------------------------------------------------- The dash through the dark
local camera = { push = 0 }
local at, wasBusy
local start = os.clock()
Swipe.run(function() at, wasBusy = os.clock() - start, Swipe.isBusy end, false, camera)
check("the room changes in the dark, after a third of a second", at > 0.3 and at < 0.5 and wasBusy, at)
check("whoever arrives can press things at once", not Swipe.isBusy and camera.push < 0)
local blur = Lighting:FindFirstChild("Dash")
local dark = screens:FindFirstChild("Swipe"):FindFirstChildOfClass("Frame")
check("while it is still clearing", blur.Enabled and dark.Visible)
task.wait(0.1)
local isSecond = false
Swipe.run(function() isSecond = true end, false, camera)
check("another one takes over from there", isSecond and not Swipe.isBusy)
task.wait(1.1)
check("and in the end the camera stands still and all is clear", camera.push == 0 and not blur.Enabled and not dark.Visible and not screens:FindFirstChild("Swipe").Enabled)

-- ---------------------------------------------------------------- The shutter
local shutter
for _, child in screens:FindFirstChild("Swipe"):GetChildren() do if child ~= dark then shutter = child end end
local isShut
Swipe.run(function() Swipe.tell("Laying the road") isShut = shutter.Visible and shutter.Position.Y.Scale > 1 task.wait(0.1) end)
check("the road is changed behind the shutter", isShut and not Swipe.isBusy and not shutter.Visible)
fake.quiet = true
Swipe.run(function() error("lost the road") end)
fake.quiet = nil
check("it goes up again even if something broke behind it", not Swipe.isBusy and not shutter.Visible)

-- ---------------------------------------------------------------- For whoever wants it still
Motion.isCalm = true
before = moved
Motion.arrive(on) Motion.deal(rows) Motion.click(rows[1].press) Motion.push({ rows[1].press }, 1) Motion.leave(on)
check("nothing slides with Menu movement off", moved == before and areHome())
start = os.clock()
Swipe.run(function() check("and the camera stays where it is", camera.push == 0) end, false, camera)
check("only a short blink", os.clock() - start < 0.25, os.clock() - start)
print("all checks passed")

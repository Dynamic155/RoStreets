-- The real driving screen, on a computer and on a phone: it goes away and comes back, and lets go of every button.
-- Run from the repo root: lune run tests/hud
local fake = require("./fake")
local load, task, roblox = fake.load, fake.task, fake.roblox
local Instance = roblox.Instance

local function check(name, ok, value)
	print((if ok then "ok   " else "FAIL ") .. name, value or "")
	assert(ok, name)
end

local pressed = {}
for _, name in { "Activated", "InputBegan" } do
	roblox.implementProperty("TextButton", name, function(self) return { Connect = function(_, fn) pressed[self] = pressed[self] or {} pressed[self][name] = fn end } end)
end
roblox.implementMethod("Frame", "GetPropertyChangedSignal", function() return { Connect = function() end } end)
fake.services.TweenService = { Create = function(_, target, _, goal) return { Play = function() for k, v in goal do target[k] = v end end } end }
load("src/client/Style").fit = function() end
local screens = Instance.new("Folder")
fake.services.Players = { LocalPlayer = { WaitForChild = function() return screens end } }

local input = {}
fake.services.UserInputService = input
for _, isPhone in { false, true } do
	input.TouchEnabled, input.KeyboardEnabled = isPhone, not isPhone
	local where = if isPhone then "on a phone" else "on a computer"
	local touch = { left = false, right = false, gas = false, brake = false, handbrake = false, nitro = false }
	local hud = load("src/client/Hud").new(touch, function() end, { { text = "Horn", run = function() end } })
	check("it is there " .. where, hud.gui.Enabled)
	if isPhone then
		local held = 0
		for button, on in pressed do
			if on.InputBegan then
				on.InputBegan({ UserInputType = roblox.Enum.UserInputType.Touch, Changed = { Connect = function() end } })
				held += 1
			end
		end
		check("six buttons can be held down", held == 6 and touch.handbrake and touch.gas, held)
	end
	hud:hide(true)
	local still = 0
	for _, isHeld in touch do still += if isHeld then 1 else 0 end
	check("it goes away and nothing stays pressed " .. where, not hud.gui.Enabled and still == 0, still)
	hud:hide(false)
	check("and comes back " .. where, hud.gui.Enabled)
	hud:say("Hello")
end
print("all checks passed")

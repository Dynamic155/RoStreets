-- The loading screen: it follows what the game reports, says so when it takes long, and leaves when all is done.
-- Run from the repo root: lune run tests/loading
local fake = require("./fake")
local load, roblox = fake.load, fake.roblox
local Instance = roblox.Instance
local function check(name, ok, value) print((if ok then "ok   " else "FAIL ") .. name, value or "") assert(ok, name) end

local said: { [string]: any } = {}
local screens = Instance.new("Folder")
local tick, isOver, hasLeft = nil, false, nil
fake.services.Players = { LocalPlayer = { GetAttribute = function(_, n) return said[n] end, SetAttribute = function(_, n, v) said[n] = v end, WaitForChild = function() return screens end } }
fake.services.RunService = { RenderStepped = { Connect = function(_, fn) tick = fn return { Disconnect = function() isOver = true end } end } }
local isRemoved = false
fake.services.ReplicatedFirst = { RemoveDefaultLoadingScreen = function() isRemoved = true end }
fake.services.TweenService = { Create = function() return { Completed = { Connect = function(_, fn) hasLeft = fn end }, Play = function() end } end }
roblox.implementMethod("ScreenGui", "GetPropertyChangedSignal", function() return { Connect = function() end } end)
load("src/first/Loading.client")
local gui = screens:FindFirstChild("Loading")
check("it covers everything from the start", gui ~= nil and isRemoved and gui.DisplayOrder == 1000)
local function text(part) for _, l in gui:GetDescendants() do if l:IsA("TextLabel") and l.Text:find(part) then return l.Text end end return nil end
local function frames(n) for _ = 1, n do if not isOver then tick(1 / 60) end end end
frames(120)
check("nothing reported yet, nothing claimed", text("^%d%%$") ~= nil and text("Opening the workshop") ~= nil, text("%d%%$"))
local Progress = load("src/client/Progress")
Progress.step("Laying the road", 0.1, 0.42, 0.5)
frames(90)
check("it follows the game", text("Laying the road") ~= nil and tonumber((text("%d%%$"):gsub("%%", ""))) >= 25, text("%d%%$"))
Progress.step("Bolting the car together", 0.1, 0.2)
check("and never goes back", said.Loading >= 0.26)
Progress.step("Almost", 0.9, 1, 1)
frames(300)
check("it stays until the game says so", not isOver and said.Loading == 0.99)
Progress.done()
frames(120)
check("then it leaves", isOver and hasLeft ~= nil and text("^100%%$") ~= nil)
hasLeft()
check("for good", screens:FindFirstChild("Loading") == nil)
print("all checks passed")

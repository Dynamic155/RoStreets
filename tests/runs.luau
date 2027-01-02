-- Plays runs from the first metre to the report, with the real screens and the real server code.
-- Run from the repo root: lune run tests/runs
local fake = require("./fake")
local load, task, roblox = fake.load, fake.task, fake.roblox
local Instance = roblox.Instance

local function check(name, ok, value)
	print((if ok then "ok   " else "FAIL ") .. name, value or "")
	assert(ok, name)
end

-- What Lune leaves out: events, tweens (they jump to the end) and remotes.
local pressed = {}
local function event(class, name)
	roblox.implementProperty(class, name, function(self) return { Connect = function(_, fn) pressed[self] = fn end } end)
end
event("TextButton", "Activated") event("TextButton", "MouseEnter") event("TextButton", "MouseLeave")
local tweens = 0
fake.services.TweenService = { Create = function(_, target, _, goal)
	return { Play = function() tweens += 1 for k, v in goal do target[k] = v end end, Completed = { Wait = function() task.wait() end } }
end }
load("src/client/Style").fit = function() end
local screens = Instance.new("Folder")
fake.services.UserInputService = { TouchEnabled = false, KeyboardEnabled = true }
local players = { LocalPlayer = { WaitForChild = function() return screens end } }
fake.services.Players = players

-- The server, with a store that fails now and then.
local stored, failing = {}, 0
fake.services.DataStoreService = { GetDataStore = function() return {
	GetAsync = function(_, key) if failing > 0 then failing -= 1 error("busy") end return stored[key] end,
	UpdateAsync = function(_, key, edit) if failing > 0 then failing -= 1 error("busy") end local new = edit(if type(stored[key]) == "table" then table.clone(stored[key]) else stored[key]) if new ~= nil then stored[key] = new end end,
} end }
local shared_ = { WaitForChild = nil, Shared = nil }
local storage = setmetatable({}, { __index = function(self, k)
	if k == "Shared" then return setmetatable({}, { __index = function(_, folder) return setmetatable({}, { __index = function(_, name) return { __path = `src/shared/{folder}/{name}` } end }) end }) end
	return nil
end })
local remotes = {}
rawset(storage, "WaitForChild", function(self, name) return if name == "Shared" then self.Shared else remotes[name] end)
fake.services.ReplicatedStorage = storage
local player = setmetatable({ UserId = 7, Name = "Test", Parent = players, attributes = {} }, { __index = { SetAttribute = function(self, k, v) self.attributes[k] = v end } })
local onBegin, clock = nil, 0
remotes.BeginRun = { FireServer = function() onBegin(player) end, OnServerEvent = { Connect = function(_, fn) onBegin = fn end } }
remotes.FinishRun = { InvokeServer = function(self, sent) task.wait() return self.OnServerInvoke(player, sent) end }
local Save = load("src/server/Save")
fake.newInstance = function(class) return if class == "RemoteEvent" then remotes.BeginRun elseif class == "RemoteFunction" then remotes.FinishRun else nil end
load("src/server/Runs").start()
fake.newInstance = nil
-- Runs here go faster than the clock; a player's would not.
local Score = load("src/shared/Scoring/Score")
local plausible = Score.isPlausible
Score.isPlausible = function(total, metres) return plausible(total, metres, 60) end

stored.Player_7 = { cash = 500, best = 10, parts = "kept" }
failing = 1
Save.load(player)
check("progress is read, after a failed try", player.attributes.cash == 500)

local restarts, circled, hidden, said = 0, false, false, nil
local Runs = load("src/client/Runs")
local runs = Runs.new({
	hud = { say = function(_, text) said = text end, hide = function(_, on) hidden = on end },
	camera = { hold = function() end, show = function(_, on) circled = on end }, restart = function() restarts += 1 end,
})
local vehicle = { slideAngle = 0, wheels = { { isGrounded = true }, { isGrounded = true }, { isGrounded = true }, { isGrounded = true } } }
local body = { x = 0, z = 0, h = 0, half = 2.24, width = 1.78, vx = 0, vz = 0 }
local car = { x = 2.4, z = 300, h = math.pi, half = 2.2, width = 1.8, vx = 0, vz = -15, state = "Drive" }
local traffic = { cars = { car }, isAgainst = function() return false end }
local function drive(seconds, speed)
	body.vz = speed
	for _ = 1, seconds * 60 do
		body.z += speed / 60
		car.z += car.vz / 60
		runs:update(1 / 60, body, vehicle, traffic, 1)
	end
end
drive(2, 0)
check("nothing starts while the car stands", runs.state == "Waiting" and runs.score.seconds == 0)
drive(20, 30)
check("it starts when the car sets off", runs.state == "Driving" and runs.score.metres > 590)
check("a near miss on the way counts", runs.score.misses == 1, runs.score.misses)
check("the score on screen follows", tonumber((runs.board.total.Text:gsub(",", ""))) > 500, runs.board.total.Text)
runs:wreck()
runs:wreck()
check("a wreck ends it and the camera circles", runs.state == "Over" and circled and hidden and runs:isLocked())
local total = runs.score.total
drive(1, 30)
check("nothing counts after that", runs.score.total == total)
task.wait(4.6)
check("the report shows the whole score", runs.board.sum.Text == load("src/client/Style").count(total) and runs.board.card.Visible, runs.board.sum.Text)
check("the server paid for it", player.attributes.cash == 500 + total // 10, player.attributes.cash)
check("and the report says so", runs.board.cash.Text == "+$" .. load("src/client/Style").count(total // 10) and runs.board.record.Text == "Best run yet" and runs.board.stamp.Visible, runs.board.cash.Text)
runs:again()
check("driving again gives a fresh car and score", restarts == 1 and runs.state == "Waiting" and runs.score.total == 0 and not circled and not hidden and not runs.board.card.Visible)
check("without paying twice", player.attributes.runs == 1)
drive(12, 40)
local before, second = player.attributes.cash, runs.score.total
runs:again()
check("a run cut short is paid too", player.attributes.cash == before + second // 10 and said ~= nil, said)
drive(3, 30)
runs:wreck()
runs:again() -- before the report
task.wait(2.2)
check("skipping the report pays once and shows none", player.attributes.runs == 3 and not runs.board.card.Visible, player.attributes.runs)
-- With an engine that is nearly done for.
do
	local mended = {}
	local card = load("src/client/EngineCard").new(function(isFree) table.insert(mended, isFree) return true end)
	local Key = roblox.Enum.KeyCode
	local isIll = true
	runs.holds = function(go)
		if isIll then card:ask({ cost = 300, canPay = false, isPoor = true, health = 0.2 }, go) end
		return isIll
	end
	drive(3, 30) runs:wreck()
	local score = runs.score
	runs:again()
	check("somebody with a broken engine is asked first", card.isOpen and runs.state == "Over" and runs.score == score)
	card:key(Key.B)
	check("and may think again", not card.isOpen and runs.state == "Over" and runs.score == score)
	runs:again() card:key(Key.E)
	check("or drive all the same", not card.isOpen and runs.state == "Waiting" and runs.score ~= score and #mended == 0)
	drive(3, 30) runs:wreck() runs:again() card:key(Key.F) task.wait(1.5)
	check("without money the free one is what F does", #mended == 1 and mended[1] == true and runs.state == "Waiting" and not card.isOpen)
	runs.holds = function() return false end
	task.wait(2.2)
end
local inGarage = false
runs.garage = function() inGarage = true end
drive(3, 30)
local kept = player.attributes.cash
runs:leave()
check("back to the garage pays as well and starts nothing", inGarage and runs.state == "Waiting" and player.attributes.cash > kept)
-- ---------------------------------------------------------------- Other kinds of runs
do
	local function wait(seconds) local begun = os.clock() while os.clock() - begun < seconds do task.wait() end end
	if runs.state ~= "Waiting" then runs:close() end
	local best, farthest = player.attributes.best, player.attributes.farthest
	runs.kind = "Clock"
	drive(5, 60)
	runs.score:bonus("Checkpoint", 250)
	runs:wreck()
	check("against the clock a wreck only costs time", runs.state == "Over" and not runs.isWreck and not runs.isOffering)
	wait(2.7)
	check("and it goes on", runs.state == "Driving")
	runs:over("Out of time")
	check("until the time is up", runs.state == "Over" and runs.isEnded)
	wait(4)
	check("then there is a report, with its bonus", runs.isReported and runs.board.title.Text == "Out of time" and runs.board.rows[7].value.Text == "250")
	check("and a record of its own", player.attributes.clock > 290 and player.attributes.best == best and player.attributes.farthest == farthest, player.attributes.clock)
	runs:again()
	runs.kind = "Chase"
	drive(3, 60)
	runs.escapes = 1
	runs:over("Busted")
	wait(4)
	check("so has the police chase", player.attributes.chase > 2.5 and player.attributes.best == best, player.attributes.chase)
	runs:again()
	runs.kind = "Endless"
	check("and everything is as before after it", not runs.isEnded and runs.escapes == 0 and runs.state == "Waiting")
end
runs.finish.InvokeServer = function() error("gone") end
drive(3, 30)
fake.quiet = true
runs:again()
fake.quiet = nil
check("a lost connection does not get in the way", runs.state == "Waiting")
check("cheating is not paid", remotes.FinishRun.OnServerInvoke(player, { total = 1e9, metres = 10 }) == nil and remotes.FinishRun.OnServerInvoke(player, "x") == nil)
Save.leave(player)
check("progress is written, and what others stored there stays", stored.Player_7.cash == player.attributes.cash and stored.Player_7.parts == "kept")
-- A read that keeps failing must never lead to a write.
fake.quiet = true
failing = 99
stored.Player_8 = { cash = 9000 }
local other = setmetatable({ UserId = 8, Name = "Other", Parent = players, attributes = {} }, getmetatable(player))
Save.load(other)
failing = 0
Save.change(other, function(r) r.cash += 5 end)
Save.leave(other)
check("nobody's cash is overwritten after a failed read", stored.Player_8.cash == 9000)
print("all checks passed")

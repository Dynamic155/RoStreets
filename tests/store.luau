-- Robux: who owns what, purchases that must never be lost or handed out twice, plates, and second chances.
-- Run from the repo root: lune run tests/store
local fake = require("./fake")
local load, task, roblox = fake.load, fake.task, fake.roblox
local Instance = roblox.Instance

local function check(name, ok, value)
	print((if ok then "ok   " else "FAIL ") .. name, value or "")
	assert(ok, name)
end

local pressed = {}
for _, name in { "Activated", "MouseEnter", "MouseLeave" } do
	roblox.implementProperty("TextButton", name, function(self) return { Connect = function(_, fn) if name == "Activated" then pressed[self] = fn end end } end)
end
fake.services.TweenService = { Create = function(_, target, _, goal)
	return { Play = function() for k, v in goal do target[k] = v end end, Completed = { Wait = function() task.wait() end } }
end }
load("src/client/Style").fit = function() end
local screens = Instance.new("Folder")
fake.services.UserInputService = { TouchEnabled = false, KeyboardEnabled = true }
local here = {}
local players = { LocalPlayer = { UserId = 7, WaitForChild = function() return screens end }, GetPlayerByUserId = function(_, id) return here[id] end }
fake.services.Players = players
fake.services.RunService = { IsStudio = function() return false end }

local stored, failing = {}, 0
fake.services.DataStoreService = { GetDataStore = function() return {
	GetAsync = function(_, key) if failing > 0 then failing -= 1 error("busy") end return stored[key] end,
	UpdateAsync = function(_, key, edit) if failing > 0 then failing -= 1 error("busy") end local new = edit(if type(stored[key]) == "table" then table.clone(stored[key]) else stored[key]) if new ~= nil then stored[key] = new end end,
} end }
local remotes, told = {}, 0
local storage = setmetatable({}, { __index = function(self, k)
	if k == "Shared" then return setmetatable({}, { __index = function(_, folder) return setmetatable({}, { __index = function(_, name) return { __path = `src/shared/{folder}/{name}` } end }) end }) end
	return nil
end })
rawset(storage, "WaitForChild", function(self, name) return if name == "Shared" then self.Shared else remotes[name] end)
rawset(storage, "FindFirstChild", function(_, name) return remotes[name] end)
fake.services.ReplicatedStorage = storage
local begins = {}
remotes.BeginRun = { FireServer = function(self) for _, fn in begins do fn(here[7]) end end, OnServerEvent = { Connect = function(_, fn) table.insert(begins, fn) end } }
remotes.StockChanged = { FireClient = function() told += 1 end }
remotes.FinishRun = { InvokeServer = function(self, sent) task.wait() return self.OnServerInvoke(here[7], sent) end }
local owns, onPass, down = {}, nil, 0
local market = {
	UserOwnsGamePassAsync = function(_, user, id) task.wait() if down > 0 then down -= 1 error("down") end return owns[user .. "/" .. id] == true end,
	PromptGamePassPurchaseFinished = { Connect = function(_, fn) onPass = fn end },
}
fake.services.MarketplaceService = market
fake.services.TextService = { FilterStringAsync = function(_, text) return { GetNonChatStringForBroadcastAsync = function() return if text:find("BAD") then "###" else text end } end }

local Offers = load("src/shared/Garage/Offers")
for i, key in Offers.order do Offers.find(key).id = 100 + i end
local Save, Store, Catalog = load("src/server/Save"), load("src/server/Store"), load("src/shared/Garage/Catalog")
local Score = load("src/shared/Scoring/Score")
Score.isPlausible = function() return true end
local runsRemote, storeRemote = remotes.FinishRun, {}
fake.newInstance = function(class) return if class == "RemoteEvent" then remotes.BeginRun elseif class == "RemoteFunction" then runsRemote else nil end
load("src/server/Runs").start()
fake.newInstance = function(class) return if class == "RemoteFunction" then storeRemote else nil end
Store.start()
fake.newInstance = nil
local function join(id)
	local p = setmetatable({ UserId = id, Name = "P" .. id, Parent = players, attributes = {} }, { __index = { SetAttribute = function(self, k, v) self.attributes[k] = v end } })
	here[id] = p
	Save.load(p)
	return p
end
local function leave(p) Store.leave(p) Save.leave(p) here[p.UserId] = nil end

-- ---------------------------------------------------------------- What fits on a plate
check("plates take letters, digits, spaces and dashes", Offers.plate("  drift-1!  ") == "DRIFT-1" and Offers.plate("way too long for it") == "WAY TOO" and Offers.plate("é*!") == nil and Offers.plate("- -") == nil and Offers.plate(5) == nil and Offers.plate("") == nil, Offers.plate("way too long for it"))
check("everybody has one", #Offers.plateFor(2026671852) == 7 and #Offers.plateFor(1) == 7, Offers.plateFor(2026671852))
check("passes multiply what a run pays", Offers.pay({}) == 1 and Offers.pay({ cash = true }) == 2 and math.abs(Offers.pay({ cash = true, vip = true }) - 2.4) < 1e-9)

-- ---------------------------------------------------------------- Passes
local vip, plate = Offers.passes.vip.id, Offers.passes.plate.id
owns["7/" .. vip] = true
down = 1
local garage = Catalog.new()
garage.passes.vip = true
assert(Catalog.fit(garage, "wheels", "wheels.crown"))
stored.Player_7 = { cash = 100, garage = { parts = garage.parts, paint = garage.paint, owned = {} }, plate = "BADWORD" }
local p = join(7)
local r = Save.get(p)
check("a pass is asked for on joining, also when Roblox stutters", r.garage.passes.vip == true and not r.garage.passes.cash)
check("what comes with it stays on the car", r.garage.parts.wheels == "wheels.crown")
check("a plate that is no longer allowed comes off", r.plate == "")
Save.change(p, function() end)
leave(p)
check("passes are not saved", stored.Player_7.garage.passes == nil and stored.Player_7.garage.parts.wheels == "wheels.crown")
owns["7/" .. vip] = nil
p = join(7) r = Save.get(p)
check("without the pass its parts come off", r.garage.parts.wheels == "wheels.stock" and not Catalog.fit(r.garage, "wheels", "wheels.crown"))
check("no amount of cash buys them", not Catalog.buy(r.garage, 1e9, "wheels.crown"))
onPass(p, vip, false)
check("closing the window gives nothing", not Save.get(p).garage.passes.vip)
onPass(p, vip, true)
check("buying it works at once, before Roblox admits it", Save.get(p).garage.passes.vip == true and told > 0)
onPass(p, 999, true)

-- ---------------------------------------------------------------- Purchases
local G, L = roblox.Enum.ProductPurchaseDecision.PurchaseGranted, roblox.Enum.ProductPurchaseDecision.NotProcessedYet
local function receipt(id, key, who) return { PurchaseId = id, ProductId = Offers.products[key].id, PlayerId = who or 7 } end
local before = Save.get(p).cash
check("cash arrives and is saved before Roblox hears about it", Store.receive(receipt("a", "small")) == G and Save.get(p).cash == before + 5000 and stored.Player_7.cash == before + 5000)
check("the same receipt never pays twice", Store.receive(receipt("a", "small")) == G and Save.get(p).cash == before + 5000)
fake.quiet = true
failing = 99
local first = Store.receive(receipt("b", "medium"))
check("if it cannot be saved, Roblox is asked to try again", first == L and Save.get(p).cash == before + 25000)
failing = 0
check("and the next try confirms it without paying again", Store.receive(receipt("b", "medium")) == G and Save.get(p).cash == before + 25000 and stored.Player_7.cash == before + 25000)
fake.quiet = nil
leave(p)
check("somebody who has left gets it next time", Store.receive(receipt("c", "large")) == L)
p = join(7)
check("which is when they come back", Store.receive(receipt("c", "large")) == G and Save.get(p).cash == before + 85000)
check("receipts are remembered between visits", Store.receive(receipt("a", "small")) == G and Save.get(p).cash == before + 85000)
check("unknown products are left alone", Store.receive({ PurchaseId = "x", ProductId = 5, PlayerId = 7 }) == L)
failing = 99
fake.quiet = true
stored.Player_9 = { cash = 9000 }
local other = join(9)
failing = 0
check("nothing is handed out while the save could not be read", Store.receive(receipt("d", "small", 9)) == L and Save.get(other).cash ~= 14000)
fake.quiet = nil

-- ---------------------------------------------------------------- Two servers
leave(p)
check("whoever leaves takes the name of the server off", stored.Player_7.lock == nil and stored.Player_7.cash == before + 85000)
stored.Player_7.lock = { by = "elsewhere", at = os.time() }
task.delay(1, function() stored.Player_7 = table.clone(stored.Player_7) stored.Player_7.cash += 1 stored.Player_7.lock = nil end)
p = join(7)
check("a player still being saved elsewhere is waited for", Save.get(p).cash == before + 85001 and stored.Player_7.lock.by == "here")
Save.change(p, function(record) record.cash -= 1 end)
Save.keep(p)
stored.Player_7.lock = { by = "elsewhere", at = os.time() }
Save.change(p, function(record) record.cash = 5 end)
fake.quiet = true
check("once another server has them, this one keeps its hands off", not Save.keep(p) and stored.Player_7.cash == before + 85000)
fake.quiet = nil
leave(p)
check("also when they leave", stored.Player_7.cash == before + 85000 and stored.Player_7.lock.by == "elsewhere")
stored.Player_7.lock.at -= 1000
p = join(7)
check("a server that is long gone holds nobody up", Save.get(p).cash == before + 85000 and stored.Player_7.lock.by == "here")

-- ---------------------------------------------------------------- Plates
local function ask(...) task.wait(0.45) return storeRemote.OnServerInvoke(p, ...) end
check("no plate without the pass", ask("plate", "HELLO") == false)
owns["7/" .. plate] = true
Store.refresh(p)
check("with it, one that Roblox allows", ask("plate", "hello 1") == "HELLO 1" and Save.get(p).plate == "HELLO 1")
check("and not one that it does not", ask("plate", "badly") == false and Save.get(p).plate == "HELLO 1")
check("nothing on it brings the old one back", ask("plate", "") == "" and Save.get(p).plate == "")
for _, bad in { { "steal" }, { 5 }, { "plate", {} } } do ask(bad[1], bad[2]) end

-- ---------------------------------------------------------------- Second chances
local sold, bought = true, 0
local restarts, hidden = 0, false
local runs = load("src/client/Runs").new({
	hud = { say = function() end, hide = function(_, on) hidden = on end }, camera = { show = function() end }, restart = function() restarts += 1 end,
	chance = {
		left = function() return Save.get(p).chances end,
		price = function() return if sold then 25 else nil end,
		buy = function() bought += 1 task.wait(0.1) task.spawn(Store.receive, receipt("chance" .. bought, "chance")) return true end,
		use = function() return ask("chance") == true end,
	},
})
local vehicle = { slideAngle = 0, wake = 0, wheels = { { isGrounded = true }, { isGrounded = true }, { isGrounded = true }, { isGrounded = true } } }
local body = { x = 0, z = 0, h = 0, half = 2.24, width = 1.78, vx = 0, vz = 0 }
local function drive(seconds)
	body.vz = 45
	for _ = 1, seconds * 60 do body.z += 45 / 60 runs:update(1 / 60, body, vehicle, nil, 1) end
end
drive(1) runs:wreck() task.wait(2)
check("a short run is not worth saving", not runs.isOffering and runs.board.card.Visible)
runs:again()
drive(40) runs:wreck() task.wait(2)
local total = runs.score.total
check("a long one is", runs.isOffering and runs.card.gui.Enabled and not runs.board.card.Visible and runs.card.carry.Text:find("25") ~= nil, runs.card.carry.Text)
local paidRuns = Save.get(p).runs
runs:carryOn()
check("bought, the same run goes on", runs.state == "Driving" and runs.score.total == total and restarts == 2 and not hidden and not runs.card.gui.Enabled and Save.get(p).chances == 0 and bought == 1)
check("and has not been paid out yet", Save.get(p).runs == paidRuns)
drive(10)
check("points are added to those before", runs.score.total > total)
runs:wreck() task.wait(2)
check("once a run", not runs.isOffering and runs.board.card.Visible)
task.wait(3)
check("then all of it is paid", Save.get(p).runs == paidRuns + 1)
Save.change(p, function(record) record.chances = 2 end)
check("the server allows one a run as well", ask("chance") == false and Save.get(p).chances == 2)
runs:again()
drive(40) runs:wreck() task.wait(2)
check("one that is left over is used first", runs.card.carry.Text:find("2 left") ~= nil)
runs:decline()
task.wait(0.2)
check("or kept for later", runs.board.card.Visible and Save.get(p).chances == 2 and bought == 1)
runs:again()
sold = false
Save.change(p, function(record) record.chances = 0 end)
drive(40) runs:wreck() task.wait(2)
check("nobody is asked while it is not on sale", not runs.isOffering and runs.board.card.Visible)
runs:again()

-- ---------------------------------------------------------------- What a run pays
owns["7/" .. Offers.passes.cash.id] = true
Store.refresh(p)
remotes.BeginRun:FireServer()
local answer = remotes.FinishRun.OnServerInvoke(p, { total = 10000, metres = 100 })
check("2x Cash and VIP pay more", Save.get(p).garage.passes.cash and answer.more == (if Save.get(p).garage.passes.vip then 2.4 else 2) and answer.earned == math.floor(1000 * answer.more + 0.001), answer.earned)
print("all checks passed")

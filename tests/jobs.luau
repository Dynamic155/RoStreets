-- Deliveries: what they pay, what they cost the load, and that nobody is paid for one that was not driven. With the real
-- server code, the real tape on the screen and a stand-in for the trailer. Run from the repo root: lune run tests/jobs
local fake = require("./fake")
local load, task, roblox = fake.load, fake.task, fake.roblox
local Instance = roblox.Instance

local function check(name, ok, value)
	print((if ok then "ok   " else "FAIL ") .. name, value or "")
	assert(ok, name)
end
local tapped
roblox.implementProperty("TextButton", "Activated", function() return { Connect = function(_, fn) tapped = fn end } end)
load("src/client/Style").fit = function() end
local screens = Instance.new("Folder")
fake.services.UserInputService = { TouchEnabled = true, KeyboardEnabled = false }
fake.services.Players = { LocalPlayer = { WaitForChild = function() return screens end } }

local Jobs, Trailers = load("src/shared/Scoring/Jobs"), load("src/shared/Garage/Trailers")
local boat, tank = Trailers.find("trailer.boat"), Trailers.find("semi.tank")

-- ---------------------------------------------------------------- The sums
local low, high = math.huge, 0
for i = 0, 1000 do
	local m = Jobs.metres(function() return i / 1000 end)
	low, high = math.min(low, m), math.max(high, m)
	assert(m % Jobs.STEP == 0)
end
check("from two to six kilometres", low == Jobs.NEAR and high == Jobs.FAR)
check("all of it pays all of it", Jobs.pay(boat, 4000, 1) == Jobs.worth(boat, 4000) and Jobs.worth(boat, 4000) == 1320, Jobs.worth(boat, 4000))
check("splinters pay a quarter", Jobs.pay(boat, 4000, 0) == 330 and Jobs.pay(boat, 4000, 7) == 1320)
check("heavier is worth more", Jobs.worth(tank, 4000) > Jobs.worth(boat, 4000) and Jobs.bonus(tank) > Jobs.bonus(boat) and Jobs.bonus(boat) > 1 and Jobs.bonus(nil) == 1, Jobs.bonus(tank))
local job = Jobs.new(100)
local seconds = 0
while not job:step(1 / 60, 25, 2, 0, 0.4) do seconds += 1 / 60 end
check("it is there when it has been driven", math.abs(seconds - 4) < 0.1 and job.good == 1, seconds)
job = Jobs.new(1e6)
for _ = 1, 600 do job:step(1 / 60, 25, 8, 0, 0) end
check("ten seconds of hard bends cost a little", job.good < 0.7 and job.good > 0.5 or job.good < 0.99 and job.good > 0.5, job.good)
local before = job.good
job:step(1 / 60, 25, 0, 0, 5)
job:step(1 / 60, 25, 0, 0, 5)
check("a kerb counts once", before - job.good > 0.02 and before - job.good < 0.06, before - job.good)
before = job.good
job:knock(1)
check("a crash costs a lot", before - job.good > 0.2, before - job.good)
for _ = 1, 20 do job:knock(1) end
check("but never more than there is", job.good == 0)

-- ---------------------------------------------------------------- The server
local record = { cash = 100, earned = 0, deliveries = 0, garage = { parts = { trailer = "" }, passes = {} } }
fake.preset("src/server/Save", { get = function() return record end, change = function(_, edit) edit(record) end })
local remote: any = {}
fake.newInstance = function(class) return if class == "RemoteFunction" then remote else nil end
fake.services.ReplicatedStorage = { Shared = fake.node("src/shared"), WaitForChild = function(_, name) return if name == "Shared" then fake.node("src/shared") else { InvokeServer = function(_, ...) task.wait() return remote.OnServerInvoke("me", ...) end } end }
local Server = load("src/server/Jobs")
Server.start()
fake.newInstance = nil
local function call(...) return remote.OnServerInvoke("me", ...) end
check("nothing without a trailer", call("offer") == nil and call("take") == nil and call("done", 1) == nil)
record.garage.parts.trailer = "trailer.boat"
local offer = call("offer")
check("an offer with one", offer and offer.metres >= Jobs.NEAR and offer.worth == Jobs.worth(boat, offer.metres), offer and offer.worth)
check("not paid before it is taken", call("done", 1) == nil and record.cash == 100)
Server.leave("me")
offer = call("offer")
check("taken once", call("take") == true and call("take") == nil)
check("nobody is there at once", call("done", 1) == nil and record.cash == 100)
check("nonsense does nothing", call("nope") == nil and call(5) == nil and call("done", "x") == nil)
-- From here on the road is short.
Jobs.FASTEST = 1e9
Server.leave("me")
offer = call("offer") call("take")
local paid = call("done", 0.5)
check("half a boat", paid and paid.earned == Jobs.pay(boat, offer.metres, 0.5) and record.cash == 100 + paid.earned and record.earned == paid.earned, paid and paid.earned)
check("paid once", call("done", 1) == nil)
Server.leave("me")
record.garage.passes.cash = true
offer = call("offer") call("take")
check("the pass doubles it", call("done", 1).earned == 2 * offer.worth)
Server.leave("me")
offer = call("offer") call("take")
record.garage.parts.trailer = "trailer.utility"
check("with another trailer it is another job", call("done", 1) == nil)
check("nan is no answer", (function() record.garage.parts.trailer = "trailer.boat" Server.leave("me") call("offer") call("take") return call("done", 0 / 0) == nil end)())
Server.leave("me")

-- ---------------------------------------------------------------- The screen
local said, cash = {}, nil
local Deliveries = load("src/client/Deliveries")
local jobs = Deliveries.new({ hud = { say = function(_, text) table.insert(said, text) end }, onPaid = function(c) cash = c end })
local trailer = { towing = { along = 25, side = 0, slide = 0, jolt = 0 }, spec = boat }
local function go(seconds_, isDriving, each) for _ = 1, seconds_ * 20 do jobs:update(1 / 20, trailer, isDriving ~= false) if each then each() end task.wait() end end
go(3)
check("they wait until one is under way", not jobs.gui.Enabled and jobs.state == "Idle")
go(4)
check("then somebody asks", jobs.gui.Enabled and jobs.state == "Offered" and jobs.title.Text:find("boat") ~= nil, jobs.title.Text .. " / " .. jobs.note.Text)
go(1, false)
check("not while one does something else", not jobs.gui.Enabled)
go(1)
tapped()
go(1)
check("a tap takes it", jobs.state == "Driving" and jobs.title.Text:find("to go") ~= nil, jobs.title.Text .. " / " .. jobs.note.Text)
jobs:knock(0.5)
go(1)
check("a knock shows", jobs.note.Text:find("87%%") ~= nil and jobs.fill.Size.X.Scale < 0.9, jobs.note.Text)
local was = record.cash
for _ = 1, 400 do if jobs.state ~= "Driving" then break end go(1) end
go(0.5)
check("delivered and paid", record.cash > was and cash == record.cash and said[#said]:find("Delivered somebody's boat, 87%% of it") ~= nil, said[#said])
go(20)
check("and the next one asks", jobs.state == "Offered")
jobs:take()
go(1)
jobs:drop("The load is done for as well")
check("a wreck ends it", jobs.state == "Idle" and not jobs.gui.Enabled and said[#said]:find("done for") ~= nil)
trailer.towing, trailer.spec = nil, nil
go(20)
check("without a trailer nobody asks", jobs.state == "Idle" and not jobs.gui.Enabled)
print("all checks passed")

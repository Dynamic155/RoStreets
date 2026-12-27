-- Rooms on the server: codes, quick join, what the host may do, races, goals, passengers, and other servers.
-- Run from the repo root: lune run tests/rooms
local process = require("@lune/process")
local fake, line = require("./fake"), require("./line")
local load, task, roblox = fake.load, fake.task, fake.roblox
local function check(name, ok, value) print((if ok then "ok   " else "FAIL ") .. name, if value == nil then "" else value) if not ok then process.exit(1) end end

local players = {}
fake.services.Players = players
fake.newInstance = line.instance
fake.world_ = { GetServerTimeNow = function() return line.now() end }
local shared = fake.node("src/shared")
fake.services.ReplicatedStorage = { Shared = shared, WaitForChild = function() return shared end }
-- One memory for every server.
local memory = {}
local function map(name)
	memory[name] = memory[name] or {}
	return {
		SetAsync = function(_, key, value, _, order) memory[name][key] = { key = key, value = value, order = order or 0 } end,
		GetAsync = function(_, key) return if memory[name][key] then memory[name][key].value else nil end,
		RemoveAsync = function(_, key) memory[name][key] = nil end,
		GetRangeAsync = function(_, _, most) local list = {} for _, item in memory[name] do table.insert(list, item) end table.sort(list, function(a, b) return a.order < b.order end) return { table.unpack(list, 1, most) } end,
	}
end
fake.services.MemoryStoreService = { GetHashMap = function(_, name) return map(name) end, GetSortedMap = function(_, name) return map(name) end }
local teleports = {}
fake.services.TeleportService = { TeleportAsync = function(_, _, who, options) table.insert(teleports, { who = who[1], job = options.ServerInstanceId, data = options.data }) end }
local instance = fake.newInstance
fake.newInstance = function(class) return if class == "TeleportOptions" then { SetTeleportData = function(self, data) self.data = data end } else instance(class) end

local Catalog, Rules, Wire = load("src/shared/Garage/Catalog"), load("src/shared/Net/Rules"), load("src/shared/Net/Wire")
local records, kept = {}, 0
fake.preset("src/server/Save", { get = function(p) return records[p] end, change = function(p, edit) if records[p] then edit(records[p]) end end, keep = function() kept += 1 return true end })
local Rooms = load("src/server/Rooms")
Rooms.start()

local function join(id, name)
	local p = line.join(players, id, name)
	local garage = Catalog.new("coupe")
	records[p] = { cash = 0, earned = 0, wins = 0, car = "coupe", garage = garage, plate = "" }
	local c = { player = p, room = nil, said = {}, claims = {}, heard = 0, scores = nil }
	c.ask_, c.event, c.packet = line.stub(p, "Room"), line.stub(p, "RoomEvent"), line.stub(p, "RoomPacket")
	c.event.OnClientEvent:Connect(function(what, ...)
		if what == "room" then c.room = ... c.rooms = (c.rooms or 0) + 1 elseif what == "say" then table.insert(c.said, (...)) elseif what == "claim" then table.insert(c.claims, { ... }) elseif what == "tally" then c.scores = ... elseif what == "bonus" then c.bonus = ... elseif what == "ride" then c.ride = ... end
	end)
	c.packet.OnClientEvent:Connect(function(b) c.heard += 1 c.from = Wire.from(b) c.last = b end)
	function c.ask(...) local answer, problem = c.ask_:InvokeServer(...) task.wait(0.06) return answer, problem end
	return c
end
local function drive(c, z, score, metres, x, isOut)
	c.packet:FireServer(Wire.car({ time = line.now(), serial = 999, x = x or 0, y = 0, z = z, turn = { x = 0, y = 0, z = 0, w = 1 }, vx = 0, vy = 0, vz = 30, yaw = 0, steer = 0, throttle = 1, brake = 0, rpm = 4000, gear = 3, springs = { 0.2, 0.2, 0.2, 0.2 }, doors = {}, out = isOut == true, score = score or 0, metres = metres or 0 }))
end

-- ---------------------------------------------------------------- Codes and hosts
local a, b, c = join(1, "Ann"), join(2, "Ben"), join(3, "Cas")
check("nobody starts in a room", a.room == nil and a.ask("drive") == false)
check("somebody hosts one", a.ask("create") == true and a.room.host == a.room.me and #a.room.members == 1)
local code = a.room.code
check("with a code to read out", Rules.code(code) == code and not code:find("[AEIOUY]"), code)
check("a wrong code finds nothing", b.ask("join", "ZZZZZ") == false and b.ask("join", "zz") == false and b.ask("join", 5) == false)
check("the right one does, however it is typed", b.ask("join", ` {code:lower():sub(1, 2)} {code:lower():sub(3)}`) == true and b.room.code == code and #a.room.members == 2)
check("everyone is told of everyone", a.room.members[2].name == "Ben" and b.room.members[1].look.car == "coupe" and a.said[1] == "Ben has joined")
check("only the host decides", b.ask("set", "contact", false) == false and a.ask("set", "contact", false) == true and b.room.settings.contact == false)
check("and only what there is", a.ask("set", "density", 50) == false and a.ask("set", "seed", 1) == false and a.ask("set", nil, nil) == false)
c.ask("join", code)
check("the host can send somebody off", a.ask("kick", c.room.me) == true and c.room == nil and c.ask("join", code) == false)

-- ---------------------------------------------------------------- On the road
check("nobody goes before the host does", a.ask("drive") == false and b.ask("start") == false and b.ask("home") == false)
check("who takes everybody along", a.ask("start") == true and a.room.isOn and b.room.isOn and b.room.round == 1 and a.ask("start") == false)
check("one drives off, the other after them", a.ask("drive").hasOthers == false)
a.event:FireServer("place", { frame = { x = 1, y = 0, z = 700, heading = 0 }, profile = "City", plan = { seed = 1, index = 3, axis = 0, left = 2, last = "Road" }, isSide = false })
drive(a, 710)
task.wait(0.1)
local way = b.ask("drive")
check("and is told where that is", way.hasOthers and way.place.frame.z == 700 and way.z == 710)
a.event:FireServer("place", { frame = { x = 0 / 0 }, profile = "Moon" })
a.event:FireServer("place", "nowhere")
task.wait(0.1)
check("nonsense is not passed on", b.ask("where", a.room.me).place.frame.z == 700)
b.heard = 0
drive(a, 720)
drive(b, 700)
task.wait(0.1)
check("what one does the other hears, with the right name on it", b.heard == 1 and b.from == a.room.me)
drive(b, 5000)
task.wait(0.1)
a.heard, b.heard = 0, 0
for _ = 1, 12 do drive(a, 720) end
task.wait(0.1)
check("from far away only now and then", b.heard == 2, b.heard)
b.heard = 0
for _ = 1, 400 do drive(a, 720) end
task.wait(0.1)
check("a flood is stopped at the server", b.heard < 30, b.heard)
a.packet:FireServer(buffer.create(5)) a.packet:FireServer("x") a.packet:FireServer(nil)
a.event:FireServer("dent", 1, 2, 0 / 0) a.event:FireServer("claim", "x") a.event:FireServer("nothing") a.event:FireServer(5)
b.event:FireServer("claim", 77, false) a.event:FireServer("claim", 77, false)
task.wait(0.15)
check("claims arrive everywhere in one order", #a.claims == 2 and a.claims[1][2] == b.claims[1][2] and a.claims[2][2] == b.claims[2][2])
check("no moving house while somebody drives", a.ask("set", "left", false) == false and a.ask("set", "density", 2) == true)

-- ---------------------------------------------------------------- Riding along
check("a seat for a friend", b.ask("ride", a.room.me) == true and a.room.members[2].rides == a.room.me)
task.wait(1)
Rooms.share(a.player, 1000, 2)
task.wait(0.1)
check("who gets half, for as long as they were there", b.ride and b.ride > 150 and b.ride <= 500 and records[b.player].cash == b.ride, b.ride)
c = join(4, "Dee") c.ask("join", code)
check("a coupe has one seat", c.ask("ride", a.room.me) == false)
records[a.player].car = "truck"
check("a pickup has two", c.ask("ride", a.room.me) == true)
a.ask("park")
check("when the driver goes in, everyone is out", a.room.members[2].rides == nil and a.room.members[3].rides == nil)
c.ask("ride", a.room.me) a.ask("drive")
c.ask("ride", a.room.me)
records[c.player].cash = 0
task.wait(1)
check("the host takes everybody home", b.ask("home") == false and a.ask("home") == true and not c.room.isOn and not c.room.members[1].isDriving and c.room.members[3].rides == nil)
Rooms.share(a.player, 1000, 2)
task.wait(0.1)
check("and whoever rode along is still paid", records[c.player].cash > 100, records[c.player].cash)
check("a seat can be asked for before setting off", c.ask("ride", a.room.me) == true and a.room.members[3].wants == a.room.me and b.ask("ride", c.room.me) == false)
a.ask("start")
check("and is taken when they do", c.room.members[3].rides == a.room.me)
c.ask("ride") a.ask("home")

-- ---------------------------------------------------------------- Team
check("a team", a.ask("set", "mode", "Team") == true)
a.ask("start") a.ask("drive") b.ask("drive")
local goal = Rules.goal(0, 2)
local total = { a = 0, b = 0 }
local before = records[a.player].cash
drive(a, 0, 1e9)
task.wait(0.7)
check("nobody scores faster than one can", a.room.total == 0 and a.scores[1][3] < 3000, a.scores[1][3])
local start = os.clock()
while a.room.level == 0 and os.clock() - start < 25 do
	total.a += 700 total.b += 700
	drive(a, 0, total.a) drive(b, 0, total.b)
	task.wait(0.1)
end
task.wait(0.1)
check("points of all are added up, and the goal pays everyone", a.room.level == 1 and a.bonus == Rules.bonus(0) and b.bonus == Rules.bonus(0) and records[a.player].cash == before + a.bonus and Rules.goal(1, 2) > goal, total.a + total.b)
a.ask("home")

-- ---------------------------------------------------------------- Race
check("a race", a.ask("set", "mode", "Race") == true and a.ask("set", "distance", 2000) == true and a.ask("drive") == false and b.ask("start") == false)
c.ask("leave")
local seed = a.room.seed
check("the host starts it, on a new road", a.ask("start") == true and a.room.phase == "Loading" and a.room.seed ~= seed and b.room.members[2].isRacing)
check("both go out", a.ask("drive") ~= false and b.ask("drive") ~= false)
a.event:FireServer("ready")
task.wait(0.4)
check("it waits for the slower one", a.room.phase == "Loading")
b.event:FireServer("ready")
c.ask("join", code)
local watched = c.ask("watch")
check("whoever comes in the middle of it looks on", c.ask("drive") == false and watched.serial == a.room.me and c.room.members[3].isWatching and not c.room.members[3].isRacing)
check("at one or at the other", c.ask("watch", true).serial == b.room.me and c.ask("watch").serial == b.room.me and c.ask("watch", true).serial == a.room.me and a.ask("watch") == false)
c.ask("leave")
task.wait(0.4)
check("then counts down", a.room.phase == "Count" and a.room.startAt > line.now() + 3)
drive(a, 0, 0, 5000)
task.wait(Rules.COUNT)
check("and off they go", a.room.phase == "Racing" and a.room.members[1].finished == nil)
drive(a, 0, 0, 5000)
task.wait(0.2)
check("nobody gets there by saying so", a.room.members[1].finished == nil)
local at = 0
start = os.clock()
while not a.room.members[1].finished and os.clock() - start < 40 do
	at += 11
	drive(a, 0, 0, at) drive(b, 0, 0, at * 0.6)
	task.wait(0.1)
end
check("whoever is first wins", a.room.members[1].rank == 1 and a.room.members[1].prize == Rules.prize(1, 2, 2000) and a.room.endAt > line.now(), a.room.members[1].finished)
b.ask("park")
task.wait(0.3)
check("once nobody is left, there are results", a.room.phase == "Results" and b.room.phase == "Results")
check("a prize is paid", records[a.player].cash > before)
check("nobody is left to look at then", (c.ask("join", code)) == true and c.ask("watch") == false and c.ask("leave") == true)
check("the next one can start", a.ask("start") == true and a.room.phase == "Loading" and a.room.members[1].finished == nil)
a.ask("leave")
check("the room lives on without its host", a.room == nil and b.room.host == b.room.me)
b.ask("leave")
task.wait(0.1)
check("until the last one goes", b.ask("join", code) == false and memory.Rooms[code] == nil)

-- ---------------------------------------------------------------- The last one driving
Rules.CUT_FIRST, Rules.CUT, Rules.COUNT = 2.5, 2, 1
do
	a.ask("create") b.ask("join", a.room.code) c.ask("join", a.room.code)
	local d = join(4, "Dee")
	check("last one driving", a.ask("set", "mode", "Last") == true and d.ask("join", a.room.code) == true and a.ask("start") == true and a.room.phase == "Loading")
	for _, one in { a, b, c, d } do one.ask("drive") one.event:FireServer("ready") end
	local begun = os.clock()
	while a.room.phase ~= "Racing" and os.clock() - begun < 10 do task.wait(0.1) end
	check("all of them set off", a.room.phase == "Racing" and a.room.endAt > line.now())
	local wins, cash = records[a.player].wins, records[d.player].cash
	local way = 0
	local function on(seconds, who) for _ = 1, seconds * 10 do way += 3 for one, share in who do drive(one, way * share, 0, way * share) end task.wait(0.1) end end
	on(0.5, { [a] = 1, [b] = 0.8, [c] = 0.6, [d] = 0.9 })
	drive(d, 5, 0, way, nil, true)
	task.wait(0.2)
	local function of(one) for _, m in a.room.members do if m.serial == one.room.me then return m end end return nil end
	check("a wreck is the end of it", of(d).finished and of(d).rank == 4 and of(d).prize > 0 and records[d.player].cash == cash + of(d).prize and a.room.phase == "Racing")
	check("one may look on then, but not drive", d.ask("drive") == false and type(d.ask("watch")) == "table" and of(d).isWatching)
	check("the others may not", b.ask("watch") == false)
	on(2.6, { [a] = 1, [b] = 0.8, [c] = 0.6 })
	check("whoever is furthest behind is next", of(c).rank == 3 and not of(b).finished and not of(a).finished)
	on(2.2, { [a] = 1, [b] = 0.8 })
	check("until one is left, who wins", of(b).rank == 2 and of(a).rank == 1 and a.room.phase == "Results" and of(a).prize > of(b).prize and of(b).prize > of(d).prize, of(a).prize)
	check("and has a win to show for it", records[a.player].wins == wins + 1 and records[b.player].wins == 0)
	check("on to the next", a.ask("start") == true and a.room.phase == "Loading" and of(d).finished == nil and of(d).isRacing)
	for _, one in { d, c, b, a } do one.ask("leave") end
end

-- ---------------------------------------------------------------- Strangers and other servers
check("quick join opens a room for anybody", a.ask("quick") == true and a.room.isPublic and a.room.settings.contact == false and a.ask("set", "contact", true) == false)
check("and finds it for the next one", b.ask("quick") == true and b.room.code == a.room.code)
check("other servers can see it", memory.OpenRooms[a.room.code].value.count == 2 and memory.Rooms[a.room.code].value.job == "here")
memory.Rooms.BBBBB = { key = "BBBBB", value = { job = "elsewhere", count = 3 } }
check("a code from another server sends one there, saved first", c.ask("join", "bbbbb") == true and teleports[1].job == "elsewhere" and teleports[1].data.room == "BBBBB" and kept == 1)
memory.Rooms.BBBBB.value.count = 8
check("unless it is full", c.ask("join", "BBBBB") == false and #teleports == 1)
a.ask("leave") b.ask("leave")
memory.OpenRooms = memory.OpenRooms or {}
memory.OpenRooms.CCCCC = { key = "CCCCC", value = { job = "elsewhere", count = 2 }, order = 6 }
check("quick join looks there too", a.ask("quick") == true and teleports[2].data.room == "CCCCC" and a.room == nil)
memory.OpenRooms.CCCCC = nil
a.ask("create")
local d = join(5, "Eve")
d.player.data = { TeleportData = { room = a.room.code }, SourceGameId = 1 }
Rooms.arrive(d.player)
task.wait(0.1)
check("whoever arrives with a code is let in", d.room and d.room.code == a.room.code)
local e = join(6, "Fin")
e.player.data = { LaunchData = a.room.code }
Rooms.arrive(e.player)
task.wait(0.1)
check("so is whoever was invited", e.room and #a.room.members == 3)
local f = join(7, "Gus")
f.player.data = { TeleportData = { room = a.room.code }, SourceGameId = 99 }
Rooms.arrive(f.player)
task.wait(0.1)
check("but not on the word of another game", f.room == nil)
for i = 8, 12 do join(i, "P" .. i).ask("join", a.room.code) end
check("eight is a full room", #a.room.members == 8 and f.ask("join", a.room.code) == false)
Rooms.leave(a.player)
task.wait(0.1)
check("whoever loses the line is gone for the others", #d.room.members == 7 and d.room.host == d.room.me)
check("prizes make sense", Rules.prize(1, 8, 20000) > Rules.prize(2, 8, 20000) and Rules.prize(1, 1, 5000) < Rules.prize(1, 2, 5000) and Rules.prize(1, 4, 5000) >= 900, Rules.prize(1, 4, 5000))
print("all checks passed")
process.exit(0)

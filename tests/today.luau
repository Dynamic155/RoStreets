-- Rain, a passing day, badges, the jobs of the day and what the server pays for them.
-- Run from the repo root: lune run tests/today
local fake = require("./fake")
local load, task = fake.load, fake.task

local function check(name, ok, value)
	print((if ok then "ok   " else "FAIL ") .. name, if value == nil then "" else value)
	assert(ok, name)
end

-- ---------------------------------------------------------------- Weather and the clock
local Weather, Clock = load("src/shared/Day/Weather"), load("src/shared/Day/Clock")
local rainy, wetTime, most, jump, spells, was = 0, 0, 0, 0, 0, 0
local before = { Weather.at(Weather.CHANGING, 1.75e9) }
for t = 1, 86400 do
	local rain, wet = Weather.at(Weather.CHANGING, 1.75e9 + t)
	assert(rain >= 0 and rain <= 1 and wet >= 0 and wet <= 1, t)
	assert(rain < 0.6 or wet > 0.3 , "it pours on a dry road")
	jump = math.max(jump, math.abs(rain - before[1]), math.abs(wet - before[2]))
	before = { rain, wet }
	rainy += if rain > 0.1 then 1 else 0
	wetTime += if wet > 0.1 then 1 else 0
	most = math.max(most, rain)
	spells += if rain > 0 and was == 0 then 1 else 0
	was = rain
end
check("it rains now and then, share of a day", rainy / 86400 > 0.12 and rainy / 86400 < 0.32, rainy / 86400)
check("and the road stays wet a while longer", wetTime > rainy * 1.15 and most > 0.95, wetTime / 86400)
check("nothing about it is sudden, most in a second", jump < 0.06, jump)
check("dry is dry and rain is rain", select("#", Weather.at(0, 5)) == 2 and Weather.at(0, 5) == 0 and Weather.at(2, 5) > 0.5)
check("a wet road holds less, grass hardly", Weather.grip(1, true) < 0.8 and Weather.grip(1, false) > 0.85 and Weather.grip(0, true) == 1)

local seen, last, total = {}, Clock.hour(0), 0
for t = 1, 1260 do
	local hour = Clock.hour(t)
	local step = (hour - last) % 24
	assert(step > 0 and step < 0.05, "the clock jumps")
	total += step
	last = hour
	seen[Clock.phase(hour)] = (seen[Clock.phase(hour)] or 0) + 1
end
check("a day goes round once in 21 minutes", math.abs(total - 24) < 0.01 and Clock.hour(0) == 6)
check("with all four times of day in it", seen[0] > 300 and seen[1] > 100 and seen[2] > 300 and seen[3] > 150)

-- ---------------------------------------------------------------- Jobs of the day
local Daily, Badges = load("src/shared/Scoring/Daily"), load("src/shared/Scoring/Badges")
local ids = {}
for day = 20000, 20060 do
	local tasks = Daily.tasks(day)
	assert(#tasks == 3)
	for i, one in tasks do
		assert(one.goal > 0 and one.cash > 0)
		ids[one.id] = true
		assert(Daily.tasks(day + 1)[i].id ~= one.id or i == 3 or i == 2, "the same job two days running")
	end
end
local kinds = 0
for _ in ids do kinds += 1 end
check("every job has its day", kinds == 10, kinds)
local streak, gift = Daily.gift(0, 0, 100)
check("the first day gives something", streak == 1 and gift == 250)
check("only once", select(2, Daily.gift(100, 1, 100)) == nil)
streak, gift = Daily.gift(100, 1, 101)
check("the next one more", streak == 2 and gift == 400)
streak, gift = Daily.gift(101, 20, 102)
check("never more than the last", streak == 21 and gift == 2000)
check("a day off starts over", (Daily.gift(101, 20, 103)) == 1)
check("broken saves do no harm", Daily.read({ day = 5, done = { "x", -4, 0 / 0 }, isPaid = {} }, 5).done[3] == 0 and Daily.read("no", 5).day == 5)
for _, badge in Badges.list do assert(badge.goal > 0 and badge.cash > 0 and #badge.about < 40, badge.id) end

local Goal, Catalog, Cars = load("src/shared/Scoring/Goal"), load("src/shared/Garage/Catalog"), load("src/shared/Garage/Cars")
local garage = Catalog.new("coupe")
local goal = Goal.next({ coupe = garage }, garage)
check("a new player saves for a part that can be had soon", goal and not goal.car and goal.price < 1500, goal.name)
garage.owned["exhaust.cannon"] = true
goal = Goal.next({ coupe = garage }, garage)
check("then for the cheapest car", goal.car == "kei")
local all = {}
for _, car in Cars.list do all[car.id] = garage end
check("and in the end for nothing", Goal.next(all, garage) == nil)
local collector for _, badge in Badges.list do if badge.id == "collector" then collector = badge end end
check("the badge for every car asks for as many as there are", (function() local n = 0 for _, car in Cars.list do n += if car.pass then 0 else 1 end return n end)() == collector.goal)

-- ---------------------------------------------------------------- The server
local stored = {}
fake.services.DataStoreService = { GetDataStore = function() return {
	UpdateAsync = function(_, key, edit) local new = edit(if type(stored[key]) == "table" then table.clone(stored[key]) else stored[key]) if new ~= nil then stored[key] = new end end,
} end }
fake.services.RunService = { IsStudio = function() return false end }
local players = {}
players.GetPlayers = function() return {} end
players.GetPlayerByUserId = function() return nil end
fake.services.Players = players
local remotes = {}
local storage = setmetatable({}, { __index = function(_, k)
	if k == "Shared" then return setmetatable({}, { __index = function(_, folder) return setmetatable({}, { __index = function(_, name) return { __path = `src/shared/{folder}/{name}` } end }) end }) end
	return nil
end })
rawset(storage, "FindFirstChild", function(_, name) return remotes[name] end)
rawset(storage, "WaitForChild", function(self, name) return if name == "Shared" then self.Shared else remotes[name] end)
fake.services.ReplicatedStorage = storage
local awarded, funnel, economy, broken, asked = {}, {}, 0, false, 0
fake.services.BadgeService = {
	UserHasBadgeAsync = function(_, _, id) return awarded[id] == true end,
	AwardBadgeAsync = function(_, _, id) asked += 1 if broken then error("down") end awarded[id] = true return true end,
}
fake.services.AnalyticsService = {
	LogOnboardingFunnelStepEvent = function(_, _, step, name) table.insert(funnel, step .. name) end,
	LogEconomyEvent = function(_, _, flow, currency, amount, balance, kind, sku) assert(currency == "Cash" and amount > 0 and balance >= 0 and #kind > 0 and #sku > 0) economy += 1 end,
	LogCustomEvent = function() error("statistics are down") end,
}
fake.quiet = true
local Save = load("src/server/Save")
local told, onLesson, today = {}, nil, {}
fake.newInstance = function(class)
	return if class == "RemoteEvent" then { OnServerEvent = { Connect = function(_, fn) onLesson = fn end }, FireClient = function(_, _, news) table.insert(told, news) end } elseif class == "RemoteFunction" then today else nil
end
local Rewards = load("src/server/Rewards")
Rewards.start()
fake.newInstance = nil
local function someone(id)
	return setmetatable({ UserId = id, Name = "Test" .. id, Parent = players, attributes = {} }, { __index = { SetAttribute = function(self, k, value) self.attributes[k] = value end } })
end
local player = someone(7)
Save.load(player)
local record = Save.get(player)
check("a new player has everything to learn", record.lesson == 0 and record.cash == 1500 and player.attributes.lesson == 0)
Rewards.join(player)
check("and is given something for coming", record.cash == 1750 and record.streak == 1 and told[1].news[1].kind == "gift" and funnel[1] == "1Joined")
Rewards.join(player)
check("once a day", record.cash == 1750)
local marks = {}
_G.Earnaldo = { milestone = function(who, name) if who == player then table.insert(marks, name) end end }
onLesson(player, "Set off") onLesson(player, "Set off") onLesson(player, "nonsense") onLesson(player, 5)
onLesson(player, "First drive done")
check("the first drive pays", record.cash == 2750 and record.lesson == 1 and told[#told].news[1].kind == "lesson")
onLesson(player, "First drive done")
check("only the first time", record.cash == 2750)
check("the way of a new player is counted in order", table.concat(funnel, ",") == "1Joined,1Joined,2Set off,5First drive done", table.concat(funnel, ","))

for _, badge in Badges.list do badge.badge = 1000 + #badge.id * 7 + badge.goal end
Save.change(player, function(r) r.runs, r.misses = 1, 120 end)
Rewards.run(player, { runs = 1, total = 5, metres = 800, seconds = 60, misses = 0, slings = 0, sideways = 0, against = 0, combo = 2, earned = 0 })
check("a test service, if there is one, hears of both", table.concat(marks, ",") == "Finished first drive,First run paid", table.concat(marks, ","))
_G.Earnaldo = nil
check("badges are handed out with their cash", record.badges.first and record.badges.shave and record.cash == 2750 + 250 + 750, record.cash)
task.wait(0.1)
local n = 0 for _ in awarded do n += 1 end
check("and on Roblox too", n == 2, n)
local cash = record.cash
Rewards.check(player)
check("but not twice", record.cash == cash)
broken = true
Save.change(player, function(r) r.combo = 8 end)
Rewards.check(player)
task.wait(0.1)
check("a badge that Roblox does not take now still counts here", record.badges.combo)
broken = false
local combo for _, badge in Badges.list do if badge.id == "combo" then combo = badge end end
check("it is not there yet", not awarded[combo.badge])
task.wait(2.3)
check("and Roblox is asked again a moment later", awarded[combo.badge] == true)

local big = { runs = 4, total = 50000, metres = 13000, seconds = 700, misses = 30, slings = 8, sideways = 30, against = 60, combo = 6, earned = 5000 }
cash = record.cash
Rewards.run(player, big)
local expected = Daily.ALL
for _, one in Daily.tasks(record.daily.day) do expected += one.cash end
check("a great run does all three jobs", record.cash - cash == expected and Daily.isAll(record.daily), record.cash - cash)
Rewards.run(player, big)
check("which pay once", record.cash - cash == expected)
local answer = today.OnServerInvoke(player)
check("the page in the menu can be filled", answer.daily.isPaid[2] and answer.badges.first and answer.cars == 1 and answer.streak == 1)

Save.leave(player)
Rewards.leave(player)
local again = someone(7)
Save.load(again)
local r2 = Save.get(again)
check("all of it is saved", r2.badges.shave and Daily.isAll(r2.daily) and r2.streak == 1 and r2.lesson == 1 and r2.cash == record.cash)
stored.Player_8 = { cash = 900, runs = 12, badges = { first = "yes", nonsense = true }, daily = 5 }
local old = someone(8)
Save.load(old)
Rewards.join(old)
check("whoever played before needs no lesson", Save.get(old).lesson == 1 and Save.get(old).badges.first == true and Save.get(old).badges.nonsense == nil)
check("money is accounted for", economy > 8, economy)

-- ---------------------------------------------------------------- Meeting the owner
local Owner = load("src/shared/Scoring/Owner")
local here = {}
players.GetPlayers = function() return here end
players.GetPlayerByUserId = function(_, id) for _, p in here do if p.UserId == id then return p end end return nil end
local function come(id)
	local p = someone(id)
	table.insert(here, p)
	Save.load(p)
	Rewards.join(p)
	return p
end
local one, two = come(21), nil
check("without the owner nobody has met them", not Save.get(one).badges.owner)
local boss = come(Owner.id)
check("when the owner comes, everybody there has", Save.get(one).badges.owner == true and told[#told].news[1].kind == "owner" and told[#told].news[1].cash == 2500)
check("but the owner has not met themselves", not Save.get(boss).badges.owner)
two = come(22)
check("and so has whoever comes later", Save.get(two).badges.owner == true)
local had = Save.get(one).cash
Rewards.join(boss)
check("once is enough", Save.get(one).cash == had)
-- The concept comes with it, and the cruiser with VIP.
do
	local shop = {}
	local before = fake.newInstance
	fake.newInstance = function(class) return if class == "RemoteFunction" then shop else nil end
	load("src/server/Shop").start()
	fake.newInstance = before
	local function ask(p, action, id) task.wait(1.1) return shop.OnServerInvoke(p, action, id) end
	local late = someone(23)
	Save.load(late)
	check("not without having met them", ask(late, "buyCar", "neon").ok == false and not Save.get(late).garages.neon)
	local answer = ask(two, "buyCar", "neon")
	check("whoever met the owner has a car waiting", answer.ok == true and answer.car == "neon" and Save.get(two).garage.car == "neon" and Save.get(two).garage.passes.met)
	check("but not the one for VIP", ask(two, "buyCar", "cruiser").ok == false)
	Save.change(two, function(r) Save.setPasses(r, { vip = true }) end)
	check("until they have it", ask(two, "buyCar", "cruiser").ok == true and Save.get(two).car == "cruiser" and Save.get(two).garage.passes.met == true)
	Save.change(two, function(r) Save.setPasses(r, {}) end)
	local r = Save.get(two)
	check("without VIP it stays in the garage", r.car ~= "cruiser" and r.garages.cruiser and ask(two, "drive", "cruiser").ok == false and ask(two, "drive", "neon").ok == true, r.car)
	Save.leave(two)
	table.remove(here, table.find(here, two))
	two = someone(22)
	Save.load(two)
	check("and it is all still there the next day", Save.get(two).car == "neon" and Save.get(two).garage.passes.met and Save.get(two).garages.cruiser ~= nil and Save.get(late).garages.cruiser == nil)
end
-- Checkers is no longer sold.
stored.Player_30 = { cash = 100, runs = 3, car = "coupe", garages = { coupe = { owned = { ["wrap.Checkers"] = true, ["wrap.Slash"] = true }, paint = { wrap = "wrap.Checkers" } } } }
local buyer = someone(30)
Save.load(buyer)
local kept = Save.get(buyer)
check("who bought checkers has the money back", kept.cash == 1300 and kept.garages.coupe.paint.wrap == "" and kept.garages.coupe.owned["wrap.Slash"] and not kept.garages.coupe.owned["wrap.Checkers"], kept.cash)
Save.leave(buyer)
buyer = someone(30)
Save.load(buyer)
check("once", Save.get(buyer).cash == 1300)
for id, name in Catalog.printed do local isSold = false for _, one in Cars.list do isSold = isSold or Catalog.book(one.id).items[id] ~= nil end assert(isSold, id) local whole = load("src/art/" .. name) assert(whole.pieces > 0, name) end
print("all checks passed")

-- Records: what a run adds to them, the boards over all servers, and the page in the menu.
-- Run from the repo root: lune run tests/boards
local fake = require("./fake")
local load, task, roblox = fake.load, fake.task, fake.roblox
local Instance, Key = roblox.Instance, roblox.Enum.KeyCode
local function check(name, ok, value) print((if ok then "ok   " else "FAIL ") .. name, if value == nil then "" else value) assert(ok, name) end

for _, name in { "Activated", "MouseEnter", "MouseLeave" } do roblox.implementProperty("TextButton", name, function() return { Connect = function() end } end) end
fake.services.TweenService = { Create = function(_, target, _, goal) return { Play = function() for k, v in goal do target[k] = v end end, Completed = { Wait = function() task.wait() end } } end }
load("src/client/Style").fit = function() end
local screens = Instance.new("Folder")
fake.services.UserInputService = { TouchEnabled = false, KeyboardEnabled = true }
local here = {}
local me = { UserId = 7, attributes = {}, WaitForChild = function() return screens end, GetAttribute = function(self, k) return self.attributes[k] end }
local players = { LocalPlayer = me, GetPlayers = function() local all = {} for _, p in here do table.insert(all, p) end return all end, GetPlayerByUserId = function(_, id) return here[id] end }
fake.services.Players = players
fake.services.RunService = { IsStudio = function() return false end }

local stored, sorted, reads, failing, sets_ = {}, {}, 0, false, 0
fake.services.DataStoreService = {
	GetDataStore = function() return { GetAsync = function(_, key) return stored[key] end, UpdateAsync = function(_, key, edit) local new = edit(if type(stored[key]) == "table" then table.clone(stored[key]) else stored[key]) if new ~= nil then stored[key] = new end end } end,
	GetOrderedDataStore = function(_, name)
		sorted[name] = {}
		return {
			SetAsync = function(_, key, value) assert(value % 1 == 0 and value > 0, "only whole numbers") sets_ += 1 sorted[name][key] = value end,
			RemoveAsync = function(_, key) sorted[name][key] = nil end,
			GetSortedAsync = function(_, up, size) reads += 1 task.wait() if failing then error("busy") end
				local all = {} for key, value in sorted[name] do table.insert(all, { key = key, value = value }) end
				table.sort(all, function(a, b) return a.value > b.value end)
				while #all > size do table.remove(all) end
				return { GetCurrentPage = function() return all end } end,
		}
	end,
}
fake.services.UserService = { GetUserInfosByUserIdsAsync = function(_, ids) local out = {} for _, id in ids do table.insert(out, { Id = id, DisplayName = "Driver " .. id }) end return out end }
local remotes = {}
local storage = setmetatable({}, { __index = function(_, k)
	if k == "Shared" then return setmetatable({}, { __index = function(_, folder) return setmetatable({}, { __index = function(_, name) return { __path = `src/shared/{folder}/{name}` } end }) end }) end
	return nil
end })
rawset(storage, "WaitForChild", function(self, name) return if name == "Shared" then self.Shared else remotes[name] end)
fake.services.ReplicatedStorage = storage
local begins = {}
remotes.BeginRun = { OnServerEvent = { Connect = function(_, fn) table.insert(begins, fn) end } }
remotes.FinishRun, remotes.Boards = {}, {}
local Save, Boards, Records = load("src/server/Save"), load("src/server/Boards"), load("src/shared/Scoring/Records")
fake.newInstance = function(class) return if class == "RemoteEvent" then remotes.BeginRun elseif class == "RemoteFunction" then remotes.FinishRun else nil end
load("src/server/Runs").start()
fake.newInstance = function(class) return if class == "RemoteFunction" then remotes.Boards else nil end
Boards.start()
fake.newInstance = nil
local function join(id)
	local p = setmetatable({ UserId = id, Name = "P" .. id, DisplayName = "Live " .. id, Parent = players, attributes = if id == 7 then me.attributes else {} }, { __index = { SetAttribute = function(self, k, v) self.attributes[k] = v end } })
	here[id] = p
	Save.load(p)
	return p
end

-- ---------------------------------------------------------------- What a run adds
for _, list in { Records.stats, Records.boards } do for _, stat in list do assert(type(Save.get(join(99))[stat.key]) == "number", stat.key .. " is not kept") end end
here[99] = nil
stored.Player_7 = { cash = 100, best = 500, runs = 3, metres = 9000 }
local p = join(7)
check("old saves keep what they had and start the rest at nothing", Save.get(p).best == 500 and Save.get(p).earned == 0 and Save.get(p).top == 0)
local run = { total = 12000, metres = 200, combo = 4, drift = 3, seconds = 4, top = 60, misses = 6, slings = 2, sideways = 3, against = 1, isWreck = true }
local clock = os.clock
load("src/shared/Scoring/Score").isPlausible = function(total) return total < 1e6 end
local function finish(sent) for _, fn in begins do fn(p) end return remotes.FinishRun.OnServerInvoke(p, sent) end
finish(run)
local r = Save.get(p)
check("a run adds to the records", r.earned == 1200 and r.runs == 4 and r.metres == 9200 and r.wrecks == 1 and r.top == 60 and r.misses == 6 and r.slings == 2 and r.sideways == 3 and r.best == 12000)
local wild = table.clone(run) wild.top, wild.misses, wild.seconds, wild.slings, wild.against, wild.sideways = 1e9, 1e9, 1e9, 0 / 0, "x", -5
finish(wild)
check("made-up numbers are cut to what is possible", r.top == 120 and r.misses < 40 and r.seconds < 12 and r.slings == 2 and r.against == 1 and r.sideways == 3)
local before = table.clone(r)
local test = table.clone(run) test.total, test.isTest = 900000, true
local answer = finish(test)
check("an admin trying things out sets no records", r.best == before.best and r.runs == before.runs and r.earned == before.earned and answer.isBest == false and answer.earned > 0)

do
	-- Time in the game: from what is known of before, and on with the clock, runs or no runs.
	stored.Player_31 = { cash = 100, runs = 3, seconds = 700 }
	local old = join(31)
	check("whoever played before starts with the time on the road", Save.get(old).played == 700)
	task.wait(0.4)
	Save.clock(old)
	local played = Save.get(old).played
	check("and it goes on in the garage as well", played > 700.3 and played < 702 and Save.get(old).seconds == 700, played)
	Save.leave(old)
	check("it is saved on the way out", stored.Player_31.played >= played, stored.Player_31.played)
	here[31] = nil
	sets_ = 0
end

-- ---------------------------------------------------------------- The boards
Save.keep(p)
check("a save puts them on the boards", sorted.Board_best["7"] == 12000 and sorted.Board_metres["7"] == 9400 and sorted.Board_earned["7"] == 2400 and sets_ == 4)
Save.keep(p)
check("but only what has changed", sets_ == 4)
for i = 1, 130 do sorted.Board_best[tostring(1000 + i)] = i * 200 end
local function ask(key, who) task.wait(0.16) return remotes.Boards.OnServerInvoke(who or p, key) end
local board = ask("best")
check("the best come first, a hundred of them", #board.rows == 100 and board.rows[1].value == 26000 and board.rows[1].name == "Driver 1130")
check("with one's own place", board.place == 71 and board.rows[71].id == 7 and board.rows[71].name == "Live 7", board.place)
Save.change(p, function(record) record.best = 30000 end)
board = ask("best")
check("a new record shows at once, without asking Roblox again", board.place == 1 and board.rows[1].id == 7 and reads == 1, reads)
stored.Player_8 = { best = 90 }
local slow = join(8)
board = ask("best", slow)
check("nobody is told a place beyond the list", board.place == nil and board.mine == 90)
here[8] = nil
for _, bad in { "cash", 5, {}, "x" } do assert(ask(bad) == nil) end
check("only the boards there are can be asked for", true)
failing = true
fake.quiet = true
check("when they cannot be read, the answer is nothing", ask("farthest") == nil)
fake.quiet = nil
failing = false
check("and the next one tries again", ask("farthest") ~= nil)
Save.change(p, function(record) record.best = 0 end)
Boards.wipe(p)
Save.keep(p)
check("cleared records leave the board", sorted.Board_best["7"] == nil)

local answers = 0
task.wait(1.1)
for _ = 1, 40 do if remotes.Boards.OnServerInvoke(p, "best") then answers += 1 end end
check("a flood of questions is cut off", answers == 10, answers)
task.wait(1.1)

-- ---------------------------------------------------------------- How it is written
local w = Records.write
check("numbers read well", w("way", 1234567, false) == "1,235 km" and w("way", 8046.72, true) == "5.0 mi" and w("speed", 50, false) == "180 km/h" and w("money", 1234.4, false) == "$1,234" and w("time", 3725, false) == "1 h 02 min" and w("time", 65, false) == "1 min 05 s" and w("combo", 2.5, false) == "x2.5" and w("points", 1e6, false) == "1,000,000", w("way", 1234567, false))

-- ---------------------------------------------------------------- The page
Save.change(p, function(record) record.best, record.top = 26100, 70 end)
remotes.Boards.InvokeServer = function(self, key) task.wait(0.2) return self.OnServerInvoke(p, key) end
local isBack = false
local menu = { stock = { settings = { mph = 0 } }, room = "Records", isTouch = false }
local tools = {
	screen = function() return { root = Instance.new("Frame"), top = Instance.new("Frame") } end, corner = function() return Instance.new("Frame") end,
}
remotes.Today = remotes.Today or { InvokeServer = function() return nil end }
local on = load("src/client/RecordsRoom").build(menu, tools)
on.open()
local shown = {}
for i, stat in Records.stats do shown[stat.key] = on.values[i].Text end
check("the sheet shows one's own numbers", on.sheetOwn.Visible and shown.top == "252 km/h" and shown.runs == "5" and shown.earned == "$2,400" and shown.best == "26,100", shown.top)
on.key(Key.E)
check("a board says it is on its way", on.sheetBoard.Visible and on.note.Text == "Looking it up")
task.wait(0.4)
check("then shows everybody", on.lines[1].name.Text == "Live 7" and on.lines[1].value.Text == "26,100" and on.lines[2].name.Text == "Driver 1130" and on.note.Text == "", on.lines[1].name.Text)
check("and oneself at the foot", on.myPlace.Text == "1." and on.myValue.Text == "26,100")
for _ = 1, 7 do on.key(Key.Down) end
task.wait(0.8)
check("turning the pages quickly shows the last one", on.title.Text == "DISTANCE" and on.lines[1].value.Text == "9.4 km" and not on.lines[2].row.Visible, on.lines[1].value.Text)
on.key(Key.Right) on.key(Key.Left)
on.key(Key.E) task.wait(0.1)
check("the last tab has the badges", on.tab == 3 and #on.badges > 10)
on.key(Key.E)
check("and round again", on.tab == 1 and on.sheetOwn.Visible)
print("all checks passed")

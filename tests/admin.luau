-- The admins' menu against the real server code: who may use it, and what it does.
-- Run from the repo root: lune run tests/admin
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
	roblox.implementProperty(class, name, function(self) return { Connect = function(_, fn) if name == "Activated" or name == "FocusLost" then pressed[self] = fn end end } end)
end
event("TextBox", "FocusLost") event("TextButton", "Activated") event("TextButton", "MouseEnter") event("TextButton", "MouseLeave")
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
local function person(id, name)
	return setmetatable({ UserId = id, Name = name, Parent = players, attributes = {} }, { __index = { SetAttribute = function(self, k, v) self.attributes[k] = v end } })
end
local boss, guest = person(2026671852, "Boss"), person(7, "Guest")
players.GetPlayers = function() return { guest, boss } end
players.GetPlayerByUserId = function(_, id) for _, p in { guest, boss } do if p.UserId == id then return p end end return nil end
local told = {}
local remote, changed = {}, { FireClient = function(_, who) told[who] = (told[who] or 0) + 1 end }
local Save, Admin = load("src/server/Save"), load("src/server/Admin")
fake.newInstance = function(class) return if class == "RemoteEvent" then changed elseif class == "RemoteFunction" then remote else nil end
Admin.start()
fake.newInstance = nil
remotes.Admin = remote
for _, p in { boss, guest } do Admin.join(p) Save.load(p) end
check("the owner is an admin and nobody else", boss.attributes.IsAdmin == true and guest.attributes.IsAdmin == false)
local before = Save.get(guest).cash
for _, action in { "look", "setCash", "addCash", "unlock", "strip", "records" } do assert(remote.OnServerInvoke(guest, action, 7, 1e6) == nil) end
check("a guest is refused everything", Save.get(guest).cash == before)
for _, bad in { "x", 0 / 0, math.huge, -math.huge, {}, 1e12 } do assert(remote.OnServerInvoke(boss, "setCash", 7, bad).said == nil) end
assert(remote.OnServerInvoke(boss, "nonsense", 7, 1).said == nil and remote.OnServerInvoke(boss, "setCash", 99, 1).said == nil and remote.OnServerInvoke(boss, {}, {}, {}).said == nil)
check("nonsense changes nothing", Save.get(guest).cash == before and not told[guest])

players.LocalPlayer = setmetatable({ UserId = 2026671852 }, { __index = { WaitForChild = function() return screens end } })
remote.InvokeServer = function(self, ...) task.wait() return self.OnServerInvoke(boss, ...) end
fake.services.Stats = { GetTotalMemoryUsageMb = function() return 900 end, InstanceCount = 12000 }
local AdminMenu = load("src/client/AdminMenu")
check("amounts are read as people type them", AdminMenu.read("25,000") == 25000 and AdminMenu.read("1.5m") == 1.5e6 and AdminMenu.read(" $20K ") == 20000 and AdminMenu.read("-50") == -50 and AdminMenu.read("abc") == nil and AdminMenu.read("") == nil and AdminMenu.read("1.2.3") == nil)
local ran, switched = 0, {}
local function some(...) local out = {} for _, text in { ... } do table.insert(out, { text = text, run = function() ran += 1 end }) end return out end
local menu = AdminMenu.new({ actions = some("Repair", "Respawn", "150 km/h", "Wreck"), times = some("Day", "Sunset", "Night", "Morning"), densities = some("Empty", "Light", "Normal", "Heavy"), facts = function() return "facts" end, onSwitch = function(id, on) switched[id] = on end, onLivery = function(number) switched.livery = number or "none" end })
local function press(text)
	-- What is written on a button is a label of its own.
	for button, fn in pressed do
		if button.ClassName == "TextButton" then
			for _, thing in button:GetChildren() do if thing:IsA("TextLabel") and thing.Text:lower() == text:lower() then fn() task.wait(0.1) return end end
		end
	end
	error("no button " .. text)
end
fake.adminMenu = menu
menu:toggle() task.wait(0.05)
check("it opens on whoever opened it", menu.players[menu.at].id == 2026671852, menu.name.Text)
menu.box.Text = "50k"
press("Set balance")
check("cash is set", Save.get(boss).cash == 50000 and told[boss] == 1 and boss.attributes.cash == 50000)
press("+10,000")
for box, fn in pressed do if box.ClassName == "TextBox" and string.find(box.PlaceholderText, "Image ID") then box.Text = "rbxassetid://123456" fn(true) assert(switched.livery == "123456") box.Text = "" fn(false) assert(switched.livery == "123456") fn(true) end end
check("a livery can be tried by its number", switched.livery == "none")
menu.box.Text = "-60k"
press("Add money")
check("and changed, down to nothing", Save.get(boss).cash == 0)
menu:turn(1)
press("+1,000")
check("for anyone in the server", Save.get(guest).cash == before + 1000 and told[guest] == 1, menu.name.Text)
press("Unlock all")
local Catalog = load("src/shared/Garage/Catalog")
local function hasAll(garage) for _, slot in Catalog.book(garage.car).slots do for _, thing in slot.items do if not thing.pass and not Catalog.owns(garage, thing.id) then return false end end end return garage.owned.mixer == true end
check("every part is unlocked", hasAll(Save.get(guest).garage))
press("Reset cars")
check("a reset asks first", hasAll(Save.get(guest).garage))
press("Sure?")
check("and then does it", next(Save.get(guest).garage.owned) == nil)
press("No damage")
press("Debug numbers")
check("switches switch", menu.on.safe and switched.safe and menu.info.Visible)
menu:update(0.3, {}, nil, load("src/shared/Scoring/Draft"))
check("the numbers show", menu.info.Text:find("12000 instances") ~= nil and menu.info.Text:find("facts") ~= nil)
press("Repair") press("Night") press("Heavy")
check("and the rest does what it says", ran == 3)
menu:find("bos")
check("somebody is found by the first letters", menu.players[menu.at].name == "Boss" and menu.name.Text == "Boss")
menu:find("nobody at all")
check("and nobody else by nonsense", menu.name.Text == "Boss" and menu.note.Text ~= "")
print("all checks passed")

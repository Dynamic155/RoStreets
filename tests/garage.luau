-- Shops, paints and fits, with the real screens, the real car body and the real server code.
-- Run from the repo root: lune run tests/garage
local fs = require("@lune/fs")
local fake = require("./fake")
local load, task, roblox = fake.load, fake.task, fake.roblox
local Instance, Key = roblox.Instance, roblox.Enum.KeyCode

local function check(name, ok, value)
	print((if ok then "ok   " else "FAIL ") .. name, if value == nil then "" else value)
	assert(ok, name)
end

-- What Lune leaves out: events, tweens (they jump to the end) and remotes.
local pressed = {}
local function event(class, name)
	pcall(roblox.implementProperty, class, name, function(self)
		pressed[self] = pressed[self] or {}
		return { Connect = function(_, fn) pressed[self][name] = fn end }
	end)
end
for _, class in { "TextButton", "TextBox" } do
	for _, name in { "Activated", "MouseEnter", "MouseLeave", "InputBegan", "FocusLost" } do event(class, name) end
end
fake.services.TweenService = { Create = function(_, target, _, goal)
	return { Play = function() for k, v in goal do target[k] = v end end, Completed = { Wait = function() task.wait() end } }
end }
fake.services.Lighting = { FindFirstChildOfClass = function() return nil end, ClockTime = 14.6, Brightness = 3.1 }
fake.services.EncodingService = { Base64Decode = function(_, b) return fake.decode(buffer.tostring(b)) end }
fake.services.UserInputService = {
	TouchEnabled = false, KeyboardEnabled = true, InputChanged = { Connect = function() end }, InputEnded = { Connect = function() end },
	GetFocusedTextBox = function() return nil end, IsMouseButtonPressed = function() return false end,
}
load("src/client/Style").fit = function() end
local screens = Instance.new("Folder")
local players = { LocalPlayer = { WaitForChild = function() return screens end } }
fake.services.Players = players
local stored = {}
fake.services.DataStoreService = { GetDataStore = function() return {
	GetAsync = function(_, key) return stored[key] end, UpdateAsync = function(_, key, edit) local new = edit(if type(stored[key]) == "table" then table.clone(stored[key]) else stored[key]) if new ~= nil then stored[key] = new end end,
} end }
local function file(path)
	return setmetatable({ __path = path }, { __index = function(_, k)
		if k == "WaitForChild" then return function(_, n) return file(path .. "/" .. n) end end
		if k == "FindFirstChild" then return function(_, n) return if fs.isFile(`{path}/{n}.luau`) then file(path .. "/" .. n) else nil end end
		return file(path .. "/" .. k)
	end })
end
local remote = {}
local slow = 0 -- frames an answer takes
remote.InvokeServer = function(self, ...) for _ = 1, slow do task.wait() end return self.OnServerInvoke(remote.player, ...) end
fake.services.ReplicatedStorage = { Shared = file("src/shared"), WaitForChild = function(self, n) return if n == "Shared" then self.Shared elseif n == "LiveryArt" then fake.art else remote end }

local Catalog, Options = load("src/shared/Garage/Catalog"), load("src/shared/Garage/Options")

-- Nothing is on sale in this test; tests/store buys things.
local Offers = load("src/shared/Garage/Offers")
for _, key in Offers.order do assert(Offers.find(key).id > 0, key .. " has no number") Offers.find(key).id = 0 end

-- ---------------------------------------------------------------- The rules
local Book = Catalog.book("coupe")
local Cars, Cargo = load("src/shared/Garage/Cars"), load("src/shared/Vehicle/Cargo")
for _, car in Cars.list do
	local book, ids, shelved = Catalog.book(car.id), {}, {}
	for name, slot in book.slots do
		for _, thing in slot.items do
			if thing.id ~= "" then
				assert(not ids[thing.id], thing.id .. " is sold twice")
				ids[thing.id] = name
			end
		end
		assert(slot.needed == nil or slot.items[1].id == slot.needed)
		assert(slot.id == name and #slot.items <= 20, name)
	end
	local modelled, count = {}, 0
	for option in fs.readFile(`src/shared/{car.meshes}/Manifest.luau`):gmatch('option = "([%w%.]+)"') do modelled[option] = true end
	for id in ids do assert(modelled[id] or book.unseen[id], id .. " has no model") count += 1 end
	for option in modelled do assert(ids[option] or book.derived[option], option .. " is modelled but not sold") end
	for _, wrap in book.wraps do assert(wrap.id == "" or Catalog.pictures[wrap.id] or (Catalog.printed[wrap.id] and fs.isFile(`src/art/{Catalog.printed[wrap.id]}.luau`)) or (fs.isFile(`src/shared/Wraps/{wrap.id:gsub("^wrap%.", "")}.luau`) and Catalog.inks[wrap.id]), wrap.id) end
	for _, page in book.pages do for _, slot in page.slots do assert(book.slots[slot] and not shelved[slot], slot) shelved[slot] = true end end
	for name in book.slots do assert(shelved[name], name .. " is on no page") end
	assert(#book.pages <= 11 and book.items[book.show.wrap] and book.items[book.show.wheels])
	check(`every part of {car.name} is modelled, sold and on a page`, true, count)
end
for load_ in Cargo.loads do assert(Catalog.book("truck").items[load_], load_ .. " is not sold") end

local plain = Catalog.new()
local onIt = 0
for name, id in plain.parts do if id ~= (Book.slots[name].needed or "") then onIt += 1 end end
check("a new car is plain", onIt == 0 and plain.paint.wrap == "" and plain.paint.finish == "finish.gloss" and next(plain.owned) == nil)
check("nothing is fitted that is not owned", not Catalog.fit(plain, "spoiler", "spoiler.gt"))
check("nor in the wrong place", not Catalog.fit(plain, "bar", "wheels.stock") and not Catalog.fit(plain, "wheels", ""))
local barred = Catalog.new()
barred.owned["bar.v"], barred.owned["splitter.lip"] = true, true
assert(Catalog.fit(barred, "splitter", "splitter.lip") and Catalog.fit(barred, "bar", "bar.v"))
check("a push bar takes the bumper and the lip off", barred.parts.splitter == "" and Catalog.mounted("coupe", barred.parts)["bumper.none"] and not Catalog.mounted("coupe", barred.parts)["bumper.front"])
assert(Catalog.fit(barred, "splitter", "splitter.lip"))
check("and a lip brings the bumper back", barred.parts.bar == "" and Catalog.mounted("coupe", barred.parts)["bumper.front"])
local blown = Catalog.new()
for _, id in { "turbo.big", "blower.roots", "intake.trumpets", "hood.scoop" } do blown.owned[id] = true end
assert(Catalog.fit(blown, "hood", "hood.scoop") and Catalog.fit(blown, "intake", "intake.trumpets") and Catalog.mounted("coupe", blown.parts)["panel.whole"])
assert(Catalog.fit(blown, "charger", "blower.roots"))
check("a supercharger comes through the hood", Catalog.mounted("coupe", blown.parts)["panel.cut"] and not Catalog.mounted("coupe", blown.parts)["panel.whole"] and blown.parts.hood == "")
check("and has no use for open trumpets", blown.parts.intake == "intake.stock")
assert(Catalog.fit(blown, "intake", "intake.trumpets"))
check("nor they for it", blown.parts.charger == "" and not Catalog.fit(blown, "intake", ""))
local paint = Catalog.paint(plain, { body = { 1, 2, 3 }, rims = { 178, 26, 26 }, finish = "finish.chrome", wrap = "wrap.Camo", glow = "red", details = { 0 / 0, 1, 1 } })
check("a mixed colour needs the mixer, a plain one does not", paint.body[1] == 208 and paint.rims[1] == 178)
check("finishes and wraps need paying for", paint.finish == "finish.gloss" and paint.wrap == "")
for _, junk in { 5, "x", {}, { parts = 3, paint = "no", owned = { mixer = 1 } }, { parts = { bar = {}, wheels = "nope" }, owned = { ["bar.hoop"] = true } } } do
	local read = Catalog.read(junk)
	assert(read.parts.wheels == "wheels.stock" and not read.owned.mixer, "a broken save got through")
end
check("a broken save becomes a plain car", true)
check("settings keep to what there is", Options.read({ traffic = 99, mph = 1 }).traffic == 1 and Options.read({ mph = 1 }).mph == 1)

-- ---------------------------------------------------------------- The server
local Save = load("src/server/Save")
fake.newInstance = function(class) return if class == "RemoteFunction" then remote else nil end
load("src/server/Shop").start()
fake.newInstance = nil
local function newPlayer(id) return setmetatable({ UserId = id, Name = "P" .. id, Parent = players, attributes = {} }, { __index = { SetAttribute = function(self, k, v) self.attributes[k] = v end } }) end
local player = newPlayer(7)
remote.player = player
stored.Player_7 = { cash = 2000, best = 5 } -- saved before there was a garage
Save.load(player)
check("an old save gets a plain car and keeps its cash", Save.get(player).cash == 2000 and Save.get(player).garage.parts.wheels == "wheels.stock")
check("somebody new starts with a little", (function() local p = newPlayer(9) Save.load(p) return Save.get(p).cash end)() == Catalog.start)
local answer = remote:InvokeServer("buy", "spoiler.gt")
check("no credit", answer.ok == false and answer.cash == 2000)
for _, bad in { { "buy", "nothing" }, { "buy", 5 }, { "fit", "bar", "bar.hoop" }, { "steal" }, { 7 }, { "paint", "x" }, { "settings", 3 } } do
	local reply = remote:InvokeServer(bad[1], bad[2], bad[3])
	assert(reply == nil or reply.cash == 2000, "nonsense cost or earned money")
end
check("nonsense changes nothing", Save.get(player).garage.parts.bar == "")
for _ = 1, 40 do remote:InvokeServer("look") end
check("too many questions go unanswered", remote:InvokeServer("look") == nil)
task.wait(1.1)

-- ---------------------------------------------------------------- The car
local CarBody = load("src/client/CarBody")
load("src/client/CarDamage").dress = function(_, piece) piece.isDressed = true end
local stock = load("src/client/Stock").new()
local car = Instance.new("Model")
local begun = os.clock()
local body = CarBody.new(car, { "A", "B", "C", "D" }, stock.garage, Cars.find("coupe"))
local function count(group, pattern)
	local n = 0
	for _, piece in body.groups[group] or {} do if piece.part.Name:find(pattern) then n += 1 assert(piece.part.Parent ~= nil) end end
	return n
end
check("only what is on the car is built", next(body.isOn) ~= nil and not body.fitted.Body_bar_hoop_Accent, `{os.clock() - begun} s`)
check("each wheel has its rim", count("WheelA", "wheels_stock") >= 2 and count("WheelD", "wheels_stock") >= 2)
local pieces = #body.damage.pieces
local function with(more) local parts = table.clone(Catalog.new().parts) for k, v in more do parts[k] = v end return parts end
body:fit(with { wheels = "wheels.drift", bar = "bar.lamps", spoiler = "spoiler.duck", diffuser = "diffuser.race" })
check("new parts go on and old ones come off", count("WheelB", "wheels_drift") >= 2 and count("WheelB", "wheels_stock") == 0 and count("Body", "bar_lamps") >= 2 and count("Boot", "spoiler_duck") == 1 and count("Body", "diffuser_stock") == 0)
check("a crash can bend them", #body.damage.pieces > pieces)
body:fit(Catalog.new().parts)
check("and off again without a trace", #body.damage.pieces == pieces and count("Body", "bar_lamps") == 0 and count("WheelC", "wheels_stock") >= 2 and #body.byMaterial.Headlight == 2, #body.byMaterial.Headlight)
-- Quickly through the shelf: the last one wins.
for _, id in { "spoiler.duck", "spoiler.street", "spoiler.gt" } do task.spawn(function() body:fit(with { spoiler = id }) end) end
task.wait(1.5)
check("in a hurry, only the last part stays on", count("Boot", "spoiler_gt") >= 2 and count("Boot", "spoiler_street") == 0 and count("Boot", "spoiler_duck") == 0)
body:fit(stock.garage.parts)

-- ---------------------------------------------------------------- The menu
load("src/client/Swipe").run = function(change) change() end
local driven, applied, held = 0, 0, 0
local lit, written = nil, nil
local visuals = { spec = Cars.find("coupe"), fit = function(_, parts) body:fit(parts) end, opened = {}, body = body, stage = nil, trailer = { isOut = true }, light = function(_, color) lit = color end, letter = function(_, text, isGold) written = text body:letter(text or "SST 001", isGold == true) end }
local Rules = load("src/shared/Net/Rules")
local joined = 0
local asked, party = {}, { room = nil }
function party:member(n) for _, m in self.room.members do if m.serial == n then return m end end return nil end
function party:me() return self:member(self.room.me) end
function party:isIn() return self.room ~= nil end
function party:isHost() return self.room.me == self.room.host end
function party:ask(action, a, b)
	table.insert(asked, { action, a, b })
	if action == "join" and a ~= "KDRGF" then return false, "No room has that code" end
	return true
end
local kindOf
local menu = load("src/client/Menu").new({ stock = stock, visuals = visuals, camera = { hold = function(_, frame) held += 1 end }, settle = function() applied += 1 end, party = party, join = function() joined += 1 end, play = function(kind) driven += 1 kindOf = kind end })
menu:open("Main")
check("the menu opens in the workshop with the car", menu:isOpen() and visuals.stage ~= nil and fake.services.Lighting.ClockTime == 0)
-- What is new, after a big update.
do
	local Updates, seen = load("src/shared/Updates"), {}
	for i, update in Updates.list do
		assert(#update.lines >= 1 and #update.lines <= 7 and not seen[update.version], update.version)
		seen[update.version] = true
		for _, line in update.lines do assert(#line[1] <= 32 and #line[2] <= 62, `{update.version}: {line[2]} is too long for the card`) end
		if update.number then assert(update.number <= Updates.number and update.number <= 200) end
	end
	local card = menu.screens.Main.update
	check("whoever has not read it is told what is new", (stock.settings.news or 0) == 0 and not card.isOpen)
	task.wait(1.1)
	check("once everything stands still", card.isOpen and card.card.Visible and stock.settings.news == Updates.number and Updates.list[card.at].number == Updates.number)
	card:turn(2) card:turn(1)
	menu:key(Key.Return)
	check("Enter puts it away and starts nothing", not card.isOpen and menu.room == "Main")
	task.wait(0.4)
	menu:go("Shop") menu:go("Main") task.wait(1.1)
	check("it comes once", not card.isOpen and not card.card.Visible)
	menu:go("Settings") menu:news() task.wait(1.1)
	check("and again when asked for, from the newest", card.at == 1 and card.isOpen and menu.room == "Main")
	menu:key(Key.B) task.wait(0.4)
	stock.settings.news = 0 menu.isNew = function() return true end
	menu:go("Shop") menu:go("Main") task.wait(1.1)
	check("a new player is not told what is new", not card.isOpen and stock.settings.news == Updates.number)
	menu.isNew = function() return false end
end
menu:key(Key.Return)
check("Play leads to the kinds of runs", menu.room == "Play" and driven == 0)
menu:key(Key.B)
menu:key(Key.Down) menu:key(Key.Down) menu:key(Key.Return)
check("multiplayer asks who is coming", menu.room == "Rooms" and driven == 0)
menu:key(Key.Return) task.wait(0.05)
check("quick join asks the server", asked[1][1] == "quick")
menu:key(Key.Down) menu:key(Key.Down)
local join = menu.screens.Rooms
join.box.Text = "BB" join.knock() task.wait(0.05)
check("a code has five letters", #asked == 1 and join.say.Text == "A code has five letters")
join.box.Text = "BBBBB" menu:key(Key.Return) task.wait(0.05)
check("a wrong one is said to be wrong", join.say.Text == "No room has that code", join.say.Text)
join.box.Text = "KDRGF" menu:key(Key.Return) task.wait(0.05)
local function member(n, name) return { serial = n, name = name, id = n, look = { car = "coupe" }, isDriving = false } end
local room = { code = "KDRGF", me = 1, host = 2, isPublic = false, settings = Rules.start(), phase = "Open", round = 0, members = { member(2, "Ann"), member(1, "Me") } }
party.room = room
menu:onRoom(room, nil) task.wait(0.05)
local lobby = menu.screens.Lobby
check("inside, the board by the door says who and what", menu.room == "Lobby" and lobby.code.Text == "KDRGF" and lobby.names[1].name.Text == "Ann" and lobby.names[1].note.Text == "host" and lobby.rows[1].value.Text == "Free cruise" and lobby.goText.Text == "WAIT" and lobby.names[1].does == "ride" and not lobby.names[1].kick.Visible)
local before = #asked
menu:key(Key.Right) task.wait(0.05)
check("a guest cannot change the rules", #asked == before)
menu:key(Key.Return) task.wait(0.05)
check("nor set off", #asked == before and driven == 0)
lobby.act("ride", room.members[1]) task.wait(0.05)
check("but may ask for a seat", asked[#asked][1] == "ride" and asked[#asked][2] == 2)
room.isOn = true menu:onRoom(room, room) menu:key(Key.Return) task.wait(0.05)
check("and join those who are out", lobby.goText.Text == "JOIN THEM" and joined == 1)
room.isOn = false
room.host = 1 menu:onRoom(room, room)
menu:key(Key.Right) task.wait(0.05)
check("the host can", asked[#asked][1] == "set" and asked[#asked][2] == "mode" and asked[#asked][3] == "Race")
room.settings.mode = "Race" menu:onRoom(room, room)
check("and starts the race", lobby.goText.Text == "START THE RACE")
menu:key(Key.Return) task.wait(0.05)
check("for everyone", asked[#asked][1] == "start" and driven == 0)
menu:key(Key.Backspace)
check("the workshop stays open to those in a room", menu.room == "Main" and menu.screens.Main.code.label.Text == "KDRGF")
menu:key(Key.Return)
check("and the door leads back to it", menu.room == "Lobby")
party.room = nil menu:onRoom(nil, room) task.wait(0.1)
check("sent off, one stands outside", menu.room == "Rooms")
menu:key(Key.Backspace)
check("back goes one step up", menu.room == "Main")
menu:key(Key.Down) menu:key(Key.Return)
check("Garage begins with the cars", menu.room == "Cars")
menu:key(Key.Two)
check("the second tab leads to the booth", menu.room == "Customize")
menu:key(Key.ButtonR2)
check("and the third to the tuning", menu.room == "Tuning")
menu:key(Key.ButtonL2)
local function frames(n) for _ = 1, n do menu:update(1 / 60) body.damage:update() task.wait() end end
menu:key(Key.Right) menu:key(Key.Right) menu:key(Key.Right) menu:key(Key.Right)
frames(20)
check("a plain colour goes on at once, for nothing", stock.garage.paint.body[1] == 178 and body.damage.options.color:ToHex():lower() == "b21a1a" and stock.cash == 2000)
menu:turnTab(2)
menu:choose(3)
frames(10)
check("a finish can be looked at first", body.paint.finish == "finish.matte" and stock.garage.paint.finish == "finish.gloss")
menu:key(Key.Return) frames(10)
check("then bought", stock.cash == 1500 and stock.garage.paint.finish == "finish.matte", stock.cash)
menu:choose(6) frames(10)
menu:key(Key.Return)
check("chrome is too dear", stock.cash == 1500 and stock.garage.paint.finish == "finish.matte")
menu:turnTab(1) frames(10)
check("and comes off again", body.paint.finish == "finish.matte")
menu:turnPage(4)
check("the bumper is on", count("Body", "bumper_front") > 5 and count("Body", "bumper_none") == 0)
menu:choose(3) task.wait(0.3)
check("a push bar takes it off", count("Body", "bumper_front") == 0 and count("Body", "bumper_none") > 5)
check("a push bar is held up against the car", count("Body", "bar_hoop") == 1 and stock.garage.parts.bar == "")
slow = 5
menu:key(Key.Return)
slow = 0
check("and stays when bought", stock.cash == 1050 and stock.garage.parts.bar == "bar.hoop")
menu:choose(4) task.wait(0.2) menu:turnPage(5) task.wait(0.2)
check("one that was not bought is taken off", count("Body", "bar_bash") == 0 and count("Body", "bar_hoop") == 1)
menu:turnPage(2) menu:choose(2) frames(6)
check("a wrap can be looked at", body.damage.options.livery ~= nil and stock.garage.paint.wrap == "")
Save.change(player, function(r) r.cash += 1700 end) stock.cash += 1700
menu:key(Key.Return) frames(6)
check("bought, its colours can be changed", stock.garage.paint.wrap == "wrap.Stripes" and stock.cash == 350)
-- The liveries that come with the game, in full colour.
do
	local before, new = table.clone(stock.garage.paint), table.clone(stock.garage.paint)
	local seen = {}
	for id in Catalog.printed do
		new.wrap = id
		local begun = os.clock()
		body:respray(new)
		for _ = 1, 100 do if body.damage.options.livery and body.damage.options.livery.pixels then break end task.wait() end
		local base = body.damage.paint.base
		assert(body.damage.options.livery and body.damage.options.livery.pixels, id)
		local colors, many, sum = {}, 0, 0
		for i = 0, buffer.len(base) - 4, 404 do
			local c = buffer.readu32(base, i)
			sum = (sum * 31 + c) % 2 ^ 40
			if not colors[c] then colors[c] = true many += 1 end
		end
		assert(many > 100 and not seen[sum], id .. " is not much of a picture")
		seen[sum] = true
		-- What is behind the drawing has a colour of its own.
		local function count(c) local n, all, v = 0, 0, body.damage.paint.views[3] for y = 0, v.h - 1, 3 do for x = 0, v.w - 1, 3 do all += 1 local at = ((v.v + y) * 1024 + v.u + x) * 4 if buffer.readu8(base, at) == c[1] and buffer.readu8(base, at + 1) == c[2] and buffer.readu8(base, at + 2) == c[3] then n += 1 end end end return n / all end
		local gloss = table.clone(new)
		gloss.finish, gloss.body, gloss.base = "finish.gloss", { 1, 250, 3 }, { 20, 20, 22 }
		body:respray(gloss)
		base = body.damage.paint.base
		local black = count({ 20, 20, 22 })
		assert(black > 0.04 and black < 0.8 and count({ 1, 250, 3 }) == 0, `{id} has {black} behind it`)
		gloss.base = { 178, 26, 26 }
		body:respray(gloss)
		base = body.damage.paint.base
		assert(count({ 178, 26, 26 }) >= black * 0.99 and count({ 20, 20, 22 }) < 0.01, id)
		check("a printed livery goes on at once, s", os.clock() - begun < 6, os.clock() - begun)
	end
	body:respray(before)
end
-- A livery that is a picture on Roblox: a quarter of the size, clear but for a red square in one corner of the left side.
do
	local pixels = buffer.create(512 * 512 * 4)
	for y = 0, 59 do for x = 0, 59 do buffer.writeu32(pixels, (y * 512 + x) * 4, 0xFF0000FF) end end
	fake.uploads[77] = { wide = 512, tall = 512, pixels = pixels }
	local many = { { car = "coupe", id = "Mine", name = "Mine", price = 100, image = 77 } }
	for i = 1, 8 do table.insert(many, { car = "coupe", id = "Lost" .. i, name = "Lost", price = 0, image = 1000 + i }) end
	Catalog.addPictures(many)
	fake.quiet = true
	Catalog.addPictures({ { car = "boat", id = "A", name = "A", price = 1, image = 1 }, { car = "coupe", id = "Mine", name = "Twice", price = 1, image = 2 }, { car = "coupe", id = "Camo", name = "Taken", price = 1, image = 3 }, { car = "coupe", id = "no good", name = "B", price = 1, image = 4 } })
	check("liveries of our own are for sale, bad lines are left out", Book.items["wrap.Mine"].price == 100 and Catalog.pictures["wrap.Mine"] == 77 and Catalog.pictures["wrap.A"] == nil and Catalog.pictures["wrap.Camo"] == nil and #Book.wraps == 24, #Book.wraps)
	local before = table.clone(stock.garage.paint)
	local new = table.clone(before)
	new.wrap = "wrap.Mine"
	body:respray(new)
	check("the car stays plain until the picture is here", body.damage.options.livery == nil)
	task.wait(0.3)
	local base, views = body.damage.paint.base, body.damage.paint.views
	local function red(view, x, y) local at = ((views[view].v + y) * 1024 + views[view].u + x) * 4 return buffer.readu8(base, at) == 255 and buffer.readu8(base, at + 1) == 0 end
	check("then it is on, blown up to size, on the left and nowhere else", red(1, 20, 20) and red(1, 100, 100) and not red(1, 200, 20) and not red(2, 20, 20) and not red(3, 20, 20))
	new.wrap = "wrap.Lost1"
	body:respray(new)
	task.wait(4)
	body:respray(new)
	check("one that Roblox does not give out leaves the car plain", body.damage.options.livery == nil and fake.bends.fetched == 4, fake.bends.fetched)
	fake.quiet = false
	menu:turnTab(1, true)
	for pick = 1, #Book.wraps do
		menu:choose(pick)
		local shown = false
		for k, tag in menu.screens.Customize.tags do shown = shown or (tag.frame.Visible and k + menu.screens.Customize.first == pick and tag.name.Text == Book.wraps[pick].name:upper()) end
		assert(shown, "nothing on the counter for wrap " .. pick)
	end
	check("a long row of wraps slides along", menu.screens.Customize.first == #Book.wraps - 7)
	for i = #Book.wraps, 1, -1 do if Catalog.pictures[Book.wraps[i].id] then table.remove(Book.wraps, i) end end
	menu:putBack()
	body:respray(before)
	menu:turnTab(1, true)
end
check("a full colour livery starts out on black", stock.garage.paint.base[1] == 20)
menu:turnTab(2) menu:choose(12) frames(6)
check("in any plain colour", menu.tab == 2 and stock.garage.paint.base[1] == 104)
do
	-- One of the full colour ones: a tab for what is behind the drawing, and it is saved.
	local was = table.clone(stock.garage.paint)
	stock.garage.owned["wrap.Dragon"] = true
	Save.get(player).garage.owned["wrap.Dragon"] = true
	menu:turnTab(1)
	for i, wrap in Book.wraps do if wrap.id == "wrap.Dragon" then menu:choose(i) end end
	check("another one keeps the colour", stock.garage.paint.wrap == "wrap.Dragon" and stock.garage.paint.base[1] == 104 and menu.screens.Customize.tabs[2] == "Colour behind it" and menu.screens.Customize.tabs[3] == nil)
	menu:turnTab(2) menu:choose(13) frames(20)
	check("and takes any other colour", stock.garage.paint.base[1] == 28 and body.damage.options.color:ToHex():lower() == "1c48a0" and stock.garage.paint.body[1] == was.body[1])
	menu:turnTab(1) menu:choose(1)
	stock:paint(was) menu:putBack() menu:turnTab(1, true) frames(6)
	stock.garage.owned["wrap.Dragon"] = nil -- the rest of this expects it to be for sale
	Save.get(player).garage.owned["wrap.Dragon"] = nil
end
for page = 1, #Book.pages do
	menu:turnPage(page)
	for tab = 1, 5 do menu:turnTab(tab) for pick = 1, 17 do menu:choose(pick) end end
end
check("every page, tab and tag can be reached", true)
-- The pass for the light under the car, tried on without owning it.
menu:turnPage(1) menu:turnTab(6) frames(2)
menu:choose(15) frames(8)
check("underglow can be looked at, but not kept", lit[1] == 92 and stock.garage.paint.under[1] == 20)
Save.get(player).garage.passes.glow = true -- the server knows first, and its answers say so
stock.garage.passes.glow = true
menu:choose(13) frames(8)
check("and kept with the pass", lit[1] == 28 and stock.garage.paint.under[1] == 28, `{lit[1]} {stock.garage.paint.under[1]}`)
stock.garage.passes.glow, Save.get(player).garage.passes.glow = nil, nil
stock:paint(stock.garage.paint)
menu:turnPage(3) menu:choose(9) task.wait(0.3)
check("VIP wheels can be tried on", count("WheelA", "wheels_crown") >= 2 and stock.garage.parts.wheels == "wheels.stock")
local cashBefore = stock.cash
menu:take()
check("but not bought with cash", stock.cash == cashBefore and stock.garage.parts.wheels == "wheels.stock")
menu:key(Key.Backspace)
frames(6)
check("leaving puts everything back", menu.room == "Main" and body.paint.wrap == "wrap.Stripes" and body.paint.finish == "finish.matte")
menu:go("Shop") frames(10) task.wait(0.3)
check("the shop opens on the first offer", menu.room == "Shop" and menu.screens.Shop.title.Text == "2X CASH" and menu.screens.Shop.label.Text == "NOT ON SALE YET")
menu:key(Key.Down) frames(12) task.wait(0.4)
check("VIP is shown on the car", body.paint.finish == "finish.candy" and count("WheelA", "wheels_crown") >= 2 and stock.garage.paint.finish == "finish.matte" and body.plate.isGold)
menu:key(Key.Down) frames(12) task.wait(0.4)
check("and comes off again for the next", count("WheelA", "wheels_crown") == 0 and lit[1] == 92 and body.paint.finish == "finish.matte" and not body.plate.isGold)
menu:key(Key.Down) frames(12)
check("the plate shows a sample", written == "SLIDE 86" and lit[1] == 20)
for _ = 1, 8 do menu:key(Key.Down) menu:key(Key.Return) frames(2) end
menu:go("Main") frames(8)
check("nothing of it stays", body.paint.finish == "finish.matte" and body.plate.text == "SST 001" and lit[1] == 20)
menu:go("Settings") menu:key(Key.Down) menu:key(Key.Right)
check("a setting changes at once", stock.settings.traffic == 2 and applied == 1)
do
	local stood = 0
	local real = visuals.stand
	visuals.stand = function(...) stood += 1 if real then return real(...) end end
	menu:go("Tuning")
	local on = menu.screens.Tuning
	on.show(1)
	menu:key(Key.Down) menu:key(Key.Down) menu:key(Key.Down) menu:key(Key.Left) menu:key(Key.Left)
	check("the car is let down in the tuning room", stock.garage.setup.front == -2 and stood == 2 and on.rows[4].value.Text == "-2 cm" and on.rows[1].value.Text == "100%")
	menu:key(Key.Up) menu:key(Key.Up) menu:key(Key.Left)
	check("and the brakes go to the back", on.rows[2].value.Text == "65% front" and stood == 2, on.rows[2].value.Text)
	menu:key(Key.B)
	visuals.stand = real
end
menu:go("Credits") menu:key(Key.B)
check("one step up, to the settings", menu.room == "Settings")
do
	-- The keys: a page of their own, and each can be another one.
	local room, Keys = menu.screens.Settings, load("src/shared/Garage/Keys")
	room.show(6)
	check("every key is there, and a way back", #room.rows == #Keys.list + 1 and room.rows[1].cap.Text == "W", #room.rows)
	menu:key(Key.Return)
	check("it asks for one", room.rows[1].cap.Text == "...")
	menu:key(Key.B)
	check("and takes it, even the one that goes back", menu.room == "Settings" and room.rows[1].cap.Text == "B" and stock.settings.key_gas == Key.B.Value and stock.settings.key_bug == Key.W.Value)
	room.rows[#room.rows].run()
	check("back to how they came", stock.settings.key_gas == Key.W.Value and room.rows[1].cap.Text == "W")
	menu:key(Key.Down) menu:key(Key.Return) menu:key(Key.Backspace)
	check("or leaves it", room.rows[2].cap.Text == "S" and menu.room == "Settings")
	room.show(1)
end
for button, on in pressed do if on.Activated and button == menu.screens.Settings.back then on.Activated() break end end
check("and so does the button", menu.room == "Main")
do
	local S = load("src/client/Style")
	local old = S.accent
	local root = Instance.new("Folder")
	local label = S.words(root, "x", 20, S.bold, S.accent, 0, 0, 10)
	check("another accent colours in what is there", S.setAccent(1, root) and S.accent ~= old and label.TextColor3 == S.accent and not S.setAccent(1, root))
	S.setAccent(0, root)
	check("and back", label.TextColor3 == old)
end
local until_ = os.clock() + 20
task.wait(0.5)
while next(stock.waiting) and os.clock() < until_ do task.wait(0.2) end
task.wait(1.6)
while next(stock.waiting) and os.clock() < until_ do task.wait(0.2) end
menu:go("Play") menu:key(Key.Right)
menu:key(Key.Return)
check("and out onto the road", kindOf == "Highway" and driven == 1 and not menu:isOpen() and visuals.stage == nil and fake.services.Lighting.ClockTime == 15.4)
local record = Save.get(player)
local differ = 0
for slot, id in stock.garage.parts do if record.garage.parts[slot] ~= id then differ += 1 end end
for name, value in stock.garage.paint do
	local other = record.garage.paint[name]
	if type(value) == "table" then for i = 1, 3 do if value[i] ~= other[i] then differ += 1 end end elseif value ~= other then differ += 1 end
end
check("the server knows all of it", differ == 0 and record.garage.parts.bar == "bar.hoop" and record.garage.paint.wrap == "wrap.Stripes" and record.settings.traffic == 2 and record.garage.setup.front == -2 and record.garage.setup.bias == -2 and record.cash == 350, differ)
Save.leave(player)
local again = newPlayer(7)
Save.load(again)
check("and so does the save", Save.get(again).garage.parts.bar == "bar.hoop" and Save.get(again).garage.owned["finish.matte"] and Save.get(again).settings.traffic == 2)
-- ---------------------------------------------------------------- Letters on a plate
local v, Vector3, CFrame = vector.create, roblox.Vector3, roblox.CFrame
local function plate(bend, turn)
	local all = {}
	for i = 0, 10 do for k = 0, 3 do for _, z in { 0, 0.01 } do
		local x, y = -0.22 + i * 0.044, 0.442 + k * 0.0387
		table.insert(all, v(x * math.cos(turn), y, 2.107 + z + bend * (x / 0.22) ^ 2 - x * math.sin(turn)))
	end end end
	return all
end
local at = CarBody.flat(plate(0, 0), 1)
check("letters lie on a flat plate", (at.Position - Vector3.new(0, 0.5, 2.120) / 0.28).Magnitude < 0.02 and at.LookVector.Z < -0.999, at.Position)
at = CarBody.flat(plate(-0.08, 0.5), 1)
check("and turn with a bent one", math.abs(math.asin(at.RightVector.Z) + 0.5) < 0.06 and at.Position.Magnitude < 9)
check("but not with one that is gone", CarBody.flat({ v(0, 1, 2), v(0, 1, 2) }, 1) == nil)
local signs = 0
for _, sign in body.signs do signs += 1 assert(sign.piece.part.Size.X < 0.45 / 0.28 and sign.piece.part.Transparency == 1) sign.known.isBent, sign.known.positions = true, plate(-0.05, 0.2) end
body:follow()
check("letters never grow with the plate", signs == 2 and body.signs[1].piece.part.Size.X < 0.45 / 0.28 and body.signs[1].piece.offset ~= body.signs[1].home)
for _, sign in body.signs do sign.known.isBent, sign.known.hidden = false, { [1] = v(0, 0, 0) } end
body:follow()
check("and vanish when it falls off", not body.signs[1].label.Visible)
for _, sign in body.signs do sign.known.hidden = {} end
body:follow()
check("until it is repaired", body.signs[1].label.Visible and body.signs[1].piece.offset == body.signs[1].home)
-- The tubes under the car, against the lowest points of the body's own paint near them.
load("src/client/Underglow").new(body)
local tubes, off = 0, 0
local Shape, under = load("src/shared/Damage/Shape"), {}
for i = 1, 5 do
	local text = fs.readFile(`src/shared/CarMesh/Body_Paint{i}.luau`):match('"(.-)"')
	local shape = Shape.decode(fake.decode(text))
	for _, f in shape.faces do table.insert(under, { shape.positions[f[1]], shape.positions[f[2]], shape.positions[f[3]] }) end
end
for _, piece in body.groups.Body do
	if piece.part.Name == "Underglow" then
		tubes += 1
		for _, share in { -0.5, 0, 0.5 } do
			local size = piece.part.Size
			local at = (piece.offset * CFrame.new(if size.X > size.Z then size.X * share else 0, 0, if size.Z > size.X then size.Z * share else 0)).Position * 0.28
			-- The lowest face straight above or below that spot.
			local y = math.huge
			for _, f in under do
				local a, b, c = f[1], f[2], f[3]
				local d = (b.z - c.z) * (a.x - c.x) + (c.x - b.x) * (a.z - c.z)
				if math.abs(d) > 1e-9 then
					local u = ((b.z - c.z) * (at.X - c.x) + (c.x - b.x) * (at.Z - c.z)) / d
					local w = ((c.z - a.z) * (at.X - c.x) + (a.x - c.x) * (at.Z - c.z)) / d
					if u >= 0 and w >= 0 and u + w <= 1 then y = math.min(y, u * a.y + w * b.y + (1 - u - w) * c.y) end
				end
			end
			off = math.max(off, math.abs(at.Y - y))
		end
	end
end
check("the tubes touch the body", tubes == 4 and off < 0.004, off)
body:clear(true)
check("the driver can see out", body.byMaterial.Glass[1].Transparency > 0.9)
body:clear(false)
check("and it is tinted from outside", body.byMaterial.Glass[1].Transparency < 0.7)
print("all checks passed")

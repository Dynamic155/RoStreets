--!strict
-- The menus: what is written over the workshop, and moving about in it. The rooms are in Garage, the goods in
-- Shared/Garage/Catalog, and what this player has in Stock.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Cars = require(Shared.Garage.Cars)
local Cargo = require(Shared.Vehicle.Cargo)
local Catalog = require(Shared.Garage.Catalog)
local Offers = require(Shared.Garage.Offers)
local Options = require(Shared.Garage.Options)
local Goal = require(Shared.Scoring.Goal)
local Modes = require(Shared.Scoring.Modes)
local Trailers = require(Shared.Garage.Trailers)
local Tune = require(Shared.Vehicle.Tune)
local Garage = require("./Garage")
local Market = require("./Market")
local CarsRoom = require("./CarsRoom")
local GuideRoom = require("./GuideRoom")
local LobbyRoom = require("./LobbyRoom")
local RecordsRoom = require("./RecordsRoom")
local ShopRoom = require("./ShopRoom")
local StoryRoom = require("./StoryRoom")
local TodayRoom = require("./TodayRoom")
local TuneRoom = require("./TuneRoom")
local Style = require("./Style")
local Views = require("./Views")
local Sky = require("./Sky")
local Burst = require("./Burst")
local Sounds = require("./Sounds")
local Swipe = require("./Swipe")

local Menu = {}
Menu.__index = Menu

local Key = Enum.KeyCode
local MARGIN = 64
local BUTTON_Y = 66
local rgb = Color3.fromRGB
local CENTER, RIGHT = Enum.TextXAlignment.Center, Enum.TextXAlignment.Right

-- The camera for each page of the booth: eye and look in metres, in the car's own frame (x right, y up, -z ahead).
-- Where to look from for shelves that every car has.
local INSTEAD: { [string]: string } = {
	tires = "wheels", canards = "front", flaps = "wheels", topper = "roof", top = "roof", pod = "hood", antenna = "roof", tail = "rear", mascot = "hood", lashes = "front", charm = "plush", sticker = "plate", lamps = "front", underfx = "under", flame = "exhaust", smoke = "rear",
}
type View = { eye: Vector3, look: Vector3, fov: number?, open: { [string]: number }? }
local VIEWS: { [string]: { [string]: View } } = {}
VIEWS.coupe = {
	paint = { eye = Vector3.new(-3.7, 1.35, -3.9), look = Vector3.new(0, 0.55, -0.1) },
	wraps = { eye = Vector3.new(-4.4, 1.5, -1.6), look = Vector3.new(0, 0.55, 0) },
	wheels = { eye = Vector3.new(-3.1, 0.62, -2.5), look = Vector3.new(-0.7, 0.36, -1.35) },
	front = { eye = Vector3.new(-1.7, 0.95, -4.7), look = Vector3.new(0, 0.50, -1.4) },
	hood = { eye = Vector3.new(-1.7, 1.75, -3.9), look = Vector3.new(0, 0.70, -1.0) },
	sides = { eye = Vector3.new(-4.3, 0.85, -1.2), look = Vector3.new(0, 0.50, 0) },
	roof = { eye = Vector3.new(-2.6, 2.1, -3.5), look = Vector3.new(0, 1.15, -0.1) },
	charm = { eye = Vector3.new(-0.7, 1.38, -2.0), look = Vector3.new(0, 1.0, -0.45) },
	rear = { eye = Vector3.new(-2.4, 1.35, 4.4), look = Vector3.new(0, 0.72, 1.4) },
	cabin = { eye = Vector3.new(-2.2, 1.35, 0.55), look = Vector3.new(0.1, 0.75, -0.35), open = { DoorLeft = 1.05 } },
	banner = { eye = Vector3.new(-1.3, 1.45, -3.6), look = Vector3.new(0, 1.0, -0.2) },
	plush = { eye = Vector3.new(-1.3, 1.55, 3.0), look = Vector3.new(0.1, 0.95, 0.8) },
	shop = { eye = Vector3.new(-3.9, 1.35, -3.7), look = Vector3.new(0, 0.55, 0) },
	under = { eye = Vector3.new(-4.1, 0.75, -2.9), look = Vector3.new(0, 0.35, 0) },
	plate = { eye = Vector3.new(-0.75, 0.85, 4.1), look = Vector3.new(0.12, 0.48, 2.0) },
	engine = { eye = Vector3.new(-1.5, 2.05, -3.7), look = Vector3.new(0, 0.60, -1.3), open = { Hood = 1.0 } },
	charger = { eye = Vector3.new(-0.95, 2.1, -3.5), look = Vector3.new(0.05, 0.62, -1.4), open = { Hood = 1.0 } },
	blower = { eye = Vector3.new(-1.7, 1.75, -3.9), look = Vector3.new(0, 0.75, -1.0) },
	exhaust = { eye = Vector3.new(1.9, 0.95, 4.2), look = Vector3.new(0.1, 0.42, 1.7) },
	nitro = { eye = Vector3.new(-1.2, 1.95, 3.9), look = Vector3.new(0, 0.62, 1.4), open = { Boot = 1.05 } },
}
VIEWS.truck = {
	paint = { eye = Vector3.new(-4.1, 1.7, -4.4), look = Vector3.new(0, 0.85, -0.1) },
	wraps = { eye = Vector3.new(-4.2, 1.8, -2.4), look = Vector3.new(0, 0.80, 0) },
	wheels = { eye = Vector3.new(-3.3, 0.75, -2.9), look = Vector3.new(-0.8, 0.44, -1.65) },
	front = { eye = Vector3.new(-2.1, 1.3, -4.9), look = Vector3.new(0, 0.72, -1.9) },
	hood = { eye = Vector3.new(-2.0, 2.15, -4.4), look = Vector3.new(0, 0.95, -1.4) },
	roof = { eye = Vector3.new(-2.6, 2.4, -3.9), look = Vector3.new(0, 1.45, -0.5) },
	sides = { eye = Vector3.new(-4.2, 1.0, -1.6), look = Vector3.new(0, 0.65, 0) },
	bed = { eye = Vector3.new(-2.9, 2.6, 4.7), look = Vector3.new(0, 0.95, 1.6) },
	tow = { eye = Vector3.new(-1.5, 1.05, 4.9), look = Vector3.new(0, 0.55, 2.7) },
	cabin = { eye = Vector3.new(-2.5, 1.75, 0.35), look = Vector3.new(0.1, 1.05, -0.25), open = { DoorLeft = 1.1 } },
	plush = { eye = Vector3.new(-1.1, 1.75, -2.2), look = Vector3.new(0, 1.18, -0.75) },
	cage = { eye = Vector3.new(-1.9, 1.9, 2.4), look = Vector3.new(0.1, 1.25, 0.6) },
	shop = { eye = Vector3.new(-4.2, 1.7, -4.3), look = Vector3.new(0, 0.85, 0) },
	under = { eye = Vector3.new(-4.2, 1.0, -3.4), look = Vector3.new(0, 0.55, 0) },
	plate = { eye = Vector3.new(-0.9, 1.0, 4.9), look = Vector3.new(0.12, 0.62, 2.8) },
	engine = { eye = Vector3.new(-1.6, 2.5, -4.3), look = Vector3.new(0, 0.85, -1.6), open = { Hood = 0.9 } },
	charger = { eye = Vector3.new(-1.0, 2.5, -4.0), look = Vector3.new(0.05, 0.85, -1.75), open = { Hood = 0.9 } },
	blower = { eye = Vector3.new(-1.9, 2.1, -4.3), look = Vector3.new(0, 1.0, -1.5) },
	exhaust = { eye = Vector3.new(3.3, 1.5, 4.5), look = Vector3.new(0.1, 0.80, 1.6) },
	chassis = { eye = Vector3.new(-4.4, 0.55, -2.6), look = Vector3.new(0, 0.55, 0) },
	nitro = { eye = Vector3.new(-1.9, 1.9, 2.6), look = Vector3.new(0, 1.0, 0.7) },
}

-- parts: stock, visuals, camera, play (starts driving; called behind the swipe).
function Menu.new(parts: any)
	local gui = Style.screen("Menu", 20)
	local isTouch = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
	local self: any = setmetatable({
		stock = parts.stock,
		visuals = parts.visuals,
		camera = parts.camera,
		play = parts.play,
		report = parts.report or function() end, -- something is broken
		learn = parts.learn or function() end, -- the driving lesson comes with the next drive
		party = parts.party,
		join = parts.join or function() end, -- out to the others, who are on the road already
		-- Rolls a car onto the stage; yields until it stands there. Filled in by Main.
		showCar = parts.showCar or function(_id: string) end,
		settle = parts.settle or function() end, -- applies changed settings
		isTouch = isTouch,
		gui = gui,
		room = nil :: string?,
		screens = {} :: { [string]: any },
		-- In the booth.
		page = 1, tab = 1, pick = 1,
		trying = nil :: any, -- parts and paint that are being looked at
		spin = 0, -- how far the camera was turned around the car
		tilt = 0,
	}, Menu)
	self:tag()
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	parts.stock.onChange = function()
		self:count()
		if self.room == "Cars" then
			self.screens.Cars.refresh()
		end
		if self.room == "Customize" then
			self:refresh()
		elseif self.room == "Shop" then
			self.screens.Shop.refresh()
		end
	end
	return self
end

-- ---------------------------------------------------------------- Bits every screen uses

-- The price tag with the cash on it, hung in the corner.
function Menu.tag(self: any)
	local corner = Style.corner(self.gui, 1, 0, 300, 130)
	local tag = Style.make("Frame", corner, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -44, 0, 34), Size = UDim2.fromOffset(200, 62), BackgroundColor3 = Style.paper, Rotation = 2.5 })
	Style.make("Frame", tag, { Position = UDim2.fromOffset(13, 24), Size = UDim2.fromOffset(14, 14), BackgroundColor3 = Style.ink, Rotation = 45 })
	self.money = Style.words(tag, "", 34, Style.marker, Style.ink, 38, 9, 148, { TextXAlignment = RIGHT })
	-- What to save for next, on a second bit of paper. Only in the first room; elsewhere the way out hangs there.
	local want = Style.make("Frame", corner, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -44, 0, 106), Size = UDim2.fromOffset(230, 66), BackgroundColor3 = Style.shade, Rotation = -1.5, Visible = false })
	self.wants = Style.words(want, "", 17, Style.bold, Style.ink, 14, 6, 204, { TextTruncate = Enum.TextTruncate.AtEnd })
	self.wantsMore = Style.words(want, "", 17, Style.marker, Style.red, 14, 27, 204)
	local bar = Style.make("Frame", want, { Position = UDim2.fromOffset(14, 52), Size = UDim2.fromOffset(202, 6), BackgroundColor3 = Style.paper })
	self.wantsFill = Style.make("Frame", bar, { Size = UDim2.fromScale(0, 1), BackgroundColor3 = Style.blue })
	self.want = want
	self:count()
end

-- The figure on the tag runs up or down to what it is now.
function Menu.roll(self: any, cash: number)
	local from = self.shownCash or cash
	self.shownCash, self.rolls = cash, (self.rolls or 0) + 1
	local mine = self.rolls
	if from == cash or not self.gui.Enabled then
		self.money.Text = `${Style.count(cash)}`
		return
	end
	self.money.Parent.Rotation = 7
	Style.move(self.money.Parent, 0.5, { Rotation = 2.5 }, Enum.EasingStyle.Back)
	task.spawn(function()
		local start = os.clock()
		while self.rolls == mine do
			local t = math.min((os.clock() - start) / 0.7, 1)
			self.money.Text = `${Style.count(from + (cash - from) * (1 - (1 - t) ^ 3))}`
			if t >= 1 then
				return
			end
			task.wait()
		end
	end)
end

function Menu.count(self: any)
	local cash = self.stock.cash
	self:roll(cash)
	local goal = Goal.next(self.stock.garages, self.stock.garage)
	self.want.Visible = goal ~= nil and self.room == "Main"
	if goal then
		self.wants.Text = `Next: {goal.name}`
		self.wantsMore.Text = if cash >= goal.price then "you can afford it" else `${Style.count(goal.price - cash)} to go`
		self.wantsFill.Size = UDim2.fromScale(math.clamp(cash / goal.price, 0, 1), 1)
	end
end

local function screen(self: any, name: string): any
	local root = Style.make("Frame", self.gui, { Name = name, BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Visible = false })
	local made = { root = root, corners = {} }
	self.screens[name] = made
	if name ~= "Main" then
		-- The way out, in the same place everywhere: under the cash, in red.
		local place = Style.corner(self.gui, 1, 0, 300, 190)
		place.Parent = root
		local back = Style.make("TextButton", place, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -44, 0, 112), Size = UDim2.fromOffset(200, 54), Rotation = -1, ZIndex = 6 })
		local strip = Style.strip(back, Style.red, 41, { Size = UDim2.fromScale(1, 1), ZIndex = 6 })
		Style.words(back, "< Back", 28, Style.black, Style.chalk, 0, 9, if self.isTouch then 200 else 158, { TextXAlignment = CENTER, ZIndex = 7 })
		if not self.isTouch then
			-- The key that does the same, on a small cap.
			local cap = Style.make("Frame", back, { Position = UDim2.fromOffset(148, 12), Size = UDim2.fromOffset(30, 30), BackgroundColor3 = Style.chalk, ZIndex = 7 })
			Style.words(cap, "B", 21, Style.black, Style.ink, 0, 2, 30, { TextXAlignment = CENTER, ZIndex = 8 })
		end
		back.MouseEnter:Connect(function()
			Style.paint(strip, Style.ink)
		end)
		back.MouseLeave:Connect(function()
			Style.paint(strip, Style.red)
		end)
		back.Activated:Connect(function()
			Sounds.play("back")
			self:go(if name == "Join" then "Rooms" elseif name == "Rooms" or name == "Solo" then "Play" elseif name == "Story" then "Solo" else "Main", true)
		end)
		made.back = back
	end
	return made
end

local function corner(self: any, on: any, ax: number, ay: number, w: number, h: number): any
	local frame = Style.corner(self.gui, ax, ay, w, h)
	frame.Parent = on.root
	return frame
end

-- A column of big words with a strip of tape behind the chosen one.
type Entry = { name: string, note: string?, run: (() -> ())?, isLocked: boolean? }
local function column(parent: any, entries: { Entry }, y: number, size: number, step: number, onPick: (number) -> (), onRun: (number) -> ()): any
	local tape = Style.strip(parent, Style.tape, 12, { Size = UDim2.fromOffset(200, step - 6), Position = UDim2.fromOffset(MARGIN - 22, y), Rotation = -1 })
	local note = Style.words(parent, "", math.floor(size * 0.52), Style.marker, Style.chalk, 0, 0, 340, { Rotation = -4, ZIndex = 3 })
	Style.edge(note)
	local list: any = { entries = entries, at = 0, labels = {}, tape = tape, note = note }
	for i, entry in entries do
		local label = Style.make("TextButton", parent, {
			Text = entry.name, TextSize = size, FontFace = Style.black, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 2,
			Position = UDim2.fromOffset(MARGIN, y + (i - 1) * step), Size = UDim2.fromOffset(math.max(180, #entry.name * size * 0.56), step - 6),
		})
		Style.edge(label)
		if entry.isLocked then
			label.TextColor3 = Style.grey
			Style.make("Frame", label, { Position = UDim2.fromScale(-0.02, 0.56), Size = UDim2.new(0, #entry.name * size * 0.44, 0, 4), BackgroundColor3 = Style.red, Rotation = -2, ZIndex = 3 })
		end
		label.MouseEnter:Connect(function()
			onPick(i)
		end)
		label.Activated:Connect(function()
			Sounds.play(if entry.isLocked then "no" else "click")
			onPick(i)
			onRun(i)
		end)
		list.labels[i] = label
	end
	-- Moves the tape. Returns whether that was a change.
	function list.choose(i: number, isAtOnce: boolean?): boolean
		if i == list.at then
			return false
		end
		if not isAtOnce then
			Sounds.play("hover", nil, 0.7)
		end
		local old = list.labels[list.at]
		if old then
			old.TextColor3 = if entries[list.at].isLocked then Style.grey else Style.chalk
			old:FindFirstChildOfClass("UIStroke").Enabled = true
			Style.move(old, 0.18, { Position = UDim2.fromOffset(MARGIN, y + (list.at - 1) * step) })
		end
		list.at = i
		local label, entry = list.labels[i], entries[i]
		label.TextColor3 = Style.ink
		label:FindFirstChildOfClass("UIStroke").Enabled = false
		local width = #entry.name * size * 0.50 + 54
		local goal = { Position = UDim2.fromOffset(MARGIN - 22, y + (i - 1) * step), Size = UDim2.fromOffset(width, step - 6), Rotation = if i % 2 == 0 then 0.8 else -1 }
		if isAtOnce then
			for key, value in goal do
				tape[key] = value
			end
		else
			Style.move(tape, 0.18, goal)
			Style.move(label, 0.18, { Position = UDim2.fromOffset(MARGIN + 8, y + (i - 1) * step) })
		end
		note.Text = entry.note or ""
		note.Position = UDim2.fromOffset(MARGIN + width + 2, y + (i - 1) * step + step * 0.10)
		return true
	end
	return list
end

local function hint(parent: any, text: string)
	Style.edge(Style.words(parent, text, 17, Style.text, Style.chalk, MARGIN, 0, 900))
end

-- ---------------------------------------------------------------- Main, Play, Credits

local function buildList(self: any, name: string, title: string, titleSize: number, entries: { Entry }, y: number)
	local on = screen(self, name)
	local top = corner(self, on, 0, 0, 760, 720)
	-- A second line is set in a little, as one would write it on a wall.
	for i, words in string.split(title, "\n") do
		Style.edge(Style.words(top, words, titleSize, Style.marker, Style.chalk, MARGIN - 6 + (i - 1) * 70, 36 + (i - 1) * titleSize * 1.0, 700, { Rotation = -2 }), 2)
	end
	local isLong = #entries > 6
	on.list = column(top, entries, y, if #entries > 9 then 34 elseif #entries > 8 then 36 elseif #entries > 7 then 40 elseif isLong then 44 else 50, if #entries > 9 then 43 elseif #entries > 8 then 46 elseif #entries > 7 then 52 elseif isLong then 59 else 68, function(i)
		on.list.choose(i)
	end, function(i)
		local run = entries[i].run
		if run then
			run()
		end
	end)
	on.list.choose(1, true)
	function on.open()
		if name ~= "Main" then
			on.list.choose(1, true)
		end
	end
	function on.key(key: Enum.KeyCode)
		local at, n = on.list.at, #entries
		if key == Key.Down or key == Key.S or key == Key.DPadDown then
			on.list.choose(at % n + 1)
		elseif key == Key.Up or key == Key.W or key == Key.DPadUp then
			on.list.choose((at - 2) % n + 1)
		elseif key == Key.Return or key == Key.Space or key == Key.ButtonA then
			local run = entries[at].run
			if run then
				run()
			end
		elseif (key == Key.Escape or key == Key.Backspace or key == Key.ButtonB) and name ~= "Main" then
			self:go(if name == "Rooms" then "Play" else "Main", true)
		end
	end
	if not self.isTouch then
		hint(corner(self, on, 0, 1, 900, 60), if name == "Main" then "Arrows to choose     Enter to go" else "Arrows to choose     Enter to go     B to go back")
	end
	return on, top
end

local CREDITS = {
	{ "Game", "Vixiie" },
	{ "Car handling based on", "Vehicle Fundamentals by Prototype Everything" },
	{ "Typefaces", "Titillium Web, Permanent Marker" },
	{ "Test driver", "the cat on the rear shelf" },
}

local function build(self: any, name: string)
	if name == "Main" then
		buildList(self, "Main", "Slipstream\nStreets", 76, {
			{ name = "Play", note = "one more run", run = function() self:go("Play") end },
			{ name = "Cars", note = "keys on the hook", run = function() self:go("Cars") end },
			{ name = "Customize", note = "she needs work", run = function() self:go("Customize") end },
			{ name = "Tuning", note = "brakes, height, springs", run = function() self:go("Tuning") end },
			{ name = "Shop", note = "for Robux", run = function() self:go("Shop") end },
			{ name = "Today", note = "three small jobs", run = function() self:go("Today") end },
			{ name = "Records", note = "who is the fastest?", run = function() self:go("Records") end },
			{ name = "Settings", note = "mind the fuse box", run = function() self:go("Settings") end },
			{ name = "Report a bug", note = "what broke?", run = function() self.report() end },
			{ name = "Credits", note = "who did this?", run = function() self:go("Credits") end },
		}, 224)
	elseif name == "Play" then
		buildList(self, "Play", "Which door?", 52, {
			{ name = "Singleplayer", note = "door's open", run = function() self:go("Solo") end },
			{ name = "Multiplayer", note = "bring friends", run = function() self:go(if self.party and self.party:isIn() then "Lobby" else "Rooms") end },
			{ name = "How to play", note = "read the manual", run = function() self:go("Guide") end },
			{ name = "Back", run = function() self:go("Main", true) end },
		}, 200)
	elseif name == "Solo" then
		local entries: { Entry } = {}
		table.insert(entries, { name = "Night Shift", note = "the phone rings", run = function() self:go("Story") end })
		for _, mode in Modes.list do
			entries[#entries + 1] = { name = mode.name, note = mode.note, run = function() self:drive(mode.id) end }
		end
		table.insert(entries, { name = "Back", run = function() self:go("Play", true) end })
		buildList(self, "Solo", "What kind of run?", 52, entries, 200)
	elseif name == "Rooms" then
		local on
		local isBusy = false
		-- Once the server has told of the room, the menu goes there by itself.
		local function ask(action: string)
			if isBusy then
				return
			end
			isBusy = true
			on.say.Text = "One moment"
			task.spawn(function()
				local ok, problem = self.party:ask(action)
				isBusy = false
				on.say.Text = if ok then "" else problem or "That did not work"
				if not ok then
					Sounds.play("no")
				end
			end)
		end
		on = buildList(self, "Rooms", "Who is coming?", 52, {
			{ name = "Quick join", note = "whoever is about", run = function() ask("quick") end },
			{ name = "Host a room", note = "friends with the code", run = function() ask("create") end },
			{ name = "Join with a code", note = "five letters", run = function() self:go("Join") end },
			{ name = "Back", run = function() self:go("Play", true) end },
		}, 200)
		on.say = Style.words(corner(self, on, 0, 0, 760, 560), "", 26, Style.marker, Style.tape, MARGIN, 500, 640, { Rotation = -1 })
		Style.edge(on.say)
		local open = on.open
		function on.open()
			open()
			on.say.Text = ""
		end
	elseif name == "Join" then
		LobbyRoom.buildJoin(self, { screen = screen, corner = corner, column = column, hint = hint })
	elseif name == "Lobby" then
		LobbyRoom.build(self, { screen = screen, corner = corner, column = column, hint = hint })
	elseif name == "Cars" then
		CarsRoom.build(self, { screen = screen, corner = corner, column = column, hint = hint })
	elseif name == "Tuning" then
		TuneRoom.build(self, { screen = screen, corner = corner, column = column, hint = hint })
	elseif name == "Shop" then
		ShopRoom.build(self, { screen = screen, corner = corner, column = column, hint = hint })
	elseif name == "Guide" then
		GuideRoom.build(self, { screen = screen, corner = corner, column = column, hint = hint })
	elseif name == "Story" then
		StoryRoom.build(self, { screen = screen, corner = corner, column = column, hint = hint })
	elseif name == "Today" then
		TodayRoom.build(self, { screen = screen, corner = corner, column = column, hint = hint })
	elseif name == "Records" then
		RecordsRoom.build(self, { screen = screen, corner = corner, column = column, hint = hint })
	elseif name == "Credits" then
		local on = screen(self, name)
		local top = corner(self, on, 0, 0, 760, 720)
		for i, line in CREDITS do
			local y = 92 + (i - 1) * 104
			Style.edge(Style.words(top, line[1], 20, Style.text, Style.tape, MARGIN, y, 500))
			Style.edge(Style.words(top, line[2], if #line[2] > 24 then 28 else 40, Style.black, Style.chalk, MARGIN, y + 24, 640))
		end
		on.list = column(top, { { name = "Back", run = function() self:go("Main", true) end } }, 560, 38, 56, function() end, function()
			self:go("Main", true)
		end)
		on.list.choose(1, true)
		function on.key(key: Enum.KeyCode)
			if key == Key.Return or key == Key.Escape or key == Key.Backspace or key == Key.ButtonB or key == Key.ButtonA or key == Key.Space then
				self:go("Main", true)
			end
		end
	elseif name == "Settings" then
		self:buildSettings()
	elseif name == "Customize" then
		self:buildBooth()
	end
end

-- ---------------------------------------------------------------- Settings

-- A form on a clipboard, the current line gone over with a highlighter.
function Menu.buildSettings(self: any)
	local on = screen(self, "Settings")
	local side = corner(self, on, 0, 0.5, 700, 700)
	local count = #Options.list
	local W, STEP = 560, math.min(36, 512 // count)
	local board = Style.make("Frame", side, { Position = UDim2.fromOffset(44, 30), Size = UDim2.fromOffset(W + 44, 640), BackgroundColor3 = rgb(118, 82, 50), Rotation = -0.8 })
	Style.make("Frame", board, { Position = UDim2.fromOffset(14, 22), Size = UDim2.fromOffset(W + 16, 604), BackgroundColor3 = Style.paper })
	Style.make("Frame", board, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, -10), Size = UDim2.fromOffset(150, 44), BackgroundColor3 = rgb(132, 134, 136), ZIndex = 4 })
	Style.make("Frame", board, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 22), Size = UDim2.fromOffset(170, 10), BackgroundColor3 = rgb(94, 96, 98), ZIndex = 4 })
	local sheet = Style.make("Frame", board, { BackgroundTransparency = 1, Position = UDim2.fromOffset(34, 40), Size = UDim2.fromOffset(W - 24, 580) })
	local pen = Style.strip(sheet, rgb(250, 220, 84), 6, { Position = UDim2.fromOffset(-10, 0), Size = UDim2.fromOffset(W - 4, STEP - 8) })
	local rows = {}
	on.at = 1
	local about = Style.words(sheet, "", 20, Style.marker, Style.blue, 0, 10 + count * STEP + 8, 380, { Rotation = -1 })
	local function show(i: number)
		on.at = i
		Style.move(pen, 0.14, { Position = UDim2.fromOffset(-10, 4 + (i - 1) * STEP) })
		about.Text = Options.list[i].about
	end
	local function turn(i: number, way: number)
		local option = Options.list[i]
		Sounds.play("click", nil, 0.8, 0.95 + math.random() * 0.1)
		self.stock:set(option.id, Options.step(option, self.stock.settings[option.id], way))
		rows[i].Text = Options.shown(option, self.stock.settings[option.id])
		self.settle()
	end
	for i, option in Options.list do
		local y = 4 + (i - 1) * STEP
		local line = Style.make("TextButton", sheet, { Position = UDim2.fromOffset(0, y), Size = UDim2.fromOffset(W - 24, STEP - 6), ZIndex = 2 })
		Style.words(line, option.name, 20, Style.bold, Style.ink, 0, 2, 300, { ZIndex = 2 })
		rows[i] = Style.words(line, Options.shown(option, self.stock.settings[option.id]), 21, Style.marker, Style.ink, 250, 2, 280, { TextXAlignment = RIGHT, ZIndex = 2 })
		Style.make("Frame", sheet, { Position = UDim2.fromOffset(0, y + STEP - 5), Size = UDim2.fromOffset(W - 24, 1), BackgroundColor3 = Style.shade })
		line.MouseEnter:Connect(function()
			show(i)
		end)
		line.Activated:Connect(function()
			show(i)
			turn(i, 1)
		end)
	end
	local back = Style.make("TextButton", sheet, { Text = "Done", TextSize = 24, FontFace = Style.black, TextColor3 = Style.paper, BackgroundTransparency = 0, BackgroundColor3 = Style.ink, Position = UDim2.fromOffset(W - 144, 12 + count * STEP), Size = UDim2.fromOffset(120, 46), Rotation = 1 })
	back.Activated:Connect(function()
		self:go("Main", true)
	end)
	show(1)
	function on.open()
		for i, option in Options.list do
			rows[i].Text = Options.shown(option, self.stock.settings[option.id])
		end
	end
	function on.key(key: Enum.KeyCode)
		if key == Key.Down or key == Key.S or key == Key.DPadDown then
			show(on.at % count + 1)
		elseif key == Key.Up or key == Key.W or key == Key.DPadUp then
			show((on.at - 2) % count + 1)
		elseif key == Key.Right or key == Key.D or key == Key.DPadRight or key == Key.Return or key == Key.ButtonA or key == Key.Space then
			turn(on.at, 1)
		elseif key == Key.Left or key == Key.A or key == Key.DPadLeft then
			turn(on.at, -1)
		elseif key == Key.Escape or key == Key.Backspace or key == Key.ButtonB then
			self:go("Main", true)
		end
	end
end

-- ---------------------------------------------------------------- The booth

local PAINT_TABS = { { "Body", "body" }, { "Finish", "finish" }, { "Wheels", "rims" }, { "Details", "details" }, { "Cabin glow", "glow" }, { "Underglow", "under" } }
local WRAP_TABS = { { "Wrap", "wrap" }, { "First colour", "ink1" }, { "Second colour", "ink2" } }
local PRINTED_TABS = { { "Wrap", "wrap" }, { "Colour behind it", "base" } }
local TAGS, CHIPS = 10, #Catalog.colors + 1

local function same(a: { number }, b: { number }): boolean
	return a[1] == b[1] and a[2] == b[2] and a[3] == b[3]
end

local function copy(garage: any): any
	return { car = garage.car, parts = table.clone(garage.parts), paint = table.clone(garage.paint) }
end

-- What can be done to the car that is being worked on.
local function bookOf(self: any): Catalog.Book
	return Catalog.book(self.stock.garage.car)
end

-- The tabs of a page: what is shown and what it changes.
local function tabsOf(self: any, page: Catalog.Page): { { any } }
	if page.id == "paint" then
		return PAINT_TABS
	elseif page.id == "wraps" then
		return if Catalog.printed[self.stock.garage.paint.wrap] then PRINTED_TABS else WRAP_TABS
	end
	local tabs = {}
	for i, id in page.slots do
		tabs[i] = { bookOf(self).slots[id].name, id }
	end
	return tabs
end

-- What lies on the counter: goods with a price, or paint chips.
local function goods(self: any): ({ Catalog.Item }?, string)
	local page = bookOf(self).pages[self.page]
	local what = tabsOf(self, page)[self.tab][2]
	if what == "finish" then
		return Catalog.finishes, what
	elseif what == "wrap" then
		return bookOf(self).wraps, what
	elseif page.id == "paint" or page.id == "wraps" then
		return nil, what
	end
	return bookOf(self).slots[what].items, what
end

local function current(self: any, what: string): string
	local garage = self.stock.garage
	return if what == "finish" then garage.paint.finish elseif what == "wrap" then garage.paint.wrap else garage.parts[what]
end

function Menu.buildBooth(self: any)
	local on = screen(self, "Customize")
	on.car = self.stock.garage.car
	local side = corner(self, on, 0, 0, 420, 560)
	local entries: { Entry } = {}
	for i, page in bookOf(self).pages do
		entries[i] = { name = page.name }
	end
	local step = math.min(47, math.floor(426 / #entries))
	on.list = column(side, entries, 48, math.min(32, math.floor(step * 0.7)), step, function() end, function(i)
		self:turnPage(i)
	end)

	-- Along the bottom: tabs, then what there is, then one button.
	local low = corner(self, on, 0, 1, 1180, 250)
	on.low = low
	on.tabs, on.tags, on.chips = {}, {}, {}
	on.line = Style.make("Frame", low, { Size = UDim2.fromOffset(60, 5), Position = UDim2.fromOffset(MARGIN, 68), BackgroundColor3 = Style.red, Rotation = -1 })
	for i = 1, 8 do
		local tab = Style.make("TextButton", low, { TextSize = 21, FontFace = Style.bold, Position = UDim2.fromOffset(MARGIN + (i - 1) * 140, 36), Size = UDim2.fromOffset(130, 32), TextXAlignment = Enum.TextXAlignment.Left })
		Style.edge(tab)
		tab.Activated:Connect(function()
			self:turnTab(i)
		end)
		on.tabs[i] = tab
	end
	on.note = Style.words(low, "", 24, Style.marker, Style.chalk, MARGIN, 0, 700, { Rotation = -1 })
	Style.edge(on.note)

	for i = 1, TAGS do
		local x = MARGIN + (i - 1) * 114
		local tag = Style.make("TextButton", low, { BackgroundTransparency = 0, BackgroundColor3 = Style.paper, Position = UDim2.fromOffset(x, 88), Size = UDim2.fromOffset(107, 92) })
		-- A hole for the string.
		Style.make("Frame", tag, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 7), Size = UDim2.fromOffset(9, 9), BackgroundColor3 = Style.ink, Rotation = 45 })
		local name = Style.words(tag, "", 18, Style.bold, Style.ink, 8, 20, 95, { TextWrapped = true, Size = UDim2.fromOffset(95, 40), TextYAlignment = Enum.TextYAlignment.Top, LineHeight = 0.85 })
		local price = Style.words(tag, "", 21, Style.marker, Style.ink, 8, 62, 97)
		tag.Activated:Connect(function()
			self:tap(i + (on.first or 0))
		end)
		on.tags[i] = { frame = tag, name = name, price = price, x = x }
	end
	for i = 1, CHIPS do
		local x = MARGIN + (i - 1) * 60
		local chip = Style.make("TextButton", low, { BackgroundTransparency = 0, BackgroundColor3 = Style.paper, Position = UDim2.fromOffset(x, 88), Size = UDim2.fromOffset(54, 92) })
		local color = Style.make("Frame", chip, { Position = UDim2.fromOffset(4, 4), Size = UDim2.fromOffset(46, 66) })
		if i <= #Catalog.colors then
			local c = Catalog.colors[i][2]
			color.BackgroundColor3 = rgb(c[1], c[2], c[3])
		else
			local all = {}
			for k = 0, 6 do
				all[k + 1] = ColorSequenceKeypoint.new(k / 6, Color3.fromHSV(k / 6, 0.75, 0.9))
			end
			color.BackgroundColor3 = Color3.new(1, 1, 1)
			Style.make("UIGradient", color, { Color = ColorSequence.new(all), Rotation = 90 })
			Style.words(chip, "Mix", 15, Style.bold, Style.ink, 0, 70, 54, { TextXAlignment = CENTER })
		end
		chip.Activated:Connect(function()
			self:tap(i)
		end)
		on.chips[i] = { frame = chip, x = x }
	end

	-- Bottom right, by the thumb.
	local right = corner(self, on, 1, 1, 330, 130)
	local button = Style.make("TextButton", right, { Position = UDim2.fromOffset(0, BUTTON_Y), Size = UDim2.fromOffset(280, 54) })
	on.buttonBack = Style.strip(button, Style.red, 21, { Size = UDim2.fromScale(1, 1) })
	on.buttonText = Style.words(button, "", 26, Style.black, Style.chalk, 0, 12, 280, { TextXAlignment = CENTER, ZIndex = 2 })
	button.Activated:Connect(function()
		self:take()
	end)
	on.button = button
	if not self.isTouch then
		hint(corner(self, on, 0, 1, 900, 42), "Up, down: part of the car     Q, E: tab     Left, right: choose     Enter: buy     B: back     Hold right mouse: look around")
	end
	self:buildMixer(on)

	function on.open()
		self.trying = copy(self.stock.garage)
		self.spin, self.tilt = 0, 0
		on.list.choose(self.page, true)
		self:turnTab(1, true)
	end
	function on.close()
		self:putBack()
		self.visuals.opened = {}
	end
	function on.key(key: Enum.KeyCode)
		local n = #bookOf(self).pages
		if key == Key.Down or key == Key.S or key == Key.DPadDown then
			self:turnPage(self.page % n + 1)
		elseif key == Key.Up or key == Key.W or key == Key.DPadUp then
			self:turnPage((self.page - 2) % n + 1)
		elseif key == Key.Right or key == Key.D or key == Key.DPadRight then
			self:choose(self.pick + 1)
		elseif key == Key.Left or key == Key.A or key == Key.DPadLeft then
			self:choose(self.pick - 1)
		elseif key == Key.E or key == Key.ButtonR1 then
			self:turnTab(self.tab + 1)
		elseif key == Key.Q or key == Key.ButtonL1 then
			self:turnTab(self.tab - 1)
		elseif key == Key.Return or key == Key.ButtonA or key == Key.Space then
			self:take()
		elseif key == Key.Escape or key == Key.Backspace or key == Key.ButtonB then
			self:go("Main", true)
		end
	end
end

-- A card to mix a colour on: shade and strength on the square, hue along the bar.
function Menu.buildMixer(self: any, on: any)
	local card = Style.make("Frame", on.low, { Position = UDim2.fromOffset(MARGIN + 700, -196), Size = UDim2.fromOffset(300, 262), BackgroundColor3 = Style.paper, Rotation = 1.2, Visible = false, ZIndex = 5 })
	local field = Style.make("TextButton", card, { Position = UDim2.fromOffset(14, 14), Size = UDim2.fromOffset(272, 168), BackgroundTransparency = 0, ZIndex = 5 })
	local white = Style.make("Frame", field, { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(1, 1, 1), ZIndex = 6 })
	Style.make("UIGradient", white, { Transparency = NumberSequence.new(0, 1) })
	local black = Style.make("Frame", field, { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(0, 0, 0), ZIndex = 7 })
	Style.make("UIGradient", black, { Transparency = NumberSequence.new(1, 0), Rotation = 90 })
	local dot = Style.make("Frame", field, { AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(14, 14), BackgroundTransparency = 1, Rotation = 45, ZIndex = 8 })
	Style.make("UIStroke", dot, { Color = Style.chalk, Thickness = 3, LineJoinMode = Enum.LineJoinMode.Miter })
	local bar = Style.make("TextButton", card, { Position = UDim2.fromOffset(14, 194), Size = UDim2.fromOffset(272, 24), BackgroundTransparency = 0, BackgroundColor3 = Color3.new(1, 1, 1), ZIndex = 5 })
	local all = {}
	for k = 0, 6 do
		all[k + 1] = ColorSequenceKeypoint.new(k / 6, Color3.fromHSV(math.min(k / 6, 0.9999), 1, 1))
	end
	Style.make("UIGradient", bar, { Color = ColorSequence.new(all) })
	local slider = Style.make("Frame", bar, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0, 0.5), Size = UDim2.fromOffset(8, 34), BackgroundColor3 = Style.ink, ZIndex = 6 })
	local code = Style.make("TextBox", card, { Position = UDim2.fromOffset(14, 224), Size = UDim2.fromOffset(272, 30), TextColor3 = Style.ink, FontFace = Style.bold, TextSize = 20, ClearTextOnFocus = false, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 5 })
	local mixer = { card = card, h = 0, s = 0, v = 1, held = nil :: string? }
	on.mixer = mixer

	local function show()
		field.BackgroundColor3 = Color3.fromHSV(mixer.h, 1, 1)
		dot.Position = UDim2.fromScale(mixer.s, 1 - mixer.v)
		slider.Position = UDim2.fromScale(mixer.h, 0.5)
		code.Text = `#{Color3.fromHSV(mixer.h, mixer.s, mixer.v):ToHex():upper()}`
	end
	local function send()
		local c = Color3.fromHSV(mixer.h, mixer.s, mixer.v)
		self:mix({ math.round(c.R * 255), math.round(c.G * 255), math.round(c.B * 255) })
	end
	function mixer.start(c: { number })
		mixer.h, mixer.s, mixer.v = rgb(c[1], c[2], c[3]):ToHSV()
		show()
	end
	local function drag(x: number, y: number)
		if mixer.held == "field" then
			mixer.s = math.clamp((x - field.AbsolutePosition.X) / field.AbsoluteSize.X, 0, 1)
			mixer.v = 1 - math.clamp((y - field.AbsolutePosition.Y) / field.AbsoluteSize.Y, 0, 1)
		elseif mixer.held == "bar" then
			mixer.h = math.clamp((x - bar.AbsolutePosition.X) / bar.AbsoluteSize.X, 0, 0.9999)
		else
			return
		end
		show()
		send()
	end
	local targets: { [string]: any } = { field = field, bar = bar }
	for name, target in targets do
		target.InputBegan:Connect(function(input: InputObject)
			if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
				mixer.held = name
				drag(input.Position.X, input.Position.Y)
			end
		end)
	end
	UserInputService.InputChanged:Connect(function(input)
		if mixer.held and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
			drag(input.Position.X, input.Position.Y)
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			mixer.held = nil
		end
	end)
	code.FocusLost:Connect(function()
		local ok, c = pcall(Color3.fromHex, code.Text)
		if ok then
			mixer.h, mixer.s, mixer.v = c:ToHSV()
			send()
		end
		show()
	end)
end

-- Shows what is being tried on the car.
local function wear(self: any, isPaint: boolean)
	if isPaint then
		-- Painting takes a moment; while a colour is being dragged, only the newest counts.
		self.wantsPaint = true
	else
		task.spawn(function()
			self.visuals:fit(self.trying.parts)
		end)
	end
end

-- Takes off everything that was only tried.
function Menu.putBack(self: any)
	local garage, trying = self.stock.garage, self.trying
	if not trying then
		return
	end
	local isRefit, isRepaint = false, false
	for slot, id in garage.parts do
		isRefit = isRefit or trying.parts[slot] ~= id
	end
	for name, value in garage.paint do
		local other = trying.paint[name]
		isRepaint = isRepaint or (if type(value) == "table" then not same(value, other) else value ~= other)
	end
	self.trying = copy(garage)
	if isRefit then
		wear(self, false)
	end
	if isRepaint then
		wear(self, true)
	end
end

function Menu.turnPage(self: any, i: number)
	if i == self.page and self.trying then
		return
	end
	self.page = i
	self.screens.Customize.list.choose(i)
	self:turnTab(1, true)
end

function Menu.turnTab(self: any, i: number, isNew: boolean?)
	local on = self.screens.Customize
	local page = bookOf(self).pages[self.page]
	local tabs = tabsOf(self, page)
	-- Colours for a wrap only make sense with a wrap on.
	local count = if page.id == "wraps" and (self.stock.garage.paint.wrap == "" or Catalog.pictures[self.stock.garage.paint.wrap]) then 1 else #tabs
	i = math.clamp(i, 1, count)
	if i == self.tab and not isNew then
		return
	end
	self:putBack()
	self.tab = i
	local x = MARGIN
	for k, tab in on.tabs do
		tab.Visible = k <= count and count > 1
		if k <= count then
			local w = #tabs[k][1] * 10.5 + 26
			tab.Text, tab.Position, tab.Size = tabs[k][1], UDim2.fromOffset(x, 36), UDim2.fromOffset(w, 32)
			tab.TextColor3 = if k == i then Style.chalk else Style.grey
			if k == i then
				Style.move(on.line, 0.18, { Position = UDim2.fromOffset(x - 4, 68), Size = UDim2.fromOffset(w - 18, 5) })
			end
			x += w
		end
	end
	on.line.Visible = count > 1
	-- Start at what is on the car.
	local list, what = goods(self)
	self.pick = 1
	if list then
		for k, thing in list do
			if thing.id == current(self, what) then
				self.pick = k
			end
		end
	else
		self.pick = CHIPS
		for k, entry in Catalog.colors do
			if same(entry[2], self.stock.garage.paint[what]) then
				self.pick = k
			end
		end
		on.mixer.start(self.stock.garage.paint[what])
	end
	self:refresh()
	self:look()
end

-- The pass that what is being looked at comes with, if it is missing.
local function passFor(self: any, thing: Catalog.Item?, what: string): string?
	local passes = self.stock.garage.passes
	local pass = if thing and thing.pass then thing.pass elseif what == "under" and not (thing and not Catalog.owns(self.stock.garage, thing.id)) then "glow" else nil
	return if pass and not passes[pass] then pass else nil
end

-- Draws the counter as it is now.
function Menu.refresh(self: any)
	local on = self.screens.Customize
	if not on or not self.trying then
		return
	end
	local garage = self.stock.garage
	local list, what = goods(self)
	-- More than fit on the counter slide along, so that there is always another one next to what is picked.
	local count = if list then #list else 0
	on.first = math.clamp(math.clamp(on.first or 0, self.pick - TAGS + 1, math.max(self.pick - 2, 0)), 0, math.max(count - TAGS, 0))
	for k, tag in on.tags do
		local i = k + on.first
		local thing = if list then list[i] else nil
		tag.frame.Visible = thing ~= nil
		if thing then
			local isPicked = i == self.pick
			local isOn = current(self, what) == thing.id
			tag.name.Text = thing.name
			tag.price.Text = if isOn then "on the car" elseif thing.pass then (if Catalog.owns(garage, thing.id) then "yours" elseif thing.pass == "glow" then "with a pass" else "VIP") elseif Catalog.owns(garage, thing.id) then (if thing.price > 0 then "yours" else "free") else `${Style.count(thing.price)}`
			tag.price.TextColor3 = if isOn then Style.blue elseif thing.pass or Catalog.owns(garage, thing.id) or self.stock.cash >= thing.price then Style.ink else Style.red
			tag.frame.BackgroundColor3 = if isPicked then Style.tape else Style.paper
			Style.move(tag.frame, 0.15, { Position = UDim2.fromOffset(tag.x, if isPicked then 74 else 88), Rotation = if isPicked then -2 else 0 })
		end
	end
	for i, chip in on.chips do
		chip.frame.Visible = list == nil
		if not list then
			local isPicked = i == self.pick
			chip.frame.BackgroundColor3 = if isPicked then Style.tape else Style.paper
			Style.move(chip.frame, 0.15, { Position = UDim2.fromOffset(chip.x, if isPicked then 74 else 88), Rotation = if isPicked then -3 else 0 })
		end
	end
	local isMixing = not list and self.pick == CHIPS
	on.mixer.card.Visible = isMixing and garage.owned.mixer == true

	local thing: Catalog.Item? = if list then list[self.pick] elseif isMixing then Catalog.mixer else nil
	on.note.Text = if thing then thing.note or "" else Catalog.colors[self.pick][1]
	if bookOf(self).pages[self.page].id == "engine" then
		local power = `{Tune.horsepower(Cars.find(garage.car).settings().engine, Tune.of(self.trying.parts))} hp`
		on.note.Text = if on.note.Text == "" then power else `{on.note.Text}. {power}`
	end
	if what == "load" and thing and thing.id ~= "" then
		on.note.Text = `{thing.note or thing.name}. {math.round(Cargo.weight(thing.id))} kg, and it pays`
	end
	if what == "trailer" and thing and thing.id ~= "" then
		local one = Trailers.find(thing.id) :: any
		on.note.Text = `{thing.note}. {string.format("%.1f", one.mass / 1000)} t, ${one.pay} a km for a delivery`
	end
	local isForSale = thing ~= nil and not Catalog.owns(garage, thing.id)
	local pass = passFor(self, thing, what)
	if what == "under" then
		on.note.Text = if not Catalog.isLit(self.trying.paint.under) then "Off" elseif isMixing and garage.owned.mixer then "Your own mix" else on.note.Text
	end
	on.button.Visible = isForSale or pass ~= nil
	if pass then
		on.buttonText.Text = if Market.isOnSale(pass) then `Get {Offers.passes[pass].name}   R$ {Style.count(Market.price(pass))}` else `Comes with {Offers.passes[pass].name}`
		Style.paint(on.buttonBack, if Market.isOnSale(pass) then Style.red else Style.ink)
	elseif isForSale and thing then
		local short = thing.price - self.stock.cash
		on.buttonText.Text = if short > 0 then `${Style.count(short)} short` else `Buy   ${Style.count(thing.price)}`
		Style.paint(on.buttonBack, if short > 0 then Style.ink else Style.red)
	end
end

-- Looks at one of the goods. What is owned goes on for good, what is not is only held up against the car.
function Menu.choose(self: any, i: number)
	local list, what = goods(self)
	i = math.clamp(i, 1, if list then #list else CHIPS)
	if i == self.pick then
		return
	end
	self.pick = i
	local trying, stock = self.trying, self.stock
	if list then
		local id = list[i].id
		if what == "finish" or what == "wrap" then
			trying.paint[what] = id
			local inks = if what == "wrap" then Catalog.inks[id] else nil
			if inks then
				trying.paint.ink1, trying.paint.ink2 = inks[1], inks[2]
			end
			wear(self, true)
			if Catalog.owns(stock.garage, id) then
				stock:paint(trying.paint)
				if what == "wrap" then
					self:turnTab(1, true) -- each kind of wrap has other colours to choose
					return
				end
			end
		else
			trying.parts[what] = id
			Catalog.settle(stock.garage.car, trying.parts, what)
			wear(self, false)
			if Catalog.owns(stock.garage, id) then
				stock:fit(what, id)
			end
			if what == "charger" or what == "trailer" then
				self:look()
			end
		end
	elseif i <= #Catalog.colors and what == "under" and not stock.garage.passes.glow then
		-- Only to look at.
		trying.paint.under = Catalog.colors[i][2]
		wear(self, true)
	elseif i <= #Catalog.colors then
		self:dip(what, Catalog.colors[i][2])
	else
		self.screens.Customize.mixer.start(trying.paint[what])
	end
	self:refresh()
end

-- A colour, right away.
function Menu.dip(self: any, what: string, color: { number })
	self.trying.paint[what] = color
	self.stock:paint(self.trying.paint)
	wear(self, true)
end

function Menu.mix(self: any, color: { number })
	local list, what = goods(self)
	if not list and self.stock.garage.owned.mixer and (what ~= "under" or self.stock.garage.passes.glow) then
		self:dip(what, color)
	end
end

-- A tag or a chip was pressed: once to look, once more to buy.
function Menu.tap(self: any, i: number)
	Sounds.play("click", nil, 0.8)
	if i == self.pick then
		self:take()
	else
		self:choose(i)
	end
end

-- Buys what is being looked at.
function Menu.take(self: any)
	local on = self.screens.Customize
	local list, what = goods(self)
	local thing = if list then list[self.pick] elseif self.pick == CHIPS then Catalog.mixer else nil
	if self.isBuying then
		return
	end
	local pass = passFor(self, thing, what)
	if pass then
		if not Market.isOnSale(pass) then
			Sounds.play("no")
			return
		end
		self.isBuying = true
		local isBought = Market.buy(pass)
		self.isBuying = false
		if isBought then
			Sounds.play("buy")
		end
		self:refresh()
		return
	end
	if not thing or Catalog.owns(self.stock.garage, thing.id) then
		return
	end
	if self.stock.cash < thing.price then
		Sounds.play("no")
		for i, off in { 9, -7, 4, 0 } do
			Style.move(on.button, 0.05, { Position = UDim2.fromOffset(off, BUTTON_Y) }, Enum.EasingStyle.Linear, nil, (i - 1) * 0.05)
		end
		return
	end
	self.isBuying = true
	local pick, tab, page = self.pick, self.tab, self.page
	local ok = self.stock:buy(thing.id)
	self.isBuying = false
	if ok then
		Sounds.play("buy")
		Burst.play(0.5, 0.45, 28)
		if what == "finish" or what == "wrap" then
			local paint = table.clone(self.stock.garage.paint)
			paint[what] = thing.id
			local inks = if what == "wrap" then Catalog.inks[thing.id] else nil
			if inks then
				paint.ink1, paint.ink2 = inks[1], inks[2]
			end
			self.stock:paint(paint)
		elseif list then
			self.stock:fit(what, thing.id)
			task.delay(0.25, function()
				Sounds.play("fit")
			end)
		end
		-- Somebody quick may have gone on already.
		if self.room == "Customize" and (pick ~= self.pick or tab ~= self.tab or page ~= self.page) then
			self:putBack()
		elseif self.room == "Customize" and what == "wrap" then
			self:turnTab(1, true)
		end
	end
	self:refresh()
end

-- ---------------------------------------------------------------- Moving about

-- Points the camera at whatever is being worked on.
function Menu.look(self: any, isAtOnce: boolean?)
	local name = self.room
	local isTowing = name == "Customize" and tabsOf(self, bookOf(self).pages[self.page])[self.tab][2] == "trailer"
	if (self.visuals.trailer.isOut == true) ~= isTowing then
		-- Trailers have a hall of their own.
		self.visuals.trailer.isOut, isAtOnce = isTowing, true
	end
	self.visuals.demo = nil
	if name ~= "Customize" and name ~= "Shop" and name ~= "Cars" and name ~= "Tuning" then
		local frame, share = Garage.shot(name, nil, nil, self.visuals.spec.far)
		self.camera:hold(frame, Garage.lens(Garage.shots[name].fov, share), isAtOnce)
		return
	end
	local what, page = "", bookOf(self).pages[self.page]
	local views = VIEWS[self.visuals.spec.id] or Views.of(self.visuals.spec.id)
	local view: any = if name == "Tuning" then { eye = views.sides.eye * 1.28, look = views.sides.look } else views.shop
	if name == "Shop" then
		local key = Offers.order[self.screens.Shop.list.at]
		view = if key == "glow" then views.under elseif key == "plate" then views.plate else views.shop
	elseif name == "Customize" then
		what = tabsOf(self, page)[self.tab][2]
		view = views[what] or views[INSTEAD[what] or ""] or views[page.id] or views.shop
		-- What sits on the dashboard is seen from ahead.
		if what == "plush" and self.visuals.spec.id == "coupe" and self.trying and self.trying.parts.plush ~= "" and self.trying.parts.plush ~= "plush.cat" then
			view = views.charm
		end
	end
	if what == "trailer" then
		view = Views.trailer(self.visuals.spec.hitch, Trailers.find(self.trying and self.trying.parts.trailer))
	elseif what == "rims" then
		view = views.wheels
	elseif what == "glow" then
		view = views.cabin
	elseif what == "charger" and self.trying and self.trying.parts.charger == "blower.roots" then
		view = views.blower
	end
	self.visuals.opened = view.open or {}
	-- Lamps are only worth looking at while they are on, and so are flames and smoke.
	self.visuals.demo = if what == "lamps" or what == "lashes" or what == "flame" or what == "smoke" then what else nil
	self.view = view
	local stage = Garage.stage(name, self.visuals.spec.far, isTowing) :: CFrame
	self.visuals.stage = stage
	local turn = CFrame.Angles(0, self.spin, 0) * CFrame.new(view.eye / 0.28)
	local eye = turn.Position * 0.28 + Vector3.new(0, self.tilt, 0)
	if self.spin ~= 0 and not isTowing then
		-- Walking round from a close look at one part must not lead through the car.
		local spec = self.visuals.spec
		local wide, long = spec.wide + 0.7, spec.shell.z + 0.7
		local x, z = eye.X, eye.Z + spec.middle.z
		if eye.Y < spec.middle.y + spec.shell.y + 0.3 and math.abs(x) < wide and math.abs(z) < long then
			local out = math.min(wide / math.max(math.abs(x), 1e-3), long / math.max(math.abs(z), 1e-3))
			eye = Vector3.new(x * out, eye.Y, z * out - spec.middle.z)
		end
	end
	local frame, share = Garage.view(name, self.visuals.spec.far, isTowing, eye, view.look)
	-- Aims a little to the left of the car and below it, so that it stands clear of the writing.
	self.camera:hold(frame * CFrame.Angles(math.rad(-4), math.rad(if name == "Tuning" then 15 else 7), 0), Garage.lens(45, share), isAtOnce)
end

local function enter(self: any, name: string)
	local old: any = self.screens[self.room or ""]
	if old then
		old.root.Visible = false
		if old.close then
			(old :: any).close()
		end
	end
	Garage.open(name)
	self.room = name
	if name == "Customize" and self.screens.Customize and self.screens.Customize.car ~= self.stock.garage.car then
		-- Another car, other shelves.
		self.screens.Customize.root:Destroy()
		self.screens.Customize = nil
		self.page, self.tab, self.pick = 1, 1, 1
	end
	if not self.screens[name] then
		build(self, name)
	end
	self.visuals.stage = Garage.stage(name, self.visuals.spec.far) or self.visuals.stage
	local on: any = self.screens[name]
	local begin: (() -> ())? = on.open
	if begin then
		begin()
	end
	on.root.Visible = true
	-- Everything slides into its place while the swipe goes off.
	on.root.Position = UDim2.fromOffset(-46, 0)
	Style.move(on.root, 0.45, { Position = UDim2.fromOffset(0, 0) })
	self:count()
	self:look(true)
end

-- Puts the car that is shown where it belongs in this room.
function Menu.place(self: any)
	if self.room then
		self.visuals.stage = Garage.stage(self.room, self.visuals.spec.far) or self.visuals.stage
		self:look(true)
	end
end

-- For the shop: a copy to try things on, and showing it.
function Menu.begin(self: any)
	self.trying = copy(self.stock.garage)
	self.spin, self.tilt = 0, 0
end

function Menu.show(self: any, isPaint: boolean)
	wear(self, isPaint)
end

-- Straight to one shelf of the booth.
function Menu.shelf(self: any, page: string, tab: number)
	if Swipe.isBusy then
		return
	end
	Swipe.run(function()
		for i, other in bookOf(self).pages do
			if other.id == page then
				self.page = i
			end
		end
		enter(self, "Customize")
		self:turnTab(tab)
	end)
end

-- To another room, behind the swipe. back: the other way.
function Menu.go(self: any, name: string, back: boolean?)
	if not Swipe.isBusy then
		Swipe.run(function()
			enter(self, name)
		end, back)
	end
end

-- Shows the menu. Call it where nobody can see the change, or at the very start.
function Menu.open(self: any, name: string?)
	Sky.indoors(true)
	Sounds.room(true)
	self.gui.Enabled = true
	enter(self, name or "Main")
end

function Menu.close(self: any)
	self.visuals.demo = nil
	local on: any = self.screens[self.room or ""]
	if on then
		on.root.Visible = false
		local finish: (() -> ())? = on.close
		if finish then
			finish()
		end
	end
	self:spray()
	self.room = nil
	self.visuals.stage = nil
	self.gui.Enabled = false
	Sky.indoors(false)
	Sounds.room(false)
	self.camera:hold(nil)
end

-- Out through the open door, alone. kind: of run, from Scoring/Modes. job: of Night Shift.
function Menu.drive(self: any, kind: string?, job: string?)
	if not Swipe.isBusy then
		Swipe.run(function()
			self:close()
			self.play(kind, job)
		end)
	end
end

-- The room has changed, or this player has come into one or left it.
function Menu.onRoom(self: any, room: any, before: any)
	if not self.room then
		return
	end
	if self.room == "Lobby" then
		if room then
			self.screens.Lobby.refresh()
		else
			task.spawn(function()
				while Swipe.isBusy do
					task.wait()
				end
				if self.room == "Lobby" and not self.party:isIn() then
					self:go("Rooms", true)
				end
			end)
		end
	elseif room and not before and not room.isOn then
		task.spawn(function()
			while Swipe.isBusy do
				task.wait()
			end
			if self.room and self.room ~= "Lobby" and self.party:isIn() then
				self:go("Lobby")
			end
		end)
	end
end

function Menu.isOpen(self: any): boolean
	return self.room ~= nil
end

function Menu.key(self: any, key: Enum.KeyCode)
	local on: any = self.screens[self.room or ""]
	local press: ((Enum.KeyCode) -> ())? = if on then on.key else nil
	if press and not Swipe.isBusy and not UserInputService:GetFocusedTextBox() then
		-- B is what the button says; Backspace and the pad's B do the same.
		press(if key == Key.B then Key.Backspace else key)
	end
end

-- Puts the newest paint on the car, if there is any.
function Menu.spray(self: any)
	if self.wantsPaint and self.trying then
		self.visuals:light(self.trying.paint.under)
		self.wantsPaint = false
		self.sprayIn = 0.1
		if self.room == "Customize" then
			Sounds.play("spray", nil, 0.5, 0.95 + math.random() * 0.1)
		end
		self.visuals.body:respray(self.trying.paint)
	end
end

-- Every frame while a menu is open.
function Menu.update(self: any, dt: number)
	self.sprayIn = (self.sprayIn or 0) - dt
	if self.sprayIn <= 0 then
		self:spray()
	end
	if (self.room == "Customize" or self.room == "Shop" or self.room == "Cars" or self.room == "Tuning") and UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton2) then
		UserInputService.MouseBehavior = Enum.MouseBehavior.LockCurrentPosition
		local delta = UserInputService:GetMouseDelta()
		self.spin -= delta.X * 0.006
		self.tilt = math.clamp(self.tilt + delta.Y * 0.006, -0.9, 1.3)
		self:look()
	else
		UserInputService.MouseBehavior = Enum.MouseBehavior.Default
	end
end

return Menu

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
local Goal = require(Shared.Scoring.Goal)
local Modes = require(Shared.Scoring.Modes)
local Trailers = require(Shared.Garage.Trailers)
local Tune = require(Shared.Vehicle.Tune)
local Updates = require(Shared.Updates)
local Garage = require("./Garage")
local Market = require("./Market")
local CarsRoom = require("./CarsRoom")
local GuideRoom = require("./GuideRoom")
local Kit = require("./Kit")
local Motion = require("./Motion")
local LobbyRoom = require("./LobbyRoom")
local RecordsRoom = require("./RecordsRoom")
local SettingsRoom = require("./SettingsRoom")
local ShopRoom = require("./ShopRoom")
local Shapes = require("./Shapes")
local StoryRoom = require("./StoryRoom")
local Wear = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared").Garage.Wear)
local TodayRoom = require("./TodayRoom")
local UpdateCard = require("./UpdateCard")
local TuneRoom = require("./TuneRoom")
local Style = require("./Style")
local Views = require("./Views")
local Sky = require("./Sky")
local Burst = require("./Burst")
local Sounds = require("./Sounds")
local Swipe = require("./Swipe")
local Thumbs = require("./Thumbs")

local Menu = {}
Menu.__index = Menu

local Key = Enum.KeyCode
local rgb = Color3.fromRGB
local RIGHT = Enum.TextXAlignment.Right

-- Screens that belong together have one title and tabs beside it, and which one comes first.
local GROUPS: { [string]: { title: string, rooms: { { string } } } } = {
	Garage = { title = "Garage", rooms = { { "Cars", "Cars" }, { "Customize", "Customize" }, { "Tuning", "Tuning" } } },
	Missions = { title = "Missions", rooms = { { "Night Shift", "Story" }, { "Daily jobs", "Today" } } },
}
-- Back always goes one step up. Whatever is not here is one step from the main menu.
local ABOVE: { [string]: string } = { Guide = "Settings", Credits = "Settings" }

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
		isNew = parts.isNew or function(): boolean return false end,
		film = parts.film or function() end, -- the opening film once more
		holds = parts.holds or function(_go: () -> ()): boolean
			return false
		end, -- asks first when the car is in no state to drive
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

-- The cash, in the corner of every screen, and in the main menu what to save for next.
function Menu.tag(self: any)
	local corner = Style.corner(self.gui, 1, 0, 340, 170)
	self.purse = corner
	local tag = Style.make("Frame", corner, { BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -36, 0, 36), Size = UDim2.fromOffset(272, 44), ZIndex = 4 })
	Shapes.slant(tag, Style.ink, 44, { Size = UDim2.fromScale(1, 1), ZIndex = 4 })
	Shapes.slant(tag, Style.line, 44, { Size = UDim2.fromScale(1, 1), ZIndex = 4 }, 1.5)
	Style.words(tag, "CASH", 23, Style.bold, Style.chalk, 30, 7, 80, { ZIndex = 5 })
	Shapes.image(tag, "slash", Style.accent, { Position = UDim2.fromOffset(92, 10), Size = UDim2.fromOffset(6, 24), ZIndex = 5 })
	self.money = Style.heavy(Style.words(tag, "", 31, Style.bold, Style.chalk, 100, 2, 146, { TextXAlignment = RIGHT, ZIndex = 5 }), 0.6)
	-- Next to save for. Only in the main menu; elsewhere the way back is here.
	local want = Style.make("TextButton", corner, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -44, 0, 92), Size = UDim2.fromOffset(278, 74), Visible = false, ZIndex = 4 })
	Shapes.panel(want, Style.ink, 14, { Size = UDim2.fromScale(1, 1), ZIndex = 4 })
	local edge = Shapes.panel(want, Style.line, 14, { Size = UDim2.fromScale(1, 1), ZIndex = 4 }, 1)
	Style.words(want, "NEXT", 16, Style.bold, Style.grey, 18, 6, 80, { ZIndex = 5 })
	self.wants = Style.words(want, "", 23, Style.bold, Style.chalk, 18, 21, 150, { TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 5 })
	self.wantsMore = Style.words(want, "", 18, Style.bold, Style.chalk, 0, 25, 262, { TextXAlignment = RIGHT, ZIndex = 5 })
	self.wantsReady = Kit.badge(want, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -12, 0, 25), Size = UDim2.fromOffset(90, 22), ZIndex = 5 })
	self.wantsBar = Kit.bar(want, 18, 56, 242, 6)
	want.MouseEnter:Connect(function()
		Style.paint(edge, Style.accent)
	end)
	want.MouseLeave:Connect(function()
		Style.paint(edge, Style.line)
	end)
	want.Activated:Connect(function()
		Sounds.play("click", nil, 0.8)
		self.wantsCar = self.goalCar
		self:go(if self.goalCar then "Cars" else "Customize")
	end)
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
	self.money.TextColor3 = if cash > from then Style.accent else Style.red
	Style.move(self.money, 0.9, { TextColor3 = Style.chalk })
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
	self.goalCar = if goal then goal.car else nil
	if goal then
		local isReady = cash >= goal.price
		self.wants.Text = goal.name
		self.wantsMore.Text = if isReady then "" else `${Style.count(goal.price - cash)} to go`
		self.wantsReady.set(if isReady then "Ready to buy" else "")
		self.wantsBar.set(cash / goal.price)
	end
end

-- A screen with everything that is the same on all of them. look: title, more (after the slash), group (see GROUPS),
-- keys (for the bar below) and shade (how dark it is behind the left side, 0 to 1).
type Look = { title: string?, more: string?, group: string?, keys: { { any } }?, shade: number? }
local function screen(self: any, name: string, look: Look): any
	local root = Style.make("Frame", self.gui, { Name = name, BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Visible = false })
	local made: any = { root = root }
	self.screens[name] = made
	-- Darker behind what is written, so that the car keeps the light.
	local shade = Style.make("Frame", root, { Position = UDim2.fromScale(-0.1, -0.1), Size = UDim2.fromScale(1.2, 1.2), BackgroundColor3 = Color3.new(0, 0, 0), ZIndex = 0 })
	local dark = 1 - (look.shade or 0.8)
	Style.make("UIGradient", shade, { Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, dark), NumberSequenceKeypoint.new(0.45, dark + (1 - dark) * 0.55), NumberSequenceKeypoint.new(1, 0.92) }) })
	local top = Style.corner(self.gui, 0, 0, 900, 116)
	top.Parent = root
	made.top = top
	if look.group then
		local group = GROUPS[look.group]
		local title = Kit.title(top, group.title)
		local names, at = {}, 1
		for i, room in group.rooms do
			names[i] = room[1]
			at = if room[2] == name then i else at
		end
		made.group = group
		local tabs = Kit.tabs(top, names, title.at - 8, 58, #names * 164, 40, function(i)
			if group.rooms[i][2] ~= self.room then
				self:go(group.rooms[i][2], i < at)
			end
		end, if self.isTouch then nil else { "1", "2", "3" })
		tabs.choose(at)
	elseif look.title then
		made.title = Kit.title(top, look.title, look.more)
	end
	if name ~= "Main" then
		-- The way back: one button, in the same place everywhere, and always one step up.
		local place = Style.corner(self.gui, 1, 0, 300, 140)
		place.Parent = root
		local back = Kit.button(place, "", 0, 0, 190, 40, "quiet", function()
			Sounds.play("back")
			self:back()
		end, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -36, 0, 90) })
		Kit.icon(back.press, "left", 26, 11, 18, Style.accent, { ZIndex = 5 })
		Style.words(back.press, "BACK", 24, Style.bold, Style.chalk, 54, 5, 90, { ZIndex = 5 })
		if not self.isTouch then
			Kit.cap(back.press, "B", 136, 9, Style.chalk, 22, { ZIndex = 5 })
		end
		made.back = back.press
	end
	if look.keys then
		Kit.keys(self, made, look.keys)
	end
	return made
end

local function corner(self: any, on: any, ax: number, ay: number, w: number, h: number): any
	local frame = Style.corner(self.gui, ax, ay, w, h)
	frame.Parent = on.root
	return frame
end

-- What the rooms in files of their own need of all this.
local TOOLS = { screen = screen, corner = corner }

-- ---------------------------------------------------------------- Main, Play, Credits

local function buildMain(self: any)
	local on = screen(self, "Main", { keys = { { { "^", "v" }, "Choose" }, { { "Enter" }, "Select" } }, shade = 0.86 })
	local side = corner(self, on, 0, 0, 560, 720)
	Style.heavy(Style.words(side, "SLIPSTREAM", 68, Style.bold, Style.chalk, 50, 34, 460, { ZIndex = 3 }), 2)
	Style.heavy(Style.words(side, "STREETS", 68, Style.bold, Style.chalk, 50, 86, 360, { ZIndex = 3 }), 2)
	local at = 50 + Style.wide("STREETS", 68) + 14
	Kit.icon(side, "streak", at, 112, 1, Style.accent, { Size = UDim2.fromOffset(110, 11), ZIndex = 3 })
	Kit.icon(side, "streak", at - 6, 126, 1, Style.accent, { Size = UDim2.fromOffset(76, 9), ZIndex = 3 })
	local entries: { any } = {
		{ name = "Play", run = function()
			-- Whoever has never driven is taken to the first lesson.
			if self.isNew() then
				self:drive("Endless")
			else
				self:go("Play")
			end
		end },
		{ name = "Missions", run = function() self:go("Story") end },
		{ name = "Multiplayer", run = function() self:go(if self.party and self.party:isIn() then "Lobby" else "Rooms") end },
		{ name = "Garage", run = function() self:go("Cars") end },
		{ name = "Shop", run = function() self:go("Shop") end },
		{ name = "Records", run = function() self:go("Records") end },
		{ name = "Settings", run = function() self:go("Settings") end },
	}
	on.entries, on.at, on.rows = entries, 0, {}
	local choose: (number, boolean?) -> ()
	for i, entry in entries do
		local isFirst, isLast = i == 1, i == #entries
		local x, y = 40, if isFirst then 176 elseif isLast then 594 else 196 + i * 56 - 60
		local w, h = if isFirst then 318 else 290, if isFirst then 64 elseif isLast then 38 else 50
		local row = Style.make("TextButton", side, { Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, h), ZIndex = 4 })
		local fill = Shapes.slant(row, if isFirst then Style.ink else Style.accent, h, { Size = UDim2.fromScale(1, 1), ZIndex = 4, Visible = isFirst })
		local edge = if isFirst then Shapes.slant(row, Style.line, h, { Size = UDim2.fromScale(1, 1), ZIndex = 4 }, 2) else nil
		local size = if isFirst then 50 elseif isLast then 24 else 34
		local label = Style.heavy(Style.words(row, entry.name:upper(), size, Style.bold, Style.chalk, if isFirst then 44 elseif isLast then 58 else 38, 0, 0, { Size = UDim2.new(1, -40, 1, 0), ZIndex = 5 }), if isFirst then 1.4 else 0.7)
		local icon: ImageLabel? = nil
		if isFirst then
			icon = Kit.icon(row, "arrow", 244, 14, 36, Style.chalk, { ZIndex = 5 })
		elseif isLast then
			icon = Kit.icon(row, "gear", 24, 7, 24, Style.chalk, { ZIndex = 5 })
		else
			Kit.icon(row, "slash", 10, 9, 1, Style.accent, { Size = UDim2.fromOffset(9, 32), ZIndex = 3 })
			Kit.rule(side, x + 8, y + h + 2, 264)
		end
		row.MouseEnter:Connect(function()
			choose(i)
		end)
		row.Activated:Connect(function()
			Sounds.play("click")
			choose(i)
			entry.run()
		end)
		on.rows[i] = { press = row, fill = fill, edge = edge, label = label, icon = icon }
	end
	function choose(i: number, isAtOnce: boolean?)
		if i == on.at then
			return
		end
		if not isAtOnce then
			Sounds.play("hover", nil, 0.7)
		end
		on.at = i
		for k, row in on.rows do
			local isHere = k == i
			local color = if isHere then Style.ink else Style.chalk
			if k == 1 and row.icon then
				Style.move(row.icon, 0.14, { Position = UDim2.fromOffset(if isHere then 254 else 244, 14) })
			end
			row.label.TextColor3 = color
			row.label:FindFirstChildOfClass("UIStroke").Color = color
			if row.icon then
				Style.paint(row.icon, color)
			end
			if k == 1 then
				Style.paint(row.fill, if isHere then Style.accent else Style.ink)
				Style.paint(row.edge, if isHere then Style.accent else Style.line)
			else
				row.fill.Visible = isHere
				-- The plate shoots in from the left, and the word makes room for it.
				if isHere and not isAtOnce and not Motion.isCalm then
					row.fill.Size = UDim2.new(0.12, 0, 1, 0)
					Style.move(row.fill, 0.14, { Size = UDim2.fromScale(1, 1) })
				end
				Style.move(row.label, 0.12, { Position = UDim2.fromOffset((if k == #on.rows then 58 else 38) + (if isHere then 10 else 0), 0) })
			end
		end
	end
	on.choose = choose
	choose(1, true)
	-- The code of the room one is in, beside Multiplayer.
	on.code = Kit.badge(on.rows[3].press, { Position = UDim2.fromOffset(238, 14), Size = UDim2.fromOffset(80, 22), ZIndex = 6, Visible = false })
	-- What stands there.
	local low = corner(self, on, 1, 1, 420, 130)
	on.update = UpdateCard.new(corner(self, on, 1, 0, 460, 720), low)
	Shapes.image(low, "slash", Style.accent, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -304, 0, 6), Size = UDim2.fromOffset(16, 58), ZIndex = 3 })
	Style.words(low, "CURRENT VEHICLE", 18, Style.bold, Style.chalk, 124, 4, 252, { ZIndex = 3 })
	on.car = Style.heavy(Style.words(low, "", 36, Style.bold, Style.chalk, 120, 20, 290, { ZIndex = 3 }), 1)
	Style.make("Frame", low, { Position = UDim2.fromOffset(106, 63), Size = UDim2.fromOffset(278, 2), BackgroundColor3 = Style.accent, ZIndex = 3 })
	-- How she is doing, over her name, and what can be done about it.
	on.state = Style.words(low, "", 21, Style.bold, Style.tape, 124, -84, 270, { ZIndex = 3 })
	local function mend(isFree: boolean)
		if on.isMending then
			return
		end
		on.isMending = true
		task.spawn(function()
			local isDone = self.stock:repair(isFree)
			on.isMending = false
			Sounds.play(if isDone then "fit" else "no", nil, 0.7)
			self:count()
			on.look()
		end)
	end
	on.fix = Kit.button(low, "", 106, -54, 166, 38, "quiet", function()
		mend(false)
	end)
	on.free = Kit.button(low, "Used, free", 280, -54, 124, 38, "quiet", function()
		mend(true)
	end)
	function on.look()
		local stock = self.stock
		local tires, engine = stock:repairCost()
		local cost = tires + engine
		on.state.Text = Wear.words(stock:wear()):upper()
		on.state.Visible = on.state.Text ~= ""
		on.fix.press.Visible, on.free.press.Visible = cost > 0, Wear.isPoor(stock:wear())
		on.fix.set(`Repair ${Style.count(cost)}`, stock.cash >= cost)
	end
	function on.open()
		on.look()
		on.car.Text = string.upper((string.gsub(Cars.find(self.stock.garage.car).name, "^The ", "")))
		local room = if self.party then self.party.room else nil
		on.code.set(if room then room.code else "")
	end
	function on.key(key: Enum.KeyCode)
		local way = Kit.way(key)
		if way ~= 0 then
			choose((on.at - 1 + way) % #entries + 1)
		elseif Kit.isTake(key) then
			Sounds.play("click")
			entries[on.at].run()
		end
	end
end

-- What kind of run: a card for each, and one button.
local ICONS: { [string]: string } = { Endless = "endless", Highway = "lanes", Clock = "clock", Chase = "police", Drift = "wheels", Gymkhana = "checkers" }
local function buildPlay(self: any)
	local on = screen(self, "Play", { title = "Play", more = "Choose a run", keys = { { { "<", ">" }, "Choose" }, { { "Enter" }, "Start" }, { { "B" }, "Back" } }, shade = 0.6 })
	local place = corner(self, on, 0.5, 1, 1180, 440)
	local W, H, GAP, ROW = 359, 124, 14, 3
	on.at, on.cards = 0, {}
	local choose: (number, boolean?) -> ()
	local function start()
		Sounds.play("buy", nil, 0.7)
		self:drive(Modes.list[on.at].id)
	end
	for i, mode in Modes.list do
		local card = Style.make("TextButton", place, { Position = UDim2.fromOffset(37 + (i - 1) % ROW * (W + GAP), 62 + (i - 1) // ROW * (H + GAP)), Size = UDim2.fromOffset(W, H), ZIndex = 3 })
		local fill = Shapes.panel(card, Style.ink, 20, { Size = UDim2.fromScale(1, 1), ZIndex = 3 })
		local edge = Shapes.panel(card, Style.line, 20, { Size = UDim2.fromScale(1, 1), ZIndex = 3 }, 1.5)
		local icon = Kit.icon(card, ICONS[mode.id], 24, 26, 72, Style.accent, { ZIndex = 4 })
		local name = Style.heavy(Style.words(card, mode.name:upper(), 33, Style.bold, Style.chalk, 116, 26, W - 124, { ZIndex = 4 }), 0.9)
		local note = Style.words(card, mode.note, 21, Style.text, Style.grey, 116, 66, W - 124, { ZIndex = 4 })
		card.MouseEnter:Connect(function()
			choose(i)
		end)
		card.Activated:Connect(function()
			choose(i)
			start()
		end)
		on.cards[i] = { press = card, fill = fill, edge = edge, icon = icon, name = name, note = note }
	end
	function choose(i: number, isAtOnce: boolean?)
		if i == on.at then
			return
		end
		if not isAtOnce then
			Sounds.play("hover", nil, 0.7)
		end
		on.at = i
		for k, card in on.cards do
			local isHere = k == i
			Style.paint(card.fill, if isHere then Style.accent else Style.ink)
			Style.paint(card.edge, if isHere then Style.accent else Style.line)
			Style.paint(card.icon, if isHere then Style.ink else Style.accent)
			card.name.TextColor3 = if isHere then Style.ink else Style.chalk
			card.name:FindFirstChildOfClass("UIStroke").Color = card.name.TextColor3
			card.note.TextColor3 = if isHere then Style.ink else Style.grey
		end
	end
	choose(1, true)
	Kit.button(place, "Start", 877, 338, 266, 50, "main", start)
	Kit.button(place, "How to play", 37, 342, 200, 42, "quiet", function()
		Sounds.play("click")
		self:go("Guide")
	end)
	function on.open()
		local cards = {}
		for i, card in on.cards do
			cards[i] = card.press
		end
		Motion.push(cards, 1)
	end
	function on.key(key: Enum.KeyCode)
		local way = Kit.side(key) + Kit.way(key) * ROW
		if way ~= 0 then
			choose((on.at - 1 + way) % #Modes.list + 1)
		elseif Kit.isTake(key) then
			start()
		end
	end
end

local CREDITS = {
	{ "Game", "Vixiie" },
	{ "Car handling based on", "Vehicle Fundamentals by Prototype Everything" },
	{ "Typeface", "Titillium Web" },
	{ "Test driver", "The cat on the rear shelf" },
}

local function buildCredits(self: any)
	local on = screen(self, "Credits", { title = "Credits", keys = { { { "B" }, "Back" } } })
	local side = corner(self, on, 0, 0, 720, 720)
	local panel = Kit.panel(side, Kit.MARGIN, 130, 600, 372)
	for i, line in CREDITS do
		local y = 22 + (i - 1) * 86
		Style.words(panel, line[1]:upper(), 19, Style.bold, Style.accent, 28, y, 540, { ZIndex = 4 })
		Style.words(panel, line[2], if #line[2] > 24 then 25 else 34, Style.bold, Style.chalk, 28, y + 24, 550, { ZIndex = 4 })
		if i < #CREDITS then
			Kit.rule(panel, 28, y + 76, 544)
		end
	end
	function on.key() end
end

local ROOMS: { [string]: any } = { Cars = CarsRoom, Tuning = TuneRoom, Shop = ShopRoom, Guide = GuideRoom, Story = StoryRoom, Today = TodayRoom, Records = RecordsRoom, Settings = SettingsRoom, Lobby = LobbyRoom }

local function build(self: any, name: string)
	if name == "Main" then
		buildMain(self)
	elseif name == "Play" then
		buildPlay(self)
	elseif name == "Rooms" then
		LobbyRoom.buildDoor(self, TOOLS)
	elseif name == "Credits" then
		buildCredits(self)
	elseif name == "Customize" then
		self:buildBooth()
	else
		ROOMS[name].build(self, TOOLS)
	end
end

-- ---------------------------------------------------------------- The booth

local PAINT_TABS = { { "Body", "body" }, { "Finish", "finish" }, { "Wheels", "rims" }, { "Details", "details" }, { "Cabin glow", "glow" }, { "Underglow", "under" } }
local WRAP_TABS = { { "Wrap", "wrap" }, { "First colour", "ink1" }, { "Second colour", "ink2" } }
local PRINTED_TABS = { { "Wrap", "wrap" }, { "Colour behind it", "base" } }
local TAGS, CHIPS = 7, #Catalog.colors + 1
local FROM, EACH = 50, 156 -- px, where the first card stands and how far it is to the next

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
	local on = screen(self, "Customize", { group = "Garage", keys = { { { "^", "v" }, "Section" }, { { "Q", "E" }, "Tab" }, { { "<", ">" }, "Browse" }, { { "Enter" }, "Buy" }, { { "Right mouse" }, "Look around" } }, shade = 0.35 })
	on.car = self.stock.garage.car
	local pages = bookOf(self).pages
	local side = corner(self, on, 0, 0, 300, 460)
	local entries = {}
	for i, page in pages do
		entries[i] = { name = page.name, icon = page.id }
	end
	Kit.panel(side, Kit.MARGIN, 118, 214, 318)
	on.list = Kit.rail(side, entries, Kit.MARGIN + 6, 128, 202, 298, if self.isTouch then 42 else math.max(27, math.min(34, math.floor(298 / #entries))), function(i)
		self:turnPage(i)
	end)

	-- Along the bottom: tabs, then what there is, then one button.
	local low = corner(self, on, 0.5, 1, 1192, 276)
	on.low = low
	Kit.panel(low, 0, 0, 1192, 212, { ZIndex = 2 })
	on.shelf = Style.make("Frame", low, { BackgroundTransparency = 1, Position = UDim2.fromOffset(20, 10), Size = UDim2.fromOffset(1152, 32), ZIndex = 4 })
	on.tabs, on.tags, on.chips = {}, {}, {}
	on.note = Style.words(low, "", 21, Style.text, Style.chalk, FROM, 172, 760, { ZIndex = 4, TextTruncate = Enum.TextTruncate.AtEnd })
	on.track = Style.make("Frame", low, { Position = UDim2.fromOffset(FROM, 163), Size = UDim2.fromOffset(TAGS * EACH - 8, 4), BackgroundColor3 = Style.metal, ZIndex = 4 })
	on.slider = Style.make("Frame", on.track, { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Style.accent, ZIndex = 5 })
	on.arrows = {}
	for i, way in { -1, 1 } do
		local press = Style.make("TextButton", low, { Position = UDim2.fromOffset(if way < 0 then 10 else 1150, 52), Size = UDim2.fromOffset(32, 104), ZIndex = 4 })
		Kit.icon(press, if way < 0 then "left" else "right", 4, 40, 24, Style.chalk, { ZIndex = 5 })
		press.Activated:Connect(function()
			self:slide(way * (TAGS - 2))
		end)
		on.arrows[i] = press
	end
	for i = 1, TAGS do
		local tag = Style.make("TextButton", low, { Position = UDim2.fromOffset(FROM + (i - 1) * EACH, 50), Size = UDim2.fromOffset(EACH - 8, 108), ZIndex = 4 })
		local fill = Shapes.panel(tag, Style.panel, 9, { Size = UDim2.fromScale(1, 1), ZIndex = 4 })
		local edge = Shapes.panel(tag, Style.metal, 9, { Size = UDim2.fromScale(1, 1), ZIndex = 4 }, 1)
		local bold = Shapes.panel(tag, Style.accent, 9, { Size = UDim2.fromScale(1, 1), ZIndex = 8, Visible = false }, 2.5)
		local art = Style.make("Frame", tag, { BackgroundTransparency = 1, Position = UDim2.fromOffset(4, 4), Size = UDim2.fromOffset(EACH - 16, 58), ZIndex = 5 })
		local name = Style.words(tag, "", 18, Style.bold, Style.chalk, 4, 60, EACH - 16, { TextXAlignment = Kit.CENTER, TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 6 })
		local price = Style.words(tag, "", 17, Style.bold, Style.chalk, 4, 81, EACH - 16, { TextXAlignment = Kit.CENTER, ZIndex = 6 })
		local badge = Kit.badge(tag, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 83), Size = UDim2.fromOffset(80, 18), ZIndex = 6, Visible = false })
		tag.MouseEnter:Connect(function()
			Style.paint(edge, Style.chalk)
		end)
		tag.MouseLeave:Connect(function()
			Style.paint(edge, Style.metal)
		end)
		tag.Activated:Connect(function()
			self:tap(i + (on.first or 0))
		end)
		on.tags[i] = { frame = tag, fill = fill, name = name, price = price, badge = badge, bold = bold, art = art }
	end
	low.InputChanged:Connect(function(input: InputObject)
		if input.UserInputType == Enum.UserInputType.MouseWheel then
			self:slide(if input.Position.Z > 0 then -1 else 1)
		end
	end)
	for i = 1, CHIPS do
		local chip = Style.make("TextButton", low, { Position = UDim2.fromOffset(FROM + (i - 1) * 64, 54), Size = UDim2.fromOffset(72, 96), ZIndex = 4 })
		local color = Shapes.slant(chip, Style.chalk, 96, { Size = UDim2.fromScale(1, 1), ZIndex = 4 })
		if i <= #Catalog.colors then
			local c = Catalog.colors[i][2]
			Style.paint(color, rgb(c[1], c[2], c[3]))
		else
			Style.paint(color, Style.ink)
			for k = 0, 5 do
				Style.make("Frame", chip, { Position = UDim2.fromOffset(22, 14 + k * 7), Size = UDim2.fromOffset(30, 7), BackgroundColor3 = Color3.fromHSV(k / 6, 0.75, 0.95), ZIndex = 5 })
			end
			Style.words(chip, "MIX", 18, Style.bold, Style.chalk, 6, 60, 50, { TextXAlignment = Kit.CENTER, ZIndex = 5 })
		end
		if i == 4 or i > #Catalog.colors then
			-- Black would sink into the panel.
			Shapes.slant(chip, Style.line, 96, { Size = UDim2.fromScale(1, 1), ZIndex = 5 }, 1.5)
		end
		local bold = Shapes.slant(chip, Style.accent, 96, { Size = UDim2.fromScale(1, 1), ZIndex = 6, Visible = false }, 4)
		chip.Activated:Connect(function()
			self:tap(i)
		end)
		on.chips[i] = { frame = chip, bold = bold }
	end
	local button = Kit.button(low, "", 852, 170, 296, 36, "main", function()
		self:take()
	end)
	on.button, on.buttonText, on.buy = button.press, button.label, button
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
		local n = #pages
		local way, aside = Kit.way(key), Kit.side(key)
		if way ~= 0 then
			self:turnPage((self.page - 1 + way) % n + 1)
		elseif aside ~= 0 then
			self:choose(self.pick + aside)
		elseif Kit.turn(key) ~= 0 then
			self:turnTab(self.tab + Kit.turn(key))
		elseif Kit.isTake(key) then
			self:take()
		end
	end
end

-- Slides the counter along without choosing anything.
function Menu.slide(self: any, by: number)
	local on = self.screens.Customize
	local list = goods(self)
	if list then
		on.first = math.clamp((on.first or 0) + by, 0, math.max(#list - TAGS, 0))
		on.isLoose = true
		self:refresh()
		on.isLoose = false
	end
end

-- A card to mix a colour on: shade and strength on the square, hue along the bar.
function Menu.buildMixer(self: any, on: any)
	local card = Kit.panel(on.low, 892, -272, 300, 262, { Visible = false, ZIndex = 5 })
	local field = Style.make("TextButton", card, { Position = UDim2.fromOffset(16, 16), Size = UDim2.fromOffset(268, 166), BackgroundTransparency = 0, ZIndex = 5 })
	local white = Style.make("Frame", field, { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(1, 1, 1), ZIndex = 6 })
	Style.make("UIGradient", white, { Transparency = NumberSequence.new(0, 1) })
	local black = Style.make("Frame", field, { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(0, 0, 0), ZIndex = 7 })
	Style.make("UIGradient", black, { Transparency = NumberSequence.new(1, 0), Rotation = 90 })
	local dot = Style.make("Frame", field, { AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(14, 14), BackgroundTransparency = 1, Rotation = 45, ZIndex = 8 })
	Style.make("UIStroke", dot, { Color = Style.chalk, Thickness = 3, LineJoinMode = Enum.LineJoinMode.Miter })
	local bar = Style.make("TextButton", card, { Position = UDim2.fromOffset(16, 194), Size = UDim2.fromOffset(268, 22), BackgroundTransparency = 0, BackgroundColor3 = Color3.new(1, 1, 1), ZIndex = 5 })
	local all = {}
	for k = 0, 6 do
		all[k + 1] = ColorSequenceKeypoint.new(k / 6, Color3.fromHSV(math.min(k / 6, 0.9999), 1, 1))
	end
	Style.make("UIGradient", bar, { Color = ColorSequence.new(all) })
	local slider = Style.make("Frame", bar, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0, 0.5), Size = UDim2.fromOffset(8, 32), BackgroundColor3 = Style.chalk, ZIndex = 6 })
	local code = Style.make("TextBox", card, { Position = UDim2.fromOffset(18, 224), Size = UDim2.fromOffset(264, 30), TextColor3 = Style.chalk, FontFace = Style.bold, TextSize = 21, ClearTextOnFocus = false, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 5 })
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
	local way = if i < self.tab and not isNew then -1 else 1
	local count = if page.id == "wraps" and (self.stock.garage.paint.wrap == "" or Catalog.pictures[self.stock.garage.paint.wrap]) then 1 else #tabs
	i = math.clamp(i, 1, count)
	if i == self.tab and not isNew then
		return
	end
	self:putBack()
	self.tab = i
	-- Other goods, other tabs; the same ones only show another as chosen.
	local names = {}
	for k = 1, count do
		names[k] = tabs[k][1]
	end
	local key = table.concat(names, "|")
	if on.names ~= key then
		on.names = key
		on.shelf:ClearAllChildren()
		on.shelves = if count > 1 then Kit.tabs(on.shelf, names, 0, 0, math.min(1152, count * 190), 32, function(k)
			self:turnTab(k)
		end) else nil
		if not on.shelves then
			Kit.heading(on.shelf, tabs[1][1], 4, 0, 26)
		end
	end
	if on.shelves then
		on.shelves.choose(i)
	end
	on.tabs = names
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
	-- The new goods are pushed along the counter from the side of their tab.
	local cards = {}
	for _, tag in if list then on.tags else on.chips do
		if tag.frame.Visible then
			table.insert(cards, tag.frame)
		end
	end
	Motion.push(cards, way)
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
	local most = math.max(count - TAGS, 0)
	on.first = math.clamp(on.first or 0, 0, most)
	if not on.isLoose then
		on.first = math.clamp(math.clamp(on.first, self.pick - TAGS + 1, math.max(self.pick - 2, 0)), 0, most)
	end
	on.track.Visible, on.arrows[1].Visible, on.arrows[2].Visible = most > 0, on.first > 0, on.first < most
	if most > 0 then
		on.slider.Position, on.slider.Size = UDim2.fromScale(on.first / count, 0), UDim2.fromScale(TAGS / count, 1)
	end
	for k, tag in on.tags do
		local i = k + on.first
		local thing = if list then list[i] else nil
		tag.frame.Visible = thing ~= nil
		if thing then
			local isPicked = i == self.pick
			local isOn, isOwned = current(self, what) == thing.id, Catalog.owns(garage, thing.id)
			tag.name.Text = thing.name:upper()
			tag.badge.set(if isOn then "On the car" elseif thing.pass and not isOwned then (if thing.pass == "glow" then "With a pass" else "VIP") else "", isOn)
			tag.price.Text = if tag.badge.holder.Visible then "" elseif isOwned then (if thing.price > 0 then "Yours" else "Free") else `${Style.count(thing.price)}`
			tag.price.TextColor3 = if isOwned then Style.grey elseif self.stock.cash >= thing.price then Style.accent else Style.red
			tag.bold.Visible = isPicked
			Style.paint(tag.fill, if isPicked then Style.panel:Lerp(Style.accent, 0.14) else Style.panel)
			Thumbs.show(tag.art, self.visuals.spec, what, thing.id, bookOf(self).pages[self.page].id)
		end
	end
	for i, chip in on.chips do
		chip.frame.Visible = list == nil
		chip.bold.Visible = i == self.pick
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
		on.buy.set(if Market.isOnSale(pass) then `Get {Offers.passes[pass].name}   R$ {Style.count(Market.price(pass))}` else `Comes with {Offers.passes[pass].name}`, Market.isOnSale(pass))
	elseif isForSale and thing then
		local short = thing.price - self.stock.cash
		on.buy.set(if short > 0 then `${Style.count(short)} short` else `Buy   ${Style.count(thing.price)}`, short <= 0)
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
			Style.move(on.button, 0.05, { Position = UDim2.fromOffset(852 + off, 170) }, Enum.EasingStyle.Linear, nil, (i - 1) * 0.05)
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
			local tag = on.tags[self.pick - (on.first or 0)]
			if tag then
				Motion.bolt(tag.frame, "fit")
			else
				Sounds.play("fit")
			end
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
		local key = self.screens.Shop.shows()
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
	-- What is written takes up the left in some rooms and the bottom in others.
	local aside, below = 12, -5
	if name == "Tuning" then
		aside, below = 15, -2
	elseif name == "Customize" then
		aside, below = 5, -7
	end
	self.camera:hold(frame * CFrame.Angles(math.rad(below), math.rad(aside), 0), Garage.lens(45, share), isAtOnce)
end

local function enter(self: any, name: string, isNear: boolean?, isJoined: boolean?)
	local old: any = self.screens[self.room or ""]
	if old then
		local wait = if isNear and self.room ~= name then Motion.leave(old, true) else 0
		if wait > 0 then
			-- Out of the way of the new one at once, gone a moment later.
			if old.group then
				old.top.Visible = false
			end
			task.delay(wait, function()
				if self.screens[self.room or ""] ~= old then
					old.root.Visible = false
				end
			end)
		else
			old.root.Visible = false
		end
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
	on.top.Visible = true
	Motion.arrive(on, isNear, isJoined)
	self:count()
	self:look(not isNear)
	if name == "Main" then
		self:announce()
	end
end

-- After a big update the main menu says what is new, once. Whoever is here for the first time has nothing to compare it to.
-- isAsked: somebody wants to read it again.
function Menu.announce(self: any, isAsked: boolean?)
	local stock = self.stock
	if not isAsked then
		if (stock.settings.news or 0) >= Updates.number then
			return
		elseif self.isNew() then
			stock:set("news", Updates.number)
			return
		end
	end
	-- When everything else has come to rest.
	self.announces = (self.announces or 0) + 1
	local mine = self.announces
	task.delay(0.9, function()
		while Swipe.isBusy do
			task.wait(0.1)
		end
		if self.announces == mine and self.room == "Main" and self.gui.Enabled then
			self.screens.Main.update:show(not isAsked)
			if (stock.settings.news or 0) < Updates.number then
				stock:set("news", Updates.number)
			end
		end
	end)
end

function Menu.news(self: any)
	if not Swipe.isBusy then
		self:go("Main", true)
		self:announce(true)
	end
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
	end, false, self.camera)
end

-- To another room: behind the swipe if it is somewhere else, at once if it is the same corner of the workshop.
-- back: the other way.
function Menu.go(self: any, name: string, back: boolean?)
	if Swipe.isBusy then
		return
	end
	if name == "Guide" and self.room then
		ABOVE.Guide = self.room -- there are two ways to it
	end
	if self.room and Garage.isSame(self.room, name) then
		enter(self, name, true)
		return
	end
	local on = self.screens[self.room or ""]
	if on then
		Motion.leave(on)
	end
	Swipe.run(function()
		enter(self, name)
	end, back, self.camera)
end

-- One step up from wherever this is.
function Menu.back(self: any)
	if self.room and self.room ~= "Main" then
		self:go(ABOVE[self.room] or "Main", true)
	end
end

-- Shows the menu. Call it where nobody can see the change, or at the very start.
-- isJoined: straight on from the opening film, with the title already in its place.
function Menu.open(self: any, name: string?, isJoined: boolean?)
	Sky.indoors(true)
	Sounds.room(true)
	self.gui.Enabled = true
	enter(self, name or "Main", false, isJoined)
	if isJoined and not Motion.isCalm then
		-- The cash comes in from its own side.
		local purse = self.purse
		purse.Position = UDim2.new(1, 400, 0, 0)
		Style.move(purse, 0.4, { Position = UDim2.fromScale(1, 0) }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out, 0.2)
	end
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
		if self.holds(function()
			self:setOff(kind, job)
		end) then
			return
		end
		self:setOff(kind, job)
	end
end
function Menu.setOff(self: any, kind: string?, job: string?)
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
	if not on or Swipe.isBusy or UserInputService:GetFocusedTextBox() then
		return
	end
	if on.takes and on.takes(key) then
		return -- it was waiting for a key
	end
	if self.room == "Main" and on.update.isOpen and (Kit.isTake(key) or key == Key.B or key == Key.Backspace or key == Key.ButtonB) then
		on.update:close()
		return
	end
	if key == Key.B or key == Key.Backspace or key == Key.Escape or key == Key.ButtonB then
		if self.room ~= "Main" then
			Sounds.play("back")
			self:back()
		end
		return
	end
	-- The tabs beside the title.
	local tab = if key == Key.One then 1 elseif key == Key.Two then 2 elseif key == Key.Three then 3 else nil
	if on.group and (tab or key == Key.ButtonL2 or key == Key.ButtonR2) then
		local rooms, at = on.group.rooms, 1
		for i, room in rooms do
			at = if room[2] == self.room then i else at
		end
		local to = tab or (at - 1 + (if key == Key.ButtonR2 then 1 else -1)) % #rooms + 1
		if rooms[to] and to ~= at then
			self:go(rooms[to][2], to < at)
		end
		return
	end
	local press: ((Enum.KeyCode) -> ())? = on.key
	if press then
		press(key)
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

--!strict
-- The admins' own menu: money and parts, asked of the server, and switches for testing on this device.
-- It is only made for admins, and the server refuses everyone else in any case.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Stats = game:GetService("Stats")
local UserInputService = game:GetService("UserInputService")
local Kit = require("./Kit")
local Motion = require("./Motion")
local Shapes = require("./Shapes")
local Sounds = require("./Sounds")
local Style = require("./Style")

local AdminMenu = {}
AdminMenu.__index = AdminMenu

local WIDE, TALL, PAD = 540, 588, 26
local INNER = WIDE - PAD * 2
local GAP = 8
local CENTER = Enum.TextXAlignment.Center
local Quint, Quad = Enum.EasingStyle.Quint, Enum.EasingStyle.Quad
local ZONES = 10 -- wakes drawn at once
local M = 0.28

-- 25000, 25,000, 25k or 1.5m.
function AdminMenu.read(text: string): number?
	local digits, unit = string.match((string.gsub(string.lower(text), "[%s,$]", "")), "^(%-?[%d%.]+)([km]?)$")
	local value = tonumber(digits)
	return if value then value * (if unit == "k" then 1e3 elseif unit == "m" then 1e6 else 1) else nil
end

-- parts: actions { { text, run } }, times and densities the same way, facts () -> string.
function AdminMenu.new(parts: any)
	local gui = Style.screen("Admin", 40)
	local isTouch = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
	local self: any = setmetatable({
		gui = gui,
		remote = ReplicatedStorage:WaitForChild("Admin") :: RemoteFunction,
		facts = parts.facts,
		onSwitch = parts.onSwitch or function() end,
		onBugs = parts.onBugs or function() end, -- the reports that have come in
		onMeet = parts.onMeet or function() end, -- what players see who meet the owner
		onLivery = parts.onLivery or function(_: string?) end,
		-- What is switched on. Read by whoever it concerns.
		on = { safe = false, nitro = false, info = false, telemetry = false, wakes = false, forces = false, passes = false } :: { [string]: boolean },
		players = {} :: { any },
		at = 1,
		isAsking = false,
		sure = nil :: string?, -- waits for a second press
		infoIn = 0,
		frames = 0,
		zones = {} :: { BasePart },
	}, AdminMenu)

	local opener = Kit.button(gui, if isTouch then "Admin" else "Admin   P", 0, 0, 112, 28, "quiet", function()
		self:toggle()
		-- On a phone the dials are at the top.
	end, { AnchorPoint = Vector2.new(0.5, if isTouch then 1 else 0), Position = UDim2.new(0.5, 0, if isTouch then 1 else 0, if isTouch then -6 else 6) })
	self.opener = opener.press

	local place = Style.corner(gui, 1, 0.5, WIDE + 40, TALL + 40)
	local card = Style.make("Frame", place, { BackgroundTransparency = 1, Position = UDim2.fromOffset(20, 20), Size = UDim2.fromOffset(WIDE, TALL), Active = true, ZIndex = 2 })
	Shapes.panel(card, Style.ink, 28, { Size = UDim2.fromScale(1, 1), ZIndex = 2 })
	Shapes.panel(card, Style.line, 28, { Size = UDim2.fromScale(1, 1), ZIndex = 2 }, 1.5)
	-- The two cut corners in the accent.
	Shapes.image(card, "cutTopLine", Style.accent, { Size = UDim2.fromOffset(30, 30), ZIndex = 3 })
	Shapes.image(card, "cutLowLine", Style.accent, { Position = UDim2.new(1, -30, 1, -30), Size = UDim2.fromOffset(30, 30), ZIndex = 3 })
	place.Visible = false
	self.place = place

	-- Buttons beside each other that share the width. list: { text, run, kind? }
	local function row(parent: Instance, x: number, y: number, w: number, list: { any }, h: number?): { any }
		local each = (w - GAP * (#list - 1)) / #list
		local made = {}
		for k, item in list do
			local button: any
			button = Kit.button(parent, item.text, math.floor(x + (k - 1) * (each + GAP)), y, math.floor(each), h or 40, item.kind or "quiet", function()
				Sounds.play("click", nil, 0.8)
				item.run(button)
			end)
			-- Long words on short buttons.
			local size = math.min(21, math.floor((each - 24) / math.max(Style.wide(item.text:upper(), 1), 0.1)))
			button.label.TextSize = size
			made[k] = button
		end
		return made
	end
	-- A frame with a title on its edge. Returns what to put things on.
	local function section(parent: Instance, text: string, y: number, h: number): any
		Style.heavy(Style.words(parent, text:upper(), 24, Style.bold, Style.chalk, 8, y, 300, { ZIndex = 4 }), 0.6)
		local at = 8 + Style.wide(text:upper(), 24) + 14
		Style.make("Frame", parent, { Position = UDim2.fromOffset(at, y + 16), Size = UDim2.fromOffset(INNER - at, 2), BackgroundColor3 = Style.accent, ZIndex = 4 })
		local box = Style.make("Frame", parent, { BackgroundTransparency = 1, Position = UDim2.fromOffset(0, y + 34), Size = UDim2.fromOffset(INNER, h), ZIndex = 3 })
		Shapes.panel(box, Style.panel, 12, { Size = UDim2.fromScale(1, 1), ZIndex = 3 })
		Shapes.panel(box, Style.line, 12, { Size = UDim2.fromScale(1, 1), ZIndex = 3 }, 1)
		return box
	end
	local function field(parent: Instance, x: number, y: number, w: number, hint: string): any
		local holder = Style.make("Frame", parent, { BackgroundTransparency = 1, Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, 40), ZIndex = 4 })
		Shapes.panel(holder, Style.metal, 7, { Size = UDim2.fromScale(1, 1), ZIndex = 4 })
		Shapes.panel(holder, Style.line, 7, { Size = UDim2.fromScale(1, 1), ZIndex = 4 }, 1)
		return Style.make("TextBox", holder, { Position = UDim2.fromOffset(12, 0), Size = UDim2.new(1, -20, 1, 0), FontFace = Style.bold, TextSize = 19, PlaceholderText = hint, PlaceholderColor3 = Style.grey, TextXAlignment = Enum.TextXAlignment.Left, ClearTextOnFocus = false, ZIndex = 6 })
	end

	-- The head: what this is, the two that open something else, and the way out.
	Kit.icon(card, "slash", PAD, 20, 1, Style.accent, { Size = UDim2.fromOffset(18, 48), ZIndex = 4 })
	Style.heavy(Style.words(card, "ADMIN CONTROL", 38, Style.bold, Style.chalk, PAD + 26, 10, 280, { ZIndex = 4 }), 1)
	Style.words(card, "S L I P S T R E A M   S T R E E T S", 15, Style.bold, Style.accent, PAD + 24, 52, 280, { ZIndex = 4 })
	row(card, 296, 26, 196, { { text = "Meet me", run = function()
		self:toggle()
		task.spawn(self.onMeet)
	end }, { text = "Bugs", run = function()
		self:toggle()
		task.spawn(self.onBugs)
	end } }, 32)
	local cross = Style.make("TextButton", card, { Position = UDim2.fromOffset(WIDE - 42, 10), Size = UDim2.fromOffset(34, 34), ZIndex = 5 })
	Kit.icon(cross, "cross", 8, 8, 18, Style.chalk, { ZIndex = 5 })
	cross.Activated:Connect(function()
		self:toggle()
	end)

	-- A page for each tab.
	local pages: { any } = {}
	for k = 1, 4 do
		pages[k] = Style.make("Frame", card, { BackgroundTransparency = 1, Position = UDim2.fromOffset(PAD, 134), Size = UDim2.fromOffset(INNER, 420), Visible = false, ZIndex = 3 })
	end
	self.pages = pages
	self.tabs = Kit.tabs(card, { "Player", "Testing", "Vehicle", "World" }, PAD, 86, INNER, 38, function(k)
		self:show(k)
	end)

	-- ---- Who it is about, their money and their progress.
	local player = pages[1]
	local chosen = section(player, "Selected player", 0, 78)
	for _, way in { -1, 1 } do
		local press = Style.make("TextButton", chosen, { AnchorPoint = Vector2.new(if way < 0 then 0 else 1, 0.5), Position = UDim2.new(if way < 0 then 0 else 1, -way * 12, 0.5, 0), Size = UDim2.fromOffset(40, 40), ZIndex = 5 })
		Shapes.panel(press, Style.line, 8, { Size = UDim2.fromScale(1, 1), ZIndex = 5 }, 1.5)
		Kit.icon(press, if way < 0 then "left" else "right", 11, 11, 18, Style.chalk, { ZIndex = 5 })
		press.Activated:Connect(function()
			Sounds.play("click", nil, 0.8)
			Motion.click(press)
			self:turn(way)
		end)
	end
	Shapes.panel(chosen, Style.chalk, 8, { Position = UDim2.fromOffset(70, 9), Size = UDim2.fromOffset(60, 60), ZIndex = 4 })
	self.face = Style.make("ImageLabel", chosen, { BackgroundTransparency = 1, Position = UDim2.fromOffset(72, 11), Size = UDim2.fromOffset(56, 56), ScaleType = Enum.ScaleType.Crop, ZIndex = 5 })
	self.name = Style.words(chosen, "", 24, Style.bold, Style.chalk, 146, 24, 154, { TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 5 })
	Style.make("Frame", chosen, { Position = UDim2.fromOffset(308, 20), Size = UDim2.fromOffset(1, 38), BackgroundColor3 = Style.line, ZIndex = 5 })
	self.cash = Style.words(chosen, "", 24, Style.bold, Style.chalk, 316, 24, 114, { TextXAlignment = CENTER, ZIndex = 5 })
	-- Looking somebody up by the first letters of their name.
	local find = Style.make("TextButton", player, { Position = UDim2.fromOffset(INNER - 34, 0), Size = UDim2.fromOffset(34, 32), ZIndex = 7 })
	Shapes.panel(find, Style.ink, 7, { Size = UDim2.fromScale(1, 1), ZIndex = 7 })
	Shapes.panel(find, Style.line, 7, { Size = UDim2.fromScale(1, 1), ZIndex = 7 }, 1.5)
	Kit.icon(find, "search", 9, 8, 16, Style.chalk, { ZIndex = 7 })
	local seek = field(player, INNER - 254, -4, 212, "Name")
	seek.Parent.Visible = false
	self.seek = seek
	find.Activated:Connect(function()
		Sounds.play("click", nil, 0.8)
		seek.Parent.Visible = not seek.Parent.Visible
		if seek.Parent.Visible then
			seek.Text = ""
			seek:CaptureFocus()
		end
	end)
	seek.FocusLost:Connect(function()
		self:find(seek.Text)
		seek.Parent.Visible = false
	end)

	local economy = section(player, "Economy", 124, 106)
	local box = field(economy, 12, 10, 186, "25,000 or 25k")
	self.box = box
	local function typed(action: string)
		return function()
			local value = AdminMenu.read(box.Text)
			if value then
				self:ask(action, value)
			else
				self:say("Type an amount first")
			end
		end
	end
	local function give(amount: number)
		return function()
			self:ask("addCash", amount)
		end
	end
	row(economy, 206, 10, INNER - 218, { { text = "Set balance", run = typed("setCash") }, { text = "Add money", run = typed("addCash"), kind = "main" } })
	row(economy, 12, 56, INNER - 24, { { text = "+1,000", run = give(1e3) }, { text = "+10,000", run = give(1e4) }, { text = "+100,000", run = give(1e5) } })

	-- These cannot be taken back, so they want a second press.
	local function twice(action: string, text: string)
		return { text = text, kind = "danger", run = function(b: any)
			if self.sure == action then
				self.sure = nil
				b.set(text)
				self:ask(action)
				return
			end
			self.sure = action
			b.set("Sure?")
			task.delay(2.5, function()
				if self.sure == action then
					self.sure = nil
				end
				b.set(text)
			end)
		end }
	end
	local progress = section(player, "Progression", 276, 62)
	row(progress, 12, 11, INNER - 24, { { text = "Unlock all", run = function()
		self:ask("unlock")
	end }, twice("strip", "Reset cars"), twice("records", "Reset records") })

	-- ---- Switches, for this device only.
	self.switches = {}
	local testing = section(pages[2], "On this device", 0, 4 * 50 + 14)
	local half = (INNER - 24 - GAP) / 2
	for k, item in { { "safe", "No damage" }, { "nitro", "Endless nitrous" }, { "telemetry", "Tire telemetry" }, { "info", "Debug numbers" }, { "wakes", "Show slipstreams" }, { "forces", "Show forces" }, { "passes", "Every pass" } } do
		local id, text = item[1], item[2]
		local press = Style.make("TextButton", testing, { Position = UDim2.fromOffset(12 + (k - 1) % 2 * (half + GAP), 10 + (k - 1) // 2 * 50), Size = UDim2.fromOffset(half, 44), ZIndex = 4 })
		local edge = Shapes.panel(press, Style.line, 8, { Size = UDim2.fromScale(1, 1), ZIndex = 4 }, 1.5)
		Style.words(press, text, 19, Style.bold, Style.chalk, 14, 10, half - 80, { ZIndex = 5 })
		-- A slot with a plate that slides across.
		Shapes.slant(press, Style.metal, 20, { Position = UDim2.fromOffset(half - 64, 12), Size = UDim2.fromOffset(52, 20), ZIndex = 5 })
		local knob = Shapes.slant(press, Style.grey, 20, { Position = UDim2.fromOffset(half - 64, 12), Size = UDim2.fromOffset(28, 20), ZIndex = 6 })
		press.Activated:Connect(function()
			Sounds.play("click", nil, 0.8, if self.on[id] then 0.9 else 1.1)
			self:switch(id)
		end)
		self.switches[id] = { press = press, edge = edge, knob = knob, off = half - 64, on = half - 40 }
	end
	-- The number of an uploaded livery, to see it on the car that is driven or shown.
	local wraps = section(pages[2], "Try a livery", 266, 60)
	local livery = field(wraps, 12, 10, INNER - 24, "Image ID, then Enter. Empty takes it off")
	livery.FocusLost:Connect(function(isEnter: boolean)
		if isEnter then
			self.onLivery(string.match(livery.Text, "%d+"))
		end
	end)

	-- ---- The car, and the world around it.
	local function grid(parent: Instance, text: string, y: number, list: { any }, across: number)
		local lines = math.ceil(#list / across)
		local place_ = section(parent, text, y, lines * 50 + 12)
		for k = 1, lines do
			local some = {}
			for i = (k - 1) * across + 1, math.min(k * across, #list) do
				table.insert(some, list[i])
			end
			row(place_, 12, 10 + (k - 1) * 50, (INNER - 24 + GAP) / across * #some - GAP, some, 42)
		end
	end
	grid(pages[3], "The car you are in", 0, parts.actions, 2)
	grid(pages[4], "Time of day", 0, parts.times, 2)
	grid(pages[4], "Traffic", 160, parts.densities, 2)

	-- The foot: what the server said, and how to close this.
	Style.make("Frame", card, { Position = UDim2.fromOffset(PAD, TALL - 60), Size = UDim2.fromOffset(INNER, 1), BackgroundColor3 = Style.line, ZIndex = 3 })
	self.note = Style.words(card, "", 20, Style.bold, Style.accent, PAD + 4, TALL - 46, 280, { ZIndex = 4 })
	if not isTouch then
		Kit.cap(card, "P", WIDE - 164, TALL - 46, Style.chalk, 24)
		Style.words(card, "CLOSE PANEL", 18, Style.bold, Style.chalk, WIDE - 132, TALL - 45, 110, { ZIndex = 4 })
	end

	-- The numbers, over the key list.
	self.info = Style.make("TextLabel", gui, {
		AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 16, 1, -16), Size = UDim2.fromOffset(330, 212), BackgroundTransparency = 0.1, BackgroundColor3 = Style.ink, TextSize = 15, TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top, Visible = false,
	})
	Style.make("UIPadding", self.info, { PaddingLeft = UDim.new(0, 10), PaddingTop = UDim.new(0, 8) })
	for id in self.on do
		self:paint(id)
	end
	self:show(1)
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	return self
end

function AdminMenu.say(self: any, text: string)
	self.note.Text = text
	if text ~= "" and self.place.Visible then
		Motion.bolt(self.note)
	end
end

function AdminMenu.show(self: any, page: number)
	local way = if page < (self.page or 1) then -1 else 1
	self.page = page
	self.tabs.choose(page)
	for i, one in self.pages do
		one.Visible = i == page
	end
	Motion.push({ self.pages[page] }, way)
end

function AdminMenu.paint(self: any, id: string)
	local item, isOn = self.switches[id], self.on[id]
	Style.paint(item.edge, if isOn then Style.accent else Style.line)
	Style.paint(item.knob, if isOn then Style.accent else Style.grey)
	Style.move(item.knob, 0.14, { Position = UDim2.fromOffset(if isOn then item.on else item.off, 12) })
end

function AdminMenu.switch(self: any, id: string)
	self.on[id] = not self.on[id]
	self:paint(id)
	self.info.Visible = self.on.info
	self.onSwitch(id, self.on[id])
	if id == "passes" then
		task.spawn(function()
			self:ask("passes", if self.on.passes then 1 else 0)
		end)
	end
end

function AdminMenu.toggle(self: any)
	self.isOpen = not self.isOpen
	local isOpen = self.isOpen
	local shut = UDim2.new(1, self.place.Size.X.Offset * 1.9, 0.5, 0)
	if isOpen then
		self.place.Visible = true
		if not Motion.isCalm then
			-- A drawer: out of the side it is mounted on.
			self.place.Position = shut
			Style.move(self.place, 0.3, { Position = UDim2.fromScale(1, 0.5) }, Quint)
		end
		task.spawn(function()
			self:ask("look")
		end)
	elseif Motion.isCalm then
		self.place.Visible = false
	else
		Style.move(self.place, 0.16, { Position = shut }, Quad, Enum.EasingDirection.In)
		task.delay(0.17, function()
			if not self.isOpen then
				self.place.Visible = false
			end
		end)
	end
end

local function show(self: any)
	local who = self.players[self.at]
	self.name.Text = if who then who.name else "Nobody"
	self.cash.Text = if who then `${Style.count(who.cash)}` else ""
	self.face.Image = if who then `rbxthumb://type=AvatarHeadShot&id={who.id}&w=150&h=150` else ""
end

-- Whoever's name begins with this, or has it somewhere.
function AdminMenu.find(self: any, text: string)
	local wanted = string.lower((string.gsub(text, "%s", "")))
	if wanted == "" then
		return
	end
	local best: number? = nil
	for i, who in self.players do
		local at = string.find(string.lower(who.name), wanted, 1, true)
		if at == 1 then
			best = i
			break
		elseif at and not best then
			best = i
		end
	end
	if best then
		self.at = best
		show(self)
	else
		self:say("Nobody here by that name")
	end
end

function AdminMenu.turn(self: any, by: number)
	if #self.players > 0 then
		self.at = (self.at - 1 + by) % #self.players + 1
	end
	show(self)
end

-- Yields until the server has answered.
function AdminMenu.ask(self: any, action: string, value: number?)
	if self.isAsking then
		return
	end
	self.isAsking = true
	local who = self.players[self.at]
	local id = if who then who.id else Players.LocalPlayer.UserId
	local ok, answer = pcall(function()
		return self.remote:InvokeServer(action, id, value)
	end)
	self.isAsking = false
	if not ok or type(answer) ~= "table" then
		self:say("The server said no")
		return
	end
	self.players, self.at = answer.players, 1
	for i, other in answer.players do
		if other.id == id then
			self.at = i
		end
	end
	show(self)
	self:say(answer.said or (if action == "look" then "" else "That did not work"))
end

-- Boxes on the road where a car's wake is felt.
local function drawZones(self: any, cars: { any }, world: any, Draft: any)
	local used = 0
	if self.on.wakes and world then
		for _, car in cars do
			if used >= ZONES then
				break
			end
			if car.state ~= "Drive" or car.v < 6 then
				continue
			end
			used += 1
			local zone = self.zones[used]
			if not zone then
				zone = Instance.new("Part")
				zone.Name = "Wake"
				zone.Anchored = true
				zone.CanCollide, zone.CanQuery, zone.CanTouch, zone.CastShadow = false, false, false, false
				zone.Material = Enum.Material.Neon
				zone.Color = Color3.fromRGB(84, 176, 255)
				zone.Transparency = 0.75
				self.zones[used] = zone
			end
			local reach = Draft.reach(car)
			local back = car.half + reach / 2
			zone.Size = Vector3.new(car.width, 0.1, reach) / M
			zone.CFrame = CFrame.new((car.x - math.sin(car.h) * back - world.originX) / M, (car.y + 0.15) / M, -(car.z - math.cos(car.h) * back - world.originZ) / M) * CFrame.Angles(0, -car.h, 0)
			zone.Parent = workspace
		end
	end
	for i = used + 1, #self.zones do
		self.zones[i].Parent = nil
	end
end

-- Every frame. near: the cars around the player.
function AdminMenu.update(self: any, dt: number, near: { any }, world: any, Draft: any)
	drawZones(self, near, world, Draft)
	self.frames += 1
	self.infoIn += dt
	if self.infoIn >= 0.25 then
		if self.on.info then
			local own = string.format("%d fps   %d MB   %d instances", self.frames / self.infoIn, Stats:GetTotalMemoryUsageMb(), Stats.InstanceCount)
			self.info.Text = own .. "\n" .. self.facts()
		end
		self.frames, self.infoIn = 0, 0
	end
end

return AdminMenu

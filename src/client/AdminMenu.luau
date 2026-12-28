--!strict
-- The admins' own menu: money and parts, asked of the server, and switches for testing on this device.
-- It is only made for admins, and the server refuses everyone else in any case.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Stats = game:GetService("Stats")
local UserInputService = game:GetService("UserInputService")
local Sounds = require("./Sounds")
local Style = require("./Style")

local AdminMenu = {}
AdminMenu.__index = AdminMenu

local WIDE, TALL, PAD = 420, 656, 24
local INNER = WIDE - PAD * 2
local CENTER = Enum.TextXAlignment.Center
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

	local opener = Style.make("TextButton", gui, {
		-- On a phone the dials are at the top.
		AnchorPoint = Vector2.new(0.5, if isTouch then 1 else 0), Position = UDim2.new(0.5, 0, if isTouch then 1 else 0, if isTouch then -6 else 6), Size = UDim2.fromOffset(92, 28), Text = if isTouch then "Admin" else "Admin   P", TextSize = 15, FontFace = Style.bold, BackgroundColor3 = Style.ink, BackgroundTransparency = 0.35,
	})
	opener.Activated:Connect(function()
		self:toggle()
	end)

	local place = Style.corner(gui, 1, 0.5, WIDE + 60, TALL + 40)
	local card = Style.make("Frame", place, { Position = UDim2.fromOffset(30, 20), Size = UDim2.fromOffset(WIDE, TALL), BackgroundColor3 = Style.paper, Active = true })
	place.Visible = false
	self.place = place

	local function button(text: string, x: number, y: number, w: number, run: (any) -> (), color: Color3?): any
		local b = Style.make("TextButton", card, {
			Text = text, TextSize = 16, FontFace = Style.bold, TextXAlignment = CENTER, BackgroundTransparency = 0, BackgroundColor3 = color or Style.ink, Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, 30),
		})
		b.Activated:Connect(function()
			Sounds.play("click", nil, 0.8)
			run(b)
		end)
		return b
	end
	-- A row of buttons that share the width.
	local function row(y: number, list: { any })
		local gap = 6
		local w = (INNER - gap * (#list - 1)) / #list
		for i, item in list do
			button(item.text, PAD + (i - 1) * (w + gap), y, w, item.run, item.color)
		end
	end
	local function heading(text: string, y: number)
		Style.words(card, text, 16, Style.black, Style.ink, PAD, y, INNER)
		Style.make("Frame", card, { Position = UDim2.fromOffset(PAD, y + 21), Size = UDim2.fromOffset(INNER, 2), BackgroundColor3 = Style.ink })
	end

	Style.words(card, "Admin", 32, Style.black, Style.ink, PAD, 10, 130)
	button("Close", WIDE - PAD - 70, 16, 70, function()
		self:toggle()
	end)

	button("Bugs", WIDE - PAD - 146, 16, 70, function()
		self:toggle()
		task.spawn(self.onBugs)
	end)
	button("Meet me", WIDE - PAD - 236, 16, 84, function()
		self:toggle()
		task.spawn(self.onMeet)
	end)

	heading("Player", 56)
	button("<", PAD, 84, 34, function()
		self:turn(-1)
	end)
	button(">", WIDE - PAD - 34, 84, 34, function()
		self:turn(1)
	end)
	self.name = Style.words(card, "", 18, Style.bold, Style.ink, PAD + 40, 87, INNER - 80, { TextXAlignment = CENTER })

	heading("Money and parts", 122)
	local box = Style.make("TextBox", card, {
		Position = UDim2.fromOffset(PAD, 150), Size = UDim2.fromOffset(150, 30), BackgroundTransparency = 0, BackgroundColor3 = Style.shade, TextColor3 = Style.ink, FontFace = Style.bold, TextSize = 17, PlaceholderText = "25000 or 25k", ClearTextOnFocus = false,
	})
	self.box = box
	local function typed(action: string)
		local value = AdminMenu.read(box.Text)
		if value then
			self:ask(action, value)
		else
			self:say("Type an amount first")
		end
	end
	button("Set to this", PAD + 156, 150, 105, function()
		typed("setCash")
	end)
	button("Add this", PAD + 267, 150, 105, function()
		typed("addCash")
	end)
	local function give(amount: number)
		return function()
			self:ask("addCash", amount)
		end
	end
	row(186, { { text = "+1,000", run = give(1e3) }, { text = "+10,000", run = give(1e4) }, { text = "+100,000", run = give(1e5) } })
	local function twice(action: string, text: string)
		return { text = text, color = Style.red, run = function(b: any)
			-- These cannot be taken back, so they want a second press.
			if self.sure == action then
				self.sure = nil
				b.Text = text
				self:ask(action)
				return
			end
			self.sure = action
			b.Text = "Sure?"
			task.delay(2.5, function()
				if self.sure == action then
					self.sure = nil
				end
				b.Text = text
			end)
		end }
	end
	row(222, { { text = "Unlock all", run = function()
		self:ask("unlock")
	end }, twice("strip", "Reset cars"), twice("records", "Reset records") })

	heading("Testing, on this device", 264)
	self.switches = {}
	for i, item in { { "safe", "No damage" }, { "nitro", "Endless nitrous" }, { "telemetry", "Tire telemetry" }, { "info", "Debug numbers" }, { "wakes", "Show slipstreams" }, { "forces", "Show forces" }, { "passes", "Every pass" } } do
		local id, text = item[1], item[2]
		local w = (INNER - 6) / 2
		self.switches[id] = { text = text, button = button(text, PAD + (i - 1) % 2 * (w + 6), 292 + (i - 1) // 2 * 36, w, function()
			self:switch(id)
		end) }
	end

	-- The number of an uploaded livery, to see it on the car that is driven or shown.
	local livery = Style.make("TextBox", card, {
		Position = UDim2.fromOffset(PAD + (INNER - 6) / 2 + 6, 400), Size = UDim2.fromOffset((INNER - 6) / 2, 30), BackgroundTransparency = 0, BackgroundColor3 = Style.shade, TextColor3 = Style.ink, FontFace = Style.bold, TextSize = 16, PlaceholderText = "Try livery: image ID", ClearTextOnFocus = false,
	})
	livery.FocusLost:Connect(function(isEnter: boolean)
		if isEnter then
			self.onLivery(string.match(livery.Text, "%d+"))
		end
	end)
	heading("Car", 440)
	row(468, parts.actions)
	heading("Time and traffic", 510)
	row(538, parts.times)
	row(574, parts.densities)
	self.note = Style.words(card, "", 18, Style.marker, Style.blue, PAD, 614, INNER)

	-- The numbers, over the key list.
	self.info = Style.make("TextLabel", gui, {
		AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 16, 1, -16), Size = UDim2.fromOffset(330, 212), BackgroundTransparency = 0.1, BackgroundColor3 = Style.ink, TextSize = 15, TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top, Visible = false,
	})
	Style.make("UIPadding", self.info, { PaddingLeft = UDim.new(0, 10), PaddingTop = UDim.new(0, 8) })
	for id in self.on do
		self:paint(id)
	end
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	return self
end

function AdminMenu.say(self: any, text: string)
	self.note.Text = text
end

function AdminMenu.paint(self: any, id: string)
	local item = self.switches[id]
	item.button.BackgroundColor3 = if self.on[id] then Style.tape else Style.shade
	item.button.TextColor3 = Style.ink
	item.button.Text = if self.on[id] then `{item.text}: on` else `{item.text}: off`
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
	self.place.Visible = not self.place.Visible
	if self.place.Visible then
		task.spawn(function()
			self:ask("look")
		end)
	end
end

local function show(self: any)
	local who = self.players[self.at]
	self.name.Text = if who then `{who.name}   ${Style.count(who.cash)}` else "Nobody"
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
				zone.Color = Style.blue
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

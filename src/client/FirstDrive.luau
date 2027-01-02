--!strict
-- The driving lesson: one thing at a time, shown before it is asked for. A card plays each trick on a little road, with the
-- buttons it takes; arrows on the real road show where to do it; and for the slipstream there is a truck to follow.
-- It is the first drive of whoever is new, with money at the end, and the book in the menu starts it again.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Draft = require(Shared.Scoring.Draft)
local Kinds = require(Shared.Traffic.Kinds)
local Controls = require("./Controls")
local Coach = require("./Coach")
local Demo = require("./Demo")
local Kit = require("./Kit")
local Motion = require("./Motion")
local Shapes = require("./Shapes")
local Sounds = require("./Sounds")
local Style = require("./Style")

local FirstDrive = {}
FirstDrive.__index = FirstDrive

local Key = Enum.KeyCode
local FAST, SLOW = 70 / 3.6, 25 / 3.6 -- m/s: what counts as moving along, and as slow
local WINDY = 60 / 3.6 -- m/s from which there is a slipstream worth the name
local ENOUGH = 1500 -- points for the last one
local GIVES_UP = 60 -- s until a trick that will not come is left out
local LOST = 240 -- m to the truck, and it is time for another one
local W, H = 640, 158
local PATH = "FirstDrive"

-- The buttons: on the keyboard, on a pad, and what the one on the screen says. down: the keys that count as pressing it.
type Button = { key: string, pad: string, touch: string, down: { Enum.KeyCode } }
-- key: its name in Shared/Garage/Keys.
local BUTTONS: { [string]: Button } = {
	gas = { key = "gas", pad = "RT", touch = "Gas", down = { Key.Up } },
	brake = { key = "brake", pad = "LT", touch = "Brake", down = { Key.Down } },
	left = { key = "left", pad = "Stick <", touch = "Left", down = { Key.Left } },
	right = { key = "right", pad = "Stick >", touch = "Right", down = { Key.Right } },
	drift = { key = "handbrake", pad = "A", touch = "Drift", down = { Key.ButtonA } },
}

-- What a step may look at. more: what only the real road has; nil in a test.
type Now = { speed: number, misses: number, slings: number, points: number, sideways: number, against: number, seconds: number, wake: number, charge: number, gap: number }
-- scene: in Demo. step: as in Metrics on the server. say: what to do, as things are just now. show: what to draw on the road.
-- isPart: goes straight on to the next one.
type Step = {
	step: string?, title: string, scene: string, buttons: { string }, needsTruck: boolean?, isPart: boolean?, patience: number?,
	say: (any, Now) -> string, share: (Now, Now) -> number, show: ((any, any) -> any)?,
}

local function always(text: string): (any, Now) -> string
	return function()
		return text
	end
end

-- Whoever is next ahead, for a close pass, and the better side of them.
local function nextAhead(self: any, more: any): (any, number)
	local me, traffic = more.me, more.traffic.traffic
	local sin, cos = math.sin(me.h), math.cos(me.h)
	local best, least = nil, 130
	for _, car in traffic.cars do
		local dx, dz = car.x - me.x, car.z - me.z
		local ahead, off = dx * sin + dz * cos, math.abs(dx * cos - dz * sin)
		if car.state == "Drive" and ahead > -car.half and off < 9 and math.cos(car.h - me.h) > 0.8 then
			-- Not from one to the other and back while they drive side by side.
			local d = ahead - (if car == self.about then 15 else 0)
			if d < least then
				best, least = car, d
			end
		end
	end
	if best ~= self.about then
		self.about, self.side = best, 0
	end
	if best and self.side == 0 then
		local left, right = traffic:beside(best, -1), traffic:beside(best, 1)
		self.side = if left > right then -1 else 1
	end
	return best, self.side
end

local STEPS: { Step } = {
	{
		step = "Set off", title = "Get going", scene = "Go", buttons = { "gas", "left", "right" },
		say = always("Hold the gas and steer. Keep going until the bar is full"),
		share = function(now)
			return now.speed / FAST
		end,
	},
	{
		title = "Now slow down", scene = "Brake", buttons = { "brake" }, say = always("Hold the brake. Standing still, it backs you up"),
		share = function(now)
			return (FAST - now.speed) / (FAST - SLOW)
		end,
	},
	{
		step = "Close pass", title = "Squeeze past a car", scene = "Pass", buttons = { "gas", "left", "right" }, say = always("Drive past on the arrows. The closer, the more it pays"),
		share = function(now, was)
			return now.misses - was.misses
		end,
		show = function(self, more)
			local car, side = nextAhead(self, more)
			return if car then { mode = "Pass", car = car, side = side, charge = 1, text = "Pass me close" } else nil
		end,
	},
	{
		title = "Hide behind the truck", scene = "Tuck", buttons = { "gas" }, needsTruck = true, isPart = true, patience = 90,
		say = function(self, now)
			return if not self.truck then "A truck will be with you in a moment. Keep driving"
				elseif now.gap > Draft.BIG_REACH then "Catch up with the truck"
				elseif now.speed < WINDY then "Faster. There is no slipstream below 60 km/h"
				elseif now.wake > 0.15 then "That's it. Stay right behind it, and the bar fills up"
				else "Closer, and right behind it. Drive on the arrows"
		end,
		share = function(now)
			return now.charge / Draft.READY
		end,
		show = function(self, more)
			local car = self.truck
			return if car then { mode = "Follow", car = car, side = 0, charge = more.draft.charge, text = if more.draft.wake < 0.15 then "Get behind me" else nil } else nil
		end,
	},
	{
		step = "Slipstream", title = "Now pull out!", scene = "Sling", buttons = { "gas", "left", "right" }, needsTruck = true, patience = 90,
		say = function(self, now)
			return if self.way ~= 0 then `Steer {if self.way < 0 then "left" else "right"}, out from behind it, and keep the gas down`
				elseif now.charge >= Draft.READY then "Hold it. Wait for a gap beside you"
				else "It has run out. Hide behind the truck again until the bar is bright"
		end,
		share = function(now, was)
			return now.slings - was.slings
		end,
		show = function(self, more)
			local car = more.draft.lead or self.truck
			local show = if car then Coach.slip(more.draft, more.me, more.traffic.traffic, car, if more.draft.wake < 0.15 then "Get behind me" else nil) else nil
			self.way = if show and show.mode == "Out" then show.side else 0
			return show
		end,
	},
	{
		title = "Throw the back out", scene = "Drift", buttons = { "drift", "left", "right" }, say = always("Steer into a bend, tap the handbrake, then steer the way you slide"),
		share = function(now, was)
			return (now.sideways - was.sideways) / 0.8
		end,
	},
	{
		title = "Dare the wrong side", scene = "Against", buttons = { "gas", "left", "right" }, say = always("Every metre among oncoming traffic pays. Look far ahead"),
		share = function(now, was)
			return (now.against - was.against) / 2.5
		end,
		show = function(_, more)
			-- Only while nobody is coming.
			for _, side in { -1, 1 } do
				if more.traffic.traffic:beside(more.me, side) == 1 then
					return { mode = "Out", car = nil, side = side, charge = 1 }
				end
			end
			return nil
		end,
	},
	{
		title = "Keep the combo alive", scene = "Combo", buttons = {}, say = always("One trick after another multiplies everything. A knock ends it"),
		share = function(now, was)
			return (now.points - was.points) / ENOUGH
		end,
	},
	{
		title = "Ten points are a dollar", scene = "Cash", buttons = {},
		say = function(self)
			return if self.isTouch then "A crash, New run or Garage ends the run and pays you out" else "A crash, a new run or the garage pays you out"
		end,
		share = function(now, was)
			return (now.seconds - was.seconds) / 6
		end,
	},
}
FirstDrive.steps = STEPS

-- tell: lets the server know of a step. parts: hud, coach and fx, which it borrows.
function FirstDrive.new(tell: (string) -> (), parts: any?)
	local gui = Style.screen(PATH, 6)
	local isTouch = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
	-- On a phone the dials are at the top.
	local top = if isTouch then 0.25 else 0.03
	local card = Style.make("Frame", gui, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, -0.5), Size = UDim2.fromOffset(W, H), BackgroundTransparency = 1 })
	Style.fit(gui, card)
	Shapes.panel(card, Style.ink, 16, { Size = UDim2.fromScale(1, 1) })
	local edge = Shapes.panel(card, Style.line, 16, { Size = UDim2.fromScale(1, 1) }, 2)
	local demo = Demo.new(card, { Position = UDim2.fromOffset(16, 16), ZIndex = 3 })
	local title = Style.heavy(Style.words(card, "", 33, Style.bold, Style.chalk, 286, 8, 300, { ZIndex = 3 }), 0.8)
	local count = Style.words(card, "", 18, Style.bold, Style.accent, 286, 16, W - 306, { ZIndex = 3, TextXAlignment = Enum.TextXAlignment.Right })
	local note = Style.words(card, "", 20, Style.text, Style.chalk, 286, 50, W - 306, { Size = UDim2.fromOffset(W - 306, 48), TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top, ZIndex = 3 })
	local caps = Style.make("Frame", card, { BackgroundTransparency = 1, Position = UDim2.fromOffset(286, 102), Size = UDim2.fromOffset(W - 306, 32), ZIndex = 3 })
	local bar = Kit.bar(card, 16, H - 17, W - 34, 7)
	-- What is stamped over it when something has been done.
	local done = Style.make("Frame", card, { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Visible = false, ZIndex = 8 })
	Shapes.panel(done, Style.accent, 16, { Size = UDim2.fromScale(1, 1), ZIndex = 8 })
	local mark = Kit.icon(done, "check", 0, 0, 1, Style.ink, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(206, H / 2), Size = UDim2.fromOffset(74, 74), ZIndex = 9 })
	local cheer = Style.heavy(Style.words(done, "THAT'S IT!", 52, Style.bold, Style.ink, 262, H / 2 - 34, 340, { ZIndex = 9 }), 1.4)
	local skip = Kit.button(card, "Skip lesson", W - 142, H + 8, 142, 30, "quiet", function() end)
	gui.Enabled = false
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	local self: any = setmetatable({
		gui = gui, count = count, title = title, note = note, fill = bar.fill, card = card, edge = edge, demo = demo, caps = caps, done = done, mark = mark, cheer = cheer, home = UDim2.fromScale(0.5, top),
		hud = if parts then parts.hud else nil, coach = if parts then parts.coach else nil, fx = if parts then parts.fx else nil,
		tell = tell, isTouch = isTouch, at = 0, was = nil :: Now?, forSeconds = 0, rest = 1.2, isOver = false, seconds = 0, buttons = {} :: { any },
		truck = nil :: any, view = nil :: any, truckIn = 0, about = nil :: any, side = 0, way = 0, shown = 0,
	}, FirstDrive)
	skip.press.Activated:Connect(function()
		self:finish("Skipped")
	end)
	return self
end

-- The truck becomes one of many.
local function release(self: any)
	local car = self.truck
	if car then
		car.isTarget = false
		car.driver.hurry, car.driver.keen = 0.95, 0.4
	end
	self.truck = nil
end

-- Takes everything away that belongs to it.
function FirstDrive.stop(self: any)
	self.isOver = true
	release(self)
	if self.hud then
		self.hud.wants = nil
	end
	if self.coach then
		self.coach:hide()
	end
	self.gui:Destroy()
end

function FirstDrive.finish(self: any, how: string)
	if not self.isOver then
		self:stop()
		self.tell(how)
	end
end

-- The buttons of a step, as caps in a row.
local function drawButtons(self: any, step: Step)
	self.caps:ClearAllChildren()
	self.buttons = {}
	local isPad = UserInputService:GetLastInputType() == Enum.UserInputType.Gamepad1
	local x = 0
	for _, name in step.buttons do
		local button = BUTTONS[name]
		local text = if self.isTouch then button.touch elseif isPad then button.pad else Controls.shown(button.key)
		local wide = math.max(34, Style.wide(text, 19) + 24)
		local cap = Style.make("Frame", self.caps, { Position = UDim2.fromOffset(x, 0), Size = UDim2.fromOffset(wide, 30), BackgroundColor3 = Style.metal, ZIndex = 4 })
		Style.make("UICorner", cap, { CornerRadius = UDim.new(0, 6) })
		local rim = Style.make("UIStroke", cap, { Color = Style.chalk, Thickness = 1.5, ApplyStrokeMode = Enum.ApplyStrokeMode.Border })
		local label = Style.words(cap, text, 19, Style.bold, Style.chalk, 0, 0, wide, { Size = UDim2.fromScale(1, 1), TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 5 })
		self.buttons[name] = { cap = cap, rim = rim, label = label, x = x, down = button.down, key = button.key }
		x += wide + 10
	end
end

local function show(self: any)
	local step = STEPS[self.at]
	self.title.Text = step.title
	self.count.Text = `{self.at} / {#STEPS}`
	self.fill.Size = UDim2.fromScale(0, 1)
	self.done.Visible = false
	self.about, self.side, self.way = nil, 0, 0
	drawButtons(self, step)
	self.demo:play(step.scene)
	local isFirst = not self.gui.Enabled
	self.gui.Enabled = true
	if Motion.isCalm then
		self.card.Position = self.home
	elseif isFirst or self.isAway then
		self.card.Position = self.home - UDim2.fromScale(0, 0.45)
		Style.move(self.card, 0.36, { Position = self.home }, Enum.EasingStyle.Back)
		task.delay(0.2, function()
			Sounds.play("drop", nil, 0.2, 1.2)
		end)
	else
		self.card.Position = self.home
	end
	self.isAway = false
end

-- Something has been done: a plate slams over the card, and the road joins in.
local function praise(self: any, step: Step)
	self.done.Visible = true
	self.cheer.Text = if step.step == "Slipstream" then "SLINGSHOT!" else "THAT'S IT!"
	if not Motion.isCalm then
		self.mark.Size = UDim2.fromOffset(170, 170)
		Style.move(self.mark, 0.16, { Size = UDim2.fromOffset(74, 74) }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	end
	Sounds.play("bank", nil, 0.8)
	if self.fx then
		self.fx:hoopla(Style.accent, 0.6)
		self.fx:slivers(0, 8, Style.accent)
	end
	-- And away, before the next one comes.
	task.delay(0.95, function()
		if not self.isOver and self.done.Visible and not Motion.isCalm then
			self.isAway = true
			Style.move(self.card, 0.18, { Position = self.home - UDim2.fromScale(0, 0.45) }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		end
	end)
end

-- Keeps a truck on the road ahead while there is something to learn from it.
local function seeToTruck(self: any, dt: number, more: any, isWanted: boolean)
	local view, me, car = more.traffic, more.me, self.truck
	if car then
		local dx, dz = car.x - me.x, car.z - me.z
		local ahead = dx * math.sin(me.h) + dz * math.cos(me.h)
		local away = math.sqrt(dx * dx + dz * dz)
		if not isWanted or view ~= self.view or car.state ~= "Drive" or away > LOST or ahead < -30 then
			release(self)
			return
		end
		-- It waits for whoever is far behind, and does not hold up whoever is close.
		car.driver.hurry = if away > 75 then 0.8 else 1.45
		local look = view.looks and view.looks[car]
		if look and look.color ~= Style.accent then
			look.color = Style.accent
			for _, part in look.paint do
				part.Color = Style.accent
			end
		end
		return
	end
	self.truckIn -= dt
	if isWanted and self.truckIn <= 0 and me.v > 6 and not more.isOut then
		self.truckIn = 1.2
		car = view.traffic:addTarget(me, Kinds.guide, 38, 150, 1.2)
		if car then
			-- It stays in its lane, whatever happens.
			car.driver.keen = 99
			self.truck, self.view = car, view
			Sounds.play("gust", nil, 0.5, 1.1)
		end
	end
end

-- Every frame on the road. speed: m/s, score: of the run, wake: how deep in a slipstream. more: the road, the traffic, the
-- slipstream and where one is on it.
function FirstDrive.update(self: any, dt: number, speed: number, score: any, wake: number, more: any?)
	if self.isOver then
		return
	end
	self.seconds += dt
	local step: Step? = STEPS[self.at]
	if more and more.traffic then
		local after = STEPS[self.at + 1]
		seeToTruck(self, dt, more, (step ~= nil and step.needsTruck == true) or (self.rest > 0 and after ~= nil and after.needsTruck == true))
	end
	local gap = 999
	if more and self.truck then
		gap = math.sqrt((self.truck.x - more.me.x) ^ 2 + (self.truck.z - more.me.z) ^ 2) - self.truck.half - more.me.half
	end
	local now: Now = { speed = speed, misses = score.misses, slings = score.slings, points = score.total, sideways = score.sideways, against = score.against, seconds = self.seconds, wake = wake, charge = if more and more.draft then more.draft.charge else self.charge or 0, gap = gap }
	local was = self.was
	if was and (now.misses < was.misses or now.points < was.points) then
		-- A new run has begun in the meantime.
		was.misses, was.slings, was.points, was.sideways, was.against = 0, 0, 0, 0, 0
	end
	local isResting = self.rest > 0
	if self.coach and more then
		local shows = if step and not isResting and step.show and more.traffic then step.show(self, more) else nil
		if not shows then
			more.draft.side = 0
		end
		self.coach:update(dt, shows, more.me, more.world)
	end
	if isResting then
		self.rest -= dt
		if self.rest <= 0 then
			self.at += 1
			if self.at > #STEPS then
				self:finish("First drive done")
				return
			end
			self.was, self.forSeconds = now, 0
			show(self)
		end
		return
	end
	self.forSeconds += dt
	local this = step :: Step
	self.note.Text = this.say(self, now)
	-- The card pulses at the moment that counts.
	local isNow = self.way ~= 0
	Style.paint(self.edge, if isNow and self.seconds * 6 % 2 < 1 then Style.accent else Style.line)

	-- The caps go down with the picture, and light up when they are really pressed.
	local held = self.demo:update(dt)
	local wants: { [string]: boolean } = {}
	for name, button in self.buttons do
		local isDown = if self.hud and self.isTouch then self.hud.touch[name] == true else false
		isDown = isDown or Controls.isDown(button.key)
		for _, key in button.down do
			isDown = isDown or UserInputService:IsKeyDown(key)
		end
		local isShown = held[name] == true
		-- With a side to go to, only that one counts.
		if self.way ~= 0 and (name == "left" or name == "right") then
			isShown = name == (if self.way < 0 then "left" else "right")
		end
		wants[name] = isShown
		button.cap.BackgroundColor3 = if isDown then Style.chalk elseif isShown then Style.accent else Style.metal
		button.label.TextColor3 = if isDown or isShown then Style.ink else Style.chalk
		button.rim.Color = if isDown then Style.accent else Style.chalk
		button.cap.Position = UDim2.fromOffset(button.x, if isDown or isShown then 3 else 0)
	end
	if self.hud then
		self.hud.wants = wants
	end

	local share = math.clamp(this.share(now, was :: Now), 0, 1)
	self.fill.Size = UDim2.fromScale(share, 1)
	if share >= 1 or self.forSeconds > (this.patience or GIVES_UP) then
		if share >= 1 and this.isPart then
			Sounds.play("tick", nil, 0.9, 1.4)
			self.rest = 0.05
			return
		end
		if share >= 1 then
			if this.step then
				self.tell(this.step)
			end
			praise(self, this)
		end
		if self.hud then
			self.hud.wants = nil
		end
		self.way = 0
		self.rest = 1.4
	end
end

function FirstDrive.hide(self: any)
	self.gui.Enabled = false
	if self.hud then
		self.hud.wants = nil
	end
	if self.coach then
		self.coach:hide()
	end
end

function FirstDrive.unhide(self: any)
	if not self.isOver and self.at > 0 then
		self.gui.Enabled = true
	end
end

return FirstDrive

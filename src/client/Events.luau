--!strict
-- Events during a run: a truck full of money to be rammed until it bursts, a car on the run, a minute to wreck everything.
-- What there is and what it pays is in Shared/Scoring/Events. Only for whoever drives alone.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Rules = require(Shared.Scoring.Events)
local Kinds = require(Shared.Traffic.Kinds)
local EventHud = require("./EventHud")
local Pops = require("./Pops")
local Quality = require("./Quality")
local Sounds = require("./Sounds")

local Events = {}
Events.__index = Events

local M = 0.28
local rgb = Color3.fromRGB
local GOLD, NOTE, DARK, ARMOUR = rgb(255, 206, 74), rgb(118, 176, 112), rgb(38, 46, 42), rgb(58, 74, 64)
local NOTES = 46 -- banknotes in the air at once
local LOST = 620 -- m, further than that they are gone
local LEAST = 1.2 -- m/s of a knock that does nothing to them

type Note = { part: Part, at: Vector3, move: Vector3, spin: Vector3, turn: Vector3, age: number, isHome: boolean }

-- parts: hud, runs, effects, crash (for softer knocks), camera.
function Events.new(parts: any)
	return setmetatable({
		hud = parts.hud, runs = parts.runs, effects = parts.effects, onSoft = parts.onSoft or function() end, onJolt = parts.onJolt or function(_: number) end,
		screen = EventHud.new(), rng = Random.new(),
		waits = Rules.FIRST_FROM, last = nil :: string?, score = nil :: any,
		on = nil :: Rules.Event?, left = 0, done = 0, car = nil :: any, view = nil :: any, base = 0, seen = 0, -- the event going on
		dress = {} :: { { part: Part, offset: CFrame } }, dressed = nil :: string?,
		notes = {} :: { Note }, folder = nil :: Folder?, chink = 0,
	}, Events)
end

local function folderOf(self: any): Folder
	if not self.folder then
		local folder = Instance.new("Folder")
		folder.Name = "Money"
		folder.Parent = workspace
		self.folder = folder
	end
	return self.folder
end

local function block(size: Vector3, color: Color3, material: Enum.Material?): Part
	local part = Instance.new("Part")
	part.Name = "Gold"
	part.Anchored = true
	part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = false, false, false, false
	part.Size, part.Color, part.Material = size / M, color, material or Enum.Material.SmoothPlastic
	return part
end

-- What makes them stand out in traffic.
local function dressUp(self: any, id: string)
	if self.dressed == id then
		return
	end
	for _, item in self.dress do
		item.part:Destroy()
	end
	self.dress, self.dressed = {}, id
	local function add(size: Vector3, at: Vector3, color: Color3, material: Enum.Material?, turn: CFrame?)
		local part = block(size, color, material)
		part.Parent = folderOf(self)
		table.insert(self.dress, { part = part, offset = CFrame.new(at / M) * (turn or CFrame.identity) })
	end
	local neon = Enum.Material.Neon
	if id == "Money" then
		for _, side in { -1, 1 } do
			-- Stripes along the box, and a dollar made of bars.
			add(Vector3.new(0.05, 0.16, 5.2), Vector3.new(side * 1.21, 3.05, 1.1), GOLD, neon)
			add(Vector3.new(0.05, 0.16, 5.2), Vector3.new(side * 1.21, 1.15, 1.1), GOLD, neon)
			for i, y in { 2.6, 2.1, 1.6 } do
				add(Vector3.new(0.06, 0.13, 0.8), Vector3.new(side * 1.22, y, 1.1), GOLD, neon)
				if i < 3 then
					add(Vector3.new(0.06, 0.5, 0.13), Vector3.new(side * 1.22, y - 0.25, 1.1 + side * (if i == 1 then -0.34 else 0.34)), GOLD, neon)
				end
			end
			add(Vector3.new(0.06, 1.35, 0.1), Vector3.new(side * 1.22, 2.1, 1.1), GOLD, neon)
		end
		add(Vector3.new(1.9, 0.14, 0.05), Vector3.new(0, 2.95, 3.97), GOLD, neon)
		add(Vector3.new(1.9, 0.14, 0.05), Vector3.new(0, 1.2, 3.97), GOLD, neon)
	else
		add(Vector3.new(0.34, 0.02, 4.4), Vector3.new(0, 1.46, 0.1), rgb(255, 60, 44), neon)
		for _, side in { -1, 1 } do
			add(Vector3.new(0.03, 0.08, 3.4), Vector3.new(side * 0.93, 0.34, 0), rgb(255, 60, 44), neon)
		end
		add(Vector3.new(1.5, 0.05, 0.3), Vector3.new(0, 1.32, 2.15), DARK)
	end
end

local function undress(self: any)
	for _, item in self.dress do
		item.part.Parent = nil
	end
end

-- Banknotes out of the back of it. home: they come flying to the player afterwards.
local function burst(self: any, at: Vector3, count: number, velocity: Vector3, power: number, isHome: boolean)
	local rng = self.rng
	for _ = 1, math.ceil(count * (0.4 + 0.6 * Quality.share)) do
		local note: Note
		if #self.notes >= NOTES then
			note = table.remove(self.notes, 1) :: Note
		else
			note = { part = block(Vector3.new(0.62, 0.02, 0.28), NOTE), at = at, move = Vector3.zero, spin = Vector3.zero, turn = Vector3.zero, age = 0, isHome = false }
		end
		note.at = at + Vector3.new(rng:NextNumber(-3, 3), rng:NextNumber(0, 4), rng:NextNumber(-3, 3))
		note.move = velocity + Vector3.new(rng:NextNumber(-1, 1), rng:NextNumber(0.5, 1.6), rng:NextNumber(-1, 1)) * power
		note.spin = Vector3.new(rng:NextNumber(-9, 9), rng:NextNumber(-9, 9), rng:NextNumber(-9, 9))
		note.age, note.isHome = 0, isHome
		note.part.Color = NOTE:Lerp(rgb(196, 214, 172), rng:NextNumber())
		note.part.Parent = folderOf(self)
		table.insert(self.notes, note)
	end
end

local function flutter(self: any, dt: number, here: Vector3, velocity: Vector3)
	self.chink -= dt
	for i = #self.notes, 1, -1 do
		local note: Note = self.notes[i]
		note.age += dt
		local isOver = note.age > 5
		if note.isHome and note.age > 0.7 then
			-- Home, faster and faster.
			local way = here + Vector3.new(0, 3, 0) - note.at
			note.move = velocity + way * math.min((note.age - 0.7) * 9 + 1.5, 14)
			if way.Magnitude < 5 then
				isOver = true
				if self.chink <= 0 then
					self.chink = 0.07
					Sounds.play("tick", nil, 0.6, 1.5 + self.rng:NextNumber() * 0.4)
				end
			end
		else
			-- Paper: it soon has the speed of the air, and falls slowly.
			local drag = 1 - math.exp(-1.6 * dt)
			note.move += (Vector3.new(0, -9, 0) - note.move) * drag
		end
		note.at += note.move * dt
		note.turn += note.spin * dt
		note.part.CFrame = CFrame.new(note.at) * CFrame.Angles(note.turn.X, note.turn.Y, note.turn.Z)
		if isOver then
			note.part:Destroy()
			table.remove(self.notes, i)
		end
	end
end

-- Takes whoever was hunted out of the traffic, or lets them stay behind as a wreck.
local function release(self: any, isWreck: boolean)
	local car, view = self.car, self.view
	self.car = nil
	undress(self)
	if car and view then
		if isWreck and car.state == "Loose" then
			car.isTarget, car.hazard = false, true
			car.hitAt = 99 -- it does not drive on
		elseif car.state ~= "Gone" then
			view.traffic:remove(car)
		end
	end
end

-- Off the road, or the end of a run.
function Events.quit(self: any)
	release(self, false)
	self.on = nil
	self.screen:hide()
	self.screen.age = 99
	self.waits = self.rng:NextNumber(Rules.FIRST_FROM, Rules.FIRST_TO)
end

local function finish(self: any, isWon: boolean)
	local event = self.on :: Rules.Event
	self.on = nil
	self.waits = self.rng:NextNumber(Rules.FROM, Rules.TO)
	self.screen:hide()
	if isWon then
		self.runs.score:bonus(event.won, event.points)
		self.screen:announce(`+{event.points // 1000},{string.format("%03d", event.points % 1000)}`, event.won, true)
		Sounds.play("buy", nil, 0.9)
		Sounds.play("stamp", nil, 0.8)
	else
		self.hud:say(event.lost, 2.5)
		Sounds.play("no", nil, 0.6)
	end
	release(self, isWon)
end

-- Begins one. Returns whether there was a place for it. me, view: as traffic knows them.
function Events.begin(self: any, event: Rules.Event, view: any, me: any): boolean
	if event.isHunt then
		local isMoney = event.id == "Money"
		local car = view.traffic:addTarget(me, if isMoney then Kinds.money else Kinds.runner, 90, if isMoney then 260 else 190, event.hurry or 1)
		if not car then
			return false
		end
		self.car, self.view = car, view
		dressUp(self, event.id)
	end
	self.on, self.left, self.done, self.last = event, event.seconds, 0, event.id
	self.base = if event.id == "Smash" then self.runs.score.wrecked else self.runs.score.misses
	self.screen:announce(event.title, event.call)
	Sounds.play("gust", nil, 0.8, 0.8)
	Sounds.play("drop", nil, 0.7, 0.8)
	return true
end

-- Somebody has been hit. Called by whoever sees to the traffic.
function Events.hit(self: any, car: any)
	if car == self.car then
		self.onSoft()
	end
end

local function hunt(self: any, dt: number, event: Rules.Event, chassis: BasePart, me: any): boolean?
	local car, view = self.car, self.view
	if car.state == "Gone" then
		return false
	end
	local look = view.looks[car]
	local base: CFrame? = if look then look.base else nil
	if car.hitAt > 0 then
		local blow = math.max(car.hitAt - LEAST, 0)
		car.hitAt = 0
		if blow > 0 and base then
			self.done += blow
			self.screen:bump()
			local at = base.Position + Vector3.new(0, 2 / M, 0)
			if event.id == "Money" then
				burst(self, at, 4 + blow, Vector3.new(car.vx, 0, -car.vz) / M * 0.8, 22, true)
			end
			Pops.show(at, `-{math.ceil(blow / event.goal * 100)}%`, GOLD, 34)
			self.onJolt(0.3)
		end
	end
	local away = math.sqrt((car.x - me.x) ^ 2 + (car.z - me.z) ^ 2)
	if base then
		for _, item in self.dress do
			item.part.CFrame = base * item.offset
			if not item.part.Parent then
				item.part.Parent = folderOf(self)
			end
		end
		if look.color ~= DARK then
			look.color = DARK
			for _, part in look.paint do
				part.Color = DARK
			end
			for _, part in look.lights.Cargo or {} do
				part.Color = ARMOUR -- the box behind the cab
			end
		end
	end
	if self.done >= event.goal then
		if base then
			local at, v = base.Position + Vector3.new(0, 1.5 / M, 0), Vector3.new(car.vx, 0, -car.vz)
			view:destroyed(car)
			self.effects:crash(at, Vector3.yAxis, v / M, 1, { GOLD, NOTE, DARK, rgb(240, 120, 30), rgb(30, 30, 32) })
			burst(self, at, if event.id == "Money" then NOTES else 16, v / M * 0.7, 46, true)
			Sounds.play("crash4", "World", 0.9, 0.8)
			self.onJolt(0.8)
		end
		return true
	elseif away > LOST then
		return false
	end
	self.screen:mark(dt, if base then base.Position + Vector3.new(0, car.kind.height / M, 0) else nil, event.title, 1 - self.done / event.goal, away, self.runs.board.isMph)
	self.screen:board(event.title, self.left, if away > 60 then "Catch it" else "Ram it", 1 - self.done / event.goal)
	return nil
end

-- Every frame on the road alone. isOff: no events here, such as during a police chase.
function Events.update(self: any, dt: number, view: any, me: any, chassis: BasePart, isOff: boolean)
	local runs = self.runs
	local velocity = chassis.AssemblyLinearVelocity
	if #self.notes > 0 then
		flutter(self, dt, chassis.Position, velocity)
	end
	local flat = velocity * Vector3.new(1, 0, 1)
	self.screen:fly(dt, chassis.Position, if flat.Magnitude > 15 then flat.Unit else (chassis.CFrame.LookVector * Vector3.new(1, 0, 1)).Unit)
	if self.score ~= runs.score then
		self:quit()
		self.score = runs.score
	end
	if runs.state ~= "Driving" or isOff or not (view and view.isReady) or (self.view and self.on and self.view ~= view and self.on.isHunt) then
		if self.on then
			self:quit()
		end
		return
	end
	local event: Rules.Event? = self.on
	if not event then
		self.waits -= if me.v > 8 then dt else 0
		if self.waits <= 0 then
			self.waits = 4 -- if there is no room for it, once more in a moment
			self:begin(Rules.pick(self.rng:NextNumber(), self.last), view, me)
		end
		return
	end
	local before = math.ceil(self.left)
	self.left -= dt
	if self.left < 6 and math.ceil(self.left) < before then
		Sounds.play("tick", nil, 0.9)
	end
	local isWon: boolean? = nil
	if event.isHunt then
		isWon = hunt(self, dt, event, chassis, me)
	else
		local done = (if event.id == "Smash" then runs.score.wrecked else runs.score.misses) - self.base
		if done > self.done then
			self.screen:bump()
		end
		self.done = done
		self.screen:board(event.title, self.left, `{math.min(done, event.goal)} of {event.goal}`, done / event.goal)
		isWon = if done >= event.goal then true else nil
	end
	if isWon == nil and self.left <= 0 then
		isWon = false
	end
	if isWon ~= nil then
		finish(self, isWon)
	end
end

function Events.shift(self: any, move: Vector3)
	for _, note in self.notes do
		note.at += move
	end
end

-- In the garage there is none of it.
function Events.hide(self: any)
	if self.on then
		self:quit()
	end
	for _, note in self.notes do
		note.part:Destroy()
	end
	table.clear(self.notes)
	self.screen.folder.Parent = nil
end

return Events

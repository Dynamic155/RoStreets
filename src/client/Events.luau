--!strict
-- Events during a run: a truck full of money to be rammed until it bursts, a car on the run, a minute to wreck everything.
-- What there is and what it pays is in Shared/Scoring/Events. Only for whoever drives alone.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Dress: { [string]: any } = require(Shared.Scoring.EventDress) :: any
local Rules = require(Shared.Scoring.Events)
local Kinds = require(Shared.Traffic.Kinds)
local Blast = require("./Blast")
local EventHud = require("./EventHud")
local Pops = require("./Pops")
local Quality = require("./Quality")
local Sounds = require("./Sounds")
local Style = require("./Style")

local Events = {}
Events.__index = Events

local M = 0.28
local rgb = Color3.fromRGB
local GOLD, NOTE, DARK = rgb(255, 206, 74), rgb(118, 176, 112), rgb(38, 46, 42)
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
		dress = {} :: { any }, dressed = nil :: string?, fire = nil :: any, swing = 0, shake = 0, time = 0, leakIn = 0,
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

-- What makes them stand out in traffic: see Shared/Scoring/EventDress.
local AXES: { [string]: CFrame } = { Can = CFrame.Angles(0, 0, math.rad(90)), Drum = CFrame.Angles(0, math.rad(90), 0) }
local function dressUp(self: any, id: string)
	if self.dressed == id then
		return
	end
	for _, item in self.dress do
		item.part:Destroy()
	end
	self.dress, self.dressed = {}, id
	for _, bit in Dress[id].bits do
		local s, at, turn, color = bit.size, bit.at, bit.turn or { 0, 0, 0 }, bit.color
		local isRound = bit.shape == "Can" or bit.shape == "Roll" or bit.shape == "Drum"
		local part = block(if isRound then Vector3.new(s[3], s[1], s[2]) else Vector3.new(s[1], s[2], s[3]), rgb(color[1], color[2], color[3]), if bit.material then (Enum.Material :: any)[bit.material] else nil)
		part.Shape = if isRound then Enum.PartType.Cylinder else Enum.PartType.Block
		part.CastShadow = s[1] * s[2] > 0.5
		if bit.shape == "Ball" then
			local mesh = Instance.new("SpecialMesh")
			mesh.MeshType = Enum.MeshType.Sphere
			mesh.Parent = part
		end
		if bit.text then
			local gui = Style.make("SurfaceGui", part, { Face = if at[1] > 0 then Enum.NormalId.Right else Enum.NormalId.Left, SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud, PixelsPerStud = 24, LightInfluence = 1 })
			Style.make("TextLabel", gui, { Size = UDim2.fromScale(1, 1), TextScaled = true, Text = bit.text, FontFace = Style.black, TextColor3 = GOLD })
		end
		part.Parent = folderOf(self)
		table.insert(self.dress, {
			part = part, kind = bit.part,
			offset = CFrame.new(Vector3.new(at[1], at[2], at[3]) / M) * CFrame.Angles(math.rad(turn[1]), math.rad(turn[2]), math.rad(turn[3])) * (AXES[bit.shape] or CFrame.identity),
		})
	end
end

-- Where a piece is by now: doors swing open as it takes knocks, lamps flash, and the loot comes off in the end.
local function settle(self: any, item: any, base: CFrame, harm: number)
	local kind = item.kind
	local offset = item.offset
	if kind == "DoorLeft" or kind == "DoorRight" then
		local at = Dress[self.dressed].doors[kind]
		local hinge = CFrame.new(Vector3.new(at[1], at[2], at[3]) / M)
		offset = hinge * CFrame.Angles(0, (if kind == "DoorLeft" then -1 else 1) * self.swing, 0) * hinge:Inverse() * offset
	elseif kind == "Beacon" then
		local isLit = self.time * 2.2 % 1 < 0.5
		item.part.Material = if isLit then Enum.Material.Neon else Enum.Material.SmoothPlastic
	elseif kind == "Loot" then
		-- It hops about on the roof.
		offset += Vector3.new(0, math.abs(math.sin(self.time * 13 + offset.X * 2)) * 0.10 * (0.4 + harm), 0)
	end
	item.part.CFrame = base * offset
end

local function undress(self: any)
	for _, item in self.dress do
		item.part.Parent = nil
	end
end

-- A banknote: a dark edge, a pale middle and a dollar in it, on both sides.
local function noteOf(): Part
	local part = block(Vector3.new(0.62, 0.015, 0.28), NOTE)
	part.Name = "Note"
	if Quality.share > 0.6 then
		for _, face in { Enum.NormalId.Top, Enum.NormalId.Bottom } do
			local gui = Style.make("SurfaceGui", part, { Face = face, SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud, PixelsPerStud = 30, LightInfluence = 1, MaxDistance = 90 })
			local inner = Style.make("Frame", gui, { Position = UDim2.fromScale(0.06, 0.12), Size = UDim2.fromScale(0.88, 0.76), BackgroundColor3 = rgb(206, 222, 188) })
			Style.make("TextLabel", inner, { Size = UDim2.fromScale(1, 1), TextScaled = true, Text = "$", FontFace = Style.black, TextColor3 = rgb(58, 104, 62) })
		end
	end
	return part
end

-- Banknotes out of the back of it. home: they come flying to the player afterwards.
local function burst(self: any, at: Vector3, count: number, velocity: Vector3, power: number, isHome: boolean)
	local rng = self.rng
	for _ = 1, math.ceil(count * (0.4 + 0.6 * Quality.share)) do
		local note: Note
		if #self.notes >= NOTES then
			note = table.remove(self.notes, 1) :: Note
		else
			note = { part = noteOf(), at = at, move = Vector3.zero, spin = Vector3.zero, turn = Vector3.zero, age = 0, isHome = false }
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
	if self.fire then
		self.fire.stop()
		self.fire = nil
	end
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
		self.swing, self.shake, self.leakIn = 0, 0, 1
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
			self.shake = 1
			self.effects:sparkle(base.Position + Vector3.new(0, 0.6 / M, 0), Vector3.yAxis, Vector3.new(car.vx, 0, -car.vz) / M, 6 + blow * 2)
			Pops.show(at, `-{math.ceil(blow / event.goal * 100)}%`, GOLD, 34)
			self.onJolt(0.3)
		end
	end
	local away = math.sqrt((car.x - me.x) ^ 2 + (car.z - me.z) ^ 2)
	if base then
		local harm = math.clamp(self.done / event.goal, 0, 1)
		local look3D = Dress[event.id]
		self.time += dt
		self.shake *= math.exp(-3 * dt)
		-- The doors fly open at the first good knock and go on banging after that.
		local open = if harm > 0.15 then 1.1 + 1.2 * harm + math.sin(self.time * 7) * 0.12 + math.sin(self.time * 23) * 0.3 * self.shake else 0
		self.swing += (open - self.swing) * (1 - math.exp(-6 * dt))
		self.fire = self.fire or Blast.burning(folderOf(self))
		self.fire.set(base * CFrame.new(Vector3.new(look3D.fire[1], look3D.fire[2], look3D.fire[3]) / M), harm, dt)
		-- It leaves a trail of notes, more and more of them.
		self.leakIn -= dt
		if self.leakIn <= 0 then
			local isMoney = event.id == "Money"
			self.leakIn = (if isMoney then 0.5 else 0.9) - 0.35 * harm
			if harm > 0.15 or not isMoney then
				local from = base * (Vector3.new(0, if isMoney then 2 else 1.8, if isMoney then 4.1 else 0.9) / M)
				burst(self, from, 1 + math.floor(harm * 3), Vector3.new(car.vx, 0, -car.vz) / M * 0.45, 9, false)
			end
		end
		for _, item in self.dress do
			settle(self, item, base, harm)
			if not item.part.Parent then
				item.part.Parent = folderOf(self)
			end
		end
		local paint = rgb(look3D.paint[1], look3D.paint[2], look3D.paint[3])
		if look.color ~= paint then
			look.color = paint
			for _, part in look.paint do
				part.Color = paint
			end
			for _, part in look.lights.Cargo or {} do
				part.Color = rgb(look3D.cargo[1], look3D.cargo[2], look3D.cargo[3]) -- the box behind the cab
			end
		end
	end
	if self.done >= event.goal then
		if base then
			local at, v = base.Position + Vector3.new(0, 1.5 / M, 0), Vector3.new(car.vx, 0, -car.vz)
			view:destroyed(car)
			Blast.at(folderOf(self), at, if event.id == "Money" then 1.25 else 0.9, v / M)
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

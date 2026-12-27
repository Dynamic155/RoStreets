--!strict
-- The crash moment. Remembers the last few seconds of the car and of the traffic around it, and shows a big crash
-- once more from the side of the road, slowly where it hurts.
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local Sounds = require("./Sounds")
local Style = require("./Style")

local Replay = {}
Replay.__index = Replay

type Frame = { t: number, at: CFrame, springs: { number }, steer: { number }, spin: { number }, doors: { [string]: number }, cars: { [any]: CFrame } }
type Mark = { t: number, kind: string, args: { any }, at: CFrame?, velocity: Vector3? } -- what bent or scratched something, and when

local KEPT = 3.4 -- s
local EVERY = 1 / 65 -- s between two pictures
local AROUND = 260 -- studs
local BEFORE, AFTER = 1.35, 1.05 -- s shown around the crash
local MARKS = 70
-- From when on, counted from the crash, and how fast.
local PACE = { { -math.huge, 0.95 }, { -0.35, 0.24 }, { 0.55, 0.7 } }

-- parts: chassis, effects.
function Replay.new(parts: any)
	return setmetatable({
		chassis = parts.chassis,
		effects = parts.effects,
		isOn = false,
		isWanted = true, -- as set by the player
		time = 0,
		wait = 0,
		frames = {} :: { Frame },
		marks = {} :: { Mark }, -- on the player's car since it was last whole
		dents = {} :: { Mark }, -- on others, lately
		hitAt = nil :: number?,
		gui = nil :: any,
		rig = nil :: any, view = nil :: any, now = 0, index = 1, markIn = 1, dentIn = 1,
		eye = Vector3.zero, drift = Vector3.zero, age = 0,
	}, Replay)
end

local function build(self: any)
	local gui = Style.screen("Replay", 25, { ScreenInsets = Enum.ScreenInsets.None })
	local isTouch = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
	self.bars = {}
	for i, y in { 0, 1 } do
		self.bars[i] = Style.make("Frame", gui, { AnchorPoint = Vector2.new(0, y), Position = UDim2.fromScale(0, y), Size = UDim2.fromScale(1, 0.11), BackgroundColor3 = Color3.new(0, 0, 0) })
	end
	local corner = Style.corner(gui, 0, 0, 400, 80)
	Style.words(corner, "Once more, slowly", 28, Style.marker, Style.tape, 46, 20, 400)
	local low = Style.corner(gui, 1, 1, 400, 80)
	Style.words(low, if isTouch then "Tap to skip" else "Any key to skip", 19, Style.text, Style.chalk, 0, 30, 354, { TextXAlignment = Enum.TextXAlignment.Right })
	gui.Enabled = false
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	self.gui = gui
end

-- Another car, another road, or the same car as good as new.
function Replay.clear(self: any)
	table.clear(self.frames)
	table.clear(self.marks)
	table.clear(self.dents)
	self.hitAt = nil
end

-- Every frame of a run. rig: vehicle, panels, visuals. view: the traffic, or nil.
function Replay.record(self: any, dt: number, rig: any, view: any)
	if self.isOn or not self.isWanted then
		return
	end
	self.time += dt
	if self.hitAt and self.time > self.hitAt + AFTER then
		return
	end
	self.wait -= dt
	if self.wait > 0 then
		return
	end
	self.wait = EVERY
	local springs, steer, spin, doors = {}, {}, {}, {}
	for i, wheel in rig.vehicle.wheels do
		springs[i], steer[i], spin[i] = wheel.springLength, wheel.steerAngle, wheel.shownAngularVelocity
	end
	for name, panel in rig.panels.list do
		doors[name] = panel.angle
	end
	local frames = self.frames
	local at = self.chassis.CFrame
	table.insert(frames, { t = self.time, at = at, springs = springs, steer = steer, spin = spin, doors = doors, cars = if view then view:note(at.Position, AROUND) else {} })
	while frames[1].t < self.time - KEPT do
		table.remove(frames, 1)
	end
	while self.dents[1] and self.dents[1].t < self.time - KEPT do
		table.remove(self.dents, 1)
	end
end

-- Something was done to the player's car: hit or scrape, with what CarDamage was told.
function Replay.mark(self: any, kind: string, velocity: Vector3, ...: any)
	if self.isOn or not self.isWanted then
		return
	end
	if #self.marks >= MARKS then
		-- An old scratch is missed the least.
		local oldest = 1
		for i, mark in self.marks do
			if mark.kind == "scrape" then
				oldest = i
				break
			end
		end
		table.remove(self.marks, oldest)
	end
	table.insert(self.marks, { t = self.time, kind = kind, args = { ... }, at = nil, velocity = velocity })
end

-- And to somebody else's.
function Replay.dent(self: any, ...: any)
	if not self.isOn and self.isWanted then
		table.insert(self.dents, { t = self.time, kind = "dent", args = { ... }, at = nil, velocity = nil })
	end
end

-- This was the big one.
function Replay.crash(self: any)
	self.hitAt = self.time
end

function Replay.canPlay(self: any): boolean
	local hit = self.hitAt
	return self.isWanted == true and not self.isOn and hit ~= nil and #self.frames > 20 and self.frames[1].t < hit - 0.4 and self.frames[#self.frames].t > hit + 0.2
end

local function apply(self: any, mark: Mark, isLoud: boolean)
	local damage = self.rig.visuals.body.damage
	local args = mark.args
	if mark.kind == "scrape" then
		damage:scrape(table.unpack(args))
		return
	end
	damage:hit(table.unpack(args))
	if isLoud then
		local origin = self.chassis.CFrame * self.rig.visuals.origin
		local point, push, speed = args[1], args[2], args[3]
		local strength = math.clamp((speed - 1) / 14, 0.05, 1)
		local color = damage.options.color
		self.effects:crash(origin * (Vector3.new(point.x, point.y, point.z) / 0.28), origin:VectorToWorldSpace(-Vector3.new(push.x, push.y, push.z)), (mark.velocity or Vector3.zero) * 0.4, strength, { color, color, Color3.fromRGB(24, 24, 26), Color3.fromRGB(205, 210, 214) })
		Sounds.play(if strength > 0.6 then "crash4" elseif strength > 0.3 then "crash3" else "crash2", "World", 0.4 + 0.5 * strength, 0.5)
	end
end

-- Beside the road, a little further on, where nothing is in the way.
local function choose(self: any, from: CFrame, to: CFrame, floor: (Vector3) -> number)
	local way = (to.Position - from.Position) * Vector3.new(1, 0, 1)
	local ahead = if way.Magnitude > 2 then way.Unit else to.LookVector
	local right = ahead:Cross(Vector3.new(0, 1, 0))
	local middle = to.Position + Vector3.new(0, 3, 0)
	local params = RaycastParams.new()
	params.FilterDescendantsInstances = { self.chassis.Parent }
	params.RespectCanCollide = true
	local best, most = middle + Vector3.new(0, 14, 0), 0
	for _, spot in { { 26, 16 }, { -26, 16 }, { 24, -8 }, { -24, -8 }, { 14, 28 }, { -14, 28 } } do
		local out = right * spot[1] + ahead * spot[2] + Vector3.new(0, 4, 0)
		local hit = workspace:Raycast(middle, out, params)
		local at = if hit then hit.Position - out.Unit * 1.5 else middle + out
		at = Vector3.new(at.X, math.max(at.Y, floor(at) + 3.5), at.Z)
		local far = (at - middle).Magnitude
		if far > most + 3 then
			best, most = at, far
		end
	end
	self.eye, self.drift = best, ahead * -1.1
end

-- floor: how high the ground is at a place, in studs. Yields until it is over or skipped.
function Replay.play(self: any, rig: any, view: any, floor: (Vector3) -> number)
	if not self:canPlay() then
		return
	end
	local hit = self.hitAt :: number
	if not self.gui then
		build(self)
	end
	self.isOn = true
	self.rig, self.view = rig, view
	local frames: { Frame } = self.frames
	self.now, self.index, self.age = math.max(hit - BEFORE, frames[1].t), 1, 0
	self.ends = math.min(hit + AFTER, frames[#frames].t)
	self.last = self.chassis.CFrame
	self.chassis.Anchored = true
	local at = frames[1].at
	for _, frame in frames do
		if frame.t <= hit then
			at = frame.at
		end
	end
	choose(self, frames[1].at, at, floor)
	-- Whole again, but for what had happened before.
	local damage = rig.visuals.body.damage
	self.effects:sweep()
	damage:restore()
	damage.velocity = Vector3.zero
	self.markIn = 1
	while self.marks[self.markIn] and self.marks[self.markIn].t < self.now do
		apply(self, self.marks[self.markIn], false)
		self.markIn += 1
	end
	self.dentIn = 1
	if view then
		view:freeze(true)
		local mended = {}
		for _, dent in self.dents do
			if dent.t >= self.now and not mended[dent.args[1]] then
				mended[dent.args[1]] = true
				view:mend(dent.args[1])
			end
		end
		while self.dents[self.dentIn] and self.dents[self.dentIn].t < self.now do
			self.dentIn += 1
		end
	end
	rig.visuals:clearMarks()
	self.gui.Enabled = true
	for i, bar in self.bars do
		bar.Size = UDim2.fromScale(1, 0)
		Style.move(bar, 0.3, { Size = UDim2.fromScale(1, if i == 1 then 0.11 else 0.11) })
	end
	while self.isOn do
		task.wait()
	end
end

-- Every frame while it is on. Everything else stands still meanwhile.
function Replay.update(self: any, dt: number)
	local hit = self.hitAt
	if not hit then
		self:stop()
		return
	end
	local rate = 1
	for _, pace in PACE do
		if self.now - hit >= pace[1] then
			rate = pace[2]
		end
	end
	local step = math.min(dt, 0.1) * rate
	self.now += step
	self.age += dt
	local frames: { Frame } = self.frames
	while self.index < #frames - 1 and frames[self.index + 1].t < self.now do
		self.index += 1
	end
	local a, b = frames[self.index], frames[self.index + 1]
	local t = math.clamp((self.now - a.t) / math.max(b.t - a.t, 1e-3), 0, 1)
	local rig = self.rig
	self.chassis.CFrame = a.at:Lerp(b.at, t)
	for i, wheel in rig.vehicle.wheels do
		wheel.springLength = a.springs[i] + (b.springs[i] - a.springs[i]) * t
		wheel.steerAngle, wheel.shownAngularVelocity = a.steer[i], a.spin[i]
	end
	for name, panel in rig.panels.list do
		panel.angle = a.doors[name] + (b.doors[name] - a.doors[name]) * t
	end
	while self.marks[self.markIn] and self.marks[self.markIn].t <= self.now do
		apply(self, self.marks[self.markIn], true)
		self.markIn += 1
	end
	rig.visuals.body.damage.velocity = (b.at.Position - a.at.Position) / math.max(b.t - a.t, 1e-3) * 0.5
	rig.visuals:update(step)
	rig.visuals.body.damage:update()
	local view = self.view
	if view then
		local places = {}
		for car, base in a.cars do
			local other = b.cars[car]
			places[car] = if other then base:Lerp(other, t) else base
			if view.looks[car] then
				view.looks[car].base = places[car]
			end
		end
		while self.dents[self.dentIn] and self.dents[self.dentIn].t <= self.now do
			view:dentAgain(table.unpack(self.dents[self.dentIn].args))
			self.dentIn += 1
		end
		view:show(places)
	end
	local camera = workspace.CurrentCamera
	if camera then
		local eye = self.eye + self.drift * self.age
		local look = self.chassis.CFrame.Position + Vector3.new(0, 0.8, 0)
		camera.CameraType = Enum.CameraType.Scriptable
		camera.CFrame = CFrame.lookAt(eye, look)
		-- Closer the slower it gets, whatever the distance.
		local away = math.max((look - eye).Magnitude, 8)
		local wide = math.deg(2 * math.atan((if rate < 0.5 then 10 else 14) / away))
		camera.FieldOfView += (math.clamp(wide, 14, 75) - camera.FieldOfView) * (1 - math.exp(-5 * dt))
	end
	if self.now >= self.ends then
		self:stop()
	end
end

-- Over, or skipped: everything as it was left.
function Replay.stop(self: any)
	if not self.isOn then
		return
	end
	self.isOn = false
	self.gui.Enabled = false
	-- What was still to come has to be seen on the car afterwards as well.
	while self.marks[self.markIn] do
		apply(self, self.marks[self.markIn], false)
		self.markIn += 1
	end
	self.chassis.CFrame = self.last
	self.chassis.AssemblyLinearVelocity, self.chassis.AssemblyAngularVelocity = Vector3.zero, Vector3.zero
	self.chassis.Anchored = false
	if self.view then
		self.view:freeze(false)
	end
	self.rig.visuals:clearMarks()
	self.hitAt = nil
end

-- The world has moved.
function Replay.shift(self: any, move: Vector3)
	for _, frame in self.frames do
		frame.at += move
		for car, base in frame.cars do
			frame.cars[car] = base + move
		end
	end
end

return Replay

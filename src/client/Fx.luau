--!strict
-- The small pleasures of driving: wind that curls round the car, light that is drawn out behind it, rings when it is
-- shot forward, scraps of paper when something is won, leaves it whirls up, and hearts from whoever sits in the back.
-- Everything is made of plain parts and the pictures Roblox brings along, and used over and over.
local UserInputService = game:GetService("UserInputService")
local Quality = require("./Quality")
local Style = require("./Style")

local Fx = {}
Fx.__index = Fx

local M = 0.28
local isPhone = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
local MOST = if isPhone then 36 else 90 -- scraps in the air
local rgb = Color3.fromRGB
local PARTY = { Style.tape, rgb(226, 58, 48), rgb(66, 140, 226), rgb(250, 248, 240), rgb(255, 190, 60), rgb(240, 130, 170) }
-- What lies beside each kind of road: by day.
local LITTER: { [string]: { Color3 } } = {
	City = { rgb(232, 228, 216), rgb(204, 176, 128), rgb(214, 140, 60) },
	Rural = { rgb(126, 160, 70), rgb(222, 150, 56), rgb(190, 96, 46) },
	Coast = { rgb(244, 178, 200), rgb(250, 220, 228), rgb(150, 180, 90) },
}
local STEPS = 20
local DRAWN = 42 -- m/s from which the lights are drawn out behind the car, about 150 km/h
local OUT_OF_SIGHT = CFrame.new(0, -900, 0)

type Scrap = { part: Part, at: Vector3, v: Vector3, turn: CFrame, spin: Vector3, age: number, lasts: number, falls: number, drag: number, sways: number, isGlow: boolean }

local function ghost(name: string): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored, part.Transparency, part.Size = true, 1, Vector3.one
	part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = false, false, false, false
	return part
end

function Fx.new()
	local folder = Instance.new("Folder")
	folder.Name = "Fx"
	folder.Parent = workspace
	-- Rings stand across the way the car goes.
	local hoop = ghost("Ring")
	local ring = Instance.new("ParticleEmitter")
	ring.Texture = "rbxasset://textures/particles/explosion01_shockwave_main.dds"
	ring.Enabled, ring.Rate = false, 0
	ring.Orientation = Enum.ParticleOrientation.VelocityPerpendicular
	ring.EmissionDirection = Enum.NormalId.Front
	ring.SpreadAngle = Vector2.zero
	ring.LightEmission = 1
	ring.Lifetime = NumberRange.new(0.42)
	ring.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.3), NumberSequenceKeypoint.new(0.5, 0.6), NumberSequenceKeypoint.new(1, 1) })
	ring.Parent = hoop
	hoop.CFrame = OUT_OF_SIGHT
	hoop.Parent = folder
	return setmetatable({
		folder = folder, hoop = hoop, ring = ring,
		scraps = {} :: { Scrap }, nextOne = 1, parts = {} :: { Part }, frames = {} :: { CFrame },
		notes = {} :: { any }, nextNote = 1,
		chassis = nil :: BasePart?, spec = nil :: any, wind = {} :: { any }, tails = {} :: { any }, windy = 0,
		at = Vector3.zero, velocity = Vector3.zero, frame = CFrame.identity,
		combo = 1, leafIn = 0, flyIn = 0, sparkIn = 0, amount = 1,
	}, Fx)
end

-- ---------------------------------------------------------------- Scraps

local function scrap(self: any, at: Vector3, v: Vector3, size: Vector3, color: Color3, lasts: number, falls: number, drag: number, sways: number, isGlow: boolean?)
	local s: Scrap = self.scraps[self.nextOne]
	if not s then
		local part = ghost("Scrap")
		part.CFrame = OUT_OF_SIGHT
		part.Parent = self.folder
		s = { part = part, at = at, v = v, turn = CFrame.identity, spin = Vector3.zero, age = 0, lasts = 0, falls = 0, drag = 0, sways = 0, isGlow = false }
		self.scraps[self.nextOne] = s
	end
	self.nextOne = self.nextOne % MOST + 1
	s.at, s.v, s.age, s.lasts, s.falls, s.drag, s.sways, s.isGlow = at, v, 0, lasts, falls, drag, sways, isGlow == true
	if s.sways > 0 then
		s.turn = CFrame.Angles(math.random() * 6, math.random() * 6, math.random() * 6)
		s.spin = Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * 18
	else
		s.turn = if v.Magnitude > 0.1 then CFrame.lookAt(Vector3.zero, v) else CFrame.identity
		s.spin = Vector3.zero
	end
	s.part.Size, s.part.Color = size, color
	s.part.Material = if isGlow then Enum.Material.Neon else Enum.Material.SmoothPlastic
	s.part.Transparency = if isGlow then 0.35 else 0
end

local function some(self: any, count: number): number
	return math.floor(count * Quality.share * (if isPhone then 0.6 else 1) * self.amount + 0.5)
end

-- Coloured paper, thrown up. along: how fast it is carried, studs/s.
function Fx.confetti(self: any, at: Vector3, along: Vector3, count: number, up: number?)
	for _ = 1, some(self, count) do
		local way = Vector3.new(math.random() - 0.5, 0, math.random() - 0.5) * 34 + Vector3.new(0, (up or 34) * (0.55 + math.random() * 0.6), 0)
		scrap(self, at, along + way, Vector3.new(0.5, 0.04, 0.32) * (0.8 + math.random() * 0.7), PARTY[math.random(1, #PARTY)], 1.6 + math.random() * 1.2, 26, 1.5, 5)
	end
end

-- Both posts of a gate go off.
function Fx.cheer(self: any, place: CFrame, half: number)
	for _, side in { -1, 1 } do
		self:confetti((place * CFrame.new(side * half * 0.8, 6, 0)).Position, self.velocity * 0.75, 30, 40)
	end
	self:hoopla(Style.tape, 1)
end

-- Bright slivers of air that shoot past. side: -1 left, 1 right, 0 all round.
function Fx.slivers(self: any, side: number, count: number, color: Color3?)
	local shell = if self.spec then self.spec.shell / M else vector.create(3, 2.5, 8)
	for _ = 1, some(self, count) do
		local x = if side == 0 then (math.random() * 2 - 1) * shell.x * 1.5 else side * (shell.x + 0.3 + math.random() * 0.8)
		local place = self.frame * Vector3.new(x, 0.6 + math.random() * shell.y * 2, -shell.z * (0.4 + math.random()))
		scrap(self, place, self.velocity * 0.35, Vector3.new(0.07, 0.07, 3 + math.random() * 4), color or Style.chalk, 0.22 + math.random() * 0.16, 0, 0, 0, true)
	end
end

-- A ring that opens round the car and flies along with it. strength: 0 to 1.
function Fx.hoopla(self: any, color: Color3, strength: number)
	local v = self.velocity
	if self.amount <= 0 or v.Magnitude < 8 then
		return
	end
	local ring: ParticleEmitter = self.ring
	self.hoop.CFrame = CFrame.lookAt(self.at + Vector3.new(0, 2, 0) + v.Unit * 6, self.at + Vector3.new(0, 2, 0) + v.Unit * 7)
	ring.Color = ColorSequence.new(color)
	ring.Speed = NumberRange.new(v.Magnitude * 0.82)
	ring.Size = NumberSequence.new(5, 14 + 16 * strength)
	ring:Emit(1)
end

-- ---------------------------------------------------------------- What passengers think

local function note(self: any): any
	local n = self.notes[self.nextNote]
	if not n then
		local part = ghost("Note")
		part.Size = Vector3.one * 0.2
		local gui = Style.make("BillboardGui", part, { AlwaysOnTop = true, LightInfluence = 0, MaxDistance = 400, Size = UDim2.fromScale(1.7, 1.7), Enabled = false })
		local pieces = {}
		for i, side in { -1, 1 } do
			pieces[i] = Style.make("Frame", gui, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5 + side * 0.2, 0.38), Size = UDim2.fromScale(0.48, 0.48) })
			Style.make("UICorner", pieces[i], { CornerRadius = UDim.new(0.5, 0) })
		end
		pieces[3] = Style.make("Frame", gui, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.54), Size = UDim2.fromScale(0.49, 0.49), Rotation = 45 })
		part.Parent = self.folder
		n = { part = part, gui = gui, pieces = pieces, age = 9, isGood = true, x = 0, sway = 0 }
		self.notes[self.nextNote] = n
	end
	self.nextNote = self.nextNote % 8 + 1
	return n
end

-- A heart out of the roof: a red one goes up, a grey one drops behind.
function Fx.heart(self: any, isGood: boolean)
	local n = note(self)
	n.age, n.isGood, n.x, n.sway = 0, isGood, (math.random() - 0.5) * 3, math.random() * 6
	for _, piece in n.pieces do
		piece.BackgroundColor3 = if isGood then rgb(232, 62, 74) else rgb(120, 116, 112)
		piece.BackgroundTransparency = 0
	end
	n.gui.Enabled = true
end

-- ---------------------------------------------------------------- What hangs on the car

local WIND, LAMP = 1, 2
-- Narrow where it begins, and nothing where it ends.
local TAPER = { NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.3), NumberSequenceKeypoint.new(0.3, 1), NumberSequenceKeypoint.new(1, 0) }), NumberSequence.new(1, 0) }

-- How much of it there is, 0 to 1: wind comes out of nowhere, light is brightest at the lamp.
local function fade(kind: number, strong: number): NumberSequence
	if kind == WIND then
		return NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.25, 1 - strong), NumberSequenceKeypoint.new(1, 1) })
	end
	return NumberSequence.new({ NumberSequenceKeypoint.new(0, 1 - strong), NumberSequenceKeypoint.new(0.35, 1 - strong * 0.35), NumberSequenceKeypoint.new(1, 1) })
end

local function trail(chassis: BasePart, a: Vector3, b: Vector3, color: Color3, glow: number, kind: number, strength: number): any
	local one, two = Instance.new("Attachment"), Instance.new("Attachment")
	one.Position, two.Position = a, b
	one.Parent, two.Parent = chassis, chassis
	local t = Instance.new("Trail")
	t.Attachment0, t.Attachment1 = one, two
	t.Color = ColorSequence.new(color)
	t.FaceCamera = true
	t.LightEmission, t.LightInfluence = glow, 1 - glow
	t.MinLength = 0.3
	t.WidthScale = TAPER[kind]
	t.Enabled = false
	t.Parent = chassis
	return { trail = t, one = one, two = two, a = a, b = b, kind = kind, strength = strength, phase = math.random() * 6 }
end

-- Another car, or the first one.
local function dress(self: any, chassis: BasePart, spec: any, origin: CFrame, body: any)
	for _, list in { self.wind, self.tails } do
		for _, t in list do
			t.trail:Destroy()
			t.one:Destroy()
			t.two:Destroy()
		end
		table.clear(list)
	end
	self.chassis, self.spec = chassis, spec
	local s, middle = spec.shell / M, spec.middle / M
	local thin = Vector3.new(0, 0.07, 0)
	-- Where its lamps are, or about there.
	local wide, high, back = s.x * 0.74, middle.y * 0.95, -middle.z + s.z * 0.99
	for _, piece in if body then body.groups.Body else {} do
		if piece.part.Name == "Body_TailLight" then
			local at, size = piece.offset.Position, piece.part.Size
			wide, high, back = math.max(size.X / 2 - 0.6, 1), at.Y, at.Z + size.Z / 2
		end
	end
	for _, side in { -1, 1 } do
		-- Off the roof, and off the flanks.
		local roof = origin * Vector3.new(side * s.x * 0.62, middle.y + s.y * 0.96, -middle.z + s.z * 0.12)
		local flank = origin * Vector3.new(side * (s.x + 0.1), middle.y * 0.95, -middle.z + s.z * 0.55)
		table.insert(self.wind, trail(chassis, roof, roof + thin, rgb(226, 236, 250), 0.4, WIND, 0.42))
		table.insert(self.wind, trail(chassis, flank, flank + thin, rgb(226, 236, 250), 0.4, WIND, 0.42))
		local lamp = origin * Vector3.new(side * wide, high, back)
		-- A bright thread in two that are wider and hardly there, which together have no edge.
		for _, layer in { { 0.05, 0.55, 255, 120, 96 }, { 0.16, 0.22, 255, 40, 30 }, { 0.34, 0.10, 255, 26, 20 } } do
			local half = Vector3.new(0, layer[1], 0)
			table.insert(self.tails, trail(chassis, lamp - half, lamp + half, rgb(layer[3], layer[4], layer[5]), 1, LAMP, layer[2]))
		end
	end
end

-- ---------------------------------------------------------------- Every frame

export type Now = {
	chassis: BasePart, visuals: any, vehicle: any, isInside: boolean, profile: string?, isUnder: boolean, isRaining: boolean, isNight: boolean, combo: number, isLocked: boolean, effects: any,
}

function Fx.update(self: any, dt: number, now: Now)
	local chassis, vehicle = now.chassis, now.vehicle
	local spec, origin = now.visuals.spec, now.visuals.origin
	if self.chassis ~= chassis or self.spec ~= spec then
		dress(self, chassis, spec, origin, now.visuals.body)
	end
	local v = chassis.AssemblyLinearVelocity
	self.frame, self.velocity, self.at = chassis.CFrame * origin, v, chassis.CFrame.Position
	local speed = v.Magnitude * M

	-- Wind: thick while tucked in behind somebody, or shot forward.
	local wake = math.max(vehicle.wake or 0, (vehicle.sling or 0) * 1.1, (vehicle.nitro or 0) * 0.8, math.clamp((speed - 50) / 40, 0, 0.6))
	self.windy += (wake * self.amount - self.windy) * (1 - math.exp(-5 * dt))
	local windy = if now.isInside or speed < 12 then 0 else self.windy
	for _, t in self.wind do
		local isOn = windy > 0.12
		t.trail.Enabled = isOn
		if isOn then
			-- It wavers, so that no line is straight.
			local clock = os.clock() * 9 + t.phase
			local sway = Vector3.new(math.sin(clock) * 0.12, math.sin(clock * 1.37) * 0.16, 0)
			t.one.Position, t.two.Position = t.a + sway, t.b + sway
			-- In small steps, so that it is not written every frame and nobody sees one.
			local step = math.ceil(math.min(windy, 1) * STEPS)
			if t.step ~= step then
				t.step = step
				t.trail.Transparency = fade(t.kind, t.strength * step / STEPS)
				t.trail.Lifetime = 0.12 + 0.2 * step / STEPS
			end
		end
	end
	local drawn = if now.visuals.headlights and not now.isInside and self.amount > 0 then math.clamp((speed - DRAWN) / 25, 0, 1) * 0.7 + (vehicle.nitro or 0) * 0.6 else 0
	for _, t in self.tails do
		t.trail.Enabled = drawn > 0.04
		local step = math.ceil(math.min(drawn, 1) * STEPS)
		if t.step ~= step then
			t.step = step
			t.trail.Transparency = fade(t.kind, t.strength * step / STEPS)
			t.trail.Lifetime = 0.06 + 0.2 * step / STEPS
		end
	end

	-- A combo that has grown by another five.
	if now.combo < self.combo then
		self.combo = now.combo
	elseif math.floor(now.combo / 5) > math.floor(self.combo / 5) and not now.isLocked then
		self.combo = now.combo
		self:hoopla(Style.tape, 0.8)
		self:confetti(self.at + Vector3.new(0, 5, 0), v * 0.9, 16)
	else
		self.combo = now.combo
	end

	-- The floor of the car on the road: sparks behind it.
	self.sparkIn -= dt
	if speed > 14 and self.sparkIn <= 0 and now.effects then
		for _, wheel in vehicle.wheels do
			local axle = wheel.axle
			if wheel.isGrounded and wheel.springLength < axle.shortest + (axle.longest - axle.shortest) * 0.06 then
				self.sparkIn = 0.07
				local at = self.frame * Vector3.new(wheel.side * 2, 0.3, if axle.position > 0 then -spec.shell.z / M * 0.7 else spec.shell.z / M * 0.7)
				now.effects:sparkle(at, -v.Unit + Vector3.new(0, 0.35, 0), v * 0.6, 7)
				break
			end
		end
	end

	-- Leaves and scraps of paper whirl up behind.
	self.leafIn -= dt
	local litter = LITTER[now.profile or ""]
	if litter and speed > 15 and self.leafIn <= 0 and not now.isRaining and not now.isUnder and self.amount > 0 then
		self.leafIn = (0.32 - 0.2 * math.clamp((speed - 15) / 40, 0, 1)) / math.max(Quality.share * (if isPhone then 0.5 else 1), 0.2) * (0.5 + math.random())
		local side = if math.random() < 0.5 then -1 else 1
		local at = self.frame * Vector3.new(side * (spec.shell.x / M + math.random() * 2), 0.4, spec.shell.z / M + 1)
		scrap(self, at, v * (0.35 + math.random() * 0.2) + self.frame.RightVector * side * (3 + math.random() * 7) + Vector3.new(0, 9 + math.random() * 9, 0), Vector3.new(0.42, 0.04, 0.3) * (0.7 + math.random() * 0.7), litter[math.random(1, #litter)], 1.3 + math.random() * 0.9, 17, 1.3, 7)
	end
	-- Fireflies beside a dark country road.
	self.flyIn -= dt
	if now.isNight and now.profile == "Rural" and self.flyIn <= 0 and not now.isRaining and not now.isUnder and self.amount > 0 then
		self.flyIn = 0.16 / math.max(Quality.share, 0.2)
		local side = if math.random() < 0.5 then -1 else 1
		local ahead = if speed > 3 then v.Unit else self.frame.LookVector
		local aside = Vector3.new(-ahead.Z, 0, ahead.X)
		local at = self.at + ahead * (70 + math.random() * 130 + speed * 3) + aside * side * (26 + math.random() * 40) + Vector3.new(0, 1 + math.random() * 6, 0)
		scrap(self, at, Vector3.new(math.random() - 0.5, math.random() * 0.5, math.random() - 0.5) * 5, Vector3.one * 0.3, rgb(214, 255, 120), 3 + math.random() * 2, 0, 0, 0, true)
	end

	-- Everything in the air.
	local parts, frames = self.parts, self.frames
	table.clear(parts)
	table.clear(frames)
	for _, s: Scrap in self.scraps do
		if s.age >= s.lasts then
			continue
		end
		s.age += dt
		if s.age >= s.lasts then
			s.part.Transparency = 1
			table.insert(parts, s.part)
			table.insert(frames, OUT_OF_SIGHT)
			continue
		end
		if s.drag > 0 then
			s.v *= math.exp(-s.drag * dt)
		end
		s.v -= Vector3.new(0, s.falls * dt, 0)
		if s.sways > 0 then
			-- Paper does not fall like a stone.
			s.v = Vector3.new(s.v.X, math.max(s.v.Y, -9), s.v.Z)
			s.at += Vector3.new(math.sin(s.age * 6 + s.spin.X) * s.sways * dt, 0, math.cos(s.age * 5 + s.spin.Y) * s.sways * dt)
			local spin = s.spin * dt
			s.turn *= CFrame.Angles(spin.X, spin.Y, spin.Z)
		end
		s.at += s.v * dt
		local left = 1 - s.age / s.lasts
		if left < 0.3 then
			s.part.Transparency = 1 - left / 0.3 * (if s.isGlow then 0.65 else 1)
		end
		table.insert(parts, s.part)
		table.insert(frames, CFrame.new(s.at) * s.turn)
	end
	if #parts > 0 then
		workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
	end
	for _, n in self.notes do
		if n.age < 1.5 then
			n.age += dt
			local t = math.min(n.age / 1.5, 1)
			local rise = if n.isGood then 2 + 6 * t else 3 + 3 * t - 9 * t * t
			local behind = if n.isGood then 1 + 2 * t else 2 + 14 * t
			n.part.CFrame = CFrame.new(self.frame * Vector3.new(n.x + math.sin(n.age * 5 + n.sway) * 0.7, (spec.middle.y + spec.shell.y) / M + rise, behind))
			local size = if t < 0.15 then t / 0.15 * 1.3 elseif t < 0.3 then 1.3 - 0.3 * (t - 0.15) / 0.15 else 1
			n.gui.Size = UDim2.fromScale(1.7 * size, 1.7 * size)
			for _, piece in n.pieces do
				piece.BackgroundTransparency = math.clamp((t - 0.65) / 0.35, 0, 1)
			end
			if t >= 1 then
				n.gui.Enabled = false
			end
		end
	end
end

-- The world has moved, studs.
function Fx.shift(self: any, move: Vector3)
	for _, s in self.scraps do
		s.at += move
	end
	for _, list in { self.wind, self.tails } do
		for _, t in list do
			t.trail:Clear()
		end
	end
	self.ring:Clear()
end

function Fx.clear(self: any)
	for _, s in self.scraps do
		if s.age < s.lasts then
			s.age = s.lasts
			s.part.Transparency = 1
			s.part.CFrame = OUT_OF_SIGHT
		end
	end
	for _, n in self.notes do
		n.age = 9
		n.gui.Enabled = false
	end
	for _, list in { self.wind, self.tails } do
		for _, t in list do
			t.trail.Enabled = false
			t.trail:Clear()
		end
	end
	self.combo, self.windy = 1, 0
end

return Fx

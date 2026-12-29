--!strict
-- Air, water, smoke and light of the opening film. Everything is made once and used over and over: rain in the space
-- around the camera, spray from the wheels, strands of wind that bend round the car in a slipstream, smoke in layers,
-- and the long reflections of every lamp on the wet road.
local AssetService = game:GetService("AssetService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Shots = require(Shared.Film.Shots)
local Timeline = require(Shared.Film.Timeline)
local Track = require(Shared.Film.Track)
local MeshFactory = require("../MeshFactory")
local Set = require("./Set")

local Fx = {}
Fx.__index = Fx

local M = 0.28
local rgb = Color3.fromRGB
local SMOKE, SPARK = "rbxasset://textures/particles/smoke_main.dds", "rbxasset://textures/particles/sparkles_main.dds"
local wander = Shots.wander

local function keys(list: { { number } }): NumberSequence
	local out = {}
	for i, k in list do
		out[i] = NumberSequenceKeypoint.new(k[1], k[2])
	end
	return NumberSequence.new(out)
end

local function air(self: any, name: string, size: Vector3): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.Transparency = 1
	part.Anchored = true
	part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = false, false, false, false
	part.Parent = self.folder
	return part
end

local function emitter(self: any, parent: Instance, props: { [string]: any }): ParticleEmitter
	local made = Instance.new("ParticleEmitter")
	made.Rate = 0
	for name, value in props do
		(made :: any)[name] = value
	end
	made.Parent = parent
	table.insert(self.emitters, made)
	return made
end

-- ---------------------------------------------------------------- Rain

local ACROSS, UP = 90, 34 -- studs
local function buildRain(self: any)
	self.clouds = {}
	for i = 1, self.amount.rain do
		local part = air(self, "Cloud", Vector3.new(ACROSS, 1, ACROSS))
		self.clouds[i] = { part = part, drops = emitter(self, part, {
			Texture = SPARK, EmissionDirection = Enum.NormalId.Bottom, Speed = NumberRange.new(92, 118), Lifetime = NumberRange.new(0.34, 0.42), SpreadAngle = Vector2.new(1.5, 1.5),
			Size = NumberSequence.new(0.42 + 0.1 * i), Squash = NumberSequence.new(3), Transparency = keys({ { 0, 0.9 }, { 0.25, 0.55 }, { 1, 0.7 } }), Color = ColorSequence.new(rgb(196, 206, 224)), LightInfluence = 0.85,
		}) }
	end
	if self.amount.splash > 0 then
		local part = air(self, "Splash", Vector3.new(70, 0.2, 70))
		self.splash = { part = part, drops = emitter(self, part, {
			Texture = SPARK, EmissionDirection = Enum.NormalId.Top, Speed = NumberRange.new(2, 5), Lifetime = NumberRange.new(0.09, 0.16), SpreadAngle = Vector2.new(50, 50),
			Size = NumberSequence.new(0.10, 0.32), Transparency = NumberSequence.new(0.5, 1), Color = ColorSequence.new(rgb(204, 214, 230)), LightInfluence = 0.9,
		}) }
	end
	-- What hangs in the air under the mountain, for the headlights to find.
	local part = air(self, "Mist", Vector3.new(34, 12, 44))
	self.mist = { part = part, drops = emitter(self, part, {
		Texture = SPARK, Speed = NumberRange.new(0.2, 1.2), Lifetime = NumberRange.new(0.5, 0.9), SpreadAngle = Vector2.new(180, 180), Size = NumberSequence.new(0.06, 0.10),
		Transparency = keys({ { 0, 1 }, { 0.3, 0.45 }, { 1, 1 } }), Color = ColorSequence.new(rgb(255, 236, 206)), LightInfluence = 0.75,
	}) }
end

-- How hard it rains where the camera is, along the way: not in the garages and not under the mountain.
local function updateRain(self: any, t: number, eye: vector, look: vector, moving: vector)
	local track = self.track
	local hero = self.hero
	local isUnder = hero.s > track.into + 4 and hero.s < track.out - 8
	local ahead = vector.create(look.x - eye.x, 0, look.z - eye.z)
	ahead = if vector.magnitude(ahead) > 0.1 then vector.normalize(ahead) else vector.create(0, 0, 1)
	local middle = eye + ahead * 8 + moving * 0.22
	local much = 1
	if t < 3.6 then
		-- Outside only, in front of the first door.
		local p = track:at(ACROSS * M / 2 + 2.5, -1)
		middle = vector.create(p.x, 0, p.z)
	elseif t > 15.0 then
		local p = track:at(track.corner, 0)
		middle = vector.create(p.x, 0, p.z)
		much = 0.8
	end
	if isUnder then
		much = 0
	end
	for i, cloud in self.clouds do
		cloud.part.CFrame = Set.frame(middle.x, math.max(eye.y, 1) + UP * M, middle.z, 0) * CFrame.Angles(0, i * 2.1, 0.05)
		cloud.drops.Rate = 330 * much
	end
	if self.splash then
		self.splash.part.CFrame = Set.frame(middle.x, 0.04, middle.z, 0)
		self.splash.drops.Rate = self.amount.splash * much
	end
	local isMisty = hero.s > track.into - 10 and hero.s < track.out + 10
	self.mist.drops.Rate = if isMisty then 220 * self.amount.smoke else 0
	if isMisty then
		self.mist.part.CFrame = Set.frame(hero.x, 1.5, hero.z, hero.way) * CFrame.new(0, 0, -(8 + hero.v * 0.3) / M)
	end
end

-- ---------------------------------------------------------------- Spray, smoke, sparks

local function buildSmoke(self: any)
	self.sprays = {}
	for i = 1, self.amount.spray do
		local part = air(self, "Spray", Vector3.new(4.5, 0.4, 1))
		self.sprays[i] = {
			part = part,
			mist = emitter(self, part, {
				Texture = SMOKE, EmissionDirection = Enum.NormalId.Back, Speed = NumberRange.new(4, 11), Lifetime = NumberRange.new(0.3, 0.7), SpreadAngle = Vector2.new(22, 14), Rotation = NumberRange.new(0, 360),
				Size = NumberSequence.new(1.3, 6), Transparency = keys({ { 0, 0.9 }, { 0.2, 0.8 }, { 1, 1 } }), Color = ColorSequence.new(rgb(190, 200, 216)), LightInfluence = 1,
			}),
			drops = emitter(self, part, {
				Texture = SPARK, EmissionDirection = Enum.NormalId.Back, Speed = NumberRange.new(14, 30), Lifetime = NumberRange.new(0.15, 0.4), SpreadAngle = Vector2.new(26, 18), Acceleration = Vector3.new(0, -40, 0),
				Orientation = Enum.ParticleOrientation.VelocityParallel, Size = NumberSequence.new(0.16, 0.08), Squash = NumberSequence.new(1.4), Transparency = NumberSequence.new(0.35, 1), Color = ColorSequence.new(rgb(214, 224, 240)), LightInfluence = 0.8,
			}),
		}
	end
	-- Behind each rear wheel, in three layers: what boils up at once, what rolls away over the road, and what hangs.
	self.tires = {}
	for _, side in { -1, 1 } do
		local part = air(self, "Tire", Vector3.new(1.2, 0.3, 1.2))
		self.tires[side] = {
			part = part,
			dense = emitter(self, part, {
				Texture = SMOKE, EmissionDirection = Enum.NormalId.Back, Speed = NumberRange.new(5, 12), Lifetime = NumberRange.new(0.35, 0.75), SpreadAngle = Vector2.new(34, 24), Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-90, 90),
				Drag = 3, Size = keys({ { 0, 1.8 }, { 0.3, 6 }, { 1, 10 } }), Transparency = keys({ { 0, 0.6 }, { 0.12, 0.42 }, { 0.6, 0.72 }, { 1, 1 } }), Color = ColorSequence.new(rgb(212, 214, 220)), LightInfluence = 0.8,
			}),
			rolling = emitter(self, part, {
				Texture = SMOKE, EmissionDirection = Enum.NormalId.Back, Speed = NumberRange.new(3, 9), Lifetime = NumberRange.new(0.9, 1.9), SpreadAngle = Vector2.new(48, 18), Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-38, 38),
				Drag = 2.2, Acceleration = Vector3.new(0, 1.6, 0), Size = keys({ { 0, 4 }, { 0.12, 10 }, { 1, 21 } }), Transparency = keys({ { 0, 0.8 }, { 0.07, 0.60 }, { 0.6, 0.80 }, { 1, 1 } }), Color = ColorSequence.new(rgb(202, 204, 212)), LightInfluence = 0.8,
			}),
			hanging = emitter(self, part, {
				Texture = SMOKE, EmissionDirection = Enum.NormalId.Top, Speed = NumberRange.new(3, 9), Lifetime = NumberRange.new(1.6, 2.8), SpreadAngle = Vector2.new(60, 60), Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-16, 16),
				Drag = 1.4, Size = keys({ { 0, 6 }, { 0.12, 15 }, { 1, 28 } }), Transparency = keys({ { 0, 1 }, { 0.08, 0.76 }, { 0.6, 0.86 }, { 1, 1 } }), Color = ColorSequence.new(rgb(182, 186, 198)), LightInfluence = 0.85,
			}),
			drops = emitter(self, part, {
				Texture = SPARK, EmissionDirection = Enum.NormalId.Back, Speed = NumberRange.new(16, 40), Lifetime = NumberRange.new(0.3, 0.7), SpreadAngle = Vector2.new(46, 34), Acceleration = Vector3.new(0, -60, 0),
				Orientation = Enum.ParticleOrientation.VelocityParallel, Size = NumberSequence.new(0.20, 0.10), Squash = NumberSequence.new(1.2), Transparency = NumberSequence.new(0.1, 0.8), Color = ColorSequence.new(rgb(232, 238, 250)), LightInfluence = 0.7,
			}),
		}
	end
	-- Where something low touches the road for an instant.
	local low = air(self, "Sparks", Vector3.new(2.6, 0.1, 0.3))
	self.sparks = { part = low, bits = emitter(self, low, {
		Texture = SPARK, EmissionDirection = Enum.NormalId.Back, Speed = NumberRange.new(18, 42), Lifetime = NumberRange.new(0.12, 0.38), SpreadAngle = Vector2.new(24, 20), Acceleration = Vector3.new(0, -50, 0),
		Orientation = Enum.ParticleOrientation.VelocityParallel, Size = NumberSequence.new(0.14, 0.02), Squash = NumberSequence.new(1.8), Color = ColorSequence.new(rgb(255, 226, 160), rgb(255, 120, 40)), LightEmission = 1, LightInfluence = 0,
	}) }
	-- What the camera goes through on its way to the garage.
	local veil = air(self, "Veil", Vector3.new(9, 4, 3))
	self.veil = { part = veil, puffs = emitter(self, veil, {
		Texture = SMOKE, Speed = NumberRange.new(2, 7), Lifetime = NumberRange.new(0.6, 1.1), SpreadAngle = Vector2.new(70, 40), Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-30, 30), Drag = 1,
		Size = keys({ { 0, 5 }, { 1, 15 } }), Transparency = keys({ { 0, 1 }, { 0.25, 0.72 }, { 0.6, 0.82 }, { 1, 1 } }), Color = ColorSequence.new(rgb(176, 172, 172)), LightInfluence = 1,
	}) }
end

local function updateSmoke(self: any, t: number, u: number, eye: vector)
	local hero, share, track = self.hero, self.amount.smoke, self.track
	local isUnder = hero.s > track.into + 12 and hero.s < track.out
	-- The nearest that are quick enough throw up water: the car itself, the other two, and whoever is next to it.
	local list: { any } = { { x = hero.x, z = hero.z, h = hero.h, v = hero.v, half = self.half } }
	for _, state in self.others do
		if state.isShown then
			table.insert(list, { x = state.x, z = state.z, h = state.h, v = state.v, half = 2.25 })
		end
	end
	for _, car in self.cars do
		if car.v > 9 and #list < #self.sprays then
			table.insert(list, { x = car.x, z = car.z, h = car.h, v = car.v, half = car.half })
		end
	end
	for i, spray in self.sprays do
		local one = list[i]
		local much = if one and one.v > 6 then math.clamp((one.v - 6) / 34, 0, 1) * (if isUnder then 0.35 else 1) else 0
		spray.mist.Rate = 46 * much * share
		spray.drops.Rate = 90 * much * share
		if one then
			spray.part.CFrame = Set.frame(one.x, 0.16, one.z, one.h) * CFrame.new(0, 0, (one.half - 0.5) / M) * CFrame.Angles(math.rad(-16), 0, 0)
		end
	end

	-- The rear tires. More of the soft kinds the longer it slides.
	local power = hero.power
	local isDrift = u > 13.8
	for side, tire in self.tires do
		tire.part.CFrame = Set.frame(hero.x, 0.12, hero.z, hero.h) * CFrame.new(side * (self.wide - 0.12) / M, 0, (self.half * 0.58) / M)
		-- The one outside carries the car.
		local own = power * (if isDrift and side > 0 then 0.75 else 1) * share
		tire.dense.Rate = (if isDrift then 200 else 34) * own
		tire.rolling.Rate = (if isDrift then 190 else 9) * own
		tire.hanging.Rate = (if isDrift then 60 else 3) * own
		tire.drops.Rate = (if isDrift then 260 else 210) * own
	end
	self.sparks.part.CFrame = Set.frame(hero.x, 0.05, hero.z, hero.h) * CFrame.new(0, 0, (self.half - 0.25) / M)
	-- The nose dips as it brakes, and the tail as it lets go.
	self.sparks.bits.Rate = if (u > 13.62 and u < 13.8) or (u > 14.42 and u < 14.56) then 150 * share else 0

	local isVeil = t > 15.02 and t < 15.5
	self.veil.puffs.Rate = if isVeil then 34 * share else 0
	if isVeil then
		-- Between the camera and where it has just been looking from.
		self.veil.part.CFrame = Set.frame(eye.x, eye.y + 0.2, eye.z + 1.6, math.pi)
	end
end

-- ---------------------------------------------------------------- Wind

-- Each strand is two ribbons: from the vehicle ahead to the nose, and from there along the car and away behind it.
local function buildWind(self: any)
	self.wind = air(self, "Wind", Vector3.one)
	self.wind.CFrame = Set.frame(0, 0, 0, 0)
	self.strands = {}
	for i = 1, self.amount.strands do
		local one: any = { seed = i * 7.31, ribbons = {}, side = if i % 2 == 0 then 1 else -1, high = (i * 0.618) % 1, wide = 0.35 + 0.65 * ((i * 0.377) % 1) }
		for k = 1, 2 do
			local a, b = Instance.new("Attachment"), Instance.new("Attachment")
			a.Parent, b.Parent = self.wind, self.wind
			local beam = Instance.new("Beam")
			beam.Attachment0, beam.Attachment1 = a, b
			beam.FaceCamera, beam.Segments = true, 14
			beam.LightInfluence, beam.LightEmission = 0.3, 0.35
			beam.Color = ColorSequence.new(rgb(206, 224, 255))
			beam.Enabled = false
			beam.Parent = self.wind
			one.ribbons[k] = { a = a, b = b, beam = beam }
		end
		self.strands[i] = one
	end
	-- Shreds that come off them.
	local shreds = air(self, "Shreds", Vector3.new(6, 4, 8))
	self.shreds = { part = shreds, bits = emitter(self, shreds, {
		Texture = SMOKE, EmissionDirection = Enum.NormalId.Back, Speed = NumberRange.new(30, 60), Lifetime = NumberRange.new(0.15, 0.35), SpreadAngle = Vector2.new(16, 10), Orientation = Enum.ParticleOrientation.VelocityParallel,
		Size = NumberSequence.new(0.5, 1.4), Squash = NumberSequence.new(1.8), Transparency = keys({ { 0, 1 }, { 0.3, 0.86 }, { 1, 1 } }), Color = ColorSequence.new(rgb(214, 228, 255)), LightInfluence = 0.4,
	}) }
end

-- Lays a ribbon from a to b that leaves and arrives in the given ways. The curve of a beam pulls along its X axes.
local function lay(ribbon: any, a: Vector3, wayA: Vector3, b: Vector3, wayB: Vector3)
	local far = (b - a).Magnitude
	local function frame(at: Vector3, way: Vector3): CFrame
		local x = way.Unit
		local y = (if math.abs(x.Y) > 0.95 then Vector3.new(1, 0, 0) else Vector3.new(0, 1, 0))
		local z = x:Cross(y).Unit
		return CFrame.fromMatrix(at, x, z:Cross(x), z)
	end
	ribbon.a.WorldCFrame, ribbon.b.WorldCFrame = frame(a, wayA), frame(b, wayB)
	ribbon.beam.CurveSize0, ribbon.beam.CurveSize1 = far * 0.36, far * 0.36
end

-- A bright bit that runs down the ribbon, so that one sees which way it flows. at: 0 to 1 and round again.
local function pulse(at: number, much: number, isEnd: boolean): NumberSequence
	local list = {}
	for i = 0, 8 do
		local x = i / 8
		local off = math.abs((x - at + 0.5) % 1 - 0.5)
		local glow = 0.35 + 0.65 * math.exp(-(off * off) / 0.018)
		local ends = if isEnd then math.clamp((1 - x) / 0.6, 0, 1) else math.clamp(x / 0.25, 0, 1)
		list[i + 1] = NumberSequenceKeypoint.new(x, 1 - math.clamp(much * glow * ends, 0, 0.85))
	end
	return NumberSequence.new(list)
end

local function updateWind(self: any, u: number)
	local cast, hero, track = self.cast, self.hero, self.track
	local who, much, torn = cast:wake(u)
	local lead: any = if who then self.byNumber[who] else nil
	local isOn = lead ~= nil and much > 0.03 and torn < 1
	self.shreds.bits.Rate = if isOn then 60 * much * (1 + 2 * torn) * self.amount.smoke else 0
	if isOn ~= self.isWindy then
		self.isWindy = isOn
		for _, one in self.strands do
			for _, ribbon in one.ribbons do
				ribbon.beam.Enabled = isOn
			end
		end
	end
	if not isOn then
		return
	end
	local from = Set.frame(lead.x, 0, lead.z, lead.h)
	-- Torn off, they stay behind where the car was and stretch.
	local base = track:way(hero.s, if torn > 0 then -1.75 else hero.d)
	local to = Set.frame(base.x, 0, base.z, hero.way):Lerp(Set.frame(hero.x, 0, hero.z, hero.way), 1 - torn * 0.4)
	self.shreds.part.CFrame = to * CFrame.new(0, 1.4 / M, -3.5 / M)
	local half, wide = self.half, self.wide
	local tall = lead.kind.height
	for _, one in self.strands do
		local seed, side = one.seed, one.side
		local shake = 0.10 + 0.9 * torn
		local w1, w2, w3 = wander(u * 9, seed), wander(u * 11, seed + 3), wander(u * 8, seed + 6)
		-- Off the edges of its back.
		local a = from * CFrame.new(side * lead.kind.width * (0.25 + 0.25 * one.wide) / M, (0.55 + (tall - 0.8) * one.high) / M, (lead.half + 0.1) / M)
		-- Parted by the nose: low ones go round it, high ones over it.
		local isOver = one.high > 0.55
		local up = if isOver then 0.95 + 0.55 * one.high else 0.45 + 0.4 * one.high
		local nose = Vector3.new(side * (if isOver then 0.25 + 0.5 * one.wide else wide + 0.10 + 0.2 * one.wide), up, -half * (if isOver then 0.45 else 0.72))
		nose += Vector3.new(w1, w2 * 0.6, w3) * shake * 0.5
		local tail = Vector3.new(side * (if isOver then 0.35 + 0.45 * one.wide else wide + 0.22 + 0.35 * one.wide), if isOver then 1.15 + 0.4 * one.high else 0.55, half + 2.2 + 4.5 * torn)
		tail += Vector3.new(w2, w3 * 0.5, w1) * (0.25 + shake)
		local back = to.LookVector * -1
		local n, e = (to * CFrame.new(nose / M)).Position, (to * CFrame.new(tail / M)).Position
		local aside = to.RightVector * (side * (if isOver then 0.05 else 0.25)) + Vector3.new(0, if isOver then 0.22 else 0, 0)
		local first, second = one.ribbons[1], one.ribbons[2]
		lay(first, a.Position, back + Vector3.new(w1, w2, 0) * 0.25 * shake, n, back + aside)
		lay(second, n + back * (torn * 9), back + aside * 0.4, e, back + Vector3.new(w3, w1, 0) * 0.3 * shake)
		local strong = much * (1 - torn) * (0.22 + 0.26 * one.wide)
		local thick = (0.014 + 0.018 * much * one.wide) * (1 - 0.5 * torn) / M
		first.beam.Width0, first.beam.Width1 = thick * 0.6, thick
		second.beam.Width0, second.beam.Width1 = thick, thick * 0.35
		local at = (u * 2.6 + seed) % 1
		first.beam.Transparency = pulse(at, strong, false)
		second.beam.Transparency = pulse((at + 0.5) % 1, strong, true)
	end
end

-- ---------------------------------------------------------------- Reflections on the wet road

-- One soft spot, stretched over a part that lies on the asphalt. Brighter than white is allowed, so it shines at night.
local function spot(): any
	local W, H = 32, 64
	local ok, image = pcall(function(): any
		local made = assert(AssetService:CreateEditableImage({ Size = Vector2.new(W, H) }), "no memory left for pictures")
		local pixels = buffer.create(W * H * 4)
		local rng = Random.new(5)
		for y = 0, H - 1 do
			-- Broken up across, as the grain of the asphalt does it.
			local grain = 0.72 + 0.28 * rng:NextNumber()
			for x = 0, W - 1 do
				local a, b = (x + 0.5) / W * 2 - 1, (y + 0.5) / H * 2 - 1
				local v = math.exp(-a * a * 5.5) * math.max(0, 1 - b * b) ^ 1.5 * (grain * (0.86 + 0.14 * rng:NextNumber()))
				local at = (y * W + x) * 4
				buffer.writeu32(pixels, at, 0x00FFFFFF)
				buffer.writeu8(pixels, at + 3, math.clamp(math.floor(v * 255), 0, 255))
			end
		end
		made:WritePixelsBuffer(Vector2.zero, Vector2.new(W, H), pixels)
		return made
	end)
	return if ok then image else nil
end

local function buildStreaks(self: any)
	self.streaks = {}
	self.image = spot()
	if not self.image then
		return
	end
	local content = Content.fromObject(self.image)
	for i = 1, self.amount.streaks do
		local part = air(self, "Glint", Vector3.new(1, 0.05, 1))
		local gui = Instance.new("SurfaceGui")
		gui.Face, gui.LightInfluence, gui.MaxDistance = Enum.NormalId.Top, 0, 1000
		gui.CanvasSize = Vector2.new(64, 128)
		local label = Instance.new("ImageLabel")
		label.BackgroundTransparency, label.Size = 1, UDim2.fromScale(1, 1)
		label.ImageContent = content
		label.Parent = gui
		gui.Parent = part
		self.streaks[i] = { part = part, gui = gui, label = label }
	end
end

type Glint = { at: vector, color: Color3, power: number, isMoving: boolean? }
local WHITE, RED = rgb(255, 240, 214), rgb(255, 40, 30)

-- Only the lamps that point at the camera: the others are hidden by the car itself.
local function lampsOf(list: { Glint }, eye: vector, x: number, z: number, h: number, half: number, wide: number, isLit: boolean, isBraking: boolean, white: Color3?)
	local s, c = math.sin(h), math.cos(h)
	local ahead = (eye.x - x) * s + (eye.z - z) * c
	for _, side in { -1, 1 } do
		local a = side * wide * 0.72
		if isLit and ahead > half * 0.6 then
			table.insert(list, { at = vector.create(x + a * c + half * s, 0.62, z - a * s + half * c), color = white or WHITE, power = 1.1, isMoving = true })
		end
		if (isLit or isBraking) and ahead < -half * 0.6 then
			table.insert(list, { at = vector.create(x + a * c - half * s, 0.72, z - a * s - half * c), color = RED, power = if isBraking then 1.5 else 0.8, isMoving = true })
		end
	end
end

local function updateStreaks(self: any, t: number, eye: vector)
	if #self.streaks == 0 then
		return
	end
	local list: { Glint } = {}
	local first = self.track.first
	for _, one in self.glints do
		local dx, dz = one.at.x - eye.x, one.at.z - eye.z
		if dx * dx + dz * dz < 95 * 95 then
			table.insert(list, one)
		end
	end
	local hero = self.hero
	lampsOf(list, eye, hero.x, hero.z, hero.h, self.half, self.wide, hero.isLit, hero.isBraking)
	for i, state in self.others do
		if state.isShown then
			lampsOf(list, eye, state.x, state.z, state.h, 2.2, 0.9, true, state.isBraking, if i == 1 then rgb(206, 160, 255) else rgb(255, 206, 110))
		end
	end
	for i, car in self.cars do
		if i <= 9 then
			lampsOf(list, eye, car.x, car.z, car.h, car.half, car.kind.width / 2, true, car.isBraking)
		end
	end
	-- Where each would be seen in a mirror, and how much of it is left there.
	local found: { any } = {}
	for _, one in list do
		local at = one.at
		local share = eye.y / math.max(eye.y + at.y, 0.05)
		local dx, dz = at.x - eye.x, at.z - eye.z
		local far = math.sqrt(dx * dx + dz * dz)
		local x, z = eye.x + dx * share, eye.z + dz * share
		-- The floors of the garages are dry, and nothing reaches in through the wall.
		local edge = Track.DOOR + 2.4
		local isDry = (z < edge and math.abs(x) < 9) or ((x - first.x) * math.sin(first.h) + (z - first.z) * math.cos(first.h) < edge and t < 5)
		if far > 1.2 and not isDry then
			local power = one.power * math.clamp(1.15 - far / 95, 0, 1) * math.clamp((far * share - 1.4) / 4, 0, 1)
			table.insert(found, { x = x, z = z, turn = math.atan2(dx, dz), far = far * share, power = power, high = at.y, color = one.color })
		end
	end
	table.sort(found, function(a: any, b: any)
		return a.power / (a.far + 6) > b.power / (b.far + 6)
	end)
	for i, streak in self.streaks do
		local one = found[i]
		if one then
			local long = math.clamp(one.far * 0.42 + one.high * 0.12, 0.6, 11)
			local wide = math.clamp(0.06 + one.far * 0.026, 0.08, 0.9)
			streak.part.Size = Vector3.new(wide / M, 0.05, long / M)
			streak.part.CFrame = Set.frame(one.x, 0.012 + (i % 8) * 0.0012, one.z, one.turn) * CFrame.new(0, -0.025, 0)
			streak.gui.Brightness = 1 + one.power * 0.6
			streak.label.ImageColor3 = one.color
			streak.label.ImageTransparency = 1 - math.clamp(one.power * 0.40, 0, 0.55) 
			streak.gui.Enabled = true
		elseif streak.gui.Enabled then
			streak.gui.Enabled = false
		end
	end
end

-- ---------------------------------------------------------------- Light on the car

-- As on any film set, two lamps go along with the star: one from where the camera is, and a stronger one behind it that
-- draws its edges. Their colours are those of the place, and they pulse as if the lamps of the road went by.
local COOL, WARM, LAMP = rgb(160, 186, 255), rgb(255, 196, 124), rgb(255, 216, 164)
local function buildStar(self: any)
	self.star = {}
	for i = 1, 2 do
		local part = air(self, "Star", Vector3.one * 0.2)
		local light = Instance.new("PointLight")
		light.Shadows, light.Brightness = false, 0
		light.Parent = part
		self.star[i] = { part = part, light = light }
	end
end

local much = Timeline.line({ { 2.9, 0 }, { 3.7, 1 }, { 11.9, 1 }, { 12.3, 0.5 }, { 13.3, 0.6 }, { 14.2, 1 }, { 15.6, 0.9 }, { 16.5, 0 } })

local function updateStar(self: any, t: number, eye: vector)
	local hero, track = self.hero, self.track
	local at = vector.create(hero.x, 0, hero.z)
	local flat = vector.create(eye.x - hero.x, 0, eye.z - hero.z)
	local way = if vector.magnitude(flat) > 0.5 then vector.normalize(flat) else vector.create(0, 0, 1)
	local aside = vector.create(way.z, 0, -way.x)
	local isUnder = hero.s > track.into and hero.s < track.out
	local isWorks = t > 13
	local color = if isUnder then LAMP elseif isWorks then WARM else COOL
	-- One lamp after the other: closer together under the mountain.
	local gap = if isUnder then 11 else 25
	local pass = math.exp(-(((hero.s % gap) / gap - 0.5) * 4.2) ^ 2)
	local share = much(t)
	local front, rim = self.star[1], self.star[2]
	-- Far enough out for the whole side to catch it.
	front.part.CFrame = CFrame.new(Set.point(at + way * (self.half + 1.9) + aside * 1.6 + vector.create(0, 2.3, 0)))
	front.light.Color, front.light.Range = color:Lerp(Color3.new(1, 1, 1), 0.35), 26
	front.light.Brightness = share * (if isUnder then 0.35 + 1.1 * pass else 0.55 + 0.35 * pass)
	-- Slides forward over the car as the lamp above does.
	local along = ((hero.s % gap) / gap - 0.5) * 4
	rim.part.CFrame = CFrame.new(Set.point(at - way * 1.6 - aside * 1.3 + vector.create(0, 3.0, 0) - vector.create(math.sin(hero.way), 0, math.cos(hero.way)) * along))
	rim.light.Color, rim.light.Range = color, 24
	rim.light.Brightness = share * (0.8 + 1.9 * pass)
end

-- ---------------------------------------------------------------- Water on the paint

-- Drops on the bodywork that is seen from so close at the very beginning. They sit on real points of the car's own shape
-- and run down it.
local function buildDrops(self: any, rig: any)
	self.drops = {}
	if self.amount.drops == 0 then
		return
	end
	local source = Shared:FindFirstChild(rig.spec.meshes) :: Instance
	local spots: { { at: vector, way: vector } } = {}
	local ok = pcall(function()
		local manifest = (require :: any)(source:FindFirstChild("Manifest"))
		for _, entry in manifest.meshes do
			if entry.material == "Paint" and entry.group == "Body" and not entry.option and not entry.from then
				local shape: any = MeshFactory.shape((require :: any)(source:FindFirstChild(entry.name)))
				for i, p in shape.positions do
					local n = shape.normals[i]
					-- The rear corner on the side of the camera; z points back here.
					if p.z > 0.9 and p.x > -0.3 and p.y > 0.42 and p.y < 1.1 and n.y > -0.05 and n.y < 0.93 and (n.x > 0.2 or n.z > 0.3) then
						table.insert(spots, { at = p, way = n })
					end
				end
				task.wait()
			end
		end
	end)
	if not ok or #spots < 20 then
		return
	end
	local rng = Random.new(12)
	for i = 1, self.amount.drops do
		local part = Instance.new("Part")
		part.Name = "Drop"
		part.Shape = Enum.PartType.Ball
		local size = rng:NextNumber(0.005, 0.011)
		part.Size = Vector3.one * (size / M)
		part.Anchored = true
		part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = false, false, false, false
		part.Material, part.Color, part.Reflectance, part.Transparency = Enum.Material.Glass, rgb(210, 220, 236), 0.35, 0.25
		part.Parent = self.folder
		self.drops[i] = { part = part, spot = spots[rng:NextInteger(1, #spots)], runs = if i % 3 == 0 then rng:NextNumber(0.03, 0.10) else 0, late = rng:NextNumber(0, 1.6), long = rng:NextNumber(0.7, 1.5) }
	end
	self.rig = rig
end

local function updateDrops(self: any, t: number)
	if #self.drops == 0 or self.isDry then
		return
	end
	if t > 3.6 then
		self.isDry = true
		for _, drop in self.drops do
			drop.part:Destroy()
		end
		table.clear(self.drops)
		return
	end
	local origin = self.rig.chassis.CFrame * self.rig.visuals.origin
	for _, drop in self.drops do
		local at, way = drop.spot.at, drop.spot.way
		local run = ((t + drop.late) % drop.long) / drop.long
		-- Waits, and then goes all at once.
		local gone = if drop.runs > 0 then drop.runs * math.clamp((run - 0.35) / 0.65, 0, 1) ^ 2 else 0
		local down = vector.create(0, -1, 0)
		down -= way * vector.dot(down, way)
		local p = at + way * 0.002 + down * gone
		drop.part.CFrame = origin * CFrame.new(Vector3.new(p.x, p.y, p.z) / M)
		drop.part.Transparency = if drop.runs > 0 and run > 0.85 then 0.25 + (run - 0.85) * 5 else 0.25
	end
end

-- ---------------------------------------------------------------- All of it

-- rig: the player's car. glints: what shines along the road, from Set.
function Fx.new(track: any, cast: any, rig: any, glints: { any }, amount: any)
	local folder = Instance.new("Folder")
	folder.Name = "FilmFx"
	folder.Parent = workspace
	local self: any = setmetatable({
		folder = folder, track = track, cast = cast, amount = amount, glints = glints, emitters = {} :: { ParticleEmitter }, half = rig.spec.shell.z, wide = rig.spec.wide,
		hero = nil :: any, others = {} :: { any }, cars = {} :: { any }, byNumber = {} :: { any }, rate = 1, last = nil :: vector?,
	}, Fx)
	buildRain(self)
	buildSmoke(self)
	buildWind(self)
	buildStreaks(self)
	buildStar(self)
	buildDrops(self, rig)
	return self
end

-- t: the time of the film. u, rate: that of the cars, and how fast it runs. actors: from Actors.
function Fx.update(self: any, t: number, dt: number, u: number, rate: number, eye: vector, look: vector, actors: any)
	self.hero, self.others, self.cars, self.byNumber = actors.now, actors.others, actors.list, actors.cars
	if rate ~= self.rate then
		-- What is in the air slows down with everything else.
		self.rate = rate
		for _, one in self.emitters do
			one.TimeScale = rate
		end
		for _, w in actors.hero.visuals.wheels do
			w.smoke.TimeScale = rate
		end
	end
	local last = self.last or eye
	local moving = if dt > 0 then (eye - last) / dt else vector.zero
	self.last = eye
	if vector.magnitude(moving) > 90 then
		moving = vector.normalize(moving) * 90
	end
	updateRain(self, t, eye, look, moving)
	updateSmoke(self, t, u, eye)
	updateWind(self, u)
	updateStreaks(self, t, eye)
	updateStar(self, t, eye)
	updateDrops(self, t)
end

function Fx.destroy(self: any, rig: any)
	for _, w in rig.visuals.wheels do
		w.smoke.TimeScale = 1
	end
	self.folder:Destroy()
	if self.image then
		self.image:Destroy()
	end
end

return Fx

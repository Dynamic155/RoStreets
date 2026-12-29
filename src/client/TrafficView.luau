--!strict
-- Draws the cars that Shared/Traffic drives: bodies, wheels and lights. When something is about to hit one, it
-- becomes a real physics object, so it gets shoved, spun and stopped like anything else.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Manifest = require(Shared.TrafficMesh.Manifest)
local Traffic = require(Shared.Traffic.Traffic)
local TrafficMesh = Shared:WaitForChild("TrafficMesh")
local Impact = require(Shared.Damage.Impact)
local Quality = require("./Quality")
local CarDamage = require("./CarDamage")
local CrashEffects = require("./CrashEffects")
local MeshFactory = require("./MeshFactory")

local M = 0.28
local BLINK = 0.38
local BUILDERS = 3
local SINK = 0.06 -- m the collision floor lies below the road
local isPhone = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
local BEAMS = if isPhone then 2 else 6 -- cars whose headlights really shine, nearest first

type Look = { color: Color3, material: Enum.Material, reflectance: number? }
local rgb = Color3.fromRGB
local Plastic, Metal = Enum.Material.SmoothPlastic, Enum.Material.Metal
local LOOKS: { [string]: Look } = {
	Paint = { color = rgb(160, 160, 160), material = Plastic, reflectance = 0.1 },
	Glass = { color = rgb(18, 22, 26), material = Plastic, reflectance = 0.22 },
	Trim = { color = rgb(24, 24, 26), material = Plastic },
	Chrome = { color = rgb(180, 182, 186), material = Metal, reflectance = 0.2 },
	Plate = { color = rgb(225, 225, 218), material = Plastic },
	Cargo = { color = rgb(214, 214, 208), material = Plastic },
	Rubber = { color = rgb(20, 20, 21), material = Enum.Material.Rubber },
	Alloy = { color = rgb(168, 171, 176), material = Metal, reflectance = 0.1 },
	Headlight = { color = rgb(205, 210, 214), material = Plastic, reflectance = 0.15 },
	TailLight = { color = rgb(105, 10, 14), material = Plastic, reflectance = 0.06 },
	IndicatorLeft = { color = rgb(158, 86, 14), material = Plastic, reflectance = 0.06 },
	IndicatorRight = { color = rgb(158, 86, 14), material = Plastic, reflectance = 0.06 },
	LampRed = { color = rgb(120, 14, 16), material = Plastic, reflectance = 0.1 },
	LampBlue = { color = rgb(18, 34, 130), material = Plastic, reflectance = 0.1 },
	TaxiLamp = { color = rgb(232, 214, 150), material = Plastic },
}

-- Mostly the greys and whites that people really buy, with some colour in between.
local PAINTS: { [string]: { Color3 } } = {
	Car = {
		rgb(226, 226, 222), rgb(226, 226, 222), rgb(168, 171, 175), rgb(168, 171, 175), rgb(92, 95, 99), rgb(38, 40, 43), rgb(38, 40, 43),
		rgb(136, 26, 30), rgb(34, 58, 104), rgb(60, 92, 122), rgb(44, 66, 54), rgb(150, 132, 104), rgb(188, 88, 30), rgb(98, 40, 46),
	},
	Work = { rgb(232, 232, 228), rgb(232, 232, 228), rgb(214, 216, 216), rgb(44, 78, 120), rgb(150, 34, 30), rgb(212, 158, 40), rgb(70, 74, 78) },
	Bus = { rgb(38, 92, 150), rgb(178, 40, 36), rgb(44, 118, 86) },
	Taxi = { rgb(238, 180, 32) },
	Police = { rgb(230, 232, 234) },
}
local PALETTE = { Taxi = "Taxi", Police = "Police", Bus = "Bus", Truck = "Work", Van = "Work" }

local STRIPE = 0.898 -- m from the middle of a saloon to its doors

type Piece = { part: MeshPart, offset: CFrame }
type Wheel = { pieces: { Piece }, at: CFrame, turn: CFrame, isFront: boolean }
type Look3D = {
	model: string,
	body: { Piece },
	wheels: { Wheel },
	lights: { [string]: { MeshPart } },
	paint: { MeshPart },
	parts: { MeshPart },
	beam: SpotLight?,
	hull: BasePart?,
	pieces: { { part: MeshPart, material: string, text: string, group: string } }, -- of the body, for denting
	damage: any,
	impact: any,
	color: Color3,
	smoke: ParticleEmitter?,
	base: CFrame?, -- where it was last drawn
	posed: CFrame?, -- of a car that somebody else's device is moving
	moved: Vector3?,
	spin: number,
	roll: number,
	pitch: number,
	heading: number,
	shown: { [string]: number },
}

local TrafficView = {}
TrafficView.__index = TrafficView

local MODELS = { "Hatch", "Sedan", "Suv", "Pickup", "Van", "Truck", "Bus", "BusRight", "TaxiSign", "WheelCar", "WheelTruck" }
local waiting: { () -> () }? = nil -- those who want to know when the models are there; nil before anyone asked
local isMade = false
local templates: { [string]: { { part: MeshPart, center: Vector3, material: string, text: string } } } = {}

-- Meshes are made a few at a time in the background, once for every road.
local function make(names: { string }, done: () -> ())
	local jobs: { { any } } = {}
	for _, name in names do
		templates[name] = {}
		for material, text in (require :: any)(TrafficMesh:WaitForChild(name)) do
			table.insert(jobs, { name, material, text })
		end
	end
	local left, at = #jobs, 0
	for _ = 1, BUILDERS do
		task.spawn(function()
			while at < #jobs do
				at += 1
				local job = jobs[at]
				local ok, part, center = pcall(MeshFactory.fromText, job[3])
				if ok then
					local look = LOOKS[job[2]]
					part.Name = job[2]
					part.Color = look.color
					part.Material = look.material
					part.Reflectance = look.reflectance or 0
					part.CastShadow = job[2] ~= "Plate"
					table.insert(templates[job[1]], { part = part, center = center :: Vector3, material = job[2], text = job[3] })
				else
					warn(`Slipstream Streets: a traffic model could not be built. {part}`)
				end
				left -= 1
				task.wait()
			end
			if left == 0 then
				left = -1
				done()
			end
		end)
	end
end

local function prepare(done: () -> ())
	if isMade then
		done()
	elseif waiting then
		table.insert(waiting, done)
	else
		local list = { done }
		waiting = list
		make(MODELS, function()
			isMade = true
			for _, tell in list do
				tell()
			end
		end)
	end
end

-- serial: this player's number, in a room.
function TrafficView.new(world: any, seed: number, density: number, serial: number?)
	local folder = Instance.new("Folder")
	folder.Name = "Traffic"
	folder.Parent = workspace
	local traffic = Traffic.new(world, seed, serial)
	traffic.density, traffic.splits = density, world.only == "Highway"
	if isPhone then
		traffic.near, traffic.far = 190, 330
	end
	local self = setmetatable({
		world = world,
		traffic = traffic,
		folder = folder,
		looks = {} :: { [any]: Look3D },
		spare = {} :: { [string]: { Look3D } },
		isReady = false,
		beamIn = 0,
		lit = {} :: { [any]: boolean },
		blink = 0,
		player = nil :: any,
		massPerKg = 0.22,
		-- Called with the car and the closing speed in m/s whenever the player hits someone.
		onHit = nil :: ((car: any, speed: number, color: Color3) -> ())?,
		-- Told of every dent, so that it can be shown again.
		onDent = function(_car: any, _velocity: Vector3, _point: vector, _push: vector, _hard: number) end,
		effects = nil :: any, -- CrashEffects, shared with the player's car
		parts = {} :: { BasePart },
		frames = {} :: { CFrame },
	}, TrafficView)
	self:setDensity(density)
	traffic.onRemove = function(car)
		self:release(car)
	end
	prepare(function()
		self.isReady = true
	end)
	return self
end

export type TrafficView = typeof(TrafficView.new(nil :: any, 1, 1))

function TrafficView.destroy(self: any)
	self.isReady = false
	self.traffic.onClaim = nil
	self.traffic:clear()
	for _, list in self.spare do
		for _, look in list do
			for _, part in look.parts do
				part:Destroy()
			end
		end
	end
	self.folder:Destroy()
end

function TrafficView.setDensity(self: any, density: number)
	-- A highway of its own has more of them.
	local most = (if isPhone then 22 else 44) * (if self.world.only == "Highway" then 1.25 else 1)
	self.traffic.density = density * (if self.world.only == "Highway" then 1.4 else 1)
	-- Fewer on a device that struggles.
	self.traffic.most = math.floor(most * math.clamp(density, 0.5, 1.6) * (0.55 + 0.45 * Quality.share))
	if density <= 0 then
		self.traffic:clear()
	end
end

local function build(self: any, kind: any): Look3D
	local model = if kind.model == "Bus" and not self.world.leftHand then "BusRight" else kind.model
	local look: Look3D = {
		model = kind.name, body = {}, wheels = {}, lights = {}, paint = {}, parts = {}, beam = nil, hull = nil,
		pieces = {}, damage = nil, impact = nil, color = Color3.new(), smoke = nil, base = nil, posed = nil, moved = nil,
		spin = 0, roll = 0, pitch = 0, heading = 0, shown = {},
	}
	local function add(name: string, into: { Piece }, scale: Vector3)
		for _, t in templates[name] do
			local part = t.part:Clone()
			part.Size = t.part.Size * scale
			table.insert(into, { part = part, offset = CFrame.new(t.center * scale) })
			table.insert(look.parts, part)
			if into == look.body then
				table.insert(look.pieces, { part = part, material = t.material, text = t.text, group = name })
			end
			look.lights[t.material] = look.lights[t.material] or {}
			table.insert(look.lights[t.material], part)
		end
	end
	add(model, look.body, Vector3.one)
	if kind.name == "Taxi" then
		add("TaxiSign", look.body, Vector3.one)
	end
	if not look.lights.Paint then
		-- Its body could not be made on this device. A plain box is better than a car that nobody sees.
		local box = Instance.new("Part")
		box.Name = "Paint"
		box.Anchored = true
		box.CanCollide, box.CanQuery, box.CanTouch = false, false, false
		box.Material = Plastic
		box.Size = Vector3.new(kind.width, kind.height - 0.3, kind.length) / M
		look.lights.Paint = { box :: any }
		table.insert(look.parts, box :: any)
		table.insert(look.body, { part = box :: any, offset = CFrame.new(0, (kind.height + 0.3) / 2 / M, 0) })
	end
	if kind.name == "Police" then
		-- What makes a plain saloon one of theirs: lamps on the roof, a stripe along the doors and a bar at the front.
		local function box(name: string, x: number, y: number, z: number, w: number, h: number, l: number)
			local part = Instance.new("Part")
			part.Name = name
			part.Anchored = true
			part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = false, false, false, false
			local plain = LOOKS[name]
			part.Color = if plain then plain.color else rgb(24, 58, 140)
			part.Material = Plastic
			part.Size = Vector3.new(w, h, l) / M
			look.lights[name] = look.lights[name] or {}
			table.insert(look.lights[name], part :: any)
			table.insert(look.parts, part :: any)
			table.insert(look.body, { part = part :: any, offset = CFrame.new(x / M, y / M, z / M) })
		end
		local top = kind.height
		box("Trim", 0, top + 0.02, 0.12, 1.16, 0.05, 0.24)
		box("LampRed", -0.33, top + 0.09, 0.12, 0.46, 0.11, 0.22)
		box("LampBlue", 0.33, top + 0.09, 0.12, 0.46, 0.11, 0.22)
		for _, side in { -1, 1 } do
			box("Stripe", side * STRIPE, 0.65, 0.1, 0.02, 0.15, 2.3)
			box("Trim", side * 0.34, 0.52, -kind.length / 2 - 0.05, 0.07, 0.5, 0.08)
		end
		box("Trim", 0, 0.68, -kind.length / 2 - 0.06, 1.1, 0.07, 0.08)
	end
	look.paint = look.lights.Paint
	local size = Manifest[kind.model]
	for _, z in { kind.front, kind.rear } do
		for _, side in { -1, 1 } do
			local wheel: Wheel = {
				pieces = {},
				at = CFrame.new(side * size.track / M, kind.wheel / M, -z / M),
				turn = if side < 0 then CFrame.Angles(0, math.pi, 0) else CFrame.identity,
				isFront = z > 0,
			}
			add(if kind.isBig then "WheelTruck" else "WheelCar", wheel.pieces, Vector3.new(size.tire, kind.wheel, kind.wheel))
			table.insert(look.wheels, wheel)
		end
	end
	local lamp = look.lights.Headlight and look.lights.Headlight[1]
	if lamp then
		local beam = Instance.new("SpotLight")
		beam.Face = Enum.NormalId.Front
		beam.Angle = 74
		beam.Range = 60
		beam.Brightness = 3.2
		beam.Color = rgb(255, 238, 208)
		beam.Shadows = false
		beam.Enabled = false
		beam.Parent = lamp
		look.beam = beam
	end
	return look
end

local function lookOf(self: any, car: any): Look3D
	local look = self.looks[car]
	if look then
		return look
	end
	local name = car.kind.name
	local spare = self.spare[name]
	local found: Look3D = if spare and #spare > 0 then table.remove(spare) :: Look3D else build(self, car.kind)
	local paints = PAINTS[(PALETTE :: any)[name] or "Car"]
	local color = paints[car.tint % #paints + 1]
	found.color = color
	for _, part in found.paint do
		part.Color = color
	end
	found.heading, found.roll, found.pitch = car.h, 0, 0
	for _, part in found.parts do
		part.Parent = self.folder
	end
	self.looks[car] = found
	return found
end

function TrafficView.release(self: any, car: any)
	local look = self.looks[car]
	if not look then
		return
	end
	self.looks[car] = nil
	look.impact, look.posed, look.moved, look.base = nil, nil, nil, nil
	if look.damage then
		-- A battered car is not worth keeping.
		look.damage:destroy()
		for _, part in look.parts do
			part:Destroy()
		end
		if look.hull then
			look.hull:Destroy()
		end
		return
	end
	for _, part in look.parts do
		part.Parent = nil
	end
	if look.hull then
		look.hull:Destroy()
		look.hull = nil
	end
	if look.beam then
		look.beam.Enabled = false
	end
	self.spare[car.kind.name] = self.spare[car.kind.name] or {}
	table.insert(self.spare[car.kind.name], look)
end

-- Sets a lamp only when it changes: 0 is off, 1 dim, 2 bright.
local function light(look: Look3D, name: string, level: number, dim: Color3, bright: Color3)
	if look.shown[name] == level then
		return
	end
	look.shown[name] = level
	for _, part in look.lights[name] or {} do
		part.Color = if level == 2 then bright elseif level == 1 then dim else LOOKS[name].color
		part.Material = if level > 0 then Enum.Material.Neon else LOOKS[name].material
	end
end

local ORANGE, RED, DARK_RED, WHITE = rgb(255, 150, 20), rgb(255, 26, 20), rgb(150, 10, 12), rgb(255, 250, 232)
local BLUE = rgb(40, 90, 255)

local function updateLights(self: any, car: any, look: Look3D, night: boolean)
	-- Everyone blinks in their own time.
	local lit = (self.blink + car.id * 0.137) % (BLINK * 2) < BLINK
	local left = lit and (car.signal < 0 or car.hazard)
	local right = lit and (car.signal > 0 or car.hazard)
	light(look, "IndicatorLeft", if left then 2 else 0, ORANGE, ORANGE)
	light(look, "IndicatorRight", if right then 2 else 0, ORANGE, ORANGE)
	light(look, "TailLight", if car.isBraking then 2 elseif night then 1 else 0, DARK_RED, RED)
	local flash = car.flash > 0 and car.flash % 0.3 > 0.12
	light(look, "Headlight", if night or flash then 2 else 0, WHITE, WHITE)
	if car.isPolice or look.shown.LampRed then
		-- Out of action they go dark.
		local turn = if car.isPolice then (self.blink + car.id * 0.21) % 0.5 else 1
		light(look, "LampRed", if turn < 0.25 and turn % 0.125 < 0.08 then 2 else 0, RED, RED)
		light(look, "LampBlue", if turn >= 0.25 and turn < 0.5 and turn % 0.125 < 0.08 then 2 else 0, BLUE, BLUE)
	end
	light(look, "TaxiLamp", if night then 2 else 0, WHITE, rgb(255, 224, 140))
end

local poseOf: (any, any) -> Traffic.Pose

local BITS = { rgb(24, 24, 26), rgb(205, 210, 214), rgb(120, 20, 22) }

-- Dents a car. at: where it stands. velocity: m/s in the world. point, push: in the frame of its model.
local function dent(self: any, car: any, look: any, at: CFrame, velocity: Vector3, point: vector, push: vector, hard: number)
	local kind = car.kind
	self.onDent(car, velocity, point, push, hard)
	if not look.damage then
		local half, wide = kind.length / 2 + 0.04, kind.width / 2 + 0.16
		local damage = CarDamage.new({
			low = vector.create(-wide, 0.12, -half), high = vector.create(wide, kind.height + 0.04, half), axles = { -kind.front, -kind.rear }, wide = kind.width / 2,
			picture = 512, color = look.color, rank = 2, seed = car.id,
		})
		for _, piece in look.pieces do
			damage:add(piece.part, piece.material, piece.text, piece.group)
		end
		damage.velocity = velocity / M
		look.damage = damage
	end
	-- Heavy vehicles have more metal to bend for the same change in speed, and bend less.
	local speed = hard * (if kind.isBig then 1.3 else 1)
	look.damage:hit(point, push, speed, if kind.isBig then 0.75 else 0.6, nil)
	if self.effects and hard > 3 then
		local place = at * (Vector3.new(point.x, point.y, point.z) / M)
		local out = at:VectorToWorldSpace(-Vector3.new(push.x, push.y, push.z))
		self.effects:crash(place, out, velocity / M, math.clamp(hard / 18, 0.05, 0.8), { look.color, look.color, BITS[1], BITS[2], BITS[3] })
	end
	if look.hull and hard > 9 and point.z < -kind.length * 0.3 and not look.smoke then
		local smoke = CrashEffects.engineSmoke(look.hull, Vector3.new(0, 0, -(kind.length / 2 - 0.7) / M))
		smoke.Rate = 12
		look.smoke = smoke
	end
end

-- Dents a car that physics is moving, from how its speed and spin jump.
function TrafficView.feel(self: any, car: any, look: any, cf: CFrame, at: CFrame, velocity: Vector3, dt: number)
	if not look.impact or dt <= 0 then
		return
	end
	if look.damage then
		look.damage.velocity = velocity / M
	end
	local spin = look.hull.AssemblyAngularVelocity
	-- The same axes the maths of the player's car uses: forward is +z.
	local function mirror(p: Vector3): vector
		return vector.create(p.X, p.Y, -p.Z)
	end
	local frame = { right = mirror(cf.RightVector), up = mirror(cf.UpVector), forward = mirror(cf.LookVector) }
	-- Standing on the ground, it does not fall; what is left of gravity is far below what counts as a hit.
	local hit = look.impact:step(frame, mirror(velocity), vector.create(-spin.X, -spin.Y, spin.Z), vector.zero, vector.zero, dt)
	if not hit or hit.speed < 1.4 then
		return
	end
	if car.isPolice or car.isTarget then
		car.hitAt = math.max(car.hitAt, hit.speed)
	end
	dent(self, car, look, at, velocity, vector.create(hit.point.x, hit.point.y, -hit.point.z), vector.create(hit.push.x, hit.push.y, -hit.push.z), hit.speed)
end

-- Where a car lies that physics is moving, for the others.
function poseOf(self: any, look: any): Traffic.Pose
	local hull = look.hull :: Part
	local at = hull.CFrame * CFrame.new(0, -hull.Size.Y / 2 + SINK / M, 0)
	local v, ahead, up = hull.AssemblyLinearVelocity * M, at.LookVector, at.UpVector
	return {
		x = at.X * M + self.world.originX, y = at.Y * M, z = -at.Z * M + self.world.originZ,
		ahead = vector.create(ahead.X, ahead.Y, -ahead.Z), up = vector.create(up.X, up.Y, -up.Z),
		vx = v.X, vy = v.Y, vz = -v.Z, at = self.traffic.clock,
	}
end

-- The other way round, for a car that somebody else's device is moving. Rolls on for a moment between two messages.
local function frameOf(self: any, pose: Traffic.Pose): CFrame
	local late = math.min(self.traffic.clock - pose.at, 0.25)
	local place = Vector3.new((pose.x + pose.vx * late - self.world.originX) / M, pose.y / M, -(pose.z + pose.vz * late - self.world.originZ) / M)
	local ahead = Vector3.new(pose.ahead.x, pose.ahead.y, -pose.ahead.z).Unit
	local right = ahead:Cross(Vector3.new(pose.up.x, pose.up.y, -pose.up.z)).Unit
	return CFrame.fromMatrix(place, right, right:Cross(ahead), -ahead)
end

-- Everything this device drives, for the others in the room.
function TrafficView.news(self: any): ({ Traffic.News }, { Traffic.Wreck })
	local list, cars = self.traffic:news()
	local wrecks: { Traffic.Wreck } = {}
	for _, car in cars do
		local look = self.looks[car]
		if look and look.hull then
			table.insert(wrecks, { id = car.id, kind = self.traffic:indexOf(car), tint = car.tint, pose = poseOf(self, look) })
		end
	end
	return list, wrecks
end

-- Where every part of a car goes that stands at base.
local LIFT = CFrame.new(0, 0.45 / M, 0)
local function pose3D(l: Look3D, base: CFrame, steer: number, parts: { BasePart }, frames: { CFrame })
	local body = base * LIFT * CFrame.Angles(l.pitch, 0, l.roll) * LIFT:Inverse()
	for _, piece in l.body do
		table.insert(parts, piece.part)
		table.insert(frames, body * piece.offset)
	end
	local rolling = CFrame.Angles(l.spin, 0, 0)
	for _, wheel in l.wheels do
		local hub = base * wheel.at
		if wheel.isFront then
			hub *= CFrame.Angles(0, -steer, 0)
		end
		hub = hub * rolling * wheel.turn
		for _, piece in wheel.pieces do
			table.insert(parts, piece.part)
			table.insert(frames, hub * piece.offset)
		end
	end
end

-- For the replay: where the cars near a place are now, and later putting them there again.
function TrafficView.note(self: any, at: Vector3, far: number): { [any]: CFrame }
	local list = {}
	for car, look in self.looks do
		local base = look.base
		if base and (base.Position - at).Magnitude < far then
			list[car] = base
		end
	end
	return list
end

function TrafficView.show(self: any, places: { [any]: CFrame })
	local parts, frames = self.parts, self.frames
	table.clear(parts)
	table.clear(frames)
	for car, base in places do
		local look = self.looks[car]
		if look then
			pose3D(look, base, car.steer, parts, frames)
			if look.damage then
				look.damage:update()
			end
		end
	end
	workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
end

-- Nothing that physics moves goes anywhere until this is over.
function TrafficView.freeze(self: any, isFrozen: boolean)
	for _, look in self.looks do
		if look.hull then
			look.hull.Anchored = isFrozen
		end
	end
end

-- A dent once more, or a car as it was before the first one.
function TrafficView.dentAgain(self: any, car: any, velocity: Vector3, point: vector, push: vector, hard: number)
	local look = self.looks[car]
	if look and look.base then
		dent(self, car, look, look.base, velocity, point, push, hard)
	end
end
function TrafficView.mend(self: any, car: any)
	local look = self.looks[car]
	if look and look.damage then
		look.damage:restore()
	end
end

-- Moves everything to where the traffic is. x, z: the player in physics metres. eye: the camera's frame.
function TrafficView.update(self: any, dt: number, now: number, player: any, eye: CFrame, night: boolean)
	if not self.isReady then
		return
	end
	local world, traffic = self.world, self.traffic
	local ox, oz = world.originX, world.originZ
	self.player = player
	self.blink = (self.blink + dt) % 1000

	-- Read back the ones that physics is moving.
	for _, car in traffic.cars do
		local look = self.looks[car]
		local hull = look and look.hull
		if hull and car.isGuest then
			-- Somebody else has hit it since. From here on they say where it is.
			car.pose = car.pose or poseOf(self, look)
			hull:Destroy()
			look.hull, look.impact, look.smoke = nil, nil, nil
		elseif hull then
			local cf, v = hull.CFrame, hull.AssemblyLinearVelocity * M
			local at = cf * CFrame.new(0, -(hull :: any).Size.Y / 2 + SINK / M, 0)
			local ahead = cf.LookVector
			self:feel(car, look, cf, at, v, dt)
			traffic:setBody(car, at.X * M + ox, at.Y * M, -at.Z * M + oz, math.atan2(ahead.X, -ahead.Z), v.X, -v.Z)
			car.isUp = cf.UpVector.Y > 0.8
			if traffic:recover(car) then
				(hull :: BasePart):Destroy()
				look.hull = nil
			end
		end
	end

	local look = eye.LookVector
	local flat = math.max(math.sqrt(look.X * look.X + look.Z * look.Z), 0.01)
	traffic:step(math.min(dt, 0.1), now, player, {
		x = eye.X * M + ox, z = -eye.Z * M + oz, dx = look.X / flat, dz = -look.Z / flat,
	})

	self.beamIn -= dt
	if self.beamIn <= 0 then
		self.beamIn = 0.25
		table.clear(self.lit)
		if night then
			local near: { { any } } = {}
			for _, car in traffic.cars do
				table.insert(near, { car, (car.x - player.x) ^ 2 + (car.z - player.z) ^ 2 })
			end
			table.sort(near, function(a: { any }, b: { any })
				return a[2] < b[2]
			end)
			for i = 1, math.min(BEAMS, #near) do
				self.lit[near[i][1]] = true
			end
		end
	end

	self:draw(dt, night)
end

-- Every car where the list says it is. The opening film has a list of its own.
function TrafficView.draw(self: any, dt: number, night: boolean)
	local traffic, ox, oz = self.traffic, self.world.originX, self.world.originZ
	local parts, frames = self.parts, self.frames
	table.clear(parts)
	table.clear(frames)
	for _, car in traffic.cars do
		local l = lookOf(self, car)
		local hull = l.hull
		local base: CFrame
		if hull then
			base = hull.CFrame * CFrame.new(0, -hull.Size.Y / 2 + SINK / M, 0)
			l.roll, l.pitch = 0, 0
		elseif car.pose then
			local pose = car.pose
			local to = frameOf(self, pose)
			local from = l.posed
			base = if from and (from.Position - to.Position).Magnitude < 20 then from:Lerp(to, 1 - math.exp(-14 * dt)) else to
			l.posed = base
			l.roll, l.pitch = 0, 0
			-- It was hit over there. That is known from how its speed jumped.
			local v = Vector3.new(pose.vx, 0, -pose.vz)
			local old = l.moved or Vector3.new(car.vx, 0, -car.vz)
			local jump = v - old
			l.moved = v
			if jump.Magnitude > 2.5 then
				local push = base:VectorToObjectSpace(jump.Unit)
				local half, wide = car.kind.length / 2, car.kind.width / 2
				local reach = math.min(half / math.max(math.abs(push.Z), 1e-3), wide / math.max(math.abs(push.X), 1e-3))
				dent(self, car, l, base, v, vector.create(-push.X * reach, 0.55, -push.Z * reach), vector.create(push.X, 0, push.Z), math.min(jump.Magnitude, 16))
			end
		else
			l.posed, l.moved = nil, nil
			base = CFrame.new((car.x - ox) / M, car.y / M, -(car.z - oz) / M) * CFrame.Angles(0, -car.h, 0) * CFrame.Angles(car.pitch, 0, 0)
			-- The body leans on its springs.
			local turn = (car.h - l.heading + math.pi) % (2 * math.pi) - math.pi
			local ease = 1 - math.exp(-7 * dt)
			local soft = if car.kind.isBig then 0.012 else 0.007
			l.roll += (math.clamp(car.v * turn / math.max(dt, 1e-3), -5, 5) * soft - l.roll) * ease
			l.pitch += (car.a * soft * 0.8 - l.pitch) * ease
		end
		l.heading, l.base = car.h, base
		-- Wheels of a car that has been hit are locked.
		if not hull and not car.pose then
			l.spin = (l.spin - car.v / car.kind.wheel * dt) % (2 * math.pi)
		end
		pose3D(l, base, car.steer, parts, frames)
		updateLights(self, car, l, night)
		if l.damage then
			l.damage:update()
			-- A headlight that lies on the road shines no more.
			local fallen = l.damage.fallen
			if l.beam and fallen["Headlight Left Front"] and fallen["Headlight Right Front"] then
				l.beam.Enabled = false
			end
		end
		if l.beam and l.beam.Enabled ~= (self.lit[car] == true) then
			l.beam.Enabled = self.lit[car] == true
		end
	end
	workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
end

-- Hands a car over to physics, moving just as it did.
local function loosen(self: any, car: any, speed: number)
	local look = self.looks[car]
	if not look or look.hull then
		return
	end
	local kind, world = car.kind, self.world
	-- The weight sits low, as in a real car, so it slides rather than topples.
	local low = kind.height * 0.55
	local size = Vector3.new(kind.width - 0.06, low + SINK, kind.length - 0.06) / M
	local hull = Instance.new("Part")
	hull.Name = "TrafficHull"
	hull.Size = size
	hull.Transparency = 1
	hull.CanQuery = false
	hull.CanTouch = false
	hull.CastShadow = false
	hull.CollisionGroup = "Cars"
	local density = math.clamp(kind.mass * self.massPerKg / (size.X * size.Y * size.Z), 0.05, 20)
	hull.CustomPhysicalProperties = PhysicalProperties.new(density, 0.75, 0.05, 3, 2)
	local pose: Traffic.Pose? = car.pose
	hull.CFrame = (if pose then look.posed or frameOf(self, pose) else CFrame.new((car.x - world.originX) / M, car.y / M, -(car.z - world.originZ) / M)
		* CFrame.Angles(0, -car.h, 0) * CFrame.Angles(car.pitch, 0, 0)) * CFrame.new(0, size.Y / 2 - SINK / M, 0)
	look.posed, look.moved = nil, nil
	local top = Instance.new("Part")
	top.Name = "TrafficHullTop"
	top.Size = Vector3.new(kind.width * 0.84, kind.height - low, kind.length * (if kind.isBig or kind.name == "Van" then 0.96 else 0.5)) / M
	top.CFrame = hull.CFrame * CFrame.new(0, (size.Y + top.Size.Y) / 2, 0)
	top.Transparency = 1
	top.Massless = true
	top.CanQuery = false
	top.CanTouch = false
	top.CastShadow = false
	top.CollisionGroup = "Cars"
	top.CustomPhysicalProperties = hull.CustomPhysicalProperties
	local weld = Instance.new("WeldConstraint")
	weld.Part0, weld.Part1 = hull, top
	weld.Parent = top
	top.Parent = hull
	hull.Parent = self.folder
	hull.AssemblyLinearVelocity = Vector3.new(car.vx, 0, -car.vz) / M
	look.hull = hull
	-- The hull is an even box, so its inertia is known. Friction with the road must not count as being hit.
	local impact = Impact.new(
		vector.create(size.X, size.Y, size.Z) * M,
		vector.create(0, (size.Y / 2) * M - SINK, 0),
		vector.create(kind.width / 2, kind.height / 2, kind.length / 2),
		vector.create(0, kind.height / 2 + 0.05, 0),
		0.5
	)
	impact:step(
		{ right = vector.create(1, 0, 0), up = vector.create(0, 1, 0), forward = vector.create(0, 0, 1) },
		vector.create(car.vx, 0, car.vz), vector.zero, vector.zero, vector.zero, 1 / 60
	)
	look.impact = impact
	self.traffic:loosen(car, speed)
end

-- Call before the physics of a frame. dt: how far ahead to look for hits.
function TrafficView.beforePhysics(self: any, body: any, dt: number, onTouch: ((any, number, Color3) -> ())?)
	if not self.isReady then
		return
	end
	local traffic: Traffic.Traffic = self.traffic
	local onHit: (any, number, Color3) -> () = onTouch or self.onHit or function() end
	for _, car in traffic:touching(body, dt) do
		local speed = math.sqrt((car.vx - body.vx) ^ 2 + (car.vz - body.vz) ^ 2)
		loosen(self, car, speed)
		local look = self.looks[car]
		onHit(car, speed, if look then look.color else rgb(160, 160, 160))
	end
	for _, wreck in traffic.wrecks do
		if wreck.vx * wreck.vx + wreck.vz * wreck.vz > 0.5 then
			for _, car in traffic:touching(wreck, dt) do
				loosen(self, car, math.sqrt((car.vx - wreck.vx) ^ 2 + (car.vz - wreck.vz) ^ 2))
			end
		end
	end
end

-- Done for, wherever it is: physics has it from now on, and it smokes.
function TrafficView.destroyed(self: any, car: any)
	loosen(self, car, 20)
	local look = self.looks[car]
	if look and look.hull and not look.smoke then
		look.smoke = CrashEffects.engineSmoke(look.hull, Vector3.new(0, 0.5, -(car.kind.length / 2 - 0.7) / M))
		look.smoke.Rate = 26
	end
end

-- Somebody who follows no lane has run into the traffic: both feel it.
function TrafficView.ram(self: any, car: any, dt: number)
	if not self.isReady or not self.looks[car] then
		return
	end
	for _, other in self.traffic:touching(car, dt) do
		local speed = math.sqrt((car.vx - other.vx) ^ 2 + (car.vz - other.vz) ^ 2)
		loosen(self, other, speed)
		if car.state == "Chase" and speed > 2.5 then
			loosen(self, car, speed)
		end
	end
end

-- The colour of a car that was knocked loose and is near enough to be touching this body.
function TrafficView.looseNear(self: any, body: any): Color3?
	for _, car in self.traffic.wrecks do
		local look = self.looks[car]
		if look and (car.x - body.x) ^ 2 + (car.z - body.z) ^ 2 < (car.half + body.half + 0.4) ^ 2 then
			return look.color
		end
	end
	return nil
end

-- After the world has moved back to the middle.
function TrafficView.shift(self: any, move: Vector3)
	for _, look in self.looks do
		if look.hull then
			look.hull.CFrame += move
		end
		if look.posed then
			look.posed += move
		end
	end
end

return TrafficView

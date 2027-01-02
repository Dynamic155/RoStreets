--!strict
-- Turns what hits the player's car into dents, scratches, sparks and, in the end, a wreck.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Impact = require(Shared.Damage.Impact)
local Settings = require(Shared.Vehicle.Settings)
local Units = require(Shared.Units)
local CarDamage = require("./CarDamage")
local Lens = require("./Lens")
local CrashEffects = require("./CrashEffects")

local M = Units.METRES_PER_STUD
local WRECK = 15 -- m/s of sudden change that ends it at once: hitting a wall at 54 km/h
local TOUGHNESS = 24 -- m/s of hits it takes in all
local SOFT = 0.35 -- what is left of such a knock
local SCRAPE_SPEED = 1.5 -- m/s

local Crash = {}
Crash.__index = Crash

type Contact = { point: vector, push: vector, speed: number, velocity: vector }

-- parts: vehicle, chassis, visuals, camera, panels, hud.
function Crash.new(parts: any)
	local self = setmetatable({
		vehicle = parts.vehicle,
		chassis = parts.chassis,
		visuals = parts.visuals,
		camera = parts.camera,
		panels = parts.panels,
		hud = parts.hud,
		car = nil :: any,
		impact = nil :: any,
		mass = 0,
		box = vector.zero,
		hits = {} :: { Contact },
		scrapes = {} :: { Contact },
		effects = CrashEffects.new(),
		smoke = CrashEffects.engineSmoke(parts.chassis, Vector3.zero),
		isSafe = false, -- nothing leaves a mark, for testing
		harm = 0, -- 0 fine, 1 wrecked
		softFor = 0, -- s in which knocks hurt less, for ramming somebody who is asking for it
		isWrecked = false,
		other = nil :: any, -- the last car it touched
		otherFor = 0,
		-- Called once when the car is done for.
		onWreck = function() end,
		-- Called for every knock and scrape.
		onBump = function() end,
		-- For the others in a room: a dent, in the frame of the model, and a car that is whole again.
		onDent = function(_point: vector, _push: vector, _speed: number, _width: number) end,
		onMend = function() end,
		-- For the replay: whatever the damage was told.
		onMark = function(_kind: string, _velocity: Vector3, ...: any) end,
		-- For the ears: how hard it hit and the place, or how hard it rubs.
		onNoise = function(_strength: number, _at: Vector3) end,
		onScrape = function(_strength: number) end,
		-- The colour of a car in traffic that is close enough to be the culprit.
		nearby = function(): Color3?
			return nil
		end,
		lastStep = 1 / 60,
	}, Crash)
	self.smoke.Rate = 0
	self:take(parts.car, parts.vehicle, parts.visuals, parts.panels)
	CarDamage.throw = function(meshes, frames, owner, out)
		self.effects:drop(meshes, frames, owner.velocity, out)
		if owner == self.visuals.body.damage then
			for _, mesh in meshes do
				if mesh.Name == "Plate" and mesh.Size.X > 0.3 / M then
					self.visuals.body:copyLetters(mesh)
				end
			end
		end
	end
	return self
end

-- Another car. car: from Shared/Garage/Cars.
function Crash.take(self: any, car: any, vehicle: any, visuals: any, panels: any)
	local settings: Settings.Vehicle = vehicle.settings
	self.car, self.vehicle, self.visuals, self.panels = car, vehicle, visuals, panels
	-- A heavier one takes its knocks a little better.
	self.toughness = TOUGHNESS * math.sqrt(settings.mass / 1420)
	self.impact = Impact.new(settings.inertiaBox, settings.centerOfMass, car.shell, car.middle, 0.09)
	self.isMid = car.smokeAt.z > 0 -- it smokes where the engine is
	self.mass, self.box = Settings.sprungMass(settings), settings.inertiaBox;
	(self.smoke.Parent :: Attachment).Position = Vector3.new(car.smokeAt.x, car.smokeAt.y, car.smokeAt.z) / M
end

-- Before every physics step: feels what the last one did to the car.
function Crash.step(self: any, dt: number)
	local body = self.vehicle.body
	local state = body:read()
	local box = self.box
	local inertia = vector.create(box.y * box.y + box.z * box.z, box.x * box.x + box.z * box.z, box.x * box.x + box.y * box.y) / 12
	-- A bank it ran into is a blow from outside, even though our own code gave it.
	local t = (body.torque - self.vehicle.wallTorque) / self.mass
	local twist = state.right * (vector.dot(t, state.right) / inertia.x) + state.up * (vector.dot(t, state.up) / inertia.y) + state.forward * (vector.dot(t, state.forward) / inertia.z)
	local push = (body.force - self.vehicle.wallForce) / self.mass - vector.create(0, body.gravity, 0)
	local hit, touch = self.impact:step(state, state.velocity, state.angularVelocity, push, twist, self.lastStep)
	self.lastStep = dt
	local v = state.velocity
	local moving = vector.create(vector.dot(v, state.right), vector.dot(v, state.up), vector.dot(v, state.forward))
	if hit and #self.hits < 8 then
		table.insert(self.hits, { point = hit.point, push = hit.push, speed = hit.speed, velocity = moving })
	end
	if touch and #self.scrapes < 12 then
		-- What the surface sees slide past at that spot, turning included.
		table.insert(self.scrapes, { point = touch.point, push = touch.push, speed = touch.speed, velocity = moving })
	end
	if self.isWrecked then
		local input = self.vehicle.input
		input.throttle, input.burnout = 0, 0
		input.brake = math.max(input.brake, 0.25)
	end
end

-- The car in traffic it is about to touch.
function Crash.meet(self: any, color: Color3)
	self.other = { math.round(color.R * 255), math.round(color.G * 255), math.round(color.B * 255) }
	self.otherFor = 0.6
end

-- How wide the thing is that it hit, in m from the middle. Nil if there is nothing there after all.
local function widthAt(self: any, at: Vector3): number?
	if self.otherFor <= 0 then
		local color = self.nearby()
		if color then
			self:meet(color)
		end
	end
	if self.otherFor > 0 then
		return 0.6
	end
	local params = OverlapParams.new()
	params.FilterDescendantsInstances = { self.chassis.Parent, self.effects.folder }
	params.RespectCanCollide = true
	local least = math.huge
	for _, part in workspace:GetPartBoundsInRadius(at, 0.5 / M, params) do
		least = math.min(least, part.Size.X * M, part.Size.Z * M)
	end
	return if least == math.huge then nil else math.clamp(least / 2, 0.1, 0.65)
end

local function flip(v: vector): vector
	return vector.create(v.x, v.y, -v.z)
end

local BITS = { Color3.fromRGB(24, 24, 26), Color3.fromRGB(205, 210, 214), Color3.fromRGB(60, 62, 66) }

local function take(self: any, hit: Contact, origin: CFrame, velocity: Vector3)
	local point, push = flip(hit.point), flip(hit.push)
	local at = origin * (Vector3.new(point.x, point.y, point.z) / M)
	local damage = self.visuals.body.damage
	local width = widthAt(self, at)
	if not width then
		return
	end
	local from = if self.otherFor > 0 then self.other else nil
	local depth = damage:hit(point, push, hit.speed, width, from)
	if depth <= 0 then
		return
	end
	self.onBump()
	self.onDent(point, push, hit.speed, width)
	self.onMark("hit", velocity, point, push, hit.speed, width, from)
	local strength = math.clamp((hit.speed - 1) / 14, 0.05, 1)
	local out = origin:VectorToWorldSpace(-Vector3.new(push.x, push.y, push.z))
	local paint = self.visuals.body.damage.options.color
	self.effects:crash(at, out, velocity, strength, { paint, paint, BITS[1], BITS[2], BITS[3] })
	self.camera:jolt(0.25 + strength * 0.75)
	Lens.kick(strength)
	self.onNoise(strength, at)

	-- Doors and lids spring open where the metal around them is pushed out of shape. Harder, and the latch is gone.
	local function spring(name: string, opens: number, breaks: number)
		if hit.speed > opens then
			self.panels:burst(name, 1 + strength * 3.5, hit.speed > breaks)
		end
	end
	local vehicle = self.vehicle
	local front, rear = vehicle.axles[1], vehicle.axles[2]
	local nose, tail = front.settings.position - 0.21, rear.settings.position - 0.24
	if hit.point.z > nose then
		spring("Hood", 4.5, 7)
		if hit.speed > 5 then
			if hit.point.x < 0.3 then
				self.visuals.broken.PopLeft = true
			end
			if hit.point.x > -0.3 then
				self.visuals.broken.PopRight = true
			end
		end
	elseif hit.point.z < tail then
		spring("Boot", 4, 6.5)
	elseif math.abs(hit.push.x) > 0.6 then
		spring(if hit.point.x < 0 then "DoorLeft" else "DoorRight", 4, 6)
	end
	-- A big one twists the whole body, and the doors with it.
	if hit.speed > 11 then
		for _, name in { "DoorLeft", "DoorRight" } do
			if math.random() < 0.45 then
				spring(name, 11, 11)
			end
		end
	end
	-- A knock near a wheel leaves it pointing slightly the wrong way.
	if hit.speed > 5 and math.abs(math.abs(hit.point.z) - (front.settings.position - 0.3)) < 0.9 then
		local axle = if hit.point.z > 0 then front else rear
		local wheel = if hit.point.x < 0 then axle.left else axle.right
		local most = if hit.point.z > 0 then 2.5 else 1
		wheel.bent = math.clamp(wheel.bent + (if math.abs(hit.push.x) > 0.15 then math.sign(hit.push.x) else math.sign(hit.point.x)) * (hit.speed - 5) * 0.18, -most, most)
	end

	-- The engine sits at one end of the car, and a blow there reaches it.
	local toEngine = (hit.point.z - (front.settings.position + rear.settings.position) / 2) * (if self.isMid then -1 else 1)
	if toEngine > 0.9 then
		vehicle.drive:hurt(math.max(0, hit.speed - 3.5) / self.toughness * 1.5)
	end
	self.harm = math.min(1, self.harm + math.max(0, hit.speed - 2) / self.toughness)
	if hit.speed > WRECK then
		self.harm = 1
	end
	if self.harm >= 1 and not self.isWrecked then
		self.isWrecked = true
		self.visuals.left, self.visuals.right = true, true
		self.onWreck()
	end
end

local function rub(self: any, contact: Contact, origin: CFrame, velocity: Vector3, dt: number)
	local v = contact.velocity
	local push = contact.push
	local slide = v - push * vector.dot(v, push)
	local speed = vector.magnitude(slide)
	if speed < SCRAPE_SPEED then
		return
	end
	-- The mark starts where they touch and runs back along the body, against the way the car goes.
	local along = -slide / speed * math.min(speed * 0.045, 1.1)
	local strength = math.clamp(contact.speed * 0.55 + speed * 0.008, 0.15, 1)
	local point = flip(contact.point)
	local at = origin * (Vector3.new(point.x, point.y, point.z) / M)
	if not widthAt(self, at) then
		return
	end
	local from = if self.otherFor > 0 then self.other else nil
	self.visuals.body.damage:scrape(point, -flip(push), flip(along), 0.07, strength, from)
	self.onMark("scrape", velocity, point, -flip(push), flip(along), 0.07, strength, from)
	-- Along a wall it is the mirror that goes first.
	self.visuals.body.damage:shake(vector.create(point.x, 0.9, point.z), 2.5 + strength * 3, 0.15, 0.06)
	if speed > 3 then
		self.onScrape(math.clamp(0.25 + speed * 0.02, 0, 0.9))
		self.onBump()
	end
	if speed > 5 then
		self.effects:sparkle(at, origin:VectorToWorldSpace(Vector3.new(-push.x, -push.y, push.z)), velocity, 1 + speed * 0.12)
		self.camera:jolt(0.16)
	end
end

-- Every frame.
function Crash.update(self: any, dt: number)
	self.otherFor = math.max(0, self.otherFor - dt)
	local origin = self.chassis.CFrame * self.visuals.origin
	local velocity = self.chassis.AssemblyLinearVelocity
	local hits, scrapes = self.hits, self.scrapes
	self.hits, self.scrapes = {}, {}
	if self.isSafe then
		hits, scrapes = {}, {}
	end
	self.softFor = math.max(0, self.softFor - dt)
	for _, hit in hits do
		hit.speed *= if self.softFor > 0 then SOFT else 1
		take(self, hit, origin, velocity)
	end
	-- One mark a frame is plenty.
	local rubbed = scrapes[#scrapes]
	if rubbed then
		rub(self, rubbed, origin, velocity, dt)
	end

	-- Dirt: a little from the road, a lot from anything softer.
	local damage = self.visuals.body.damage
	local dirty = 0
	for _, wheel in self.vehicle.wheels do
		if wheel.isGrounded then
			dirty += if wheel.surfaceRolling > 0.005 then 1 / 500 else 1 / 90000
		end
	end
	damage.dirt = math.min(0.9, damage.dirt + dirty / 4 * velocity.Magnitude * M * dt)
	damage.velocity = velocity
	for _, name in { "PopLeft", "PopRight" } do
		if damage.fallen[name] then
			self.visuals.broken[name] = true
		end
	end
	damage:update()
	local ill = math.max(self.harm, 1 - self.vehicle.drive.health)
	self.smoke.Rate = if self.isWrecked then 26 elseif ill > 0.5 then (ill - 0.45) * 24 else 0
end

-- A car that has just been moved must not feel that as a crash.
function Crash.jump(self: any)
	self.impact:reset()
	table.clear(self.hits)
	table.clear(self.scrapes)
end

-- A fresh car.
function Crash.repair(self: any)
	self:jump()
	self.harm, self.isWrecked = 0, false
	self.visuals.broken = {}
	self.visuals.left, self.visuals.right = false, false
	for _, wheel in self.vehicle.wheels do
		wheel.bent = 0
	end
	self.visuals.body.damage:restore()
	self.onMend()
end

return Crash

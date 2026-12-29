--!strict
-- A friend's car. Their own device drives it and tells where it is about twenty times a second. Here it is drawn where
-- it must be by now, and, if the room allows contact, it is solid enough to lean on.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local CarBuilder = require(Shared.CarBuilder)
local Cars = require(Shared.Garage.Cars)
local Catalog = require(Shared.Garage.Catalog)
local Panels = require(Shared.Vehicle.Panels)
local Passes = require(Shared.Scoring.Passes)
local Settings = require(Shared.Vehicle.Settings)
local Setup = require(Shared.Garage.Setup)
local Vehicle = require(Shared.Vehicle.Vehicle)
local Wire = require(Shared.Net.Wire)
local Mix = require(Shared.Sounds.Mix)
local Tune = require(Shared.Vehicle.Tune)
local CarVisuals = require("./CarVisuals")
local EngineVoice = require("./EngineVoice")
local Sounds = require("./Sounds")
local Style = require("./Style")

local M = 0.28
local SEE = 700 -- m
local SOLID = 45 -- m, nearer than this it can be touched
local JUMP = 14 -- m off, and it is put where it belongs at once
local STUCK = 6 -- the same while it is solid
local OLD = 2.5 -- s without news before the car is taken away
local LEAD = 0.45 -- s, the most one looks ahead of the last news
local DOORS = { "DoorLeft", "DoorRight", "Hood", "Boot" }

local Remote = {}
Remote.__index = Remote

-- member: as the server describes them. folder: where cars go.
function Remote.new(member: any, folder: Instance, isLeft: boolean)
	local self: any = setmetatable({
		serial = member.serial, name = member.name, look = nil :: any, key = "",
		folder = folder, isLeft = isLeft,
		model = nil :: Model?, chassis = nil :: BasePart?, visuals = nil :: any, vehicle = nil :: any, panels = nil :: any, spec = nil :: any,
		state = nil :: Wire.State?, heardAt = -math.huge, -- of the clock on the wall
		x = 0, y = 0, z = 0, turn = CFrame.identity, -- where it is shown; metres that never shift
		isShown = false, isSolid = false, ghostFor = 0,
		body = { x = 0, y = 0, z = 0, h = 0, v = 0, vx = 0, vz = 0, a = 0, half = 2.2, width = 1.8, signal = 0, isPlayer = true, serial = member.serial, state = "Drive" },
		behind = nil :: any, -- their trailer, as traffic sees it
		pose = { position = vector.zero, right = vector.zero, up = vector.zero, forward = vector.zero, velocity = vector.zero, angularVelocity = vector.zero } :: any,
		tag = nil :: any, loops = nil :: any, motor = nil :: any, building = 0, isGone = false, isRidden = false, isSliding = false,
	}, Remote)
	self:dress(member)
	return self
end

-- Their car as it is now: another one, other parts or other paint. Builds in the background.
function Remote.dress(self: any, member: any)
	local look = member.look
	local paint = look.paint or {}
	local words = { look.car, look.plate or "", tostring(look.isVip) }
	for _, list in { look.parts or {}, paint, look.setup or {} } do
		local names = {}
		for name, value in list do
			table.insert(names, name .. "=" .. (if type(value) == "table" then table.concat(value, ",") else tostring(value)))
		end
		table.sort(names)
		table.insert(words, table.concat(names, ";"))
	end
	local key = table.concat(words, "|")
	if key == self.key then
		return
	end
	self.key, self.look = key, look
	self.building += 1
	local mine = self.building
	task.spawn(function()
		local spec = Cars.find(look.car)
		-- Read as from a save, so that whatever this version does not know is left out.
		local owned: { [string]: boolean } = {}
		for _, id in look.parts or {} do
			owned[id] = true
		end
		owned.mixer = true
		owned[paint.finish or ""], owned[paint.wrap or ""] = true, true
		local ok, garage: any = pcall(Catalog.read, { parts = look.parts, paint = look.paint, owned = owned, setup = look.setup }, { vip = look.isVip, glow = true, plate = true, met = true }, spec.id)
		if not ok then
			garage = Catalog.new(spec.id)
		end
		garage.isFriend = true
		local model = CarBuilder.build(spec)
		model.Name = "Friend"
		model:SetAttribute("DriverSide", if self.isLeft then 1 else -1)
		local chassis = model.PrimaryPart :: BasePart
		chassis.Anchored = true
		for _, part in model:GetChildren() do
			if part:IsA("BasePart") then
				part.CanCollide = false
			end
		end
		local vehicle = Vehicle.new(nil :: any, Setup.apply(spec.settings(garage.parts), garage.setup), Settings.fullAssists())
		local panels = Panels.new(spec.id)
		local done, visuals: any = pcall(CarVisuals.new, model, spec, vehicle, panels, garage)
		if not done then
			warn(`Slipstream Streets: the car of {self.name} could not be built. {visuals}`)
			model:Destroy()
			return
		end
		if self.isGone or self.building ~= mine then
			visuals.body:destroy()
			model:Destroy()
			return
		end
		self:strip()
		for _, wheel in vehicle.wheels do
			local w: any = wheel
			w.isGrounded, w.surfaceRolling = true, 0
			w.slide = function()
				return if self.isSliding then 0.6 else 0
			end
		end
		visuals.plate = { text = look.plate or "", isGold = look.isVip == true }
		visuals:letter()
		visuals:light(garage.paint.under)
		self.model, self.chassis, self.visuals, self.vehicle, self.panels, self.spec = model, chassis, visuals, vehicle, panels, spec
		-- For the dials of somebody who rides along.
		vehicle.body = { read = function()
			local s = self.state
			return { velocity = if s then vector.create(s.vx, s.vy, s.vz) else vector.zero, up = vector.create(0, 1, 0) }
		end } :: any
		self.body.half, self.body.width = spec.shell.z, spec.wide * 2 + 0.04
		self:label(chassis)
		self.loops = {}
		self.motor = EngineVoice.new("World", chassis, 12, 420, true)
		self.motor:take(spec.id, Tune.of(garage.parts).pops / 3)
		self.loops.horn = Sounds.loop(self.motor.car.horn, "World", chassis, 30, 700)
		self.loops.screech = Sounds.loop("screech", "World", chassis, 12, 330)
	end)
end

function Remote.label(self: any, chassis: BasePart)
	local tag = Style.make("BillboardGui", nil, {
		Name = "Name", Size = UDim2.fromOffset(220, 30), StudsOffsetWorldSpace = Vector3.new(0, 7.5, 0), MaxDistance = 1500, LightInfluence = 0, AlwaysOnTop = true, Adornee = chassis, ResetOnSpawn = false,
	})
	Style.edge(Style.words(tag, self.name, 19, Style.marker, Style.chalk, 0, 0, 220, { TextXAlignment = Enum.TextXAlignment.Center }))
	tag.Parent = chassis
	self.tag = tag
end

-- Takes the car apart, before another takes its place.
function Remote.strip(self: any)
	if self.motor then
		self.motor:destroy()
		self.motor = nil
	end
	if self.visuals then
		self.visuals.body:destroy()
	end
	if self.model then
		self.model:Destroy()
	end
	self.model, self.chassis, self.visuals, self.tag, self.loops = nil, nil, nil, nil, nil
	self.isShown, self.isSolid, self.behind = false, false, nil
end

function Remote.destroy(self: any)
	self.isGone = true
	self:strip()
end

function Remote.hear(self: any, state: Wire.State)
	local old = self.state
	if old and state.time <= old.time then
		return -- overtaken on the way
	end
	self.state, self.heardAt = state, os.clock()
end

-- Whether they are about, and out on the road.
function Remote.isHere(self: any): boolean
	return self.state ~= nil and not self.state.parked and os.clock() - self.heardAt < OLD
end

-- Where the car must be by now.
local function guess(self: any, now: number): (number, number, number, CFrame)
	local s = self.state
	local late = math.clamp(now - s.time, 0, LEAD)
	local q = s.turn
	local turn = CFrame.Angles(0, s.yaw * late, 0) * CFrame.new(0, 0, 0, q.x, q.y, q.z, q.w)
	return s.x + s.vx * late, s.y + s.vy * late * 0.5, s.z + s.vz * late, turn
end

local function solid(self: any, isSolid: boolean)
	if self.isSolid == isSolid then
		return
	end
	self.isSolid = isSolid
	for _, part in self.model:GetChildren() do
		if part:IsA("BasePart") and part ~= self.chassis then
			part.CanCollide = isSolid
		end
	end
	self.chassis.Anchored = not isSolid
end

-- Every frame, before the pictures. me: this player's car as traffic sees it, or nil when they have none out.
function Remote.update(self: any, dt: number, now: number, world: any, me: any, isContact: boolean)
	local chassis: BasePart? = self.chassis
	if not chassis then
		-- Still being built, but traffic has to know of it already.
		if self:isHere() then
			local x, y, z, turn = guess(self, now)
			self.x, self.y, self.z, self.turn = x, y, z, turn
			self:reckon()
		end
		return
	end
	local isHere = self:isHere()
	local x, y, z, turn = 0, 0, 0, CFrame.identity
	if isHere then
		x, y, z, turn = guess(self, now)
		isHere = me == nil or math.abs(x - me.x) + math.abs(z - me.z) < SEE
		if not isHere then
			self.x, self.y, self.z, self.turn = x, y, z, turn
			self:reckon()
		end
	end
	if isHere ~= self.isShown then
		self.isShown = isHere
		self.x, self.y, self.z, self.turn = x, y, z, turn
		self.ghostFor = 1.2
		if isHere then
			self.model.Parent = self.folder
		else
			solid(self, false)
			self.model.Parent = nil
			for _, loop in self.loops do
				loop:set(0)
			end
			self.motor:quiet()
		end
	end
	if not isHere then
		return
	end
	local s = self.state
	local origin = self.visuals.origin
	local ox, oz = world.originX, world.originZ
	if self.isSolid then
		-- Physics has moved it.
		local at = chassis.CFrame * origin
		self.x, self.y, self.z, self.turn = at.X * M + ox, at.Y * M, -at.Z * M + oz, at.Rotation
	else
		self.x += s.vx * dt
		self.z += s.vz * dt
		local pull = 1 - math.exp(-9 * dt)
		self.x += (x - self.x) * pull
		self.y += (y - self.y) * (1 - math.exp(-14 * dt))
		self.z += (z - self.z) * pull
		self.turn = (CFrame.Angles(0, s.yaw * dt, 0) * self.turn):Lerp(turn, 1 - math.exp(-11 * dt))
	end
	self.ghostFor = math.max(0, self.ghostFor - dt)
	if math.abs(x - self.x) + math.abs(z - self.z) + math.abs(y - self.y) > (if self.isSolid then STUCK else JUMP) then
		-- Put back on the road, stuck behind something here, or the line was cut for a while.
		self.x, self.y, self.z, self.turn = x, y, z, turn
		self.ghostFor = 1.5
		self.visuals:clearMarks()
		solid(self, false)
	end
	self:reckon()
	local wanted = isContact and me ~= nil and self.ghostFor <= 0 and math.abs(self.x - me.x) + math.abs(self.z - me.z) < SOLID and os.clock() - self.heardAt < 0.7
	if wanted and not self.isSolid then
		-- Not while one stands inside the other.
		wanted = Passes.gap(me, self.body) > 0.25
	end
	solid(self, wanted)
	if not self.isSolid then
		chassis.AssemblyLinearVelocity = Vector3.new(s.vx, s.vy, -s.vz) / M -- for the camera of a passenger
		chassis.CFrame = CFrame.new((self.x - ox) / M, self.y / M, -(self.z - oz) / M) * self.turn * origin:Inverse()
	end

	-- What the driver is doing, for the wheels, lamps and dials.
	local vehicle, visuals = self.vehicle, self.visuals
	vehicle.input.throttle, vehicle.input.brake = s.throttle, s.brake
	vehicle.speedForward = self.body.v
	vehicle.nitro = if s.nitro then 1 else 0
	vehicle.drive.rpm, vehicle.drive.gear = s.rpm, s.gear
	self.isSliding = s.sliding
	for i, wheel in vehicle.wheels do
		wheel.springLength = s.springs[i]
		wheel.steerAngle = if wheel.axle.position > 0 then s.steer else 0
		wheel.shownAngularVelocity = self.body.v / wheel.radius
	end
	for i, name in DOORS do
		local panel = self.panels.list[name]
		local angle = s.doors[i] * 1.2
		panel.angle += (angle - panel.angle) * (1 - math.exp(-9 * dt))
		panel.isLatched = angle < 0.02
	end
	visuals.headlights, visuals.left, visuals.right = s.lights, s.left, s.right
	local trailer = visuals.trailer
	if trailer.towing then
		-- It follows by itself; only what is behind their car is worked out here.
		local at, state = chassis.CFrame, self.pose
		local p, r, u, f = at.Position * M, at.RightVector, at.UpVector, at.LookVector
		state.position = vector.create(p.X, p.Y, -p.Z)
		state.right, state.up, state.forward = vector.create(r.X, r.Y, -r.Z), vector.create(u.X, u.Y, -u.Z), vector.create(f.X, f.Y, -f.Z)
		state.velocity, state.angularVelocity = vector.create(s.vx, s.vy, s.vz), vector.create(0, -s.yaw, 0)
		local steps = math.clamp(math.ceil(dt * 90), 1, 6)
		for i = 1, steps do
			local late = state.velocity * (dt * (i - steps) / steps)
			state.position += late
			trailer:pull(state, nil, s.brake, function(gx: number, gz: number): (number, number, number)
				return world:ground(gx, gz)
			end, 9.81, dt / steps)
			state.position -= late
		end
		self.behind = trailer:reckon(world)
	else
		self.behind = nil
	end
	visuals:update(dt)
	visuals.body.damage.velocity = Vector3.new(s.vx, s.vy, -s.vz) / M
	visuals.body.damage:update()

	local me_ = me or self.body
	local dx, dz = self.x - me_.x, self.z - me_.z
	local away = math.max(math.sqrt(dx * dx + dz * dz), 1)
	local shift = Mix.doppler(((me_.vx - s.vx) * dx + (me_.vz - s.vz) * dz) / away)
	local rpm = math.max(s.rpm, 600)
	local loud = (0.25 + 0.45 * s.throttle) * (if s.out or self.isRidden then 0 else 1)
	self.motor:set(rpm, s.throttle, loud, shift)
	self.loops.horn:set(if s.horn and not self.isRidden then 0.7 else 0, shift * self.motor.car.hornSpeed)
	self.loops.screech:set(if s.sliding then 0.4 else 0, shift)
end

-- The car as traffic, the slipstream and the others' bumpers see it.
function Remote.reckon(self: any)
	local s, body = self.state, self.body
	local look = self.turn.LookVector
	body.h = math.atan2(look.X, -look.Z)
	local ahead = if self.spec then self.spec.middle.z else 0
	body.x, body.y, body.z = self.x + math.sin(body.h) * ahead, self.y, self.z + math.cos(body.h) * ahead
	body.vx, body.vz = s.vx, s.vz
	body.v = s.vx * math.sin(body.h) + s.vz * math.cos(body.h)
	body.signal = if s.left == s.right then 0 elseif s.left then -1 else 1
end

-- Before every step of the physics, while it is solid: drives the hull towards where it belongs. It gives way when it
-- is hit, and the friend feels the same knock on their own device.
function Remote.push(self: any, now: number, world: any, gravity: number)
	if not self.isSolid then
		return
	end
	local chassis: BasePart = self.chassis
	local s = self.state
	local x, y, z, turn = guess(self, now)
	local to = CFrame.new((x - world.originX) / M, y / M, -(z - world.originZ) / M) * turn * self.visuals.origin:Inverse()
	local at = chassis.CFrame
	local off = to.Position - at.Position
	if off.Magnitude > 20 then
		off = off.Unit * 20
	end
	local wanted = Vector3.new(s.vx, 0, -s.vz) / M + off * 7
	chassis.AssemblyLinearVelocity = chassis.AssemblyLinearVelocity:Lerp(wanted, 0.35)
	local axis, angle = (to.Rotation * at.Rotation:Inverse()):ToAxisAngle()
	if angle > math.pi then
		angle -= 2 * math.pi
	end
	local spin = if math.abs(angle) > 1e-4 then axis * angle * 8 else Vector3.zero
	chassis.AssemblyAngularVelocity = chassis.AssemblyAngularVelocity:Lerp(spin + Vector3.new(0, s.yaw, 0), 0.35);
	(chassis:FindFirstChild("DriveForce") :: VectorForce).Force = Vector3.new(0, chassis.Mass * gravity, 0)
end

-- After the world has moved back to the middle.
function Remote.shift(self: any, move: Vector3)
	if self.chassis and self.isShown then
		self.chassis.CFrame += move
		self.visuals:clearMarks()
		self.visuals.trailer:shift(move)
	end
end

-- They were hit over there: the same dent here. point and push in the frame of the model.
function Remote.dent(self: any, point: vector, push: vector, speed: number, width: number, effects: any)
	local visuals = self.visuals
	if not visuals or not self.isShown then
		return
	end
	visuals.body.damage:hit(point, push, math.min(speed, 30), math.clamp(width, 0.1, 0.8), nil)
	if effects and speed > 2 then
		local at = self.chassis.CFrame * visuals.origin
		local paint = visuals.body.damage.options.color
		effects:crash(at * (Vector3.new(point.x, point.y, point.z) / M), at:VectorToWorldSpace(-Vector3.new(push.x, push.y, push.z)), Vector3.new(self.state.vx, 0, -self.state.vz) / M, math.clamp(speed / 16, 0.05, 1), { paint, paint, Color3.fromRGB(24, 24, 26) })
		Sounds.play(if speed < 6 then "crash1" elseif speed < 11 then "crash2" else "crash3", "World", math.clamp(speed / 14, 0.2, 1), 1, self.chassis, 40)
	end
end

function Remote.mend(self: any)
	if self.visuals then
		self.visuals.body.damage:restore()
		self.visuals.broken = {}
	end
end

return Remote

--!strict
-- Everything about the car that is seen but not felt: body, wheels, lights, smoke and tire marks.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Units = require(ReplicatedStorage.Shared.Units)
local MathUtil = require(ReplicatedStorage.Shared.Vehicle.MathUtil)
local CarBody = require("./CarBody")
local Suspension = require("./Suspension")
local Underbody = require("./Underbody")
local CargoView = require("./CargoView")
local Cargo = require(ReplicatedStorage.Shared.Vehicle.Cargo)
local Settings = require(ReplicatedStorage.Shared.Vehicle.Settings)
local Mods = require(ReplicatedStorage.Shared.Garage.Mods)
local Setup = require(ReplicatedStorage.Shared.Garage.Setup)
local Vehicle = require(ReplicatedStorage.Shared.Vehicle.Vehicle)
local TrailerView = require("./TrailerView")
local Puffs = require("./Puffs")
local Underglow = require("./Underglow")

local M = Units.METRES_PER_STUD
local STEER_SPEED = 320 -- deg/s, display only
local BLINK_TIME = 0.38
local POP_ANGLE = math.rad(38) -- as modelled in tools/car_model.py
local POP_SPEED = 2.2 -- lamps up in just under half a second
local SHOW_STEER = 22 -- deg
-- The dials: how far they lean back, and from where to where the needles swing. The marks are part of the model.
local DIAL_TILT, DIAL_SWEEP = -0.20, math.rad(250)
local DIAL_RPM, DIAL_SPEED = 8000, 280 -- at the last mark; the speed in km/h

local SMOKE, DUST = Color3.fromRGB(215, 215, 218), Color3.fromRGB(150, 128, 98)
local THICK = if UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled then 0.5 else 1

local CarVisuals = {}
CarVisuals.__index = CarVisuals

-- spec: which car, from Shared/Garage/Cars. Yields until it is built.
function CarVisuals.new(car: Model, spec: any, vehicle: any, panels: any, garage: any, onProgress: ((number) -> ())?)
	local chassis = car.PrimaryPart :: BasePart
	local wheels, wheelNames = {}, {}
	local com = vehicle.settings.centerOfMass
	for _, axle in vehicle.axles do
		for _, wheel in { axle.left, axle.right } do
			local name = axle.settings.name .. (if wheel.side < 0 then "Left" else "Right")
			table.insert(wheelNames, name)
			local smokePoint = Instance.new("Attachment")
			smokePoint.Parent = chassis
			local smoke = Instance.new("ParticleEmitter")
			smoke.Rate = 0
			smoke.Lifetime = NumberRange.new(0.7, 1.8)
			smoke.Speed = NumberRange.new(1, 3)
			smoke.SpreadAngle = Vector2.new(40, 40)
			smoke.Size = NumberSequence.new(1.2, 8.5)
			smoke.Rotation = NumberRange.new(0, 360)
			smoke.RotSpeed = NumberRange.new(-40, 40)
			smoke.VelocityInheritance = 0.15
			smoke.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.82), NumberSequenceKeypoint.new(0.12, 0.62), NumberSequenceKeypoint.new(1, 1) })
			smoke.Color = ColorSequence.new(Color3.fromRGB(215, 215, 218))
			smoke.LightInfluence = 1
			Puffs.smoke(smoke)
			smoke.Parent = smokePoint

			local inner, outer = Instance.new("Attachment"), Instance.new("Attachment")
			inner.Parent, outer.Parent = chassis, chassis
			local mark = Instance.new("Trail")
			mark.Attachment0, mark.Attachment1 = inner, outer
			mark.Color = ColorSequence.new(Color3.fromRGB(14, 14, 15))
			mark.Transparency = NumberSequence.new(0.45, 1)
			mark.Lifetime = 8
			mark.MinLength = 0.4
			mark.LightInfluence = 1
			mark.Enabled = false
			mark.Parent = chassis

			local m = wheel.localMount
			table.insert(wheels, {
				wheel = wheel,
				name = name,
				turn = if wheel.side < 0 then CFrame.Angles(0, math.pi, 0) else CFrame.identity,
				mount = CFrame.new((m.x - com.x) / M, (m.y - com.y) / M, -(m.z - com.z) / M),
				spin = 0,
				steer = 0,
				spring = wheel.springLength,
				smokePoint = smokePoint,
				smoke = smoke,
				inner = inner,
				outer = outer,
				mark = mark,
			})
		end
	end

	local body = CarBody.new(car, wheelNames, garage, spec, onProgress)
	-- Phones do without what is hardly seen on them.
	local function lamp(part: Instance, face: Enum.NormalId, color: Color3, range: number, angle: number): SpotLight
		local l = Instance.new("SpotLight")
		l.Face = face
		l.Color = color
		l.Range = range
		l.Angle = angle
		l.Enabled = false
		l.Parent = part
		return l
	end
	local beams, glows = {}, {}
	for _, part in body.byMaterial.Headlight or {} do
		if not part.Name:find("^Pop") and part.Name ~= "Body_Headlight" then
			continue
		end
		local beam = lamp(part, Enum.NormalId.Front, Color3.fromRGB(255, 240, 212), 120, 62)
		beam.Brightness = 7
		beam.Shadows = true
		table.insert(beams, beam)
	end
	for _, part in body.byMaterial.TailLight or {} do
		if part.Name ~= "Body_TailLight" then
			continue
		end
		table.insert(glows, lamp(part, Enum.NormalId.Back, Color3.fromRGB(255, 30, 25), 18, 130))
	end
	local cabin = Instance.new("PointLight")
	cabin.Range = 7
	local cabinPoint = Instance.new("Attachment")
	-- On the dash itself, so that it goes wherever the body is shown.
	for _, piece in body.groups.Body do
		if piece.part.Name == "Body_Carpet" then
			cabinPoint.CFrame = piece.offset:Inverse() * CFrame.new(0, spec.cabinAt.y / M, spec.cabinAt.z / M)
			cabinPoint.Parent = piece.part
		end
	end
	-- Flames from the pipes while the nitrous flows. Where those are depends on the exhaust, see plumb.
	local flames, cores, flash = {}, {}, Instance.new("PointLight")
	for _ = 1, 2 do
		local pipe = Instance.new("Attachment")
		pipe.Parent = chassis
		local flame = Instance.new("ParticleEmitter")
		flame.Enabled = false
		flame.Rate = 90
		flame.Lifetime = NumberRange.new(0.05, 0.11)
		flame.Speed = NumberRange.new(16, 24)
		flame.SpreadAngle = Vector2.new(5, 5)
		flame.LockedToPart = true
		flame.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.42), NumberSequenceKeypoint.new(0.4, 0.62), NumberSequenceKeypoint.new(1, 0) })
		flame.Transparency = NumberSequence.new(0.25, 1)
		flame.Color = ColorSequence.new(Color3.fromRGB(120, 170, 255), Color3.fromRGB(255, 150, 70))
		flame.LightEmission = 1
		Puffs.flame(flame)
		flame.Parent = pipe
		table.insert(flames, flame)
		table.insert(cores, Puffs.core(pipe))
		flash.Parent = pipe
	end
	flash.Color, flash.Range, flash.Brightness, flash.Enabled = Color3.fromRGB(130, 160, 255), 18, 2.5, false
	cabin.Parent = cabinPoint

	local self: any = setmetatable({
		spec = spec,
		cargo = nil :: any, -- a CargoView, on a pickup
		setup = garage.setup, -- from Garage/Setup
		underbody = nil :: any,
		trailer = nil :: any, -- a TrailerView
		chassis = chassis,
		vehicle = vehicle,
		wheels = wheels,
		body = body,
		panels = panels,
		beams = beams,
		glows = glows,
		cabin = cabin,
		flames = flames,
		cores = cores, -- the bright middle of each
		flash = flash,
		under = Underglow.new(body),
		plate = { text = "", isGold = false }, -- what is really on the car
		-- In the garage: where the car stands, instead of on the road, and what is held open for a look.
		stage = nil :: CFrame?,
		opened = {} :: { [string]: number },
		pop = 0,
		dials = { NeedleRpm = 0, NeedleSpeed = 0 } :: { [string]: number }, -- 0 to 1
		isInside = false, -- the camera sits in the car
		wet = 0, -- the road, 0 to 1
		driverX = spec.driver * ((car:GetAttribute("DriverSide") :: number?) or 1) / M,
		origin = CFrame.new(-com.x / M, -com.y / M, com.z / M),
		headlights = false,
		left = false,
		right = false,
		blink = 0,
		bang = 0, -- s left of a flame from the exhaust
		broken = {} :: { [string]: boolean }, -- lamps that a crash has smashed
	}, CarVisuals)
	self:rig(vehicle)
	self:plumb(garage.parts)
	self:tint(garage.parts)
	self.parts = table.clone(garage.parts)
	if spec.bed then
		self.cargo = CargoView.new(body.folder, Cargo.new((spec.bed :: any)(garage.parts)))
		self:reload()
	end
	self.trailer = TrailerView.new(self, not garage.isFriend)
	self.trailer:fit(garage.parts.trailer or "")
	return self
end

-- Fills the bed again, with whatever belongs in it. Yields the first time.
function CarVisuals.reload(self: any)
	if self.cargo then
		self.cargo.cargo.bed = self.spec.bed(self.parts)
		self.cargo:fill(self.parts.load or "")
	end
end

-- Puts other parts on, with all that moves or changes along with them. Yields.
function CarVisuals.fit(self: any, parts: { [string]: string })
	local old = self.parts
	self.parts = table.clone(parts)
	if old.ride ~= parts.ride or old.drive ~= parts.drive then
		self:stand(self.setup)
	end
	self:plumb(parts)
	self:tint(parts)
	if self.cargo and (old.load ~= parts.load or old.bed ~= parts.bed or old.exhaust ~= parts.exhaust) then
		task.spawn(self.reload, self)
	end
	if old.trailer ~= parts.trailer then
		task.spawn(self.trailer.fit, self.trailer, parts.trailer or "")
	end
	self.body:fit(parts)
end

-- As high as its parts and its setup have it stand. For the workshop; on the road Main sees to it.
function CarVisuals.stand(self: any, setup: any)
	self.setup = setup
	self:rig(Vehicle.new(self.vehicle.body, Setup.apply(self.spec.settings(self.parts), setup), Settings.fullAssists()))
end

-- What the shelves "lamps", "flame", "smoke" and "underfx" do.
function CarVisuals.tint(self: any, parts: { [string]: string })
	local function color(c: any): Color3?
		return if type(c) == "table" then Color3.fromRGB(c[1], c[2], c[3]) else nil
	end
	local lamp = color(Mods.lamps[parts.lamps or ""])
	self.lampColor = lamp or Color3.fromRGB(255, 250, 235)
	for _, beam in self.beams do
		beam.Color = if lamp then Color3.new(1, 1, 1):Lerp(lamp, 0.75) else Color3.fromRGB(255, 240, 212)
	end
	local fire: any = Mods.flames[parts.flame or ""]
	self.isFireRainbow = fire == Mods.RAINBOW
	local hot, cool = Color3.fromRGB(120, 170, 255), Color3.fromRGB(255, 150, 70)
	if type(fire) == "table" then
		hot, cool = color(fire[1]) :: Color3, color(fire[2]) :: Color3
	end
	self.fireColor = if type(fire) == "table" then hot else nil
	for i, flame in self.flames do
		flame.Color = ColorSequence.new(hot, cool)
		self.cores[i].Color = Puffs.heart(hot)
	end
	local smoke: any = Mods.smokes[parts.smoke or ""]
	self.isSmokeRainbow = smoke == Mods.RAINBOW
	self.smokeColor = color(smoke) or SMOKE
	for _, w in self.wheels do
		w.isSoft = nil -- gets its colour again
	end
	self.under:show(if (parts.underfx or "") ~= "" then parts.underfx else nil)
end

-- Runs whatever is set to rainbow through its colours.
local function rainbow(self: any, dt: number)
	if not self.isFireRainbow and not self.isSmokeRainbow then
		return
	end
	self.hue = ((self.hue or 0) + dt * 0.35) % 1
	self.hueWait = (self.hueWait or 0) - dt
	if self.hueWait > 0 then
		return
	end
	self.hueWait = 0.08
	if self.isFireRainbow then
		self.fireColor = Color3.fromHSV(self.hue, 0.7, 1)
		for i, flame in self.flames do
			local one: Color3, other: Color3 = Color3.fromHSV((self.hue + i * 0.2) % 1, 0.7, 1), Color3.fromHSV((self.hue + i * 0.2 + 0.2) % 1, 0.8, 1)
			flame.Color = ColorSequence.new(one, other)
			self.cores[i].Color = Puffs.heart(one)
		end
	end
	if self.isSmokeRainbow then
		self.smokeColor = Color3.fromHSV(self.hue, 0.45, 1)
		for _, w in self.wheels do
			if not w.isSoft then
				w.smoke.Color = ColorSequence.new(self.smokeColor :: Color3)
			end
		end
	end
end

-- Moves the flames to wherever these parts have the ends of the exhaust.
function CarVisuals.plumb(self: any, parts: { [string]: string })
	local com = self.vehicle.settings.centerOfMass
	local pipes = self.spec.pipes(parts)
	for i, flame in self.flames do
		local pipe = pipes[i]
		flame:SetAttribute("Spare", pipe == nil)
		if pipe then
			local at, way = pipe.at, pipe.way
			local place = Vector3.new(at.x - com.x, at.y - com.y, at.z + com.z) / M
			flame.Parent.CFrame = CFrame.lookAt(place, place + Vector3.new(way.x, way.y, way.z)) * CFrame.Angles(math.rad(-90), 0, 0)
		end
	end
end

-- Hangs the wheels on another set of springs and shafts, after a part has changed how the car stands or drives.
function CarVisuals.rig(self: any, vehicle: any)
	self.vehicle = vehicle
	local com = vehicle.settings.centerOfMass
	for i, wheel in vehicle.wheels do
		local w: any, m = self.wheels[i], wheel.localMount
		w.wheel, w.spring, w.spin, w.steer = wheel, wheel.springLength, 0, 0
		w.mount = CFrame.new((m.x - com.x) / M, (m.y - com.y) / M, -(m.z - com.z) / M)
		if w.links then
			w.links:destroy()
		end
		-- Phones do without what is hardly seen on them.
		if THICK == 1 then
			local isLive = self.spec.under.live and wheel.axle.position < 0
			w.links = Suspension.new(self.body.folder, wheel.side, wheel.axle.driveShare > 0, isLive, wheel.axle.rest)
		end
	end
	local old: any = self.underbody
	if old then
		old:destroy()
		self.underbody = nil
	end
	if THICK == 1 then
		self.underbody = Underbody.new(self.body.folder, self.spec, vehicle, self.wheels)
	end
end

-- For good: the body, and everything of it that hangs from the chassis.
function CarVisuals.destroy(self: any)
	self:hide(true)
	for _, w in self.wheels do
		for _, name in { "smokePoint", "inner", "outer", "mark" } do
			w[name]:Destroy()
		end
	end
	for _, flame in self.flames do
		flame.Parent:Destroy()
	end
	self.body:destroy()
end

-- Off the road and out of sight, or back. The car stays built.
function CarVisuals.hide(self: any, isHidden: boolean)
	self.body.folder.Parent = if isHidden then nil else self.chassis.Parent
	if isHidden then
		for _, flame in self.flames do
			flame.Enabled = false
		end
		for _, core in self.cores do
			core.Enabled = false
		end
		self.flash.Enabled = false
		for _, w in self.wheels do
			w.smoke.Rate, w.mark.Enabled = 0, false
		end
	end
end

local function light(self: any, name: string, color: Color3, on: boolean)
	for _, part in self.body.byMaterial[name] or {} do
		if part.Color ~= color then
			part.Color = color
			part.Material = if on then Enum.Material.Neon else Enum.Material.SmoothPlastic
		end
	end
end

local function updateLights(self: any, dt: number)
	local vehicle = self.vehicle
	-- Below walking pace the car holds itself, which should not show as braking.
	local braking = vehicle.input.brake > 0.05 and (math.abs(vehicle.speedForward) > 0.5 or vehicle.input.brake > 0.5)
	local isLit = self.headlights or self.demo == "lamps" or self.demo == "lashes"
	self.pop = MathUtil.moveTowards(self.pop, if isLit then 1 else 0, POP_SPEED * dt)
	local shining = isLit and self.pop > 0.7
	light(self, "Headlight", if shining then self.lampColor else Color3.fromRGB(200, 205, 210), shining)
	for _, beam in self.beams do
		beam.Enabled = shining
	end
	for name in self.broken do
		for _, piece in self.body.groups[name] or {} do
			if piece.part.Material == Enum.Material.Neon then
				piece.part.Color = Color3.fromRGB(70, 72, 74)
				piece.part.Material = Enum.Material.SmoothPlastic
			end
			local beam = piece.part:FindFirstChildOfClass("SpotLight")
			if beam then
				beam.Enabled = false
			end
		end
	end
	light(self, "Marker", if shining then Color3.fromRGB(255, 160, 50) else Color3.fromRGB(168, 96, 18), shining)
	light(
		self,
		"TailLight",
		if braking then Color3.fromRGB(255, 25, 20) elseif self.headlights then Color3.fromRGB(150, 10, 12) else Color3.fromRGB(95, 8, 12),
		braking or self.headlights
	)
	for _, glow in self.glows do
		glow.Enabled = braking or self.headlights
		glow.Brightness = if braking then 4 else 1
	end
	local doors = self.panels.list
	-- A glow round the dash, and a white lamp with a door open.
	local isOpen = not doors.DoorLeft.isLatched or not doors.DoorRight.isLatched
	self.cabin.Color = if isOpen then Color3.fromRGB(255, 226, 180) else Color3.fromRGB(255, 255, 255):Lerp(self.body.colors.Glow, 0.85)
	self.cabin.Brightness = if isOpen then 0.9 else 0.45
	self.body:clear(self.isInside)
	-- The banner on the windscreen is film that can be seen through from behind.
	for _, name in { "Banner", "Film" } do
		for _, part in self.body.byMaterial[name] or {} do
			part.LocalTransparencyModifier = if self.isInside then 1 else 0
		end
	end
	local reversing = vehicle.drive.gear < 0
	light(self, "ReverseLight", if reversing then Color3.fromRGB(255, 255, 250) else Color3.fromRGB(180, 180, 180), reversing)

	self.blink = if self.left or self.right then (self.blink + dt) % (BLINK_TIME * 2) else 0
	local lit = self.blink < BLINK_TIME
	local sides: { [string]: boolean } = { IndicatorLeft = self.left and lit, IndicatorRight = self.right and lit }
	for name, active in sides do
		light(self, name, if active then Color3.fromRGB(255, 150, 20) else Color3.fromRGB(150, 80, 10), active)
	end
end

-- The light under the car. Black is none.
function CarVisuals.light(self: any, color: { number })
	self.under:set(if math.max(color[1], color[2], color[3]) > 24 then Color3.fromRGB(color[1], color[2], color[3]) else nil)
end

-- The plates. nil for what is really on the car.
function CarVisuals.letter(self: any, text: string?, isGold: boolean?)
	self.body:letter(text or self.plate.text, if isGold == nil then self.plate.isGold else isGold)
end

-- A bang in the exhaust.
function CarVisuals.backfire(self: any)
	self.bang = 0.06
	for _, flame in self.flames do
		if not flame:GetAttribute("Spare") then
			flame:Emit(math.random(3, 7))
		end
	end
end

-- After the world has moved, old tire marks and smoke would stretch across it.
function CarVisuals.clearMarks(self: any)
	for _, w in self.wheels do
		w.mark:Clear()
		w.smoke:Clear()
	end
end

function CarVisuals.update(self: any, dt: number)
	local stage = self.stage
	local chassis: CFrame = self.chassis.CFrame
	if stage then
		-- On its wheels, as high as its springs hold it.
		local first = self.wheels[1]
		chassis = stage * CFrame.new(0, (first.wheel.radius + first.spring) / M - first.mount.Y, 0)
		self.showing = chassis * self.origin
	end
	local body = self.body
	local steering = 0
	local push = if stage then (if self.demo == "flame" then 1 else 0) else self.vehicle.nitro
	rainbow(self, dt)
	self.under:step(dt, if stage then 0 else math.abs(self.vehicle.speedForward))
	for _, flame in self.flames do
		flame.Enabled = push > 0.2 and not flame:GetAttribute("Spare")
	end
	self.bang = math.max(0, self.bang - dt)
	local isLit = push > 0.2 or self.bang > 0
	for i, core in self.cores do
		core.Enabled = isLit and not self.flames[i]:GetAttribute("Spare")
	end
	self.flash.Enabled = isLit
	if isLit then
		-- It flickers, on the road as well.
		self.flicker = (self.flicker or 0) + dt * 22
		self.flash.Brightness = 2.6 + 1.2 * math.noise(self.flicker, 3)
	end
	self.flash.Color = if self.fireColor then self.fireColor elseif self.bang > 0 then Color3.fromRGB(255, 170, 90) else Color3.fromRGB(130, 160, 255)
	local hubs: { CFrame } = {}
	for i, w in self.wheels do
		local wheel = w.wheel
		-- Roblox pitches forward about -x, so rolling forwards is a negative angle.
		w.spin = (w.spin - wheel.shownAngularVelocity * dt) % (2 * math.pi)
		-- Parked for show, the front wheels are turned a little.
		w.steer = MathUtil.moveTowards(w.steer, if stage then (if wheel.axle.position < 0 then 0 else SHOW_STEER) else wheel.steerAngle, STEER_SPEED * dt)
		w.spring += ((if stage then wheel.axle.rest - 0.015 else math.max(wheel.springLength, 0)) - w.spring) * (1 - math.exp(-40 * dt))
		local hub = w.mount * CFrame.new(0, -w.spring / M, 0) * CFrame.Angles(0, -math.rad(w.steer), 0)
		-- The top of the wheel leans in further the more its strut is pressed.
		local axle = wheel.axle
		local pressed = (axle.longest - wheel.springLength) / (axle.longest - axle.shortest)
		local camber = math.rad(axle.camber + 2.4 * (0.45 - pressed))
		hub *= CFrame.Angles(0, 0, wheel.side * -camber)
		body:place("Wheel" .. w.name, chassis * hub * CFrame.Angles(w.spin, 0, 0) * w.turn)
		body:place("Caliper" .. w.name, chassis * hub * w.turn)
		hubs[i] = hub
		if w.links then
			w.links:place(chassis, w.mount, hub, body.parts, body.frames)
		end
		if math.abs(w.steer) > math.abs(steering) then
			steering = w.steer
		end

		local slide = if stage then 0 else wheel:slide()
		local ground = hub * CFrame.new(0, -wheel.radius / M + 0.06, 0)
		w.smokePoint.CFrame = ground
		-- White from rubber on asphalt, brown from anything softer.
		local isSoft = not stage and wheel.isGrounded and wheel.surfaceRolling > 0.005
		if isSoft ~= w.isSoft then
			w.isSoft = isSoft
			local dust: Color3 = if isSoft then DUST else self.smokeColor
			w.smoke.Color = ColorSequence.new(dust)
		end
		local thick = THICK * Puffs.share
		local thrown = if stage or isSoft or not wheel.isGrounded then 0 else self.wet * math.clamp(math.abs(self.vehicle.speedForward) - 9, 0, 40) * 0.9
		w.smoke.Rate = if thrown > 0 then thrown * thick + slide * 30 * thick elseif isSoft then math.clamp(math.abs(self.vehicle.speedForward) * 1.1 - 3, 0, 30) * thick else slide * 62 * thick
		if stage and self.demo == "smoke" and wheel.axle.position < 0 then
			w.smoke.Rate = 26 * thick
		end
		w.inner.CFrame = ground * CFrame.new(-0.36, 0, 0)
		w.outer.CFrame = ground * CFrame.new(0.36, 0, 0)
		w.mark.Enabled = slide > 0.05 and not isSoft
	end
	if self.underbody then
		self.underbody:place(chassis, hubs, if stage then 0 else dt, body.parts, body.frames)
	end
	updateLights(self, dt)

	local origin = chassis * self.origin
	body:follow()
	body:place("Body", origin)
	for name, panel in self.panels.list do
		-- Axes flip under the mirror between the car's frame and Roblox's.
		local axis = panel.spec.axis
		body:hinge(name, origin, CFrame.fromAxisAngle(Vector3.new(-axis.x, -axis.y, axis.z), if stage then self.opened[name] or 0 else panel.angle))
	end
	local ease = self.pop * self.pop * (3 - 2 * self.pop)
	for _, name in { "PopLeft", "PopRight" } do
		body:hinge(name, origin, CFrame.Angles(POP_ANGLE * ease, 0, 0))
	end
	body:place("Driver", origin * CFrame.new(self.driverX, 0, 0))
	-- The rim leans away from the driver at the top and turns about 14 times as far as the road wheels.
	body:place(
		"SteeringWheel",
		origin * CFrame.new(self.driverX, self.spec.wheelAt.y / M, self.spec.wheelAt.z / M) * CFrame.Angles(-0.38, 0, 0) * CFrame.Angles(0, 0, -math.rad(steering * 14))
	)
	local vehicle = self.vehicle
	local shown: { [string]: number } = { NeedleRpm = vehicle.drive.rpm / DIAL_RPM, NeedleSpeed = math.abs(vehicle.speedForward) * 3.6 / DIAL_SPEED }
	for name, value in shown do
		local dial = self.dials[name]
		dial += (math.clamp(value, 0, 1.02) - dial) * (1 - math.exp(-18 * dt))
		self.dials[name] = dial
		body:place(name, origin * CFrame.new(self.driverX, 0, 0) * body.pivots[name] * CFrame.Angles(DIAL_TILT, 0, 0) * CFrame.Angles(0, 0, (0.5 - dial) * DIAL_SWEEP))
	end
	if self.cargo then
		self.cargo:place(origin, body.parts, body.frames)
	end
	self.trailer:place(origin, stage ~= nil, dt, body.parts, body.frames)
	body:flush()
end

return CarVisuals

--!strict
-- The cars of the opening film. The player's own car, two that are built for it, and everybody else, who are borrowed from
-- the traffic. They go where Shared/Film/Cast says, with their wheels on the ground, and are handed back as they were.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local CarBuilder = require(Shared.CarBuilder)
local Cars = require(Shared.Garage.Cars)
local Catalog = require(Shared.Garage.Catalog)
local Kinds = require(Shared.Traffic.Kinds)
local Panels = require(Shared.Vehicle.Panels)
local Settings = require(Shared.Vehicle.Settings)
local Setup = require(Shared.Garage.Setup)
local Vehicle = require(Shared.Vehicle.Vehicle)
local CarVisuals = require("../CarVisuals")
local TrafficView = require("../TrafficView")
local Set = require("./Set")

local Actors = {}
Actors.__index = Actors

local M = 0.28
local FLOOR = Set.FLOOR

-- Two cars that nobody could mix up with each other. The third is for whoever drives one of them.
type Look = { car: string, plate: string, parts: { [string]: string }, wrap: string, body: { number }, rims: { number }, under: { number }, details: { number } }
local LOOKS: { Look } = {
	{ car = "sedan", plate = "GHOST", wrap = "wrap.SedanStripes", body = { 92, 72, 176 }, rims = { 236, 236, 240 }, under = { 150, 70, 255 }, details = { 150, 70, 255 },
		parts = { wheels = "wheels.split", spoiler = "spoiler.gt", skirts = "skirts.race", splitter = "splitter.race", fenders = "fenders.flares", exhaust = "exhaust.big", ride = "ride.low", lamps = "lamps.purple", diffuser = "diffuser.race", canards = "canards.two" } },
	{ car = "rally", plate = "FOXFIRE", wrap = "wrap.RallyStripes", body = { 214, 92, 26 }, rims = { 226, 178, 84 }, under = { 255, 96, 24 }, details = { 255, 150, 40 },
		parts = { wheels = "wheels.turbine", spoiler = "spoiler.double", skirts = "skirts.street", splitter = "splitter.lip", exhaust = "exhaust.big", lamps = "lamps.amber", pod = "pod.four" } },
	{ car = "roadster", plate = "TIDE", wrap = "wrap.RoadsterBlades", body = { 24, 120, 150 }, rims = { 40, 42, 46 }, under = { 40, 190, 255 }, details = { 40, 190, 255 },
		parts = { wheels = "wheels.mesh", spoiler = "spoiler.swoop", skirts = "skirts.street", splitter = "splitter.lip", fenders = "fenders.flares", lamps = "lamps.ice", ride = "ride.low" } },
}

type Rig = { chassis: BasePart, visuals: any, vehicle: any, panels: any, spec: any, model: Model? }

local function build(look: Look, folder: Instance): Rig
	local spec = Cars.find(look.car)
	local book = Catalog.book(look.car)
	local owned: { [string]: boolean } = { mixer = true, [look.wrap] = true }
	for slot, id in look.parts do
		if book.slots[slot] then
			owned[id] = true
		end
	end
	local garage: any = Catalog.new(look.car)
	garage.passes.glow, garage.passes.vip = true, true
	garage.owned = owned
	for slot, id in look.parts do
		if book.slots[slot] then
			Catalog.fit(garage, slot, id)
		end
	end
	local paint = table.clone(garage.paint)
	paint.wrap, paint.body, paint.base, paint.rims, paint.under, paint.details = look.wrap, look.body, look.body, look.rims, look.under, look.details
	garage.paint = Catalog.paint(garage, paint)
	garage.isFriend = true
	local model = CarBuilder.build(spec)
	model.Name = "Actor"
	model:SetAttribute("DriverSide", 1)
	local chassis = model.PrimaryPart :: BasePart
	chassis.Anchored = true
	chassis.CFrame = CFrame.new(0, FLOOR / M - 300, 0) -- out of sight until it is its turn
	for _, part in model:GetChildren() do
		if part:IsA("BasePart") then
			part.CanCollide = false
		end
	end
	local vehicle = Vehicle.new(nil :: any, Setup.apply(spec.settings(garage.parts), garage.setup), Settings.fullAssists())
	local panels = Panels.new(spec.id)
	local ok, visuals: any = pcall(CarVisuals.new, model, spec, vehicle, panels, garage)
	if not ok then
		model:Destroy()
		error(visuals, 0)
	end
	visuals.plate = { text = look.plate, isGold = false }
	visuals:letter()
	visuals:light(garage.paint.under)
	model.Parent = folder
	return { chassis = chassis, visuals = visuals, vehicle = vehicle, panels = panels, spec = spec, model = model }
end

-- What is changed on a car that has to be given back.
local KEPT = { "springLength", "steerAngle", "shownAngularVelocity", "isGrounded", "surfaceRolling" }
local function borrow(rig: Rig): () -> ()
	local vehicle, visuals, chassis = rig.vehicle, rig.visuals, rig.chassis
	local wheels = {}
	for i, wheel in vehicle.wheels do
		wheels[i] = {}
		for _, name in KEPT do
			wheels[i][name] = (wheel :: any)[name]
		end
	end
	local before = {
		at = chassis.CFrame, isAnchored = chassis.Anchored, throttle = vehicle.input.throttle, brake = vehicle.input.brake, speed = vehicle.speedForward, gear = vehicle.drive.gear, rpm = vehicle.drive.rpm, nitro = vehicle.nitro,
		headlights = visuals.headlights, wet = visuals.wet, isInside = visuals.isInside, stage = visuals.stage, left = visuals.left, right = visuals.right, towing = visuals.trailer.towing,
	}
	return function()
		for i, wheel in vehicle.wheels do
			for _, name in KEPT do
				(wheel :: any)[name] = wheels[i][name]
			end
			(wheel :: any).slide = nil
		end
		chassis.CFrame, chassis.Anchored = before.at, before.isAnchored
		vehicle.input.throttle, vehicle.input.brake, vehicle.speedForward = before.throttle, before.brake, before.speed
		vehicle.drive.gear, vehicle.drive.rpm, vehicle.nitro = before.gear, before.rpm, before.nitro
		visuals.headlights, visuals.wet, visuals.isInside, visuals.stage, visuals.left, visuals.right = before.headlights, before.wet, before.isInside, before.stage, before.left, before.right
		visuals.trailer.towing = before.towing
		visuals.cabin.Enabled = true
		visuals:clearMarks()
	end
end

-- Takes over what a wheel slides, for its smoke and its marks.
local function prepare(rig: Rig)
	rig.chassis.Anchored = true
	rig.visuals.stage, rig.visuals.isInside, rig.visuals.left, rig.visuals.right = nil, false, false, false
	rig.visuals.trailer.towing = nil
	for _, wheel in rig.vehicle.wheels do
		local w: any = wheel
		w.isGrounded, w.surfaceRolling, w.slides = true, 0, 0
		w.slide = function()
			return w.slides
		end
	end
end

-- Puts a car where a state of Cast has it.
local function pose(rig: Rig, state: any, dt: number, wet: number)
	local visuals, vehicle = rig.visuals, rig.vehicle
	local ground = Set.frame(state.x, 0, state.z, state.h)
	local first = visuals.wheels[1]
	local rest = first.wheel.radius + first.wheel.axle.rest - 0.015
	local chassis = ground * CFrame.new(0, (rest - state.dip) / M - first.mount.Y, 0) * CFrame.Angles(state.pitch, 0, -state.roll)
	rig.chassis.CFrame = chassis
	local floor = FLOOR / M
	for _, w in visuals.wheels do
		local wheel = w.wheel
		local axle = wheel.axle
		local isRear = axle.position < 0
		-- As long as it takes to reach the road.
		local long = ((chassis * w.mount).Position.Y - floor) * M - wheel.radius
		wheel.springLength = math.clamp(long, axle.shortest - 0.03, axle.longest + 0.04)
		wheel.steerAngle = if isRear then 0 else math.deg(state.steer)
		wheel.shownAngularVelocity = state.v / wheel.radius * (if isRear then 1 + state.power * 0.9 else 1) + (if isRear then state.power * 14 else 0)
		wheel.slides = if isRear then state.power * 0.85 else 0
	end
	vehicle.speedForward = state.v
	vehicle.input.brake = if state.isBraking then 0.7 else 0
	vehicle.input.throttle = if state.a > 1 then 1 else 0
	vehicle.drive.gear = math.clamp(math.floor(state.v / 13) + 1, 1, 5)
	vehicle.drive.rpm = if state.isOn then 1000 + (state.v % 13) / 13 * 5200 + state.power * 2200 else 0
	vehicle.nitro = 0
	visuals.headlights = state.isLit
	visuals.wet = wet
	visuals.cabin.Enabled = state.isOn
	visuals:update(dt)
end

-- rig: of the player's car. set: from Set. cast: from Shared/Film/Cast. Yields until everybody is there.
function Actors.new(rig: Rig, set: any, cast: any, amount: any, onProgress: (number) -> ())
	local folder = Instance.new("Folder")
	folder.Name = "FilmCars"
	folder.Parent = workspace
	local self: any = setmetatable({ hero = rig, cast = cast, set = set, folder = folder, rivals = {} :: { Rig }, traffic = nil :: any, cars = {} :: { any }, list = {} :: { any }, giveBack = nil :: any }, Actors)
	if amount.rivals then
		local n = 0
		for _, look in LOOKS do
			if n < 2 and look.car ~= rig.spec.id then
				local ok, made = pcall(build, look, folder)
				if ok then
					table.insert(self.rivals, made)
					prepare(made)
				else
					warn(`Slipstream Streets: a car of the opening film could not be built. {made}`)
				end
				n += 1
				onProgress(n * 0.4)
			end
		end
	end
	local view: any = TrafficView.new(set.world, 1, 0)
	view.traffic.density = 0
	self.traffic = view
	local start = os.clock()
	while not view.isReady and os.clock() - start < 15 do
		task.wait()
	end
	local kinds: { [string]: any } = {}
	for _, kind in Kinds.list do
		kinds[kind.name] = kind
	end
	for i, one in cast.others do
		self.cars[i] = { id = i, tint = one.tint, kind = kinds[one.kind], x = 0, y = FLOOR, z = 0, h = 0, v = 0, a = 0, steer = 0, pitch = 0, signal = 0, isBraking = one.isBraking == true, hazard = false, flash = 0, half = kinds[one.kind].length / 2, isStanding = one.v == 0 }
	end
	if not amount.rivals then
		-- Two from the traffic drive along instead.
		for i, kind in { "Sedan", "Hatch" } do
			self.cars[#cast.others + i] = { id = 90 + i, tint = if i == 1 then 8 else 12, kind = kinds[kind], x = 0, y = FLOOR, z = 0, h = 0, v = 0, a = 0, steer = 0, pitch = 0, signal = 0, isBraking = false, hazard = false, flash = 0, half = kinds[kind].length / 2 }
		end
	end
	onProgress(1)
	return self
end

-- From here on the player's car belongs to the film.
function Actors.begin(self: any)
	self.giveBack = borrow(self.hero)
	prepare(self.hero)
end

-- u: the time of the cars. dt: how much of it has passed. wet: how wet it is where the player's car is.
function Actors.update(self: any, u: number, dt: number, wet: number)
	local cast = self.cast
	local hero = cast:hero(u)
	self.now = hero
	pose(self.hero, hero, dt, wet)
	self.others = {}
	for i = 1, 2 do
		local state = cast:rival(i, u)
		local rig: Rig? = self.rivals[i]
		if rig then
			if state.isShown then
				pose(rig, state, dt, 1)
			elseif rig.chassis.CFrame.Position.Y > (FLOOR - 50) / M then
				rig.chassis.CFrame = CFrame.new(0, FLOOR / M - 300, 0)
				rig.visuals.headlights = false
				rig.visuals:update(dt)
				rig.visuals:clearMarks()
			end
		else
			local car = self.cars[#cast.others + i]
			if car then
				car.x, car.z, car.h, car.v, car.a, car.steer, car.isOut = state.x, state.z, state.h, state.v, state.a, state.steer, state.isShown
			end
		end
		self.others[i] = state
	end
	-- Everybody else.
	local list = self.list
	table.clear(list)
	local seen: { [any]: boolean } = {}
	cast:each(u, function(i: number, one: any, x: number, z: number, h: number, v: number)
		local car = self.cars[i]
		car.x, car.z, car.h, car.v = x, z, h, v
		car.isBraking = one.isBraking == true
		table.insert(list, car)
		seen[car] = true
	end)
	for i = #cast.others + 1, #self.cars do
		if self.cars[i].isOut then
			table.insert(list, self.cars[i])
			seen[self.cars[i]] = true
		end
	end
	local view = self.traffic
	view.traffic.cars = list
	for car in table.clone(view.looks) do
		if not seen[car] then
			view:release(car)
		end
	end
	-- The nearest ones light the road.
	table.sort(list, function(a: any, b: any)
		return (a.x - hero.x) ^ 2 + (a.z - hero.z) ^ 2 < (b.x - hero.x) ^ 2 + (b.z - hero.z) ^ 2
	end)
	table.clear(view.lit)
	for i = 1, math.min(5, #list) do
		view.lit[list[i]] = true
	end
	view.blink = (view.blink + dt) % 1000
	view:draw(dt, true)
end

-- The car goes back to whoever had it; the rest goes.
function Actors.destroy(self: any)
	if self.giveBack then
		local back: () -> () = self.giveBack
		back()
		self.giveBack = nil
	end
	for _, rig in self.rivals do
		pcall(rig.visuals.destroy, rig.visuals)
		if rig.model then
			rig.model:Destroy()
		end
	end
	if self.traffic then
		self.traffic.traffic.cars = {}
		for car in table.clone(self.traffic.looks) do
			self.traffic:release(car)
		end
		self.traffic:destroy()
	end
	self.folder:Destroy()
end

return Actors

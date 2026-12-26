--!strict
-- What a car has in tow, as it is seen: its body, wheels, lamps and plate, and a box that keeps loose traffic out of it.
-- How it moves: Shared/Vehicle/Towing. What there is: Shared/Garage/Trailers.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Meshes = Shared:WaitForChild("TrailerMesh")
local Manifest = require(Meshes:WaitForChild("Manifest")) :: any
local Settings = require(Shared.Vehicle.Settings)
local Towing = require(Shared.Vehicle.Towing)
local Trailers = require(Shared.Garage.Trailers)
local CarBody = require("./CarBody")

local M = 0.28
local rgb = Color3.fromRGB
local Mat = Enum.Material
local LOOKS: { [string]: any } = {
	Wood = { color = rgb(176, 134, 86), material = Mat.WoodPlanks }, WoodDark = { color = rgb(134, 98, 60), material = Mat.Wood },
	BoatWhite = { color = rgb(232, 230, 222), material = Mat.SmoothPlastic, reflectance = 0.12 }, Rust = { color = rgb(128, 84, 60), material = Mat.CorrodedMetal },
}
-- Lamps and the like go by the car's own.
local WIRED = { TailLight = true, IndicatorLeft = true, IndicatorRight = true, Marker = true, Accent = true }
local GROUPS: { [string]: string } = {
	["trailer.utility"] = "utility", ["trailer.boat"] = "boat", ["trailer.box"] = "box", ["trailer.carrier"] = "carrier",
	["semi.flat"] = "flat", ["semi.box"] = "semibox", ["semi.tank"] = "tank",
}
local SMALL, BIG = 0.30, 0.50 -- m, the wheels as they were modelled
local PLATE = { way = 1, width = 0.44, height = 0.115 }

local TrailerView = {}
TrailerView.__index = TrailerView

type Piece = { part: BasePart, offset: CFrame, wheel: { x: number, z: number }? }

-- visuals: the car that tows. isOwn: this player's, so that what it meets on the road matters.
function TrailerView.new(visuals: any, isOwn: boolean)
	return setmetatable({
		visuals = visuals,
		isOwn = isOwn,
		hitch = visuals.spec.hitch :: vector?, -- where on the car
		id = "", -- which one is there
		wanted = "",
		spec = nil :: any,
		towing = nil :: any,
		pieces = {} :: { Piece },
		colors = nil :: any, -- the paint it was last given
		sign = nil :: any,
		glow = nil :: SpotLight?,
		hull = nil :: Part?,
		puller = nil :: any,
		spin = 0,
		isOut = true, -- in the picture; in the garage only while one looks at trailers
		body = { x = 0, y = 0, z = 0, h = 0, v = 0, vx = 0, vz = 0, a = 0, half = 2, width = 2, signal = 0, isPlayer = true, isTrailer = true, state = "Drive" },
	}, TrailerView)
end

-- Takes it off the hook for good.
function TrailerView.clear(self: any)
	local body = self.visuals.body
	for _, piece in self.pieces do
		local list = body.byMaterial[piece.part.Name]
		local at = if list then table.find(list, piece.part) else nil
		if at then
			table.remove(list, at)
		end
		piece.part:Destroy()
	end
	if self.sign then
		table.remove(body.signs, table.find(body.signs, self.sign) :: number)
	end
	if self.glow then
		table.remove(self.visuals.glows, table.find(self.visuals.glows, self.glow) :: number)
	end
	if self.hull then
		self.hull:Destroy()
	end
	table.clear(self.pieces)
	self.id, self.spec, self.towing, self.sign, self.glow, self.hull, self.colors = "", nil, nil, nil, nil, nil, nil
end

-- Hitches another one up. Yields while it is built.
function TrailerView.fit(self: any, id: string)
	if not self.hitch or not Trailers.find(id) then
		id = ""
	end
	self.wanted = id
	if id == self.id then
		return
	end
	local spec: any = Trailers.find(id)
	local visuals = self.visuals
	local made: { Piece } = {}
	local letters: BasePart? = nil
	if spec then
		local group, round, size = GROUPS[id], if spec.isSemi then "WheelBig" else "WheelSmall", spec.wheel / (if spec.isSemi then BIG else SMALL)
		for _, entry in Manifest.meshes do
			if entry.group ~= group and entry.group ~= round then
				continue
			end
			local ok, part, at, center = pcall(CarBody.shape, Meshes, entry)
			if self.wanted ~= id or not ok then
				if ok then
					part:Destroy()
				end
				break
			end
			local look = LOOKS[entry.material] or visuals.body:lookOf(entry.material)
			part.Name, part.Color, part.Material, part.Reflectance, part.Transparency = entry.material, look.color, look.material, look.reflectance or 0, look.transparency or 0
			part.CastShadow = entry.material ~= "Glass"
			if entry.group == group then
				table.insert(made, { part = part, offset = at })
				if entry.material == "Plate" then
					table.insert(made, { part = nil :: any, offset = CFrame.new(center + Vector3.new(0, 0, 0.0075 / M)) })
				end
				continue
			end
			part.Size *= size
			local isUsed = false
			for _, z in spec.hubs do
				for _, side in { 1, -1 } do
					local one = if isUsed then part:Clone() else part
					isUsed = true
					table.insert(made, { part = one, offset = CFrame.new(center * size), wheel = { x = side * spec.track / 2, z = z } })
				end
			end
		end
	end
	if self.wanted ~= id then
		for _, piece in made do
			if piece.part then
				piece.part:Destroy()
			end
		end
		return -- something else has been chosen since
	end
	self:clear()
	self.id = id
	if not spec then
		return
	end
	local body = visuals.body
	for i, piece in made do
		if not piece.part then
			letters, self.sign = body:addSign(PLATE)
			piece.part = letters :: BasePart
			made[i] = piece
		end
		local name = piece.part.Name
		if WIRED[name] then
			body.byMaterial[name] = body.byMaterial[name] or {}
			table.insert(body.byMaterial[name], piece.part)
			if name == "TailLight" and not self.glow then
				local glow = Instance.new("SpotLight")
				glow.Face, glow.Color, glow.Range, glow.Angle, glow.Enabled = Enum.NormalId.Back, rgb(255, 30, 25), 18, 130, false
				glow.Parent = piece.part
				self.glow = glow
				table.insert(visuals.glows, glow)
			end
		end
		piece.part.Parent = body.folder
	end
	self.pieces, self.spec, self.towing = made, spec, Towing.new(spec)
	if self.isOwn then
		local hull = Instance.new("Part")
		hull.Name = "Trailer"
		hull.Anchored, hull.Transparency = true, 1
		hull.CanCollide, hull.CanQuery, hull.CanTouch, hull.CastShadow = false, false, false, false
		hull.CollisionGroup = "Cars"
		hull.Size = Vector3.new(spec.width, spec.height - 0.35, spec.tail - 0.5) / M
		for _, part in visuals.chassis.Parent:GetChildren() do
			if part:IsA("BasePart") and part ~= visuals.chassis then
				local apart = Instance.new("NoCollisionConstraint")
				apart.Part0, apart.Part1 = hull, part
				apart.Parent = hull
			end
		end
		hull.Parent = body.folder
		self.hull = hull
	end
end

-- With every step of the physics. state: of the car. vehicle: nil for a friend's car, which feels nothing of it.
-- Returns the push on the car.
function TrailerView.pull(self: any, state: any, vehicle: any, brake: number, ground: any, gravity: number, dt: number): (vector, vector)
	local towing = self.towing
	if not towing then
		return vector.zero, vector.zero
	end
	local puller = self.puller
	if not puller or puller.of ~= vehicle or puller.id ~= self.id then
		puller = {
			of = vehicle, id = self.id, hitch = self.hitch, com = self.visuals.vehicle.settings.centerOfMass,
			mass = if vehicle then Settings.sprungMass(vehicle.settings) else nil, turning = if vehicle then vehicle.inertia.y else nil,
		}
		self.puller = puller
		if vehicle then
			vehicle.isTowing = true
		end
	end
	towing:step(state, puller, brake, ground, gravity, dt)
	return towing.force, towing.torque
end

-- The world has moved, studs.
function TrailerView.shift(self: any, move: Vector3)
	if self.towing then
		self.towing:shift(move.X * M, -move.Z * M)
	end
end

-- Straight behind the car again.
function TrailerView.reset(self: any)
	if self.towing then
		self.towing:release()
	end
end

-- The body as traffic sees it, in metres that never shift, or nil with nothing in tow.
function TrailerView.reckon(self: any, world: any): any
	if not self.towing or not self.towing.isHitched then
		return nil
	end
	local body = self.body
	self.towing:body(body)
	body.x += world.originX
	body.z += world.originZ
	return body
end

local function flip(p: vector): Vector3
	return Vector3.new(p.x, p.y, -p.z)
end

-- origin: of the car, on the ground under it. isStaged: parked for show.
function TrailerView.place(self: any, origin: CFrame, isStaged: boolean, dt: number, parts: { BasePart }, frames: { CFrame })
	local towing, spec = self.towing, self.spec
	if not towing then
		return
	end
	local body = self.visuals.body
	if self.colors ~= body.colors then
		self.colors = body.colors
		local paint = body:lookOf("Paint")
		for _, piece in self.pieces do
			if piece.part.Name == "Paint" then
				piece.part.Color, piece.part.Material, piece.part.Reflectance = paint.color, paint.material, paint.reflectance
			end
		end
	end
	local frame: CFrame
	local hitch = flip(self.hitch) / M
	if isStaged then
		frame = origin * CFrame.new(0, 0, hitch.Z)
	elseif towing.isHitched then
		-- By the coupling as it is in this picture, so that nothing trembles.
		local _, right, up, ahead = towing:pose()
		local at = (origin * CFrame.new(hitch)).Position - flip(up) * (spec.coupling / M)
		frame = CFrame.fromMatrix(at, flip(right), flip(up), -flip(ahead))
	else
		frame = origin * CFrame.new(0, 0, hitch.Z)
	end
	if isStaged and not self.isOut then
		frame += Vector3.new(0, -400, 0) -- round the back
	end
	if not isStaged then
		self.spin = (self.spin - towing.along / spec.wheel * dt) % (2 * math.pi)
	end
	local turn = CFrame.Angles(self.spin, 0, 0)
	for _, piece in self.pieces do
		local wheel = piece.wheel
		table.insert(parts, piece.part)
		if wheel then
			table.insert(frames, frame * CFrame.new(wheel.x / M, spec.wheel / M, -wheel.z / M) * turn * (if wheel.x < 0 then CFrame.Angles(0, math.pi, 0) else CFrame.identity) * piece.offset)
		else
			table.insert(frames, frame * piece.offset)
		end
	end
	local hull = self.hull
	if hull then
		local isSolid = not isStaged and towing.isHitched
		if hull.CanCollide ~= isSolid then
			hull.CanCollide = isSolid
		end
		hull.CFrame = frame * CFrame.new(0, (0.35 + spec.height) / 2 / M, (spec.tail + 0.5) / 2 / M)
		-- Whatever leans on it is taken along.
		hull.AssemblyLinearVelocity = Vector3.new(towing.vx, 0, -towing.vz) / M
	end
end

return TrailerView

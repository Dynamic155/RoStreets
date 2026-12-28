--!strict
-- What is far away and overhead: a city against the sky, blue mountains, balloons, a blimp, planes, birds, fireworks after
-- dark, and a helicopter during a chase. All of plain parts. The far things keep their distance; the near ones do not.
local UserInputService = game:GetService("UserInputService")
local Quality = require("./Quality")
local Sky = require("./Sky")
local Style = require("./Style")

local Backdrop = {}

local M = 0.28
local isPhone = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
local TOWERS = if isPhone then 26 else 58
local BIRDS = if isPhone then 6 else 11
local rgb = Color3.fromRGB

type Piece = { part: BasePart, offset: CFrame }
local folder: Folder? = nil
local far: { Piece } = {} -- keeps its distance
local farParts: { BasePart }, farFrames: { CFrame } = {}, {}
local windows: { BasePart } = {}
local beacons: { BasePart } = {}
local at = Vector3.new(math.huge, 0, 0) -- where the far things were last put
local balloons: { any }, blimp: any, plane: any, flock: any, chopper: any = {}, nil, nil, nil, nil
local bursts: { { emitter: ParticleEmitter, spot: BasePart } } = {}
local cityWay = 0 -- which way the city lies
local wasNight: boolean? = nil
local clock, birdsIn, planeIn, showIn, burstsLeft, burstIn = 0, 14, 25, 12, 0, 0
local rng = Random.new()

local function block(size: Vector3, color: Color3, material: Enum.Material?, shape: Enum.PartType?): Part
	local part = Instance.new("Part")
	part.Name = "Far"
	part.Anchored = true
	part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = false, false, false, false
	part.Shape = shape or Enum.PartType.Block
	part.Size = size / M
	part.Color = color
	part.Material = material or Enum.Material.SmoothPlastic
	part.Parent = folder
	return part
end

local function round(size: Vector3, color: Color3): Part
	local part = block(size, color)
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Parent = part
	return part
end

-- A thing of several parts that moves in one piece. The offsets are in metres.
local function group(list: { { any } }): { Piece }
	local pieces = {}
	for i, item in list do
		pieces[i] = { part = item[1], offset = CFrame.new(item[2] / M) * (item[3] or CFrame.identity) }
	end
	return pieces
end
local function place(pieces: { Piece }, frame: CFrame)
	for _, piece in pieces do
		piece.part.CFrame = frame * piece.offset
	end
end
local function show(pieces: { Piece }, isShown: boolean)
	for _, piece in pieces do
		piece.part.Parent = if isShown then folder else nil
	end
end

local function skyline()
	cityWay = rng:NextNumber(0, 2 * math.pi)
	for i = 1, TOWERS do
		-- Tallest in the middle, with a few that stand out.
		local across = (i - 0.5) / TOWERS * 2 - 1 + rng:NextNumber(-0.03, 0.03)
		local rise = math.exp(-across * across * 3.2)
		local high = 26 + 120 * rise * rng:NextNumber(0.35, 1) + (if rng:NextNumber() < 0.08 then 45 * rise else 0)
		local wide, deep = rng:NextNumber(15, 30), rng:NextNumber(15, 28)
		local way, away = cityWay + across * math.rad(44), rng:NextNumber(590, 690)
		local shade = rng:NextNumber(0, 1)
		local tower = block(Vector3.new(wide, high, deep), rgb(92, 102, 118):Lerp(rgb(150, 150, 152), shade), if shade < 0.4 then Enum.Material.Glass else Enum.Material.Concrete)
		tower.Reflectance = if shade < 0.4 then 0.12 else 0
		-- Its front to us.
		local base = CFrame.Angles(0, -way, 0) * CFrame.new(0, 0, -away / M)
		table.insert(far, { part = tower, offset = base * CFrame.new(0, (high / 2 - 6) / M, 0) })
		for k = 1, rng:NextInteger(2, if isPhone then 2 else 4) do
			local tall = high * rng:NextNumber(0.3, 0.8)
			local strip = block(Vector3.new(rng:NextNumber(0.7, 1.6), tall, 0.3), ({ rgb(255, 214, 150), rgb(255, 232, 190), rgb(190, 220, 255) })[rng:NextInteger(1, 3)])
			table.insert(windows, strip)
			table.insert(far, { part = strip, offset = base * CFrame.new((k - 2.5) * wide * 0.21 / M, (tall / 2 - 4 + rng:NextNumber(0, high - tall)) / M, (deep / 2 + 0.3) / M) })
		end
		if high > 118 then
			local mast = block(Vector3.new(0.8, 22, 0.8), rgb(96, 98, 104))
			table.insert(far, { part = mast, offset = base * CFrame.new(0, (high + 5) / M, 0) })
			local light = block(Vector3.one * 3, rgb(255, 46, 36), Enum.Material.Neon, Enum.PartType.Ball)
			table.insert(beacons, light)
			table.insert(far, { part = light, offset = base * CFrame.new(0, (high + 17) / M, 0) })
		end
	end
end

-- A block stood on one of its corners and sunk into the ground is a mountain.
local function mountains()
	local lean = CFrame.Angles(0, 0, math.rad(35.264)) * CFrame.Angles(math.rad(45), 0, 0)
	for i = 1, if isPhone then 9 else 15 do
		local side = rng:NextNumber(230, 420)
		local peak = rng:NextNumber(90, 210)
		local way, away = cityWay + math.pi + (i / 15 - 0.5) * math.rad(260), rng:NextNumber(980, 1150)
		local turn = CFrame.Angles(0, -way, 0) * CFrame.new(0, 0, -away / M) * CFrame.Angles(0, rng:NextNumber(0, 6), 0)
		local corner = side * math.sqrt(3) / 2 -- from the middle to a corner
		table.insert(far, { part = block(Vector3.one * side, rgb(86, 104, 128):Lerp(rgb(112, 124, 138), rng:NextNumber()), Enum.Material.Slate), offset = turn * CFrame.new(0, (peak - corner) / M, 0) * lean })
		if peak > 130 then
			local cap = side * 0.16
			table.insert(far, { part = block(Vector3.one * cap, rgb(228, 234, 240), Enum.Material.Snow), offset = turn * CFrame.new(0, (peak + 1.5 - cap * math.sqrt(3) / 2) / M, 0) * lean })
		end
	end
end

local function balloon(i: number): any
	local colors = ({ { rgb(214, 52, 44), rgb(250, 206, 70) }, { rgb(40, 120, 190), rgb(240, 240, 236) }, { rgb(240, 130, 40), rgb(110, 60, 150) }, { rgb(50, 150, 110), rgb(248, 220, 120) } })[(i - 1) % 4 + 1]
	local list: { { any } } = { { round(Vector3.new(15, 17, 15), colors[1]), Vector3.new(0, 14, 0) } }
	for k = 0, 2 do
		table.insert(list, { round(Vector3.new(5.4, 17.25, 15.25), colors[2]), Vector3.new(0, 14, 0), CFrame.Angles(0, k * math.pi / 3, 0) })
	end
	table.insert(list, { block(Vector3.new(4.4, 1.4, 4.4), colors[1]), Vector3.new(0, 5.7, 0) })
	table.insert(list, { block(Vector3.new(1.9, 1.4, 1.9), rgb(128, 90, 56), Enum.Material.WoodPlanks), Vector3.new(0, 0.7, 0) })
	for _, x in { -0.9, 0.9 } do
		table.insert(list, { block(Vector3.new(0.1, 3.9, 0.1), rgb(60, 54, 48)), Vector3.new(x, 3.2, 0) })
	end
	return { pieces = group(list), x = 0, z = 0, high = 0, turn = 0, isOut = true, fire = list[5][1] }
end

local function airship(): any
	local hull = round(Vector3.new(11, 11, 42), rgb(232, 232, 228))
	local list: { { any } } = {
		{ hull, Vector3.zero }, { round(Vector3.new(11.2, 3.2, 41), rgb(190, 42, 30)), Vector3.new(0, 0, 0) }, { block(Vector3.new(2.4, 2.2, 8), rgb(52, 54, 60)), Vector3.new(0, -6.2, -3) },
		{ block(Vector3.new(0.5, 13, 6), rgb(190, 42, 30)), Vector3.new(0, 0, 18) }, { block(Vector3.new(13, 0.5, 6), rgb(190, 42, 30)), Vector3.new(0, 0, 18) },
	}
	for _, side in { -1, 1 } do
		local board = block(Vector3.new(0.2, 5, 22), rgb(24, 26, 34))
		table.insert(list, { board, Vector3.new(side * 5.6, 0.6, -1) })
		local gui = Instance.new("SurfaceGui")
		gui.Face = if side > 0 then Enum.NormalId.Right else Enum.NormalId.Left
		gui.SizingMode, gui.PixelsPerStud = Enum.SurfaceGuiSizingMode.PixelsPerStud, 6
		gui.LightInfluence, gui.MaxDistance, gui.Brightness = 0, 4000, 1.4
		gui.Parent = board
		Style.make("TextLabel", gui, { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Text = "SLIPSTREAM FM 99.5", TextScaled = true, FontFace = Style.black, TextColor3 = rgb(255, 214, 120) })
	end
	return { pieces = group(list), way = 0, from = Vector3.zero, along = 0 }
end

local function airliner(): any
	local body = block(Vector3.new(4, 4, 38), rgb(236, 238, 242))
	local list: { { any } } = { { body, Vector3.zero }, { block(Vector3.new(34, 0.6, 5), rgb(206, 210, 216)), Vector3.new(0, -0.8, 2) }, { block(Vector3.new(13, 0.5, 3), rgb(206, 210, 216)), Vector3.new(0, 0.8, 17) }, { block(Vector3.new(0.6, 8, 5), rgb(190, 42, 30)), Vector3.new(0, 5, 16.5) } }
	local light = block(Vector3.one * 2.4, rgb(255, 60, 50), Enum.Material.Neon, Enum.PartType.Ball)
	table.insert(list, { light, Vector3.new(0, -2.6, 0) })
	for _, x in { -6, 6 } do
		local ends = {}
		for i, dx in { -1.1, 1.1 } do
			local spot = Instance.new("Attachment")
			spot.Position = Vector3.new(x + dx, -1, 6) / M
			spot.Parent = body
			ends[i] = spot
		end
		local trail = Instance.new("Trail")
		trail.Attachment0, trail.Attachment1 = ends[1], ends[2]
		trail.Lifetime, trail.FaceCamera, trail.LightInfluence = 9, true, 1
		trail.Color = ColorSequence.new(rgb(248, 250, 252))
		trail.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(1, 1) })
		trail.WidthScale = NumberSequence.new(0.6, 3)
		trail.Parent = body
	end
	return { pieces = group(list), light = light, trails = body, along = 0, way = 0, from = Vector3.zero, isOut = false }
end

local function birds(): any
	local all = {}
	for i = 1, BIRDS do
		local dark = rgb(38, 38, 42):Lerp(rgb(92, 92, 96), rng:NextNumber())
		all[i] = { body = block(Vector3.new(0.14, 0.13, 0.42), dark), left = block(Vector3.new(0.5, 0.03, 0.2), dark), right = block(Vector3.new(0.5, 0.03, 0.2), dark), at = Vector3.zero, move = Vector3.zero, beat = rng:NextNumber(0, 6), wait = 0 }
	end
	return { all = all, isOut = false, left = 0 }
end

local function helicopter(): any
	local dark, white = rgb(28, 32, 44), rgb(230, 232, 236)
	local rotor, tail = block(Vector3.new(11, 0.08, 0.4), rgb(40, 40, 44)), block(Vector3.new(0.08, 2, 0.25), rgb(40, 40, 44))
	local lamp = block(Vector3.new(0.7, 0.7, 0.7), rgb(255, 250, 235), Enum.Material.Neon, Enum.PartType.Ball)
	local beam = Instance.new("SpotLight")
	beam.Face, beam.Angle, beam.Range, beam.Brightness, beam.Shadows = Enum.NormalId.Front, 24, 60, 8, false
	beam.Parent = lamp
	local red, blue = block(Vector3.one * 0.4, rgb(255, 40, 40), Enum.Material.Neon), block(Vector3.one * 0.4, rgb(50, 90, 255), Enum.Material.Neon)
	return {
		pieces = group({
			{ round(Vector3.new(2.3, 2.2, 5), dark), Vector3.zero }, { round(Vector3.new(1.9, 1.5, 2.4), rgb(120, 160, 190)), Vector3.new(0, 0.2, -1.6) }, { block(Vector3.new(0.5, 0.5, 5.4), dark), Vector3.new(0, 0.4, 4.4) }, { block(Vector3.new(0.2, 1.7, 0.9), white), Vector3.new(0, 1.1, 7) },
			{ block(Vector3.new(2.36, 0.3, 3), white), Vector3.new(0, -0.1, 0.2) }, { block(Vector3.new(0.12, 0.12, 3.6), rgb(70, 72, 78)), Vector3.new(-1, -1.6, -0.2) }, { block(Vector3.new(0.12, 0.12, 3.6), rgb(70, 72, 78)), Vector3.new(1, -1.6, -0.2) }, { block(Vector3.new(0.3, 0.7, 0.3), dark), Vector3.new(0, 1.3, 0) },
			{ red, Vector3.new(-0.7, -1.2, 0.8) }, { blue, Vector3.new(0.7, -1.2, 0.8) },
		}),
		rotor = rotor, tail = tail, lamp = lamp, red = red, blue = blue, at = nil :: Vector3?, move = Vector3.zero, spin = 0, isOut = false,
	}
end

local function firework(): any
	local spot = block(Vector3.one, rgb(0, 0, 0))
	spot.Transparency = 1
	local emitter = Instance.new("ParticleEmitter")
	emitter.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	emitter.Enabled, emitter.Rate = false, 0
	emitter.LightEmission, emitter.LightInfluence, emitter.Brightness = 1, 0, 5
	emitter.SpreadAngle = Vector2.new(180, 180)
	emitter.Speed = NumberRange.new(95, 150)
	emitter.Drag = 1.6
	emitter.Acceleration = Vector3.new(0, -26, 0)
	emitter.Lifetime = NumberRange.new(1.5, 2.5)
	emitter.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 16), NumberSequenceKeypoint.new(0.7, 9), NumberSequenceKeypoint.new(1, 0) })
	emitter.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.6, 0.1), NumberSequenceKeypoint.new(1, 1) })
	emitter.Parent = spot
	return { spot = spot, emitter = emitter }
end

local function build()
	local made = Instance.new("Folder")
	made.Name = "Backdrop"
	made.Parent = workspace
	folder = made
	skyline()
	mountains()
	for i, piece in far do
		farParts[i] = piece.part
	end
	for i = 1, if isPhone then 2 else 4 do
		balloons[i] = balloon(i)
	end
	blimp, plane, flock, chopper = airship(), airliner(), birds(), helicopter()
	show(plane.pieces, false)
	show(chopper.pieces, false)
	chopper.rotor.Parent, chopper.tail.Parent, chopper.lamp.Parent = nil, nil, nil
	for _, bird in flock.all do
		bird.body.Parent, bird.left.Parent, bird.right.Parent = nil, nil, nil
	end
	for i = 1, 4 do
		bursts[i] = firework()
	end
end

-- The city wakes up, or goes to bed.
local function lightUp(isNight: boolean)
	for _, strip in windows do
		strip.Material = if isNight then Enum.Material.Neon else Enum.Material.Glass
		strip.Transparency = if isNight then 0.1 else 0.55
	end
end

local function flat(v: Vector3): Vector3
	return v * Vector3.new(1, 0, 1)
end

local function fly(dt: number, here: Vector3, velocity: Vector3)
	if not flock.isOut then
		birdsIn -= dt
		if birdsIn > 0 or velocity.Magnitude < 40 then
			return
		end
		-- Sitting about somewhere ahead, until somebody comes along.
		birdsIn = rng:NextNumber(16, 38)
		flock.isOut, flock.left = true, 7
		local way = flat(velocity).Unit
		local side = way:Cross(Vector3.yAxis) * (if rng:NextNumber() < 0.5 then -1 else 1)
		local middle = here + way * (velocity.Magnitude * 1.7 + 60) + side * rng:NextNumber(10, 30)
		for _, bird in flock.all do
			bird.at = middle + Vector3.new(rng:NextNumber(-16, 16), rng:NextNumber(-3, 3), rng:NextNumber(-16, 16))
			bird.move = way * rng:NextNumber(6, 26) - side * rng:NextNumber(10, 34) + Vector3.new(0, rng:NextNumber(24, 42), 0)
			bird.wait = rng:NextNumber(0, 0.5)
			bird.body.Parent, bird.left.Parent, bird.right.Parent = folder, folder, folder
		end
	end
	flock.left -= dt
	for _, bird in flock.all do
		bird.wait -= dt
		if bird.wait <= 0 then
			bird.at += bird.move * dt
			bird.move += Vector3.new(rng:NextNumber(-20, 20), 0, rng:NextNumber(-20, 20)) * dt
			bird.beat += dt * 26
		end
		local frame = CFrame.lookAt(bird.at, bird.at + bird.move)
		local flap = math.sin(bird.beat) * 0.9
		bird.body.CFrame = frame
		bird.left.CFrame = frame * CFrame.Angles(0, 0, -flap) * CFrame.new(-0.28 / M, 0, 0)
		bird.right.CFrame = frame * CFrame.Angles(0, 0, flap) * CFrame.new(0.28 / M, 0, 0)
	end
	if flock.left <= 0 then
		flock.isOut = false
		for _, bird in flock.all do
			bird.body.Parent, bird.left.Parent, bird.right.Parent = nil, nil, nil
		end
	end
end

-- Follows a chase from above and behind, its lamp on the car.
local function hunt(dt: number, here: Vector3, velocity: Vector3, isChased: boolean, isNight: boolean)
	if isChased ~= chopper.isOut then
		chopper.isOut = isChased
		show(chopper.pieces, isChased)
		chopper.rotor.Parent, chopper.tail.Parent = if isChased then folder else nil, if isChased then folder else nil
		chopper.lamp.Parent = if isChased then folder else nil
		chopper.at = nil
	end
	if not isChased then
		return
	end
	local way = if velocity.Magnitude > 10 then flat(velocity).Unit else Vector3.new(0, 0, -1)
	local wanted = here + way * (18 / M) + way:Cross(Vector3.yAxis) * (math.sin(clock * 0.35) * 26 / M) + Vector3.new(0, (30 + 5 * math.sin(clock * 0.5)) / M, 0)
	if not chopper.at or (chopper.at - wanted).Magnitude > 260 / M then
		chopper.at = wanted - way * (150 / M) + Vector3.new(0, 40 / M, 0)
	end
	local before = chopper.at
	-- Keeps up with the car, and drifts about where it wants to be.
	chopper.at += velocity * dt + (wanted - before) * (1 - math.exp(-0.9 * dt))
	local tilt = math.clamp(velocity.Magnitude / 300, 0, 0.4)
	local frame = CFrame.lookAt(chopper.at, chopper.at + way) * CFrame.Angles(-tilt, 0, math.sin(clock * 0.35 + 1.5) * 0.15)
	place(chopper.pieces, frame)
	chopper.spin += dt * 27
	chopper.rotor.CFrame = frame * CFrame.new(0, 1.75 / M, 0) * CFrame.Angles(0, chopper.spin, 0)
	chopper.tail.CFrame = frame * CFrame.new(0.3 / M, 1.1 / M, 7.1 / M) * CFrame.Angles(chopper.spin * 1.7, 0, 0)
	chopper.lamp.CFrame = CFrame.lookAt((frame * CFrame.new(0, -1.5 / M, -1.5 / M)).Position, here)
	local blink = clock * 3 % 1 < 0.5
	chopper.red.Transparency, chopper.blue.Transparency = if blink then 0 else 0.8, if blink then 0.8 else 0
	chopper.lamp.Transparency = if isNight then 0 else 0.4
end

local function celebrate(dt: number, here: Vector3, isNight: boolean)
	if not isNight or Quality.share < 0.5 then
		return
	end
	showIn -= dt
	if showIn <= 0 and burstsLeft == 0 then
		burstsLeft, showIn = rng:NextInteger(5, 11), rng:NextNumber(26, 60)
	end
	burstIn -= dt
	if burstsLeft > 0 and burstIn <= 0 then
		burstsLeft -= 1
		burstIn = rng:NextNumber(0.25, 1)
		local burst = bursts[burstsLeft % #bursts + 1]
		local way = cityWay + rng:NextNumber(-0.45, 0.45)
		burst.spot.CFrame = CFrame.new(here + Vector3.new(math.sin(way) * 520, rng:NextNumber(110, 200), -math.cos(way) * 520) / M)
		burst.emitter.Color = ColorSequence.new(Color3.fromHSV(rng:NextNumber(), rng:NextNumber(0.35, 0.9), 1))
		burst.emitter:Emit(70)
	end
end

-- Every frame on the road. here and velocity: of the car, in studs. originX, originZ: how far the world has moved, m.
function Backdrop.update(dt: number, here: Vector3, velocity: Vector3, originX: number, originZ: number, isUnder: boolean, isChased: boolean)
	if not folder then
		build()
	end
	(folder :: Folder).Parent = workspace
	clock += dt
	local isNight = Sky.time == Sky.NIGHT
	if isNight ~= wasNight then
		wasNight = isNight
		lightUp(isNight)
	end
	if isUnder then
		return -- nobody sees any of it
	end
	if flat(here - at).Magnitude > 14 then
		at = here
		local base = CFrame.new(here.X, 0, here.Z)
		for i, piece in far do
			farFrames[i] = base * piece.offset
		end
		workspace:BulkMoveTo(farParts, farFrames, Enum.BulkMoveMode.FireCFrameChanged)
	end
	for _, light in beacons do
		light.Transparency = if clock % 1.6 < 0.8 then 0 else 0.85
	end

	-- Balloons hang where they are. One that was left behind turns up again further on.
	local way = if velocity.Magnitude > 10 then flat(velocity).Unit else Vector3.new(0, 0, -1)
	local x, z = here.X * M + originX, here.Z * M - originZ
	for i, one in balloons do
		local dx, dz = one.x - x, one.z - z
		if one.isOut or dx * dx + dz * dz > 640 * 640 then
			local aside = way:Cross(Vector3.yAxis) * ((if i % 2 == 0 then 1 else -1) * rng:NextNumber(90, 330))
			local out = way * rng:NextNumber(if one.isOut then 60 else 380, 520) + aside
			one.x, one.z, one.high, one.isOut, one.turn = x + out.X, z + out.Z, rng:NextNumber(55, 130), false, rng:NextNumber(0, 6)
		end
		one.x += 1.4 * dt
		local bob = math.sin(clock * 0.3 + i) * 3
		place(one.pieces, CFrame.new((one.x - originX) / M, (one.high + bob) / M, (one.z + originZ) / M) * CFrame.Angles(0, one.turn + clock * 0.05, 0))
		one.fire.Material = if isNight and (clock + i * 1.7) % 5 < 1.6 then Enum.Material.Neon else Enum.Material.SmoothPlastic
	end

	-- The blimp goes round, slowly, always in sight of somebody.
	local round_ = clock * 0.012 + cityWay + 1.2
	local spot = here + Vector3.new(math.sin(round_) * 330, 118 - here.Y * M, -math.cos(round_) * 330) / M
	place(blimp.pieces, CFrame.lookAt(spot, spot + Vector3.new(math.cos(round_), 0.02, math.sin(round_))))

	planeIn -= dt
	if planeIn <= 0 and not plane.isOut then
		plane.isOut, plane.along, plane.way = true, -1500, rng:NextNumber(0, 6)
		plane.from = here + (CFrame.Angles(0, plane.way, 0).RightVector * rng:NextNumber(-500, 500) + Vector3.new(0, rng:NextNumber(330, 460), 0)) / M
		show(plane.pieces, true)
	end
	if plane.isOut then
		plane.along += 105 * dt
		local heading = CFrame.Angles(0, plane.way, 0)
		place(plane.pieces, CFrame.new(plane.from) * heading * CFrame.new(0, 0, -plane.along / M))
		plane.light.Transparency = if clock % 1.1 < 0.15 then 0 else 1
		if plane.along > 1500 then
			plane.isOut, planeIn = false, rng:NextNumber(40, 90)
			show(plane.pieces, false)
		end
	end
	if not isNight then
		fly(dt, here, velocity)
	elseif flock.isOut then
		flock.left = 0
		fly(dt, here, velocity)
	end
	hunt(dt, here, velocity, isChased, isNight)
	celebrate(dt, here, isNight)
end

-- The world has moved, studs.
function Backdrop.shift(move: Vector3)
	if not folder then
		return
	end
	at = Vector3.new(math.huge, 0, 0)
	for _, bird in flock.all do
		bird.at += move
	end
	if chopper.at then
		chopper.at += move
	end
	plane.from += move
end

-- In the garage there is none of it.
function Backdrop.hide()
	if folder then
		(folder :: Folder).Parent = nil
		at = Vector3.new(math.huge, 0, 0)
	end
end

return Backdrop

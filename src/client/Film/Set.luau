--!strict
-- Where the opening film is shot: its road, the two garages, the works at its end and the city around. Built once behind
-- the loading screen, on this device only, high above the road that is driven on, and taken away again when it is over.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local City = require(Shared.Film.City)
local Track = require(Shared.Film.Track)
local Garage = require("../Garage")
local MeshFactory = require("../MeshFactory")
local World = require("../World")

local Set = {}
Set.__index = Set
Set.last = nil :: any -- the one that was begun last, even if it never got finished

local M = 0.28
local FLOOR = 3200 * M -- m; the height of the garages, and so of the road
Set.FLOOR = FLOOR
local rgb = Color3.fromRGB
local Mat = Enum.Material
local LIT: { [string]: Color3 } = { Warm = rgb(255, 196, 120), White = rgb(214, 226, 255) }
local WALLS: { [string]: Color3 } = { Wall1 = rgb(38, 42, 54), Wall2 = rgb(52, 50, 58) }

-- A place of Track, in studs. y: m above the road.
function Set.frame(x: number, y: number, z: number, h: number): CFrame
	return CFrame.new(x / M, (FLOOR + y) / M, -z / M) * CFrame.Angles(0, -h, 0)
end
function Set.point(p: vector): Vector3
	return Vector3.new(p.x / M, (FLOOR + p.y) / M, -p.z / M)
end

local function block(self: any, size: Vector3, frame: CFrame, color: Color3, material: Enum.Material): Part
	local part = Instance.new("Part")
	part.Anchored = true
	part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = false, false, false, false
	part.TopSurface, part.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	part.Size = Vector3.new(math.min(size.X / M, 2048), size.Y / M, math.min(size.Z / M, 2048))
	part.CFrame = frame
	part.Color = color
	part.Material = material
	part.Parent = self.folder
	return part
end

-- Signs along the street, sticking out over the pavement. Nobody's real shops.
local SIGNS: { { any } } = {
	-- s, side, height, tall, words, colour
	{ 17, -1, 4.6, 3.6, "RAMEN", rgb(255, 92, 66) }, { 33, 1, 5.2, 2.6, "24H", rgb(214, 232, 255) }, { 47, -1, 5.4, 4.4, "ARCADE", rgb(255, 116, 190) }, { 62, 1, 4.6, 3.4, "TYRES", rgb(217, 246, 74) },
	{ 78, -1, 5.0, 2.8, "BAR", rgb(255, 176, 84) }, { 90, 1, 5.6, 4.0, "HOTEL", rgb(120, 214, 255) }, { 150, -1, 5.0, 3.8, "SUSHI", rgb(255, 84, 74) }, { 164, 1, 5.2, 3.2, "KARA\nOKE", rgb(190, 132, 255) },
	{ 181, -1, 4.8, 3.6, "MOTORS", rgb(255, 190, 96) }, { 198, 1, 5.0, 3.0, "TEA", rgb(130, 236, 190) }, { 214, -1, 5.2, 3.4, "PARTS", rgb(217, 246, 74) },
}

local function sign(self: any, one: { any }): any
	local track = self.track
	local s, side, low, tall, words, color = one[1], one[2], one[3], one[4], one[5], one[6]
	local p = track:at(s, side * 12.75)
	local at = Set.frame(p.x, low + tall / 2, p.z, p.h)
	block(self, Vector3.new(1.0, tall, 0.22), at, rgb(20, 20, 24), Mat.Metal)
	block(self, Vector3.new(0.5, 0.06, 0.06), at * CFrame.new(side * 0.7 / M, tall * 0.35 / M, 0), rgb(40, 40, 44), Mat.Metal)
	block(self, Vector3.new(0.5, 0.06, 0.06), at * CFrame.new(side * 0.7 / M, -tall * 0.35 / M, 0), rgb(40, 40, 44), Mat.Metal)
	-- A tube round the edge.
	for _, e in { { 0, tall / 2 - 0.05, 0.96, 0.05 }, { 0, 0.05 - tall / 2, 0.96, 0.05 }, { -0.47, 0, 0.05, tall - 0.06 }, { 0.47, 0, 0.05, tall - 0.06 } } do
		local tube = block(self, Vector3.new(e[3], e[4], 0.27), at * CFrame.new(e[1] / M, e[2] / M, 0), color, Mat.Neon)
		tube.Name = "Tube"
	end
	for _, face in { Enum.NormalId.Front, Enum.NormalId.Back } do
		local plate = block(self, Vector3.new(0.9, tall - 0.14, 0.23), at, rgb(20, 20, 24), Mat.Metal)
		plate.Transparency = 1
		local gui = Instance.new("SurfaceGui")
		gui.Face, gui.LightInfluence, gui.Brightness, gui.MaxDistance = face, 0, 1.6, 900
		gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		gui.PixelsPerStud = 40
		local label = Instance.new("TextLabel")
		label.BackgroundTransparency = 1
		label.Size = UDim2.fromScale(1, 1)
		-- One letter under the other.
		label.Text = if string.find(words, "\n") then words else (string.gsub(words, "(.)", "%1\n"):sub(1, -2))
		label.TextScaled = true
		label.FontFace = Font.new("rbxasset://fonts/families/TitilliumWeb.json", Enum.FontWeight.Bold)
		label.TextColor3 = color:Lerp(Color3.new(1, 1, 1), 0.25)
		label.Parent = gui
		gui.Parent = plate
	end
	local lamp = block(self, Vector3.new(0.1, 0.1, 0.1), at, color, Mat.SmoothPlastic)
	lamp.Transparency = 1
	local light = Instance.new("PointLight")
	light.Color, light.Range, light.Brightness, light.Shadows = color, 30, 2.2, false
	light.Parent = lamp
	return { at = vector.create(p.x, low + tall / 2, p.z), color = color, power = 1 }
end

-- What the garages look like from the street.
local function facade(self: any, frame: CFrame, wide: number, name: string, hasFloods: boolean)
	-- frame: the middle of the room, facing out of the door.
	local out = -(Track.DOOR + 0.16)
	local function on(w: number, h: number, d: number, x: number, y: number, z: number, color: Color3, material: Enum.Material): Part
		return block(self, Vector3.new(w, h, d), frame * CFrame.new(x / M, y / M, z / M), color, material)
	end
	local door = Garage.doorway
	-- Walls on either side, higher than the room behind, with a ledge and a strip of light over the door.
	local left, right = door.x - door.w / 2 - 0.12, door.x + door.w / 2 + 0.12
	on(wide + left, 6.4, 0.3, (left - wide) / 2, 3.2, out, rgb(72, 58, 52), Mat.Brick)
	on(wide - right, 6.4, 0.3, (right + wide) / 2, 3.2, out, rgb(72, 58, 52), Mat.Brick)
	on(right - left, 6.4 - door.h, 0.3, door.x, (6.4 + door.h) / 2, out, rgb(72, 58, 52), Mat.Brick)
	on(wide * 2 + 0.4, 0.28, 0.6, 0, 6.5, out, rgb(44, 44, 46), Mat.Concrete)
	on(wide * 2, 6.4, 12, 0, 3.2, 12.9, rgb(58, 50, 48), Mat.Brick)
	on(door.w + 0.7, 0.12, 1.1, door.x, door.h + 0.34, out - 0.5, rgb(40, 42, 44), Mat.Metal)
	local strip = on(door.w, 0.05, 0.10, door.x, door.h + 0.25, out - 0.7, rgb(255, 214, 150), Mat.Neon)
	local light = Instance.new("SpotLight")
	light.Face, light.Color, light.Range, light.Angle, light.Brightness, light.Shadows = Enum.NormalId.Bottom, rgb(255, 196, 120), 34, 150, 4, false
	light.Parent = strip
	light.Brightness = 2.2
	-- Floodlights on the edge of the roof, over the crossing.
	for _, x in { -4.4, 4.2 } do
		local lamp = on(0.5, 0.3, 0.2, x, 6.1, out - 0.45, rgb(255, 214, 150), Mat.Neon)
		lamp.CFrame = CFrame.lookAt(lamp.CFrame.Position, (frame * CFrame.new(x * 0.4 / M, 0, (out - 13) / M)).Position)
		local flood = Instance.new("SpotLight")
		flood.Face, flood.Color, flood.Range, flood.Angle, flood.Brightness, flood.Shadows = Enum.NormalId.Front, rgb(255, 188, 112), 60, 84, if hasFloods then 6 else 0, false
		flood.Parent = lamp
	end
	table.insert(self.glints, { at = self.toTrack((frame * CFrame.new(door.x / M, (door.h + 0.25) / M, (out - 0.7) / M)).Position), color = rgb(255, 196, 120), power = 1.3 })
	local board = on(6.2, 1.1, 0.12, door.x, 4.6, out - 0.2, rgb(20, 20, 20), Mat.Metal)
	local gui = Instance.new("SurfaceGui")
	gui.Face, gui.LightInfluence, gui.Brightness, gui.MaxDistance = Enum.NormalId.Front, 0, 1.4, 900
	gui.SizingMode, gui.PixelsPerStud = Enum.SurfaceGuiSizingMode.PixelsPerStud, 40
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency, label.Size, label.Text, label.TextScaled = 1, UDim2.fromScale(1, 1), name, true
	label.FontFace = Font.new("rbxasset://fonts/families/TitilliumWeb.json", Enum.FontWeight.Bold, Enum.FontStyle.Italic)
	label.TextColor3 = rgb(217, 246, 74)
	label.Parent = gui
	gui.Parent = board
end

local function land(self: any)
	local track = self.track
	local low = -Track.HIGH
	-- The street and its district stand on a rise; the bridge leads from the hill beside it over the valley.
	local dark = rgb(30, 31, 36)
	local middle = track:at(track.into - 150, 0)
	block(self, Vector3.new(560, Track.HIGH - 0.45, 350), Set.frame(middle.x, (low - 0.45) / 2 - 0.2, middle.z, middle.h), dark, Mat.Asphalt)
	-- Under the works, with walls that go straight down.
	local works = track:at(track.corner + 34, 12)
	local deep = 146
	block(self, Vector3.new(130, Track.HIGH - 0.3, deep), Set.frame(works.x, (low - 0.3) / 2 - 0.12, works.z, works.h), rgb(54, 54, 58), Mat.Concrete)
	-- The valley itself.
	local bridge = track:at(track.out + 40, 0)
	for a = 0, 2 do
		for b = -1, 1 do
			local at = Set.frame(bridge.x, low - 1.4, bridge.z, bridge.h) * CFrame.new(b * 2040, 0, -a * 2040 + 500)
			local part = block(self, Vector3.new(573, 1.4, 573), at, rgb(22, 23, 28), Mat.Asphalt)
			part.Reflectance = 0.04
		end
	end
	-- In front of the last garage: what would be the beginning of a side street. Its asphalt only closes the gap between
	-- the crossing and the floor of the garage, which begins 0.4 m before the door, and lies a hair lower than both.
	local cross = track:at(track.corner, 0)
	local arm = Set.frame(cross.x, -0.1, cross.z, cross.h + math.pi / 2)
	local apron = block(self, Vector3.new(18.2, 0.2, 0.5), arm * CFrame.new(0, -0.01 / M, -19.1 / M), rgb(50, 50, 54), Mat.Asphalt)
	apron.Name = "Asphalt"
	self.apron = { apron }
	for _, side in { -1, 1 } do
		table.insert(self.apron, block(self, Vector3.new(26, 0.36, 60), arm * CFrame.new(side * (9.1 + 13) / M, 0.08 / M, -(19.1 + 30) / M), rgb(118, 116, 110), Mat.Pavement))
	end
	-- The same at the very start, on either side of the first garage and a little lower than its floor.
	local start = Set.frame(track:at(0, 0).x, -0.1, track:at(0, 0).z, track:at(0, 0).h)
	block(self, Vector3.new(120, 0.2, 60), start * CFrame.new(0, -0.06 / M, 30 / M), dark, Mat.Asphalt)
end

-- The last light of the day, low behind the towers.
local function horizon(self: any)
	local bridge = self.track:at(self.track.out + 40, 0)
	for i = -4, 4 do
		local turn = i * math.rad(27)
		local at = Set.frame(bridge.x, 52, bridge.z, bridge.h + turn) * CFrame.new(0, 0, -1150 / M)
		local part = block(self, Vector3.new(573, 200, 0.3), at, rgb(0, 0, 0), Mat.SmoothPlastic)
		part.Transparency = 1
		local gui = Instance.new("SurfaceGui")
		gui.Face, gui.LightInfluence, gui.Brightness, gui.MaxDistance = Enum.NormalId.Back, 0, 3.5, 100000 -- the haze takes most of it
		gui.CanvasSize = Vector2.new(64, 64)
		local glow = Instance.new("Frame")
		glow.BorderSizePixel, glow.Size, glow.BackgroundColor3 = 0, UDim2.fromScale(1, 1), Color3.new(1, 1, 1)
		local shade = Instance.new("UIGradient")
		shade.Rotation = 90
		local much = math.exp(-(i * i) / 7) -- strongest straight ahead
		shade.Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, rgb(70, 56, 128)), ColorSequenceKeypoint.new(0.45, rgb(168, 88, 120)), ColorSequenceKeypoint.new(0.8, rgb(255, 142, 74)), ColorSequenceKeypoint.new(1, rgb(255, 176, 98)) })
		shade.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.45, 1 - 0.38 * much), NumberSequenceKeypoint.new(0.82, 1 - 0.86 * much), NumberSequenceKeypoint.new(1, 1 - 0.95 * much) })
		shade.Parent = glow
		glow.Parent = gui
		gui.Parent = part
	end
end

-- track: from Shared/Film/Track. amount: from Shared/Film/Config. Yields until all of it stands. onProgress: 0 to 1.
function Set.new(track: any, amount: any, onProgress: (number) -> ())
	local folder = Instance.new("Folder")
	folder.Name = "Film"
	local self: any = setmetatable({
		track = track, folder = folder, world = nil :: any, copy = nil :: any, main = nil :: any, glints = {} :: { any }, beacons = {} :: { BasePart }, dots = {} :: { any }, dotParts = {} :: { BasePart }, dotFrames = {} :: { CFrame },
	}, Set)
	function self.toTrack(at: Vector3): vector
		return vector.create(at.X * M, at.Y * M - FLOOR, -at.Z * M)
	end
	folder.Parent = workspace
	Set.last = self

	-- The garage it ends in is the real one. The one it begins in is a copy.
	self.main = Garage.main()
	local first = track.first
	self.copy = Garage.copy(Set.frame(first.x, 0, first.z, first.h))
	onProgress(0.05)

	local world: any = World.new(1, true, track.exit)
	world.lift = FLOOR - Track.HIGH
	world.wet, world.isNight = 1, true
	self.world = world
	local begin = track:at(20, -1.7)
	world:update(begin.x, begin.z)
	local start = os.clock()
	while world:share() < 1 and os.clock() - start < 40 do
		onProgress(0.05 + 0.6 * world:share())
		task.wait()
		world:update(begin.x, begin.z)
	end
	-- Everything small is up as well, and everything is wet.
	for _ = 1, 60 do
		world:update(begin.x, begin.z)
	end
	world:updateSignals(6)

	Set.sleep(self)
	land(self)
	horizon(self)
	facade(self, self.copy.base, 15, "SLIPSTREAM GARAGE", false)
	facade(self, self.main.base, 15, "SLIPSTREAM GARAGE", true)
	for _, one in SIGNS do
		table.insert(self.glints, sign(self, one))
	end
	-- As wet as the road.
	for _, part in self.apron do
		part.Color, part.Reflectance = part.Color:Lerp(Color3.new(), 0.45), 0.16
	end

	-- What shines along the road, for the reflections on it.
	for node in world.active do
		for _, light in node.lights do
			local part = light.Parent :: any
			if part and part:IsA("BasePart") then
				table.insert(self.glints, { at = self.toTrack(part.CFrame.Position), color = light.Color, power = if light:IsA("PointLight") then 0.8 else 1.1 })
			end
		end
	end

	local blocks, beacons = City.build(track, amount.city)
	local done, waiting = 0, #blocks
	local at = 0
	for _ = 1, 3 do
		task.spawn(function()
			while at < #blocks do
				at += 1
				local one = blocks[at]
				local ok, part, center = pcall(MeshFactory.fromMesh, one.mesh, nil)
				if ok and not self.isGone then
					part.CFrame = CFrame.new(0, (FLOOR - Track.HIGH) / M, 0) * CFrame.new(center :: Vector3)
					part.CastShadow = false
					local lit = LIT[one.kind]
					part.Color = lit or WALLS[one.kind]
					part.Material = if lit then Mat.Neon else Mat.Concrete
					part.Parent = folder
				end
				done += 1
				waiting -= 1
			end
		end)
	end
	while waiting > 0 do
		onProgress(0.65 + 0.35 * done / #blocks)
		task.wait()
	end
	for _, p in beacons do
		local lamp = block(self, Vector3.one * 1.6, Set.frame(p.x, p.y - Track.HIGH, p.z, 0), rgb(255, 46, 36), Mat.Neon)
		lamp.Shape = Enum.PartType.Ball
		table.insert(self.beacons, lamp)
	end

	-- Traffic so far away that it is only its lights: pairs of white and red beads in the streets of the valley.
	local bridge = track:at(track.out + 40, 0)
	local base = Set.frame(bridge.x, -Track.HIGH + 0.9, bridge.z, bridge.h)
	local rng = Random.new(77)
	for i = 1, amount.dots do
		local isAcross = i % 3 ~= 0
		local isBack = rng:NextNumber() < 0.5
		local lane = if isAcross then rng:NextInteger(0, 9) * 62 - 11 else rng:NextInteger(-5, 5) * 62
		local lamp = block(self, Vector3.new(1.7, 0.5, 0.5), base, if isBack then rgb(255, 40, 30) else rgb(255, 240, 214), Mat.Neon)
		self.dots[i] = { lane = lane, isAcross = isAcross, v = (if isBack then 1 else -1) * rng:NextNumber(13, 21), from = rng:NextNumber(0, 900), off = if isBack then -2.6 else 2.6, base = base }
		self.dotParts[i] = lamp
	end
	onProgress(1)
	return self
end

-- u: the time of the cars.
function Set.update(self: any, u: number)
	for i, dot in self.dots do
		local along = (dot.from + dot.v * u) % 900 - 450
		if dot.isAcross then
			self.dotFrames[i] = dot.base * CFrame.new(along / M, 0, -(dot.lane + dot.off) / M)
		else
			self.dotFrames[i] = dot.base * CFrame.new((dot.lane + dot.off) / M, 0, -(along + 420) / M)
		end
	end
	if #self.dotParts > 0 then
		workspace:BulkMoveTo(self.dotParts, self.dotFrames, Enum.BulkMoveMode.FireCFrameChanged)
	end
	local isOn = u % 1.4 < 0.8
	if isOn ~= self.isBlinking then
		self.isBlinking = isOn
		for _, lamp in self.beacons do
			lamp.Transparency = if isOn then 0 else 0.85
		end
	end
end

-- open: metres. dusk: 0 to 1, how much of the glow there is that the main menu has under its door instead of a street.
function Set.openDoor(room: any, open: number, dusk: number)
	if room.door.open ~= open then
		room:roll(open)
	end
	room.dusk.Transparency = 1 - dusk
	room.duskLight.Enabled = dusk > 0
	room.duskLight.Brightness = 5 * dusk
end

-- The garage of the beginning is asleep. What little light there is comes from outside.
function Set.sleep(self: any)
	for _, thing in self.copy.folder:GetDescendants() do
		if thing:IsA("Light") then
			thing.Enabled = false
		elseif thing:IsA("BasePart") and thing.Material == Mat.Neon then
			thing.Material, thing.Color = Mat.SmoothPlastic, rgb(60, 62, 66)
		end
	end
	local door = Garage.doorway
	local inside = self.copy.base
	local at = inside * CFrame.new(door.x / M, 3.6 / M, -9.5 / M)
	local lamp = block(self, Vector3.new(0.4, 0.4, 0.1), CFrame.lookAt(at.Position, (inside * CFrame.new(door.x / M, 0.1 / M, 0)).Position), rgb(0, 0, 0), Mat.SmoothPlastic)
	lamp.Transparency = 1
	local street = Instance.new("SpotLight")
	street.Face, street.Color, street.Range, street.Angle, street.Brightness, street.Shadows = Enum.NormalId.Front, rgb(170, 196, 255), 60, 46, 3.2, true
	street.Parent = lamp
	-- Just enough to see where the car ends.
	local edge = block(self, Vector3.new(0.1, 0.1, 0.1), inside * CFrame.new(2.6 / M, 1.7 / M, 2.9 / M), rgb(0, 0, 0), Mat.SmoothPlastic)
	edge.Transparency = 1
	local rim = Instance.new("PointLight")
	rim.Color, rim.Range, rim.Brightness, rim.Shadows = rgb(120, 150, 220), 20, 0, false
	rim.Parent = edge
	self.rim = rim
	-- What the street throws in, off the floor and the walls, the further the door is up.
	self.bounce = {}
	for i, place in { Vector3.new(-2.4, 1.0, -2.2), Vector3.new(2.2, 1.0, -2.0), Vector3.new(0, 2.9, 2.2) } do
		local part = block(self, Vector3.new(0.1, 0.1, 0.1), inside * CFrame.new(place / M), rgb(0, 0, 0), Mat.SmoothPlastic)
		part.Transparency = 1
		local glow = Instance.new("PointLight")
		glow.Color, glow.Range, glow.Brightness, glow.Shadows = if i == 2 then rgb(255, 186, 120) else rgb(150, 172, 226), 30, 0, false
		glow.Parent = part
		self.bounce[i] = glow
	end
end

-- Yields, unless isAtOnce.
function Set.destroy(self: any, isAtOnce: boolean?)
	if self.isGone then
		return
	end
	self.isGone = true
	if self.main then
		Set.openDoor(self.main, Garage.AJAR, 1)
	end
	if self.copy then
		self.copy.folder:Destroy()
	end
	self.folder:Destroy()
	-- Street by street, so that nobody feels it go.
	local world = self.world
	if not world then
		return
	end
	for node in table.clone(world.active) do
		if node.folder then
			node.folder:Destroy()
			node.ground:Destroy()
		end
		if not isAtOnce then
			task.wait()
		end
	end
	world:destroy()
end

return Set

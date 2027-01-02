--!strict
-- Puts up what Shared/Road/Courses has planned: the asphalt, kerbs and lines, walls, tires and containers, lamps, trees,
-- and the gantry over the line. Everything in metres from the course's own middle, which never moves.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Courses = require(Shared.Road.Courses)
local KitRules = require(Shared.Road.Kit)
local Kits = require("./Kits")
local MeshFactory = require("./MeshFactory")
local Style = require("./Style")

local CourseBuild = {}

local M = 0.28
local isPhone = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
local rgb = Color3.fromRGB
local Mat = Enum.Material
local WHITE, RED, DARK, STEEL = rgb(226, 224, 216), rgb(188, 48, 40), rgb(34, 35, 38), rgb(118, 122, 126)
local BOXES = { rgb(42, 92, 140), rgb(176, 72, 44), rgb(60, 116, 84), rgb(196, 150, 58), rgb(112, 118, 124) }
local GRASS = 0.08 -- m the land lies lower

export type Built = { breaks: { any }, lamps: { BasePart } }

local function frameOf(x: number, y: number, z: number, h: number): CFrame
	return CFrame.new(x / M, y / M, -z / M) * CFrame.Angles(0, -h, 0)
end
CourseBuild.frameOf = frameOf

local function block(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material?, isSolid: boolean?): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide = isSolid == true
	part.CanQuery, part.CanTouch = isSolid == true, false
	part.CastShadow = size.X * size.Y * size.Z > 1
	part.Size = size / M
	part.CFrame = cf
	part.Color, part.Material = color, material or Mat.SmoothPlastic
	part.TopSurface = Enum.SurfaceType.Smooth
	part.Parent = parent
	return part
end

type Mesh = { positions: { vector }, normals: { vector }, faces: { { number } } }
local function mesh(): Mesh
	return { positions = {}, normals = {}, faces = {} }
end
-- A piece of a strip along the track, seen from above. Its corners: near left, near right, far left, far right.
local function quad(into: Mesh, a: vector, b: vector, c: vector, d: vector)
	local n = #into.positions
	local normal = vector.normalize(vector.cross(c - a, b - a))
	for _, p in { a, b, c, d } do
		table.insert(into.positions, p)
		table.insert(into.normals, normal)
	end
	table.insert(into.faces, { n + 1, n + 3, n + 2 })
	table.insert(into.faces, { n + 2, n + 3, n + 4 })
end

local function lay(parent: Instance, name: string, shape: Mesh, color: Color3, material: Enum.Material)
	if #shape.faces == 0 then
		return
	end
	local part, center = MeshFactory.fromMesh(shape)
	part.Name, part.Color, part.Material = name, color, material
	part.Anchored = true
	part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = false, false, false, false
	part.CFrame = CFrame.new(center)
	part.Parent = parent
end

-- The ribbon itself. Yields while the meshes are made.
local function track(course: Courses.Course, parent: Instance)
	local asphalt, lines, red, white = mesh(), mesh(), mesh(), mesh()
	local n = #course.xs
	local half, kerb = course.half, Courses.KERB
	local function point(i: number, d: number, y: number): vector
		local k = (i - 1) % n + 1
		local h = course.hs[k]
		return vector.create(course.xs[k] + math.cos(h) * d, y, course.zs[k] - math.sin(h) * d)
	end
	local function strip(into: Mesh, i: number, from: number, to: number, y: number, y2: number?)
		quad(into, point(i, from, y), point(i, to, y2 or y), point(i + 1, from, y), point(i + 1, to, y2 or y))
	end
	for i = 1, n do
		strip(asphalt, i, -half, half, 0)
		-- Down to the grass on either side.
		strip(asphalt, i, -half - kerb - 0.5, -half, -GRASS * 1.5, 0)
		strip(asphalt, i, half, half + kerb + 0.5, 0, -GRASS * 1.5)
		strip(lines, i, -half + 0.15, -half + 0.3, 0.012)
		strip(lines, i, half - 0.3, half - 0.15, 0.012)
		local a, b = course.hs[(i - 5) % n + 1], course.hs[(i + 3) % n + 1]
		if math.abs((b - a + math.pi) % (2 * math.pi) - math.pi) > 0.13 then
			local into = if i // 1 % 2 == 0 then red else white
			strip(into, i, -half - kerb, -half, 0.02, 0.014)
			strip(into, i, half, half + kerb, 0.014, 0.02)
		end
	end
	lay(parent, "Asphalt", asphalt, rgb(66, 66, 69), Mat.Asphalt)
	lay(parent, "Lines", lines, WHITE, Mat.SmoothPlastic)
	lay(parent, "Kerb", red, RED, Mat.SmoothPlastic)
	lay(parent, "Kerb", white, WHITE, Mat.SmoothPlastic)
	-- The line to cross, in squares.
	for i = 0, 15 do
		for k = 0, 1 do
			local x, z, h = Courses.at(course, k * 0.8, -half + (i + 0.5) * half * 2 / 16)
			block(parent, "Line", Vector3.new(half * 2 / 16, 0.03, 0.8), frameOf(x, 0.002, z, h), if (i + k) % 2 == 0 then WHITE else DARK)
		end
	end
	-- Where a corner should be touched.
	for _, corner in course.corners do
		for by = -4, 4, 2 do
			local x, z, h = Courses.at(course, corner.s + by, corner.side * (half - 1.7))
			block(parent, "Line", Vector3.new(0.16, 0.03, 1.2), frameOf(x, 0.002, z, h + corner.side * 0.7), rgb(240, 180, 50))
		end
	end
end

local function wall(parent: Instance, item: Courses.Wall, i: number)
	local at = frameOf(item.x, 0, item.z, item.h)
	local up = function(y: number): CFrame
		return at * CFrame.new(0, y / M, 0)
	end
	if item.kind == "Barrier" then
		-- Two feet and a top, and red and white by turns.
		block(parent, "Wall", Vector3.new(item.long, 0.32, item.deep), up(0.16), rgb(176, 174, 166), Mat.Concrete)
		local body = block(parent, "Wall", Vector3.new(item.long, item.tall, item.deep * 0.56), up(item.tall / 2), if i // 2 % 2 == 0 then WHITE else RED, Mat.SmoothPlastic, true)
		body.CustomPhysicalProperties = PhysicalProperties.new(1, 0.15, 0.1, 100, 1)
		return
	elseif item.kind == "Box" then
		-- A container, or two on top of each other.
		local floors = math.max(1, math.floor(item.tall / 2.6 + 0.5))
		for floor = 1, floors do
			local color = BOXES[(i * 3 + floor * 2) % #BOXES + 1]
			local middle = (floor - 0.5) * 2.6
			block(parent, "Box", Vector3.new(item.long, 2.58, item.deep), up(middle), color, Mat.Metal, true)
			local dark = color:Lerp(Color3.new(), 0.35)
			for _, x in { -item.long / 2 + 0.07, item.long / 2 - 0.07 } do
				block(parent, "Post", Vector3.new(0.18, 2.6, item.deep + 0.08), at * CFrame.new(x / M, middle / M, 0), dark, Mat.Metal)
			end
			for _, y in { -1.2, 1.2 } do
				block(parent, "Post", Vector3.new(item.long, 0.18, item.deep + 0.06), up(middle + y), dark, Mat.Metal)
			end
			if not isPhone then
				for k = 1, 12 do
					block(parent, "Rib", Vector3.new(0.34, 2.2, item.deep + 0.05), at * CFrame.new((-item.long / 2 + k * item.long / 13) / M, middle / M, 0), color:Lerp(dark, 0.35), Mat.Metal)
				end
			end
		end
		return
	end
	-- Stacks of tires with something behind them that gives a little.
	local body = block(parent, "Wall", Vector3.new(item.long, item.tall, item.deep * 0.6), up(item.tall / 2), DARK, Mat.Fabric, true)
	body.CustomPhysicalProperties = PhysicalProperties.new(0.5, 0.5, 0.25, 100, 1)
	if isPhone then
		block(parent, "Band", Vector3.new(item.long, 0.24, item.deep * 0.62), up(item.tall * 0.62), if i % 2 == 0 then WHITE else RED)
		return
	end
	local count = math.max(2, math.floor(item.long / 0.72 + 0.5))
	for k = 1, count do
		local stack = block(parent, "Tires", Vector3.new(item.tall, 0.7, 0.7), at * CFrame.new((-item.long / 2 + (k - 0.5) * item.long / count) / M, item.tall / 2 / M, 0) * CFrame.Angles(0, 0, math.pi / 2), if (k + i) % 4 == 0 then WHITE elseif (k + i) % 4 == 2 then RED else DARK, Mat.Fabric)
		stack.Shape = Enum.PartType.Cylinder
		stack.CastShadow = false
		if item.deep > 1.4 then
			stack.CFrame *= CFrame.new(0, 0, (if k % 2 == 0 then 0.35 else -0.35) / M)
		end
	end
end

local function mast(parent: Instance, spot: Courses.Spot): BasePart
	local at = frameOf(spot.x, 0, spot.z, spot.h)
	block(parent, "Mast", Vector3.new(0.24, 10, 0.24), at * CFrame.new(0, 5 / M, 0), STEEL, Mat.Metal, true)
	local head = at * CFrame.new(0, 10.1 / M, -0.3 / M) * CFrame.Angles(math.rad(-38), 0, 0)
	block(parent, "Mast", Vector3.new(2.5, 0.9, 0.2), head * CFrame.new(0, 0, 0.14 / M), DARK, Mat.Metal)
	return block(parent, "Lamp", Vector3.new(2.3, 0.72, 0.12), head, rgb(226, 226, 214))
end

local LEAVES = { rgb(72, 112, 56), rgb(88, 124, 60), rgb(62, 98, 54) }
local function tree(parent: Instance, x: number, z: number, rng: Random)
	local size, at = rng:NextNumber(0.8, 1.5), frameOf(x, -GRASS, z, rng:NextNumber(0, 6))
	local trunk = block(parent, "Trunk", Vector3.new(3.2 * size, 0.36, 0.36), at * CFrame.new(0, 1.6 * size / M, 0) * CFrame.Angles(0, 0, math.pi / 2), rgb(92, 72, 54), Mat.Wood)
	trunk.Shape = Enum.PartType.Cylinder
	local color = LEAVES[rng:NextInteger(1, #LEAVES)]
	for i, spot in { { 0, 4.0, 0, 3.6 }, { 0.9, 3.3, 0.5, 2.4 }, { -0.8, 3.5, -0.6, 2.6 } } do
		if i > 1 and isPhone then
			break
		end
		local leaf = block(parent, "Leaf", Vector3.one * (spot[4] * size), at * CFrame.new(spot[1] * size / M, spot[2] * size / M, spot[3] * size / M), color:Lerp(Color3.new(), (i - 1) * 0.07), Mat.LeafyGrass)
		leaf.Shape = Enum.PartType.Ball
	end
end

-- Something from the kit: whatever gives way may be run over, and is told to Smash.
local function thing(parent: Instance, item: Courses.Thing, breaks: { any })
	local at = frameOf(item.x, 0, item.z, item.h)
	local bits: { [number]: { BasePart } } = {}
	for _, one in Kits.of(item.name) do
		local part = one.part:Clone()
		part.CFrame = at * one.offset
		part.Parent = parent
		bits[one.bit] = bits[one.bit] or {}
		table.insert(bits[one.bit], part)
	end
	local kind = KitRules.breaks[item.name]
	if kind then
		table.insert(breaks, {
			x = item.x, y = 0, z = item.z, heading = item.h, wide = kind.wide, long = kind.long, weight = kind.weight, rolls = item.name == "Barrel", name = item.name, worth = KitRules.worth(item.name), isOnRoad = false, bits = bits,
		})
	end
end
CourseBuild.thing = thing

-- Over the line, with the name on it.
local function gantry(parent: Instance, course: Courses.Course)
	local start = course.start
	local wide = if course.half > 0 then course.half * 2 + 5 else 12
	local at = if course.half > 0 then frameOf(start.x, 0, start.z, start.h) else frameOf(start.x, 0, start.z - 6, start.h)
	for _, side in { -1, 1 } do
		for _, deep in { -0.45, 0.45 } do
			block(parent, "Gantry", Vector3.new(0.14, 6.4, 0.14), at * CFrame.new(side * wide / 2 / M, 3.2 / M, deep / M), STEEL, Mat.Metal)
		end
		block(parent, "Gantry", Vector3.new(0.5, 6.4, 1), at * CFrame.new(side * wide / 2 / M, 3.2 / M, 0), DARK, nil, true).Transparency = 1
		for k = 1, 5 do
			block(parent, "Gantry", Vector3.new(0.08, 0.08, 1.3), at * CFrame.new(side * wide / 2 / M, k * 1.1 / M, 0) * CFrame.Angles(math.rad(if k % 2 == 0 then 45 else -45), 0, 0), STEEL, Mat.Metal)
		end
	end
	local board = block(parent, "Gantry", Vector3.new(wide, 1.5, 0.3), at * CFrame.new(0, 6.2 / M, 0), DARK)
	for _, y in { -0.8, 0.8 } do
		block(parent, "Gantry", Vector3.new(wide, 0.1, 0.34), at * CFrame.new(0, (6.2 + y) / M, 0), Style.accent, Mat.Neon)
	end
	for _, face in { Enum.NormalId.Front, Enum.NormalId.Back } do
		local gui = Style.make("SurfaceGui", board, { Face = face, SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud, PixelsPerStud = 24, LightInfluence = 0.4 })
		Style.make("TextLabel", gui, { Position = UDim2.fromScale(0.05, 0.1), Size = UDim2.fromScale(0.9, 0.8), TextScaled = true, FontFace = Style.black, TextColor3 = Style.chalk, Text = if course.half > 0 then "DRIFT" else "GYMKHANA" })
	end
	-- Seats beside it, for when somebody comes to watch.
	if course.half > 0 then
		for row = 0, 5 do
			block(parent, "Stand", Vector3.new(34, 0.5 + row * 0.5, 0.9), frameOf(start.x - course.half - 11 - row * 0.9, (0.5 + row * 0.5) / 2 - GRASS, start.z + 26, math.pi / 2), rgb(150, 150, 146), Mat.Concrete, true)
			block(parent, "Stand", Vector3.new(33, 0.12, 0.45), frameOf(start.x - course.half - 11.1 - row * 0.9, 0.56 + row * 0.5 - GRASS, start.z + 26, math.pi / 2), if row % 2 == 0 then RED else WHITE)
		end
	end
end

-- Yields. Returns what can be run over and what shines at night.
function CourseBuild.build(course: Courses.Course, folder: Instance, onProgress: ((number) -> ())?): Built
	local breaks: { any }, lamps: { BasePart } = {}, {}
	local started = os.clock()
	local function breathe(share: number)
		if onProgress then
			onProgress(share)
		end
		if os.clock() - started > 0.008 then
			task.wait()
			started = os.clock()
		end
	end
	-- The land all around, in four so that no part is too large.
	for _, x in { -1, 1 } do
		for _, z in { -1, 1 } do
			block(folder, "Land", Vector3.new(570, 1, 570), CFrame.new(x * 285 / M + 150 / M, (-GRASS - 0.5) / M, z * 285 / M - 50 / M), rgb(88, 110, 62), Mat.Grass, true)
		end
	end
	if course.half > 0 then
		track(course, folder)
	else
		local low, high = course.low, course.high
		local wide, deep = high[1] - low[1], high[2] - low[2]
		block(folder, "Floor", Vector3.new(wide, 0.5, deep), frameOf(low[1] + wide / 2, -0.25, low[2] + deep / 2, 0), rgb(84, 84, 86), Mat.Asphalt, true)
		-- Old lines on it, from when lorries were parked here.
		for i = 1, 11 do
			block(folder, "Line", Vector3.new(0.12, 0.03, 9), frameOf(low[1] + 60 + i * 3.6, -0.003, low[2] + 60, 0), rgb(170, 168, 158))
		end
	end
	breathe(0.3)
	gantry(folder, course)
	for i, item in course.walls do
		wall(folder, item, i)
		breathe(0.3 + 0.4 * i / #course.walls)
	end
	for _, item in course.things do
		thing(folder, item, breaks)
		breathe(0.75)
	end
	for _, spot in course.lamps do
		table.insert(lamps, mast(folder, spot))
	end
	-- Trees out on the grass, and hills behind them.
	local rng = Random.new(77)
	local low, high = course.low, course.high
	local placed = 0
	for _ = 1, 400 do
		if placed >= (if isPhone then 26 else 60) then
			break
		end
		local x, z = rng:NextNumber(low[1] - 50, high[1] + 50), rng:NextNumber(low[2] - 50, high[2] + 50)
		local isFree = true
		if course.half > 0 then
			local _, d = Courses.project(course, x, z)
			isFree = math.abs(d) > course.half + 15
		else
			isFree = x < low[1] - 6 or x > high[1] + 6 or z < low[2] - 6 or z > high[2] + 6
		end
		if isFree then
			placed += 1
			tree(folder, x, z, rng)
			breathe(0.85)
		end
	end
	for i = 1, 16 do
		local part = block(folder, "Hill", Vector3.new(rng:NextNumber(320, 520), rng:NextNumber(50, 120), rng:NextNumber(200, 300)), CFrame.new(), rgb(74, 94, 58):Lerp(rgb(96, 98, 70), rng:NextNumber()), Mat.Grass)
		part.CastShadow = false
		Instance.new("SpecialMesh", part).MeshType = Enum.MeshType.Sphere
		local angle, away = (i + rng:NextNumber(-0.3, 0.3)) / 16 * 2 * math.pi, rng:NextNumber(560, 680)
		part.CFrame = CFrame.new((150 + math.sin(angle) * away) / M, -10 / M, (-50 - math.cos(angle) * away) / M) * CFrame.Angles(0, -angle, 0)
	end
	breathe(1)
	return { breaks = breaks, lamps = lamps }
end

return CourseBuild

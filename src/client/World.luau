--!strict
-- Builds the road ahead of the car, clears it behind, and keeps the car near the middle of Roblox's world,
-- where physics is precise. All positions here are metres in the car's frame; "logical" ones never shift.
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Dressing = require(Shared.Road.Dressing)
local Profiles = require(Shared.Road.Profiles)
local Route = require(Shared.Road.Route)
local Shapes = require(Shared.Road.Shapes)
local Signals = require(Shared.Traffic.Signals)
local Surface = require(Shared.Road.Surface)
local TileMesh = require(Shared.Road.TileMesh)
local PropMesh = Shared:WaitForChild("PropMesh")
local RoadMarks = Shared:WaitForChild("RoadMarks")
local Colliders = require(PropMesh.Manifest)
local Kit = require(Shared.Road.Kit)
local Breaks = Kit.breaks
local Kits = require("./Kits")
local Lamps = require("./Lamps")
local Looks = require("./Looks")
local Quality = require("./Quality")
local MeshFactory = require("./MeshFactory")

local M = 0.28
-- Phones see less far. Haze hides where the road ends.
local isPhone = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
local AHEAD = if isPhone then 270 else 430 -- m of road kept in front
local BEHIND = if isPhone then 110 else 160
local ASIDE = if isPhone then 60 else 100 -- m kept along roads not taken
local WALL, THICK = 70, 3 -- m: the walls along a road that nobody may leave
local NEAR = if isPhone then 35 else 120 -- m within which small things are shown
local TURNOVER = if isPhone then 25 else 60 -- of them put up or taken away in a frame
local KEEP = 60 -- m further before a piece is cleared, so it never flickers at the edge
local BUDGET = 0.003 -- s a frame may spend building
local SHIFT_AT = 2500 -- m from the middle before the world is moved back
local HILLS = 16
local MARK_LIFT = 0.028
-- What water does to things: how much darker they get and how much they shine.
local WET: { [string]: { number } } = {
	Asphalt = { 0.52, 0.17 }, Kerb = { 0.68, 0.06 }, Walk = { 0.62, 0.10 }, Plaza = { 0.62, 0.12 }, PaintWhite = { 0.84, 0.12 }, PaintYellow = { 0.84, 0.12 }, Gravel = { 0.68, 0 }, Barrier = { 0.76, 0.04 }, Roofing = { 0.7, 0.08 },
}
local PUDDLES = if isPhone then 2 else 6 -- on each stretch of road

type Item = { part: BasePart, offset: CFrame }
type Template = { { part: MeshPart, offset: CFrame, material: string, isFine: boolean? } }
type Signal = { part: BasePart, color: string, arm: number }

type Node = {
	piece: Route.Piece,
	parent: Node?,
	entry: number, -- which of the parent's exits this is
	children: { [number]: Node },
	features: { Surface.Feature },
	sink: number,
	folder: Folder?,
	ground: Folder?,
	jobs: { () -> () }?,
	isReady: boolean,
	signals: { Signal },
	lights: { Light }, -- what those and the lamps of a tunnel throw on the road
	lamps: { BasePart },
	windows: { BasePart },
	breaks: { any }, -- what gives way when it is hit, see Smash
	glows: { BasePart }, -- signs and strings of lamps
	fine: { BasePart }, -- small things, shown from close by only
	isNear: boolean,
	shown: number, -- how many of them are where they should be
	wetAs: number?, -- how wet it looks
	puddles: { BasePart }?,
}

local World = {}
World.__index = World

local tiles: { [string]: { meshes: Template, boxes: { TileMesh.Box }, water: { TileMesh.Sheet } } } = {}
local LAND = { Grass = true, Plaza = true, Rock = true }
local SHADES = { Rail = true, Barrier = true, TunnelRoof = true, TunnelTile = true, Portal = true, Turf = true, SteelRed = true, SteelGreen = true, SteelWhite = true, Rock = true }
local propTemplates: { [string]: Template } = {}
local marks: { [string]: BasePart } = {}

-- Runs a builder once per name; anyone else asking meanwhile waits for it.
local building: { [string]: boolean } = {}
local function once<T>(cache: { [string]: T }, name: string, build: () -> T): T
	while building[name] do
		task.wait()
	end
	if cache[name] == nil then
		building[name] = true
		local ok, result = pcall(build)
		building[name] = nil
		if not ok then
			error(result, 0)
		end
		cache[name] = result
	end
	return cache[name]
end

local function dress(part: BasePart, material: string)
	local look = Looks[material]
	part.Name = material
	part.Color = look.color
	part.Material = look.material
	part.Reflectance = look.reflectance or 0
	part.Transparency = look.transparency or 0
end

local function frameOf(x: number, y: number, z: number, heading: number): CFrame
	return CFrame.new(x / M, y / M, -z / M) * CFrame.Angles(0, -heading, 0)
end

local function tileFor(piece: Route.Piece, leftHand: boolean)
	-- A hill that starts high falls to the plain differently from one that starts low.
	local key = `{piece.key}@{piece.frame.y}@{leftHand}`
	return once(tiles, key, function()
		local tile = TileMesh.build(piece, leftHand)
		local meshes: Template = {}
		for material, mesh in tile.meshes do
			local part, center = MeshFactory.fromMesh(mesh)
			dress(part, material)
			part.CastShadow = SHADES[material] == true
			table.insert(meshes, { part = part, offset = CFrame.new(center), material = material })
		end
		return { meshes = meshes, boxes = tile.boxes, water = tile.water }
	end)
end

local function propFor(name: string): Template
	return once(propTemplates, name, function()
		local template: Template = {}
		for key, text in (require :: any)(PropMesh:WaitForChild(name)) do
			local material = (string.gsub(key, "%+$", ""))
			if isPhone and material == "PaneClear" then
				continue -- see-through glass costs more than it shows on a small screen
			end
			local part, center = MeshFactory.fromText(text)
			dress(part, material)
			-- Fallen leaves are too thin to cast a shadow worth its cost.
			local isFine = key ~= material
			part.CastShadow = not isFine and material ~= "LeafBrown" and material ~= "LeafGold" and material ~= "LeafRed" and material ~= "ShopLight"
			table.insert(template, { part = part, offset = CFrame.new(center), material = material, isFine = isFine })
		end
		return template
	end)
end

-- Makes every model before it is needed, one at a time, while the player is still in the garage.
-- How much of what is around the car stands, 0 to 1.
function World.share(self: World): number
	local ready, all = 0, 0
	for node in self.active do
		all += 1
		ready += if node.isReady then 1 else 0
	end
	return if all > 0 then ready / all else 0
end

function World.warm()
	task.spawn(function()
		for _, module in PropMesh:GetChildren() do
			if module.Name ~= "Manifest" then
				pcall(propFor, module.Name)
				task.wait()
			end
		end
	end)
end

local function markFor(name: string): BasePart
	return once(marks, name, function()
		local part = Instance.new("Part")
		part.Name = name
		part.Transparency = 1
		part.Anchored = true
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part.CastShadow = false
		MeshFactory.decal((require :: any)(RoadMarks:WaitForChild(name))).Parent = part
		return part
	end)
end

local function solid(parent: Instance, frame: CFrame, sx: number, sy: number, sz: number)
	local part = Instance.new("Part")
	part.Name = "Solid"
	part.Size = Vector3.new(sx, sy, sz) / M
	part.CFrame = frame
	part.Transparency = 1
	part.Anchored = true
	part.CanTouch = false
	part.CastShadow = false
	part.Parent = parent
end

-- Warm air out of a drain on a cold street.
local function steam(parent: Instance, frame: CFrame)
	local spot = Instance.new("Part")
	spot.Name = "Steam"
	spot.Anchored, spot.Transparency = true, 1
	spot.CanCollide, spot.CanQuery, spot.CanTouch, spot.CastShadow = false, false, false, false
	spot.Size = Vector3.new(2, 0.1, 2)
	spot.CFrame = frame
	local cloud = Instance.new("ParticleEmitter")
	cloud.Texture = "rbxasset://textures/particles/smoke_main.dds"
	cloud.Color = ColorSequence.new(Color3.fromRGB(216, 218, 222))
	cloud.LightInfluence = 1
	cloud.EmissionDirection = Enum.NormalId.Top
	cloud.Speed, cloud.SpreadAngle = NumberRange.new(3, 6), Vector2.new(12, 12)
	cloud.Lifetime = NumberRange.new(2, 3.4)
	cloud.Rotation, cloud.RotSpeed = NumberRange.new(0, 360), NumberRange.new(-20, 20)
	cloud.Size = NumberSequence.new(1.5, 9)
	cloud.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.2, 0.72), NumberSequenceKeypoint.new(1, 1) })
	cloud.Rate = 7
	cloud.Parent = spot
	spot.Parent = parent
end

-- from: the exit that leads to the first piece, to come in where the others are. Without it, at the very beginning.
-- only: a road that stays of one kind, with walls that nobody sees along both sides of it.
function World.new(seed: number, leftHand: boolean, from: Route.Exit?, only: string?)
	local folder = Instance.new("Folder")
	folder.Name = "Road"
	folder.Parent = workspace
	-- Only the car's hull needs these. The wheels get the exact surface from ground().
	local ground = Instance.new("Folder")
	ground.Name = "RoadGround"
	ground.Parent = workspace

	-- The road of the film brings its own land along.
	local isFilm = from ~= nil and from.plan.laid ~= nil
	local plain = {}
	for x = if isFilm then 2 else -1, 1 do
		for z = -1, 1 do
			local part = Instance.new("Part")
			part.Name = "Plain"
			part.Size = Vector3.new(2048, 4, 2048)
			part.Anchored = true
			part.CastShadow = false
			part.TopSurface = Enum.SurfaceType.Smooth
			dress(part, "Grass")
			part.Parent = ground
			table.insert(plain, { part = part, x = x * 2048, z = z * 2048 })
		end
	end

	-- Hills all round where the land meets the sky. They keep their distance, as far things seem to.
	local hills = {}
	local rng = Random.new(seed % 100000)
	for i = 1, if isFilm then 0 else HILLS do
		local part = Instance.new("Part")
		part.Name = "Hill"
		part.Anchored = true
		part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = false, false, false, false
		part.Material = Enum.Material.Grass
		part.Color = Color3.fromRGB(74, 94, 58):Lerp(Color3.fromRGB(96, 98, 70), rng:NextNumber(0, 1))
		local shape = Instance.new("SpecialMesh")
		shape.MeshType = Enum.MeshType.Sphere
		local high = rng:NextNumber(50, 130)
		part.Size = Vector3.new(rng:NextNumber(320, 560), high, rng:NextNumber(200, 300)) / M
		shape.Parent = part
		part.Parent = ground
		local angle = (i + rng:NextNumber(-0.35, 0.35)) / HILLS * 2 * math.pi
		local away = rng:NextNumber(700, 860)
		hills[i] = { part = part, offset = CFrame.new(math.sin(angle) * away / M, -(high * 0.12 + 4) / M, -math.cos(angle) * away / M) * CFrame.Angles(0, -angle, 0) }
	end

	local root: Node = {
		piece = if from then Route.next(from, leftHand) else Route.start(seed, only), parent = nil, entry = 0, children = {}, features = {}, sink = 0, isReady = false,
		signals = {}, lights = {}, lamps = {}, windows = {}, breaks = {}, glows = {}, fine = {}, isNear = true, shown = 0,
	}
	return setmetatable({
		leftHand = leftHand,
		only = only,
		folder = folder,
		groundFolder = ground,
		plain = plain,
		hills = hills,
		hillX = math.huge,
		hillZ = math.huge,
		plainX = math.huge,
		plainZ = math.huge,
		root = root,
		from = from,
		current = root,
		active = {} :: { [Node]: boolean },
		queue = {} :: { Node },
		isBuilding = false,
		-- In whole metres, near where it begins.
		originX = if isFilm then 0 elseif from then math.round(from.frame.x) else 0,
		originZ = if isFilm then 0 elseif from then math.round(from.frame.z) else 0,
		isFilm = isFilm,
		lift = 0, -- m the whole road is up in the air; only that of the film
		isNight = false,
		wet = 0, -- 0 to 1, as the weather has it
		signalState = "",
		problem = nil :: string?,
	}, World)
end

export type World = typeof(World.new(1, true))

function World.frame(self: World, piece: Route.Piece): CFrame
	local f = piece.frame
	return frameOf(f.x - self.originX, f.y + self.lift, f.z - self.originZ, f.heading)
end

-- Everything a piece needs, split into small jobs so that no frame does too much.
local function plan(self: World, node: Node)
	local piece = node.piece
	local folder, ground = Instance.new("Folder"), Instance.new("Folder")
	node.folder, node.ground = folder, ground
	local origin = self:frame(piece)
	local originX, originZ = self.originX, self.originZ
	local jobs: { () -> () } = {}
	node.jobs = jobs

	local dressing = Dressing.build(piece, self.leftHand, node.parent == nil and not self.isFilm)
	node.features = dressing.features

	table.insert(jobs, function()
		local tile = tileFor(piece, self.leftHand)
		if node.folder ~= folder then
			return -- cleared while the model was being made
		end
		for _, item in tile.meshes do
			local part = item.part:Clone()
			-- Ground of side streets lies a touch lower, so overlapping lawns do not flicker.
			local drop = if LAND[item.material] then node.sink else 0
			part.CFrame = origin * CFrame.new(0, -drop / M, 0) * item.offset
			part.Parent = folder
		end
		for _, w in tile.water do
			local part = Instance.new("Part")
			part.Size = Vector3.new(math.min(w.sx / M, 2047), 0.2, math.min(w.sz / M, 2047))
			part.CFrame = origin * frameOf(w.x, w.y, w.z, w.heading) * CFrame.new(0, -0.1, 0)
			part.Anchored = true
			part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = false, false, false, false
			dress(part, "Water")
			part.Parent = folder
		end
		for _, b in tile.boxes do
			solid(if b.isGround then ground else folder, origin * frameOf(b.x, b.y, b.z, b.heading) * CFrame.Angles(b.pitch or 0, 0, 0), b.sx, b.sy, b.sz)
		end
	end)

	-- Nobody leaves a road that is all there is. Smooth, so that a car slides along it, and without a mark on the paint.
	if self.only then
		table.insert(jobs, function()
			local profile, path = Profiles.list[piece.profile], piece.path
			local spans = math.max(1, math.ceil(path.length / (if path.straight then 50 else 9)))
			local long = path.length / spans
			local function wall(s: number, d: number, wide: number, deep: number)
				local x, y, z, h = Shapes.at(path, s, d)
				local part = Instance.new("Part")
				part.Name = "Edge"
				part.Anchored, part.Transparency = true, 1
				part.CanQuery, part.CanTouch, part.CastShadow = false, false, false
				part.CustomPhysicalProperties = PhysicalProperties.new(1, 0, 0, 100, 100)
				part.Size = Vector3.new(wide, WALL, deep) / M
				part.CFrame = origin * frameOf(x, y + WALL / 2 - 12, z, h)
				part.Parent = ground
			end
			local reach = Profiles.outer(profile) - 0.42 + THICK / 2
			for _, side in { -1, 1 } do
				for i = 1, spans do
					wall(long * (i - 0.5), side * reach, THICK, long * (1 + math.abs(path.bend) * reach / path.length) + 0.4)
				end
			end
			if node.parent == nil and not self.from then
				wall(1.6, 0, reach * 2, 0.6) -- and nobody leaves by the way they came
			end
		end)
	end

	-- Small, so it is only there from nearby.
	local function fineOnly(part: BasePart)
		table.insert(node.fine, part)
		if not node.isNear then
			part.Parent = nil
		end
	end
	-- Something a car can send flying. bits: its parts, by which of them stay together.
	local function breakable(prop: Dressing.Prop, bits: { [number]: { BasePart } })
		local kind = Breaks[prop.name]
		local at = Route.toWorld(piece.frame, prop.x, prop.y, prop.z, prop.heading)
		local ground = Surface.sample(piece, prop.x, prop.z)
		table.insert(node.breaks, {
			x = at.x, y = at.y, z = at.z, heading = piece.frame.heading + prop.heading, wide = kind.wide, long = kind.long, weight = kind.weight, rolls = prop.name == "Drum" or prop.name == "Barrel", isWet = kind.isWet, name = prop.name, worth = Kit.worth(prop.name), isOnRoad = ground ~= nil and ground.isRoad, bits = bits,
			-- Its lamp goes out, and it changes from red to green no more.
			gone = if kind.isTall then function(part: BasePart)
				local lamp = table.find(node.lamps, part)
				if lamp then
					table.remove(node.lamps, lamp)
					part.Material = Enum.Material.SmoothPlastic
					local light = part:FindFirstChildOfClass("SpotLight")
					local at = if light then table.find(node.lights, light) else nil
					if light then
						Lamps.remove(light)
						light:Destroy()
					end
					if at then
						table.remove(node.lights, at)
					end
				end
				for i = #node.signals, 1, -1 do
					if node.signals[i].part == part then
						table.remove(node.signals, i)
					end
				end
			end else nil,
			-- What is written on it goes with it.
			signs = if string.find(prop.name, "Sign") or prop.name == "SmallBoard" then function(): { BasePart }
				-- (The world may have moved since this was built.)
				local found, middle = {}, (World.frame(self, piece) * frameOf(prop.x, prop.y + 1.6, prop.z, 0)).Position
				for _, part in folder:GetChildren() do
					if part.Name == "SignText" and ((part :: BasePart).CFrame.Position - middle).Magnitude < 1.4 / M then
						table.insert(found, part :: BasePart)
					end
				end
				return found
			end else nil,
		})
	end

	local lamps = 0 -- in a tunnel
	for _, prop in dressing.props do
		if prop.name == "Steam" then
			if not isPhone then
				table.insert(jobs, function()
					steam(folder, origin * frameOf(prop.x, prop.y, prop.z, 0))
				end)
			end
			continue
		elseif Kits.has(prop.name) then
			table.insert(jobs, function()
				local frame, bits = origin * frameOf(prop.x, prop.y, prop.z, prop.heading), {}
				for _, item in Kits.of(prop.name) do
					local part = item.part:Clone()
					part.CFrame = frame * item.offset
					part.Parent = folder
					if item.glows then
						table.insert(node.glows, part)
					end
					if Breaks[prop.name] or math.max(part.Size.X, part.Size.Y, part.Size.Z) < 1.6 / M then
						fineOnly(part)
					end
					bits[item.bit] = bits[item.bit] or {}
					table.insert(bits[item.bit], part)
				end
				if Breaks[prop.name] then
					breakable(prop, bits)
				end
			end)
			continue
		end
		table.insert(jobs, function()
			local template = propFor(prop.name)
			if node.folder ~= folder then
				return -- cleared while the model was being made
			end
			local frame = origin * frameOf(prop.x, prop.y, prop.z, prop.heading)
			local gives = Breaks[prop.name] ~= nil
			local whole: { BasePart } = {}
			for _, item in template do
				local part = item.part:Clone()
				part.CFrame = frame * item.offset
				local look = Looks[item.material]
				if look.tints and prop.tint then
					part.Color = look.tints[prop.tint]
				end
				if string.find(item.material, "^Signal") then
					table.insert(node.signals, { part = part, color = item.material, arm = prop.arm or 0 })
				elseif item.material == "Lamp" then
					table.insert(node.lamps, part)
				elseif item.material == "GlassLit" or item.material == "ShopWall" then
					table.insert(node.windows, part)
				elseif item.material == "AlwaysLit" then
					lamps += 1
					if not isPhone or lamps % 2 == 0 then
						local light = Instance.new("PointLight")
						light.Color, light.Range, light.Brightness, light.Shadows = Color3.fromRGB(255, 222, 170), 44, 1.5, false
						light.Parent = part
						Lamps.add(light, part)
						table.insert(node.lights, light)
					end
				end
				if gives then
					table.insert(whole, part)
					if not Breaks[prop.name].isTall then
						fineOnly(part)
						if not node.isNear then
							continue
						end
					end
				elseif item.isFine then
					table.insert(node.fine, part)
					if not node.isNear then
						continue
					end
				end
				part.Parent = folder
			end
			if gives then
				breakable(prop, { whole })
				return
			end
			for _, c in Colliders[prop.name] do
				solid(folder, frame * CFrame.new(c[4] / M, c[5] / M, -c[6] / M), c[1], c[2], c[3])
			end
		end)
	end

	for i, mark in dressing.marks do
		table.insert(jobs, function()
			local original = markFor(mark.name)
			if node.folder ~= folder then
				return -- cleared while the model was being made
			end
			local part = original:Clone()
			part.Size = Vector3.new(mark.width / M, 0.05, mark.length / M)
			-- Lies along the slope of the road under it.
			local function height(x: number, z: number): number
				local s = Surface.sample(piece, x, z)
				return if s then s.height - piece.frame.y else 0
			end
			local forward, right = vector.create(math.sin(mark.heading), 0, math.cos(mark.heading)), vector.create(math.cos(mark.heading), 0, -math.sin(mark.heading))
			local h = height(mark.x, mark.z)
			local pitch = math.atan((height(mark.x + forward.x, mark.z + forward.z) - height(mark.x - forward.x, mark.z - forward.z)) / 2)
			local roll = math.atan((height(mark.x + right.x, mark.z + right.z) - height(mark.x - right.x, mark.z - right.z)) / 2)
			-- Each a hair higher than the last, so marks that cross do not flicker.
			local lift = MARK_LIFT + (i % 12) * 0.0015
			part.CFrame = origin * frameOf(mark.x, h + lift, mark.z, mark.heading) * CFrame.Angles(pitch, 0, roll) * CFrame.new(0, -0.025, 0)
			part.Parent = folder
		end)
	end

	for _, sign in dressing.signs do
		table.insert(jobs, function()
			local part = Instance.new("Part")
			part.Name = "SignText"
			part.Size = Vector3.new(sign.width / M, sign.height / M, 0.02)
			part.CFrame = origin * frameOf(sign.x, sign.y, sign.z, sign.heading)
			part.Transparency = 1
			part.Anchored = true
			part.CanCollide = false
			part.CanQuery = false
			part.CanTouch = false
			part.CastShadow = false
			local gui = Instance.new("SurfaceGui")
			gui.Face = Enum.NormalId.Front
			gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
			gui.PixelsPerStud = if sign.isSmall then 60 elseif sign.width > 2 then 24 else 90
			gui.LightInfluence = 1
			gui.MaxDistance = if sign.isSmall then 260 else 1200
			gui.Adornee = part
			gui.Parent = part
			local label = Instance.new("TextLabel")
			label.BackgroundTransparency = 1
			label.Size = UDim2.fromScale(1, 1)
			label.Text = sign.text
			label.TextScaled = true
			label.FontFace = if sign.font then Font.fromEnum((Enum.Font :: any)[sign.font]) else Font.new("rbxasset://fonts/families/TitilliumWeb.json", Enum.FontWeight.Bold)
			label.TextColor3 = if sign.dark then Color3.fromRGB(245, 245, 240) else Color3.fromRGB(20, 20, 22)
			label.Parent = gui
			part.Parent = folder
		end)
	end

	-- The world may have shifted while this was waiting; build() checks and starts over.
	return function(): boolean
		return self.originX == originX and self.originZ == originZ
	end
end

local function clear(self: World, node: Node)
	self.active[node] = nil
	if node.folder then
		node.folder:Destroy();
		(node.ground :: Folder):Destroy()
	end
	node.folder, node.ground, node.jobs = nil, nil, nil
	node.isReady = false
	for _, part in node.fine do
		part:Destroy()
	end
	for _, light in node.lights do
		Lamps.remove(light)
	end
	node.lights, node.wetAs, node.puddles = {}, nil, nil
	node.signals, node.lamps, node.windows, node.fine, node.breaks, node.glows = {}, {}, {}, {}, {}, {}
	node.shown = 0
end

local function lightUp(self: World, node: Node)
	local night = self.isNight
	for i, part in node.lamps do
		part.Material = if night then Enum.Material.Neon else Enum.Material.SmoothPlastic
		part.Color = if night then Color3.fromRGB(255, 214, 160) else Looks.Lamp.color
		local light = part:FindFirstChildOfClass("SpotLight")
		if light and not night then
			Lamps.remove(light)
			local at = table.find(node.lights, light)
			if at then
				table.remove(node.lights, at)
			end
			light:Destroy()
		elseif night and not light and (not isPhone or i % 2 == 0) then
			local new = Instance.new("SpotLight")
			new.Face = Enum.NormalId.Bottom
			new.Angle = 130
			-- Those of the highway are higher up.
			new.Range = if part.Size.X > 10 then 70 else 52
			new.Brightness = if part.Size.X > 10 then 3 else 2.6
			new.Color = Color3.fromRGB(255, 206, 150)
			new.Parent = part
			Lamps.add(new, part)
			table.insert(node.lights, new)
		end
	end
	for _, part in node.glows do
		part.Material = if night then Enum.Material.Neon else Enum.Material.SmoothPlastic
	end
	for _, part in node.windows do
		part.Material = if night then Enum.Material.Neon else Looks[part.Name].material
		local isShop = part.Name == "ShopWall"
		part.Color = if night then (if isShop then Color3.fromRGB(150, 112, 66) else Color3.fromRGB(214, 164, 96)) else Looks[part.Name].color
	end
end

-- One worker builds the queue, nearest pieces first.
local function build(self: World)
	if self.isBuilding then
		return
	end
	self.isBuilding = true
	task.spawn(function()
		while #self.queue > 0 do
			local node = table.remove(self.queue, 1) :: Node
			if not self.active[node] or node.isReady then
				continue
			end
			local isCurrent = plan(self, node)
			local jobs = node.jobs :: { () -> () }
			local started = os.clock()
			local finished = true
			for i, job in jobs do
				if not self.active[node] or not isCurrent() then
					finished = false
					break
				end
				local ok, message = pcall(job)
				if not ok and not self.problem then
					self.problem = tostring(message)
					warn(`Slipstream Streets: part of the road could not be built. If this is a published game, turn on "Allow Mesh / Image APIs". {message}`)
				end
				if i == 1 and node.folder then
					-- The road itself shows first, then what stands beside it.
					(node.folder :: Folder).Parent = self.folder;
					(node.ground :: Folder).Parent = self.groundFolder
				end
				if os.clock() - started > (if self.isFilm then 0.02 else BUDGET) then
					task.wait()
					started = os.clock()
				end
			end
			if finished and self.active[node] and isCurrent() then
				node.isReady = true
				node.jobs = nil
				self.signalState = ""
				if self.isNight then
					lightUp(self, node)
				end
			elseif self.active[node] then
				-- The world moved under it. Throw the half-built piece away and queue it again.
				clear(self, node)
				self.active[node] = true
				table.insert(self.queue, 1, node)
			end
		end
		self.isBuilding = false
	end)
end

local function childOf(self: World, node: Node, i: number): Node
	local child = node.children[i]
	if not child then
		local new: Node = {
			piece = Route.next(node.piece.exits[i], self.leftHand), parent = node, entry = i, children = {}, features = {},
			sink = if i > 1 then (node.sink + 0.03) % 0.09 else node.sink, isReady = false, signals = {}, lights = {}, lamps = {}, windows = {}, breaks = {}, glows = {}, fine = {}, isNear = false, shown = 0,
		}
		node.children[i] = new
		return new
	end
	return child
end

-- For traffic, which plans further ahead than the road is built.
World.child = childOf

-- Pieces within reach of the current one, with their distance along the road.
local function gather(self: World, extra: number): { [Node]: number }
	local found: { [Node]: number } = {}
	local function forward(node: Node, distance: number, limit: number)
		found[node] = distance
		local stop = distance + node.piece.path.length
		for i, exit in node.piece.exits do
			local reach = if exit.isSide and not self.isFilm then math.min(limit, stop + ASIDE) else limit
			if stop < reach + extra then
				forward(childOf(self, node, i), stop, reach)
			end
		end
	end
	forward(self.current, 0, if self.isFilm then 5000 else AHEAD)

	-- Back the way the car came, with the turnings it did not take.
	local node: Node, distance = self.current, 0
	while node.parent and (distance < BEHIND + extra or self.isFilm) do
		local parent = node.parent :: Node
		distance += parent.piece.path.length
		found[parent] = math.min(found[parent] or math.huge, distance)
		for i in parent.piece.exits do
			if i ~= node.entry and (distance < ASIDE + extra or self.isFilm) then
				local other = childOf(self, parent, i)
				if not found[other] then
					forward(other, distance, distance + (if self.isFilm then 5000 else ASIDE - 60))
				end
			end
		end
		node = parent
	end
	return found
end

local function contains(node: Node, x: number, z: number): (boolean, boolean)
	local lx, lz = Route.toLocal(node.piece.frame, x, z)
	local s = Surface.sample(node.piece, lx, lz)
	return s ~= nil, s ~= nil and s.isRoad
end

-- x, z: the car in physics metres. Call often; it does little unless the car has reached another piece.
-- Water stands where the road is lowest: along the edge, and in the ruts.
local function puddle(self: World, node: Node, rng: Random): BasePart?
	local piece = node.piece
	local profile = Profiles.list[piece.profile]
	local side = if rng:NextNumber() < 0.5 then -1 else 1
	local out = if rng:NextNumber() < 0.6 then profile.median / 2 + profile.laneWidth * profile.lanes - 0.35 else profile.median / 2 + profile.laneWidth * (rng:NextInteger(1, profile.lanes) - 0.5) + 0.8 * side
	local s = rng:NextNumber(4, piece.path.length - 4)
	local ax, ay, az, h = Shapes.at(piece.path, s, out * side)
	local at = self:frame(piece) * frameOf(ax, ay, az, h)
	local x, z = at.X * M, -at.Z * M
	local wide, long = rng:NextNumber(0.35, 0.8), rng:NextNumber(0.9, 2.6)
	-- Lies on the road as the road lies there.
	local along, across = at.LookVector, at.RightVector
	local function high(a: number, b: number): number
		local px, pz = x + along.X * a + across.X * b, z - along.Z * a - across.Z * b
		return (self:ground(px, pz))
	end
	local up, down, left, right, middle = high(long / 2, 0), high(-long / 2, 0), high(0, -wide / 2), high(0, wide / 2), high(0, 0)
	if math.abs(up + down - 2 * middle) > 0.02 or math.abs(right - left) > 0.05 then
		return nil -- too crooked for water to stay
	end
	local part = Instance.new("Part")
	part.Name = "Water"
	part.Anchored = true
	part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = false, false, false, false
	part.Material = Enum.Material.SmoothPlastic
	part.Color = Color3.fromRGB(34, 38, 44)
	part.Reflectance = 0.42
	local shape = Instance.new("SpecialMesh")
	shape.MeshType = Enum.MeshType.Sphere
	shape.Parent = part
	part.Size = Vector3.new(wide, 0.05, long) / M
	local ahead = Vector3.new(along.X, 0, along.Z).Unit * long + Vector3.new(0, up - down, 0)
	local aside = Vector3.new(across.X, 0, across.Z).Unit * wide + Vector3.new(0, right - left, 0)
	part.CFrame = CFrame.fromMatrix(Vector3.new(at.X, (middle + self.lift + 0.004) / M, at.Z), aside.Unit, aside:Cross(ahead).Unit)
	return part
end

-- Puts the weather on a stretch of road. level: 0 to 1, how wet.
local function soak(self: World, node: Node, level: number)
	node.wetAs = level
	local folder, piece = node.folder, node.piece
	if not folder or (piece.part == "Tunnel" and not self.isFilm) then
		return
	end
	for _, part in (folder :: Folder):GetChildren() do
		local wet = WET[part.Name]
		if wet then
			local look, it = Looks[part.Name], part :: BasePart
			it.Color = look.color:Lerp(Color3.new(0, 0, 0), (1 - wet[1]) * level)
			it.Reflectance = (look.reflectance or 0) + wet[2] * level
		end
	end
	if level >= 0.3 and not node.puddles and piece.profile ~= "Ramp" and Quality.share > 0.4 then
		local list, rng = {}, Random.new(math.floor(math.abs(piece.middleX * 13 + piece.middleZ * 7)) % 1e6)
		for _ = 1, PUDDLES do
			local ok, part = pcall(puddle, self, node, rng)
			if ok and part then
				table.insert(list, part)
				part.Parent = folder
			end
		end
		node.puddles = list
	end
	for _, part in node.puddles or {} do
		part.Transparency = 1 - 0.72 * math.clamp((level - 0.2) / 0.6, 0, 1)
	end
end

function World.update(self: World, x: number, z: number)
	local lx, lz = x + self.originX, z + self.originZ
	local inside, onRoad = contains(self.current, lx, lz)
	if not onRoad then
		-- Another road wins if the car is on its asphalt, or if this piece has been left altogether.
		local best: Node? = nil
		for node in self.active do
			local isIn, isOn = contains(node, lx, lz)
			if isOn then
				best = node
				break
			elseif isIn and not inside and not best then
				best = node
			end
		end
		if best then
			self.current = best
		end
	end

	local wanted = gather(self, 0)
	local kept = gather(self, KEEP)
	for node in self.active do
		if not kept[node] then
			clear(self, node)
		end
	end
	-- One stretch a time takes on the weather.
	local level = math.floor(self.wet * 12 + 0.5) / 12
	for node in self.active do
		if node.isReady and (node.wetAs or 0) ~= level then
			soak(self, node, level)
			break
		end
	end
	-- Small things come and go a few at a time, so that nobody notices and no frame has much to do.
	local left = TURNOVER
	for node in self.active do
		local near = (kept[node] or math.huge) < NEAR * (0.4 + 0.6 * Quality.share) + (if node.isNear then 25 else 0)
		if near ~= node.isNear then
			node.isNear, node.shown = near, 0
		end
		local fine, folder = node.fine, node.folder
		while left > 0 and folder and node.shown < #fine do
			node.shown += 1
			local part = fine[node.shown]
			local parent: Instance? = if near then folder else nil
			if part.Parent ~= parent then
				part.Parent = parent
				left -= 1
			end
		end
	end
	local added = false
	for node in wanted do
		if not self.active[node] then
			self.active[node] = true
			table.insert(self.queue, node)
			added = true
		end
	end
	if added then
		table.sort(self.queue, function(a, b)
			return (wanted[a] or kept[a] or math.huge) < (wanted[b] or kept[b] or math.huge)
		end)
		build(self)
	end

	local px, pz = math.round(x / 57.344) * 57.344, math.round(z / 57.344) * 57.344
	if math.abs(x - self.hillX) + math.abs(z - self.hillZ) > 4 then
		self.hillX, self.hillZ = x, z
		local middle = CFrame.new(x / M, 0, -z / M)
		for _, hill in self.hills do
			hill.part.CFrame = middle * hill.offset
		end
	end
	if px ~= self.plainX or pz ~= self.plainZ then
		self.plainX, self.plainZ = px, pz
		for _, p in self.plain do
			p.part.CFrame = CFrame.new(px / M + p.x, Profiles.PLAIN / M - 2.15, -pz / M + p.z)
		end
	end
end

-- Takes it all away.
function World.destroy(self: World)
	table.clear(self.queue)
	for node in self.active do
		clear(self, node)
	end
	self.folder:Destroy()
	self.groundFolder:Destroy()
end

-- The exit that led onto the road a little way back, for somebody who wants to come here. nil at the beginning.
function World.place(self: World): Route.Exit?
	local node = self.current
	for _ = 1, 3 do
		node = node.parent or node
	end
	return if node.parent then node.parent.piece.exits[node.entry] else self.from
end

-- Goes down the road until a point, in metres that never shift, for somebody who came in behind it. Returns whether
-- it was found.
function World.seek(self: World, x: number, z: number): boolean
	local layer: { Node } = { self.root }
	for _ = 1, 7 do
		local after: { Node } = {}
		for _, node in layer do
			local _, isOn = contains(node, x, z)
			if isOn then
				self.current = node
				return true
			end
			for i in node.piece.exits do
				table.insert(after, childOf(self, node, i))
			end
		end
		layer = after
	end
	return false
end

-- Moves everything so the car is back in the middle. Returns how far to move the car, in studs, or nil.
function World.shift(self: World, x: number, z: number): Vector3?
	if math.abs(x) < SHIFT_AT and math.abs(z) < SHIFT_AT then
		return nil
	end
	local dx, dz = math.round(x), math.round(z)
	self.originX += dx
	self.originZ += dz
	local move = Vector3.new(-dx / M, 0, dz / M)
	local parts, frames = {}, {}
	for node in self.active do
		for _, holder in { node.folder, node.ground } do
			for _, part in (holder :: any):GetChildren() do
				table.insert(parts, part)
				table.insert(frames, part.CFrame + move)
			end
		end
		for _, part in node.fine do
			if not part.Parent then
				part.CFrame += move
			end
		end
	end
	workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
	return move
end

-- The exact ground under a point, in physics metres. The wheels ask this four times a step.
function World.ground(self: World, x: number, z: number): (number, number, number)
	local lx, lz = x + self.originX, z + self.originZ
	local best: Surface.Sample? = nil
	local function try(node: Node)
		if best and best.isRoad then
			return
		end
		local px, pz = Route.toLocal(node.piece.frame, lx, lz)
		local s = Surface.sample(node.piece, px, pz, node.features)
		if s and (not best or s.isRoad or s.height > best.height) then
			best = s
		end
	end
	local current = self.current
	try(current)
	if not best or not (best :: Surface.Sample).isRoad then
		for node in self.active do
			local p = node.piece
			local dx, dz = lx - p.middleX, lz - p.middleZ
			local reach = p.path.length / 2 + Profiles.EDGE + 5
			if node ~= current and dx * dx + dz * dz < reach * reach then
				try(node)
			end
		end
	end
	if best then
		return (best :: Surface.Sample).height, (best :: Surface.Sample).grip, (best :: Surface.Sample).rolling
	end
	return Profiles.PLAIN, 0.6, 0.03
end

-- How far down the road a point is from where the world begins, m. Turnings count as they come.
function World.progress(self: World, x: number, z: number): number
	local node: Node? = self.current
	local piece = self.current.piece
	local px, pz = Route.toLocal(piece.frame, x + self.originX, z + self.originZ)
	local way = math.clamp((Shapes.project(piece.path, px, pz)), 0, piece.path.length)
	while node and node.parent do
		node = node.parent :: Node
		way += node.piece.path.length
	end
	return way
end

-- The middle of the road at some distance along it, facing the way it goes, and how wide it is there. Nil when that is
-- not built yet, or when it is not certain which way it will go.
function World.along(self: World, way: number): (CFrame?, number)
	local node: Node = self.current
	local start = 0
	local up = node.parent
	while up do
		start += up.piece.path.length
		up = up.parent
	end
	for _ = 1, 6 do
		local piece = node.piece
		if way < start then
			return nil, 0
		elseif way <= start + piece.path.length then
			if piece.kind == "Cross" then
				return nil, 0
			end
			local x, y, z, h = Shapes.at(piece.path, way - start, 0)
			local profile = Profiles.list[piece.profile]
			return self:frame(piece) * frameOf(x, y, z, h), profile.median + profile.laneWidth * profile.lanes * 2 + 3
		end
		start += piece.path.length
		local child = node.children[1]
		if #piece.exits > 1 or not child or not self.active[child] then
			return nil, 0
		end
		node = child
	end
	return nil, 0
end

-- A safe place to put the car: its own lane, near where it is now. back: so many metres before that. lane: counted
-- from the middle, the first unless told otherwise.
function World.spawn(self: World, x: number, z: number, back: number?, lane: number?): CFrame
	local piece = self.current.piece
	local px, pz = Route.toLocal(piece.frame, x + self.originX, z + self.originZ)
	local s = math.clamp((Shapes.project(piece.path, px, pz)) - (back or 0), 4, piece.path.length - 4)
	local profile = Profiles.list[piece.profile]
	local d = if piece.profile == "Ramp" then 0
		else (profile.median / 2 + profile.laneWidth * (math.min(lane or 1, profile.lanes) - 0.5)) * (if self.leftHand then -1 else 1)
	local ax, ay, az, h = Shapes.at(piece.path, s, d)
	return self:frame(piece) * frameOf(ax, ay, az, h)
end

-- What kind of road the car is on.
function World.profile(self: World): string
	return self.current.piece.profile
end

-- What there is to see here, and which part of it. nil on an ordinary road.
function World.scene(self: World): (string?, string?)
	return self.current.piece.scene, self.current.piece.part
end

-- Whether a point, in physics metres, is inside a tunnel.
function World.isUnder(self: World, x: number, z: number): boolean
	local piece = self.current.piece
	if piece.scene ~= "Tunnel" then
		return false
	end
	local px, pz = Route.toLocal(piece.frame, x + self.originX, z + self.originZ)
	local t = Shapes.project(piece.path, px, pz) / piece.path.length
	return piece.part == "Tunnel" or (piece.part == "TunnelIn" and t > 0.66) or (piece.part == "TunnelOut" and t < 0.34)
end

-- True once the road around the car can be driven on.
function World.isReady(self: World): boolean
	return self.current.isReady
end

local GLOW = {
	Red = Color3.fromRGB(255, 48, 40), Amber = Color3.fromRGB(255, 176, 40), Green = Color3.fromRGB(60, 255, 140),
}

function World.updateSignals(self: World, now: number)
	local along, across = Signals.at(0, now), Signals.at(1, now)
	local state = along .. across
	if state == self.signalState then
		return
	end
	self.signalState = state
	for node in self.active do
		for _, s in node.signals do
			local name = string.sub(s.color, 7)
			local isOn = (if s.arm % 2 == 0 then along else across) == name
			s.part.Color = if isOn then GLOW[name] else Looks[s.color].color
			s.part.Material = if isOn then Enum.Material.Neon else Enum.Material.SmoothPlastic
		end
	end
end

-- Lamps and windows, once it gets dark or light. A black sky will do as well.
function World.updateNight(self: World)
	-- They come on at sunset already.
	local night = Lighting.ClockTime < 6.3 or Lighting.ClockTime > 17.3 or Lighting.Brightness < 1.75
	if night == self.isNight then
		return
	end
	self.isNight = night
	for node in self.active do
		lightUp(self, node)
	end
end

return World

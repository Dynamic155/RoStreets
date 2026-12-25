--!strict
-- Builds the modelled car from the mesh data in Shared/CarMesh and moves it with the chassis.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local EncodingService = game:GetService("EncodingService")

local Damage = require("./CarDamage")
local CarMesh = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("CarMesh")
local Livery = require(ReplicatedStorage.Shared:WaitForChild("Livery")) :: any
local MeshFactory = require("./MeshFactory")
local M = 0.28
local BUILDERS = 4 -- meshes in the making at once; editable ones are heavy on memory

type Look = { color: Color3, material: Enum.Material, reflectance: number?, transparency: number? }
local rgb = Color3.fromRGB
local Plastic, Metal = Enum.Material.SmoothPlastic, Enum.Material.Metal

local LOOKS: { [string]: Look } = {
	Paint = { color = rgb(226, 222, 230), material = Plastic, reflectance = 0.1 },
	Glass = { color = rgb(20, 26, 30), material = Enum.Material.Glass, reflectance = 0.1, transparency = 0.5 },
	Trim = { color = rgb(15, 15, 16), material = Enum.Material.Fabric },
	Plastic = { color = rgb(28, 28, 30), material = Plastic },
	Chrome = { color = rgb(200, 202, 206), material = Metal, reflectance = 0.35 },
	PlasticGloss = { color = rgb(17, 17, 20), material = Plastic, reflectance = 0.12 },
	Interior = { color = rgb(30, 29, 34), material = Plastic },
	InteriorMid = { color = rgb(54, 51, 60), material = Enum.Material.Fabric },
	Carpet = { color = rgb(26, 26, 29), material = Enum.Material.Fabric },
	Seat = { color = rgb(38, 36, 42), material = Enum.Material.Fabric },
	SeatAccent = { color = rgb(72, 66, 84), material = Enum.Material.Fabric },
	Plush = { color = rgb(250, 236, 242), material = Enum.Material.Fabric },
	Glow = { color = rgb(255, 84, 168), material = Enum.Material.Neon },
	GaugeMark = { color = rgb(246, 236, 244), material = Enum.Material.Neon },
	Screen = { color = rgb(104, 62, 140), material = Enum.Material.Neon },
	Decal = { color = rgb(226, 132, 176), material = Plastic },
	Film = { color = rgb(240, 150, 194), material = Plastic },
	Banner = { color = rgb(18, 17, 21), material = Plastic, reflectance = 0.05 },
	Gauge = { color = rgb(10, 10, 11), material = Plastic, reflectance = 0.05 },
	Metal = { color = rgb(120, 122, 126), material = Metal },
	AlloyDark = { color = rgb(34, 34, 38), material = Metal, reflectance = 0.1 },
	Rubber = { color = rgb(20, 20, 21), material = Enum.Material.Rubber },
	Accent = { color = rgb(206, 70, 132), material = Plastic, reflectance = 0.04 },
	Plate = { color = rgb(225, 225, 218), material = Plastic },
	TailLight = { color = rgb(95, 8, 12), material = Plastic, reflectance = 0.08 },
	IndicatorLeft = { color = rgb(150, 80, 10), material = Plastic, reflectance = 0.08 },
	IndicatorRight = { color = rgb(150, 80, 10), material = Plastic, reflectance = 0.08 },
	ReverseLight = { color = rgb(180, 180, 180), material = Plastic, reflectance = 0.08 },
	Headlight = { color = rgb(200, 205, 210), material = Plastic, reflectance = 0.2 },
}

local CarBody = {}
CarBody.__index = CarBody

type Piece = { part: MeshPart, offset: CFrame }

-- What a crash can bend. Seats, wheels and dials keep their shape.
local SOFT = { Body = true, DoorLeft = true, DoorRight = true, Hood = true, Boot = true, PopLeft = true, PopRight = true }
local FIRM = { Seat = true, SeatAccent = true, Carpet = true, Gauge = true, GaugeMark = true, Plush = true, Screen = true }

-- Yields while the meshes are made.
function CarBody.new(car: Model, wheelNames: { string })
	local manifest = require(CarMesh:WaitForChild("Manifest")) :: any
	local folder = Instance.new("Folder")
	folder.Name = "Body"

	local groups: { [string]: { Piece } } = {}
	local byMaterial: { [string]: { MeshPart } } = {}
	local paint = car:GetAttribute("Paint")
	local left = #manifest.meshes
	local problem: string? = nil
	local paintColor = (paint or LOOKS.Paint.color) :: Color3
	local damage = Damage.new({ 
		low = vector.create(-1.04, 0.10, -2.40), high = vector.create(1.04, 1.30, 2.21), wide = 0.87, axles = { -1.51, 1.26 },
		picture = 1024, color = paintColor, rank = 1, seed = 1,
		livery = { size = Livery.size, palette = Livery.palette, runs = EncodingService:Base64Decode(buffer.fromstring(Livery.data)) },
	})

	local function add(group: string, part: MeshPart, center: Vector3)
		part.Parent = folder
		groups[group] = groups[group] or {}
		table.insert(groups[group], { part = part, offset = CFrame.new(center) })
	end

	local function build(entry: any)
		local ok, result, center = pcall(function(): (MeshPart, Vector3)
			return MeshFactory.fromText((require :: any)(CarMesh:WaitForChild(entry.name)))
		end)
		if ok then
			local part, look = result :: MeshPart, LOOKS[entry.material]
			part.Name = entry.name
			part.Color = if entry.material == "Paint" and paint then paint :: Color3 else look.color
			part.Material = look.material
			part.Reflectance = look.reflectance or 0
			part.Transparency = look.transparency or 0
			part.CastShadow = entry.material ~= "Glass"
			if SOFT[entry.group] and not FIRM[entry.material] then
				damage:add(part, entry.material, (require :: any)(CarMesh:WaitForChild(entry.name)), entry.group)
			end
			byMaterial[entry.material] = byMaterial[entry.material] or {}
			table.insert(byMaterial[entry.material], part)
			if entry.group == "Wheel" or entry.group == "Caliper" then
				for i, wheel in wheelNames do
					add(entry.group .. wheel, if i == 1 then part else part:Clone(), center)
				end
			else
				add(entry.group, part, center)
			end
		else
			problem = tostring(result)
		end
	end

	local nextMesh = 0
	for _ = 1, BUILDERS do
		task.spawn(function()
			while nextMesh < #manifest.meshes do
				nextMesh += 1
				build(manifest.meshes[nextMesh])
				left -= 1
			end
		end)
	end
	while left > 0 do
		task.wait()
	end
	if problem then
		warn(`RoStreets: some car meshes could not be built. If this is a published game, turn on "Allow Mesh / Image APIs". {problem}`)
	end
	damage:prime()
	-- Shown once the livery is on, so that no one sees a blank car.
	local start = os.clock()
	while not damage:isReady() and os.clock() - start < 10 do
		task.wait()
	end
	folder.Parent = car

	local pivots: { [string]: CFrame } = {}
	for group, p in manifest.pivots do
		pivots[group] = CFrame.new(p.x / M, p.y / M, -p.z / M)
	end
	return setmetatable({
		folder = folder,
		damage = damage,
		groups = groups,
		byMaterial = byMaterial,
		pivots = pivots,
		parts = {} :: { BasePart },
		frames = {} :: { CFrame },
	}, CarBody)
end

export type CarBody = typeof(CarBody.new(nil :: any, {}))

-- Queues a group at a frame. Everything moves at once in flush.
function CarBody.place(self: CarBody, group: string, frame: CFrame)
	for _, piece in self.groups[group] or {} do
		table.insert(self.parts, piece.part)
		table.insert(self.frames, frame * piece.offset)
	end
end

-- Turns a group about its hinge.
function CarBody.hinge(self: CarBody, group: string, origin: CFrame, turn: CFrame)
	local pivot = self.pivots[group]
	self:place(group, origin * pivot * turn * pivot:Inverse())
end

function CarBody.flush(self: CarBody)
	workspace:BulkMoveTo(self.parts, self.frames, Enum.BulkMoveMode.FireCFrameChanged)
	table.clear(self.parts)
	table.clear(self.frames)
end

return CarBody

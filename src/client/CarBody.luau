--!strict
-- Builds the modelled car from the mesh data in Shared/CarMesh and moves it with the chassis.
-- The meshes are made in code, so there is nothing to import or upload. A published game needs
-- "Allow Mesh / Image APIs" turned on in Experience Settings > Security.
local AssetService = game:GetService("AssetService")
local EncodingService = game:GetService("EncodingService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CarMesh = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("CarMesh")
local M = 0.28
local HEADER = 32
local BUILDERS = 4 -- meshes in the making at once; editable ones are heavy on memory

type Look = { color: Color3, material: Enum.Material, reflectance: number?, transparency: number? }
local rgb = Color3.fromRGB
local Plastic, Metal = Enum.Material.SmoothPlastic, Enum.Material.Metal

local LOOKS: { [string]: Look } = {
	Paint = { color = rgb(168, 20, 28), material = Plastic, reflectance = 0.14 },
	PaintDark = { color = rgb(80, 12, 16), material = Plastic, reflectance = 0.05 },
	Glass = { color = rgb(20, 26, 30), material = Enum.Material.Glass, reflectance = 0.1, transparency = 0.5 },
	Trim = { color = rgb(15, 15, 16), material = Enum.Material.Fabric },
	Plastic = { color = rgb(28, 28, 30), material = Plastic },
	Chrome = { color = rgb(200, 202, 206), material = Metal, reflectance = 0.35 },
	Interior = { color = rgb(38, 38, 41), material = Plastic },
	Carpet = { color = rgb(26, 26, 29), material = Enum.Material.Fabric },
	Seat = { color = rgb(74, 70, 66), material = Enum.Material.Fabric },
	Gauge = { color = rgb(10, 10, 11), material = Plastic, reflectance = 0.05 },
	Metal = { color = rgb(120, 122, 126), material = Metal },
	Alloy = { color = rgb(178, 181, 186), material = Metal, reflectance = 0.12 },
	Rubber = { color = rgb(20, 20, 21), material = Enum.Material.Rubber },
	Accent = { color = rgb(150, 18, 20), material = Plastic },
	Plate = { color = rgb(225, 225, 218), material = Plastic },
	TailLight = { color = rgb(95, 8, 12), material = Plastic, reflectance = 0.08 },
	IndicatorLeft = { color = rgb(150, 80, 10), material = Plastic, reflectance = 0.08 },
	IndicatorRight = { color = rgb(150, 80, 10), material = Plastic, reflectance = 0.08 },
	ReverseLight = { color = rgb(180, 180, 180), material = Plastic, reflectance = 0.08 },
	Headlight = { color = rgb(200, 205, 210), material = Plastic, reflectance = 0.2 },
}

-- Reads what tools/car_export.py wrote. Returns positions around the mesh's middle, in studs.
local function decode(text: string): ({ Vector3 }, { Vector3 }, { { number } }, Vector3, Vector3)
	local data = EncodingService:Base64Decode(buffer.fromstring(text))
	local corners, triangles = buffer.readu32(data, 0), buffer.readu32(data, 4)
	local function header(i: number): Vector3
		return Vector3.new(buffer.readf32(data, i), buffer.readf32(data, i + 4), buffer.readf32(data, i + 8)) / M
	end
	local low, size = header(8), header(20)
	local positions = table.create(corners) :: { Vector3 }
	local normals = table.create(corners) :: { Vector3 }
	local faces = table.create(triangles) :: { { number } }
	local at = HEADER
	for i = 1, corners do
		positions[i] = Vector3.new(
			(buffer.readu16(data, at) / 65535 - 0.5) * size.X,
			(buffer.readu16(data, at + 2) / 65535 - 0.5) * size.Y,
			(buffer.readu16(data, at + 4) / 65535 - 0.5) * size.Z
		)
		at += 6
	end
	for i = 1, corners do
		normals[i] = Vector3.new(buffer.readi8(data, at), buffer.readi8(data, at + 1), buffer.readi8(data, at + 2)).Unit
		at += 3
	end
	for i = 1, triangles do
		faces[i] = { buffer.readu16(data, at) + 1, buffer.readu16(data, at + 2) + 1, buffer.readu16(data, at + 4) + 1 }
		at += 6
	end
	return positions, normals, faces, low + size / 2, size
end

local function buildMesh(name: string): (MeshPart, Vector3)
	local positions, normals, faces, center = decode((require :: any)(CarMesh:WaitForChild(name)))
	local mesh = AssetService:CreateEditableMesh()
	assert(mesh, "no memory left for the car's meshes")
	local vertexIds = mesh:BatchAdd(Enum.MeshAttribute.Vertex, positions)
	local normalIds = mesh:BatchAdd(Enum.MeshAttribute.Normal, normals)
	local corners, shading = table.create(#faces), table.create(#faces)
	for i, f in faces do
		corners[i] = { vertexIds[f[1]], vertexIds[f[2]], vertexIds[f[3]] }
		shading[i] = { normalIds[f[1]], normalIds[f[2]], normalIds[f[3]] }
	end
	mesh:BatchSetFaceAttributes(mesh:BatchAdd(Enum.MeshAttribute.Face, corners), shading)

	-- A finished mesh costs far less memory once it is no longer editable.
	local content = Content.fromObject(mesh)
	local ok, result, sealed = pcall(function()
		return AssetService:CreateDataModelContentAsync(content)
	end)
	local isSealed = ok and result == Enum.CreateContentResult.Success
	local part = AssetService:CreateMeshPartAsync(
		if isSealed then sealed else content,
		{ CollisionFidelity = Enum.CollisionFidelity.Box }
	)
	if isSealed then
		mesh:Destroy()
	end
	return part, center
end

local CarBody = {}
CarBody.__index = CarBody

type Piece = { part: MeshPart, offset: CFrame }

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

	local function add(group: string, part: MeshPart, center: Vector3)
		part.Parent = folder
		groups[group] = groups[group] or {}
		table.insert(groups[group], { part = part, offset = CFrame.new(center) })
	end

	local function build(entry: any)
		local ok, result, center = pcall(buildMesh, entry.name)
		if ok then
			local part, look = result :: MeshPart, LOOKS[entry.material]
			part.Name = entry.name
			part.Color = if entry.material == "Paint" and paint then paint :: Color3 else look.color
			part.Material = look.material
			part.Reflectance = look.reflectance or 0
			part.Transparency = look.transparency or 0
			part.CastShadow = entry.material ~= "Glass"
			part.Anchored = true
			part.CanCollide = false
			part.CanQuery = false
			part.CanTouch = false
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
	folder.Parent = car

	local pivots: { [string]: CFrame } = {}
	for group, p in manifest.pivots do
		pivots[group] = CFrame.new(p.x / M, p.y / M, -p.z / M)
	end
	return setmetatable({
		folder = folder,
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

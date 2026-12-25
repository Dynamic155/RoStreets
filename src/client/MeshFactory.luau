--!strict
-- Makes MeshParts from plain numbers, so models live in the code and nothing has to be uploaded.
-- A published game needs "Allow Mesh / Image APIs" turned on in Experience Settings > Security.
local AssetService = game:GetService("AssetService")
local EncodingService = game:GetService("EncodingService")

local MeshFactory = {}
local M = 0.28
local HEADER = 32

-- Swaps an editable object for a finished copy, which costs far less memory.
local function seal(object: Object): (any, boolean)
	local content = Content.fromObject(object)
	local ok, result, sealed = pcall(function()
		return AssetService:CreateDataModelContentAsync(content)
	end)
	if ok and result == Enum.CreateContentResult.Success then
		return sealed, true
	end
	return content, false
end

-- positions are in studs around the mesh's own middle.
local function make(positions: { Vector3 }, normals: { Vector3 }, faces: { { number } }): MeshPart
	local mesh = AssetService:CreateEditableMesh()
	assert(mesh, "no memory left for meshes")
	local vertexIds = mesh:BatchAdd(Enum.MeshAttribute.Vertex, positions)
	local normalIds = mesh:BatchAdd(Enum.MeshAttribute.Normal, normals)
	local corners, shading = table.create(#faces), table.create(#faces)
	for i, f in faces do
		corners[i] = { vertexIds[f[1]], vertexIds[f[2]], vertexIds[f[3]] }
		shading[i] = { normalIds[f[1]], normalIds[f[2]], normalIds[f[3]] }
	end
	mesh:BatchSetFaceAttributes(mesh:BatchAdd(Enum.MeshAttribute.Face, corners), shading)
	local content, isSealed = seal(mesh)
	local part = AssetService:CreateMeshPartAsync(content, { CollisionFidelity = Enum.CollisionFidelity.Box })
	if isSealed then
		mesh:Destroy()
	end
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	return part
end

-- Reads what the scripts in tools/ write. Returns the part and where its middle belongs. Yields.
function MeshFactory.fromText(text: string): (MeshPart, Vector3)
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
	return make(positions, normals, faces), low + size / 2
end

-- From a mesh in the car's frame: metres, z forward. Yields.
function MeshFactory.fromMesh(mesh: { positions: { vector }, normals: { vector }, faces: { { number } } }): (MeshPart, Vector3)
	local low: Vector3, high: Vector3 = Vector3.one * math.huge, Vector3.one * -math.huge
	local positions = table.create(#mesh.positions) :: { Vector3 }
	local normals = table.create(#mesh.normals) :: { Vector3 }
	for i, p in mesh.positions do
		local q = Vector3.new(p.x / M, p.y / M, -p.z / M)
		positions[i] = q
		low = low:Min(q) :: Vector3
		high = high:Max(q) :: Vector3
		local n = mesh.normals[i]
		normals[i] = Vector3.new(n.x, n.y, -n.z)
	end
	local center = (low + high) / 2
	for i, p in positions do
		positions[i] = p - center
	end
	local faces = table.create(#mesh.faces) :: { { number } }
	for i, f in mesh.faces do
		faces[i] = { f[1], f[3], f[2] } -- the mirror flips the winding
	end
	return make(positions, normals, faces), center
end

-- From a picture written by tools/textures.py. Yields.
function MeshFactory.decal(picture: { size: number, dark: { number }, light: { number }, pixels: string }): Decal
	local packed = EncodingService:Base64Decode(buffer.fromstring(picture.pixels))
	local count = picture.size * picture.size
	local pixels = buffer.create(count * 4)
	local shades = {}
	for s = 0, 15 do
		local t = s / 15
		shades[s] = {}
		for c = 1, 3 do
			shades[s][c] = math.round(picture.dark[c] + (picture.light[c] - picture.dark[c]) * t)
		end
	end
	for i = 0, count - 1 do
		local v = buffer.readu8(packed, i)
		local shade = shades[v % 16]
		buffer.writeu8(pixels, i * 4, shade[1])
		buffer.writeu8(pixels, i * 4 + 1, shade[2])
		buffer.writeu8(pixels, i * 4 + 2, shade[3])
		buffer.writeu8(pixels, i * 4 + 3, v // 16 * 17)
	end
	local size = Vector2.new(picture.size, picture.size)
	local image = AssetService:CreateEditableImage({ Size = size })
	assert(image, "no memory left for pictures")
	image:WritePixelsBuffer(Vector2.zero, size, pixels)
	-- The decal keeps using the image, so it stays alive.
	local decal = AssetService:CreateDecalAsync({ TextureContent = Content.fromObject(image) })
	decal.Face = Enum.NormalId.Top
	return decal
end

return MeshFactory

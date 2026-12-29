--!strict
-- Makes MeshParts from plain numbers, so models live in the code and nothing has to be uploaded.
-- A published game needs "Allow Mesh / Image APIs" turned on in Experience Settings > Security.
local AssetService = game:GetService("AssetService")
local EncodingService = game:GetService("EncodingService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Shape = require(ReplicatedStorage:WaitForChild("Shared").Damage.Shape)

local MeshFactory = {}
local M = 0.28
local HEADER = 32
local TRIES = 9 -- of making a mesh, while a crowd of others is being made and the memory for it is short
local MOST = if UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled then 4 else 6 -- meshes open at once. Roblox gives a device room for about eight.
local PATIENCE = 3 -- s to queue for a place before asking Roblox anyway
local CALM = 60 -- s without a refusal before trying one more at once again
local PAD = 0.3 -- m around a mesh that may bend, so that its bounds never change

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

-- Called when the device has no memory left for editable meshes. Should free some.
MeshFactory.onPressure = nil :: (() -> ())?

-- Everything that makes meshes shares these places: cars, traffic, the road and dents. Asking Roblox for more than fits
-- gets nothing but a warning, so whoever comes too late waits for a place.
local room, used, refusedAt = MOST, 0, 0

-- How many meshes may stay open for the next dent. The rest of the room is for making new ones.
function MeshFactory.spare(): number
	return math.max(1, room - 2)
end

local function discard(mesh: EditableMesh)
	used = math.max(0, used - 1)
	mesh:Destroy()
end

-- Yields until there is a place.
local function newMesh(): EditableMesh
	local start = os.clock()
	while used >= room and os.clock() - start < PATIENCE do
		task.wait()
	end
	if room < MOST and os.clock() - refusedAt > CALM then
		room += 1
		refusedAt = os.clock()
	end
	used += 1
	local mesh = AssetService:CreateEditableMesh()
	if not mesh then
		used -= 1
		-- This device has less room than most.
		room = math.clamp(used, 2, room)
		refusedAt = os.clock()
		if MeshFactory.onPressure then
			MeshFactory.onPressure()
		end
	end
	assert(mesh, "no memory left for meshes")
	return mesh
end

local function fill(mesh: EditableMesh, positions: { Vector3 }, normals: { Vector3 }, faces: { { number } }, colors: { Color3 }?): (MeshPart, boolean)
	local vertexIds = mesh:BatchAdd(Enum.MeshAttribute.Vertex, positions)
	local normalIds = mesh:BatchAdd(Enum.MeshAttribute.Normal, normals)
	local corners, shading = table.create(#faces), table.create(#faces)
	for i, f in faces do
		corners[i] = { vertexIds[f[1]], vertexIds[f[2]], vertexIds[f[3]] }
		shading[i] = { normalIds[f[1]], normalIds[f[2]], normalIds[f[3]] }
	end
	local faceIds = mesh:BatchAdd(Enum.MeshAttribute.Face, corners)
	mesh:BatchSetFaceAttributes(faceIds, shading)
	if colors then
		-- Soft shading and colours baked into the corners. A model without them is only plainer.
		pcall(function()
			local colorIds = mesh:BatchAdd(Enum.MeshAttribute.Color, colors)
			local tinted = table.create(#faces)
			for i, f in faces do
				tinted[i] = { colorIds[f[1]], colorIds[f[2]], colorIds[f[3]] }
			end
			mesh:BatchSetFaceAttributes(faceIds, tinted)
		end)
	end
	local content, isSealed = seal(mesh)
	local part = AssetService:CreateMeshPartAsync(content, { CollisionFidelity = Enum.CollisionFidelity.Box })
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	return part, isSealed
end

-- positions are in studs around the mesh's own middle. Yields, and tries again if there is no room for it just now.
local function make(positions: { Vector3 }, normals: { Vector3 }, faces: { { number } }, colors: { Color3 }?): MeshPart
	local problem: any = nil
	for i = 1, TRIES do
		local mesh: EditableMesh? = nil
		local ok, part, isSealed = pcall(function(): (MeshPart, boolean)
			mesh = newMesh()
			return fill(mesh :: EditableMesh, positions, normals, faces, colors)
		end)
		if mesh then
			if not ok or isSealed then
				discard(mesh :: EditableMesh)
			else
				used -= 1 -- it stays open for good, and is not ours to wait for
			end
		end
		if ok then
			return part
		end
		problem = part
		if i < TRIES then
			task.wait(math.min(0.25 * i, 1.5))
		end
	end
	error(problem, 0)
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
	-- What is left is one byte of light for each corner, or three of colour.
	local colors: { Color3 }? = nil
	local rest = (buffer.len(data) - at) // math.max(corners, 1)
	if rest == 1 or rest == 3 then
		local found = table.create(corners) :: { Color3 }
		for i = 1, corners do
			if rest == 1 then
				local v = buffer.readu8(data, at)
				found[i] = Color3.fromRGB(v, v, v)
			else
				found[i] = Color3.fromRGB(buffer.readu8(data, at), buffer.readu8(data, at + 1), buffer.readu8(data, at + 2))
			end
			at += rest
		end
		colors = found
	end
	return make(positions, normals, faces, colors), low + size / 2
end

function MeshFactory.shape(text: string): Shape.Shape
	return Shape.decode(EncodingService:Base64Decode(buffer.fromstring(text)))
end

-- A mesh that is still open for changes.
export type Live = { mesh: EditableMesh, vertices: { any }, normals: { any } }

-- Numbers in metres to Roblox's own, around the middle of the shape.
local function convert(shape: Shape.Shape, positions: { vector }, normals: { vector }): ({ Vector3 }, { Vector3 })
	local middle = (shape.low + shape.high) / 2
	local points, turns = table.create(#positions) :: { Vector3 }, table.create(#normals) :: { Vector3 }
	for i, p in positions do
		local q = (p - middle) / M
		points[i] = Vector3.new(q.x, q.y, q.z)
		local n = normals[i]
		turns[i] = Vector3.new(n.x, n.y, n.z)
	end
	return points, turns
end

-- Moves the points of a mesh that is still open. Shows at once.
function MeshFactory.bend(live: Live, shape: Shape.Shape, positions: { vector }, normals: { vector })
	local points, turns = convert(shape, positions, normals)
	live.mesh:BatchSetValues(live.vertices, points)
	live.mesh:BatchSetValues(live.normals, turns)
end

local function show(part: MeshPart, content: Content)
	local fresh = AssetService:CreateMeshPartAsync(content, { CollisionFidelity = Enum.CollisionFidelity.Box })
	part:ApplyMesh(fresh)
	part.Size = fresh.Size
	fresh:Destroy()
end

local function lay(mesh: EditableMesh, part: MeshPart, shape: Shape.Shape, positions: { vector }, normals: { vector }): Live
	local points, turns = convert(shape, positions, normals)
	local vertices = mesh:BatchAdd(Enum.MeshAttribute.Vertex, points)
	local normalIds = mesh:BatchAdd(Enum.MeshAttribute.Normal, turns)
	local corners, shading = table.create(#shape.faces), table.create(#shape.faces)
	for i, f in shape.faces do
		corners[i] = { vertices[f[1]], vertices[f[2]], vertices[f[3]] }
		shading[i] = { normalIds[f[1]], normalIds[f[2]], normalIds[f[3]] }
	end
	local faces = mesh:BatchAdd(Enum.MeshAttribute.Face, corners)
	mesh:BatchSetFaceAttributes(faces, shading)
	local uvs, uses = shape.uvs, shape.corners
	if uvs and uses then
		local places = table.create(#uvs) :: { Vector2 }
		for i, uv in uvs do
			places[i] = Vector2.new(uv.x, uv.y)
		end
		local ids = mesh:BatchAdd(Enum.MeshAttribute.UV, places)
		local wrapped = table.create(#uses)
		for i, u in uses do
			wrapped[i] = { ids[u[1]], ids[u[2]], ids[u[3]] }
		end
		mesh:BatchSetFaceAttributes(faces, wrapped)
	end
	-- Specks too small to see in two far corners hold the bounds, and so the middle, where they are.
	local size = shape.high - shape.low
	local corner = Vector3.new(size.x / 2 + PAD, size.y / 2 + PAD, size.z / 2 + PAD) / M
	for _, at in { corner, -corner } do
		local a, b, c = mesh:AddVertex(at), mesh:AddVertex(at * 0.9999), mesh:AddVertex(at * Vector3.new(0.9999, 1, 1))
		mesh:AddTriangle(a, b, c)
	end
	show(part, Content.fromObject(mesh))
	return { mesh = mesh, vertices = vertices, normals = normalIds }
end

-- Gives a part a new mesh that stays open for changes. Yields.
function MeshFactory.open(part: MeshPart, shape: Shape.Shape, positions: { vector }, normals: { vector }): Live
	local mesh = newMesh()
	local ok, live = pcall(lay, mesh, part, shape, positions, normals)
	if not ok then
		-- Left open it would take up its place for the rest of the game.
		discard(mesh)
		error(live, 0)
	end
	return live
end

-- For a mesh that is no longer needed.
function MeshFactory.drop(live: Live)
	discard(live.mesh)
end

-- Closes a mesh for changes, which frees most of its memory. It keeps its looks. Returns whether that worked. Yields.
function MeshFactory.close(part: MeshPart, live: Live): boolean
	local content, isSealed = seal(live.mesh)
	if isSealed then
		show(part, content)
		discard(live.mesh)
	end
	return isSealed
end

-- Gives a part the mesh of another one, at once.
function MeshFactory.wear(part: MeshPart, other: MeshPart)
	part:ApplyMesh(other)
	part.Size = other.Size
end

-- A few faces of a shape as a part of their own. positions: of the whole shape as it is now. Returns the part and
-- where its middle was, in m. Yields.
function MeshFactory.cut(positions: { vector }, normals: { vector }, vertices: { number }, faces: { { number } }): (MeshPart, vector)
	local low: vector, high: vector = vector.one * math.huge, vector.one * -math.huge
	for _, i in vertices do
		low = vector.min(low, positions[i]) :: vector
		high = vector.max(high, positions[i]) :: vector
	end
	local middle = (low + high) / 2
	local index: { [number]: number } = {}
	local points: { Vector3 }, turns: { Vector3 } = {}, {}
	for k, i in vertices do
		local q, n = (positions[i] - middle) / M, normals[i]
		index[i] = k
		points[k], turns[k] = Vector3.new(q.x, q.y, q.z), Vector3.new(n.x, n.y, n.z)
	end
	local own = table.create(#faces) :: { { number } }
	for k, f in faces do
		own[k] = { index[f[1]], index[f[2]], index[f[3]] }
	end
	return make(points, turns, own), middle
end

-- From a mesh in the car's frame: metres, z forward. Yields.
function MeshFactory.fromMesh(mesh: { positions: { vector }, normals: { vector }, faces: { { number } } }, colors: { Color3 }?): (MeshPart, Vector3)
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
	return make(positions, normals, faces, colors), center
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

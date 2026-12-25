--!strict
-- Bends the meshes of one vehicle and shows its battered paint. The maths is in Shared/Damage.
-- Meshes are rebuilt one after the other in the background, so a crash does not stall the game. The ones hit last
-- stay open for changes, which makes the next dent instant; older ones are closed to save memory.
local AssetService = game:GetService("AssetService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Dent = require(Shared.Damage.Dent)
local Paintwork = require(Shared.Damage.Paintwork)
local Shape = require(Shared.Damage.Shape)
local MeshFactory = require("./MeshFactory")

local isPhone = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
local OPEN = if isPhone then 4 else 16 -- meshes left open
local PICTURES = if isPhone then 3 else 8 -- cars with their own paint picture
local EDGE = { 0.12, 0.17 } -- m, longest edge of a mesh that can bend, for the player and for traffic
local BUDGET = 0.004 -- s of work before giving the game a frame
local ROWS = 14 -- rows of dirt drawn in a frame

type Piece = {
	part: MeshPart,
	material: string,
	text: string,
	center: vector,
	reach: number,
	positions: { vector }?,
	normals: { vector }?,
	waiting: { Dent.Dent },
	isBent: boolean,
	isQueued: boolean,
	isStale: boolean, -- shows a shape it no longer has
	isDressed: boolean, -- wears the picture
	live: MeshFactory.Live?,
	owner: any,
}
type Options = {
	low: vector, high: vector, -- bounds of the body, m
	axles: { number },
	picture: number, -- pixels along each side
	color: Color3,
	rank: number, -- 1 for the player, who goes first; 2 for traffic
	seed: number,
}

local CarDamage = {}
CarDamage.__index = CarDamage

local queue: { Piece } = {}
local open: { Piece } = {} -- oldest first
local isWorking = false
local pictures = 0

-- Every vehicle of a kind bends the same mesh, so the numbers are read once.
local shapes: { [string]: Shape.Shape } = {}
local function shapeOf(piece: Piece): Shape.Shape
	local shape = shapes[piece.text]
	if not shape then
		shape = Shape.refine(MeshFactory.shape(piece.text), EDGE[piece.owner.rank], 15000)
		shapes[piece.text] = shape
	end
	return shape
end

local function close(piece: Piece)
	local live = piece.live
	piece.live = nil
	if live then
		if piece.owner.isGone then
			live.mesh:Destroy()
		else
			MeshFactory.close(piece.part, live)
			piece.owner:dress(piece)
		end
	end
end

MeshFactory.onPressure = function()
	local old = open
	open = {}
	for _, piece in old do
		close(piece)
	end
end

local function work(piece: Piece)
	local owner = piece.owner
	local shape = shapeOf(piece)
	local paint = owner.paint
	if paint and piece.material == "Paint" and not shape.uvs then
		-- The bounds are the same for every vehicle of a kind, so its picture coordinates are too.
		shape.uvs, shape.corners = paint:wrap(shape.positions, shape.normals, shape.faces)
	end
	local positions = piece.positions or table.clone(shape.positions)
	local normals = piece.normals or table.clone(shape.normals)
	piece.positions, piece.normals = positions, normals
	local waiting = piece.waiting
	piece.waiting = {}
	local mustShow = piece.isStale or (paint ~= nil and piece.material == "Paint" and not piece.isDressed)
	piece.isStale = false
	for _, dent in waiting do
		if Dent.apply(dent, positions, normals, shape.positions, owner.half) > 0 then
			piece.isBent, mustShow = true, true
		end
	end
	if not mustShow then
		return
	end
	local live = piece.live
	if live then
		MeshFactory.bend(live, shape, positions, normals)
		local at = table.find(open, piece)
		if at then
			table.remove(open, at)
		end
	else
		local made = MeshFactory.open(piece.part, shape, positions, normals)
		if owner.isGone then
			made.mesh:Destroy()
			return
		end
		piece.live = made
		owner:dress(piece)
	end
	table.insert(open, piece)
	while #open > OPEN do
		close(table.remove(open, 1) :: Piece)
	end
end

local function run()
	if isWorking then
		return
	end
	isWorking = true
	task.spawn(function()
		local start = os.clock()
		while #queue > 0 do
			-- The player first, and paint before trim.
			local best, least = 1, math.huge
			for i, piece in queue do
				local rank = piece.owner.rank * 2 + (if piece.material == "Paint" then 0 else 1)
				if rank < least then
					best, least = i, rank
				end
			end
			local piece = table.remove(queue, best) :: Piece
			piece.isQueued = false
			if not piece.owner.isGone then
				local ok, problem = pcall(work, piece)
				if not ok then
					warn(`RoStreets: a part could not be bent. {problem}`)
				end
			end
			if os.clock() - start > BUDGET then
				task.wait()
				start = os.clock()
			end
		end
		isWorking = false
	end)
end

function CarDamage.new(options: Options)
	return setmetatable({
		options = options,
		rank = options.rank,
		half = math.max(options.high.z, -options.low.z),
		pieces = {} :: { Piece },
		paint = nil :: Paintwork.Paintwork?,
		image = nil :: EditableImage?,
		isGone = false,
		dirt = 0, -- wanted; the picture follows in steps
		sweep = nil :: number?, -- the row that is being redrawn
	}, CarDamage)
end

export type CarDamage = typeof(CarDamage.new(nil :: any))

-- text: the mesh data the part was made from.
function CarDamage.add(self: CarDamage, part: MeshPart, material: string, text: string)
	table.insert(self.pieces, {
		part = part, material = material, text = text, center = vector.zero, reach = 0,
		positions = nil, normals = nil, waiting = {}, isBent = false, isQueued = false, isStale = false, isDressed = false, live = nil, owner = self,
	})
end

local function enqueue(piece: Piece)
	if not piece.isQueued then
		piece.isQueued = true
		table.insert(queue, piece)
	end
end

-- Puts the picture on a part after its mesh has changed.
function CarDamage.dress(self: CarDamage, piece: Piece)
	local image = self.image
	if image and piece.material == "Paint" then
		piece.isDressed = true
		piece.part.TextureContent = Content.fromObject(image)
		piece.part.Color = Color3.new(1, 1, 1)
	end
end

-- Gives the paint its picture. Until then the car is plain.
function CarDamage.prime(self: CarDamage)
	if self.paint or self.isGone or (self.rank > 1 and pictures >= PICTURES) then
		return
	end
	local o = self.options
	local image = AssetService:CreateEditableImage({ Size = Vector2.new(o.picture, o.picture) })
	if not image then
		return
	end
	pictures += 1
	local color = { math.round(o.color.R * 255), math.round(o.color.G * 255), math.round(o.color.B * 255) }
	local paint = Paintwork.new(o.picture, o.low, o.high, color, o.axles, o.seed)
	self.paint, self.image = paint, image
	image:WritePixelsBuffer(Vector2.zero, image.Size, paint:compose({ x0 = 0, y0 = 0, x1 = o.picture - 1, y1 = o.picture - 1 }))
	for _, piece in self.pieces do
		if piece.material == "Paint" then
			enqueue(piece)
		end
	end
	run()
end

-- A hit, in the car's frame in metres (Roblox axes). speed: the sudden change in m/s. width: half the size of what
-- it hit, m. from: the colour that rubs off. Returns how deep it went, m.
function CarDamage.hit(self: CarDamage, point: vector, push: vector, speed: number, width: number, from: { number }?): number
	local depth = Dent.depthFor(speed)
	if depth <= 0 then
		return 0
	end
	-- A narrow thing carries the same push on less metal.
	depth = math.min(depth * (0.75 / math.clamp(width + 0.2, 0.3, 0.9)) ^ 0.5, 0.46)
	local dent: Dent.Dent = { point = point, push = push, depth = depth, width = width, seed = math.random() * 60 }
	self:prime()
	local reach = Dent.radius(dent)
	for _, piece in self.pieces do
		local shape = shapes[piece.text]
		if shape then
			local near = vector.clamp(point, shape.low, shape.high) - point
			if vector.dot(near, near) > reach * reach then
				continue
			end
		end
		table.insert(piece.waiting, dent)
		enqueue(piece)
	end
	run()
	if self.paint then
		self.paint:batter(point, -push, width + 0.12 + depth, math.min(1, 0.2 + depth / 0.28), from)
	end
	return depth
end

-- Something sliding along the body. along: its way, in m.
function CarDamage.scrape(self: CarDamage, point: vector, normal: vector, along: vector, height: number, strength: number, from: { number }?)
	self:prime()
	if self.paint then
		self.paint:scrape(point, normal, along, height, strength, from)
	end
end

-- Call every frame: sends what changed in the picture.
function CarDamage.update(self: CarDamage)
	local paint, image = self.paint, self.image
	if not paint or not image or self.isGone then
		return
	end
	local rect = table.remove(paint.changed)
	if rect then
		-- Large areas go in slices.
		local rows = math.max(16, 60000 // (rect.x1 - rect.x0 + 1))
		if rect.y1 - rect.y0 + 1 > rows then
			table.insert(paint.changed, { x0 = rect.x0, y0 = rect.y0 + rows, x1 = rect.x1, y1 = rect.y1 })
			rect.y1 = rect.y0 + rows - 1
		end
		image:WritePixelsBuffer(Vector2.new(rect.x0, rect.y0), Vector2.new(rect.x1 - rect.x0 + 1, rect.y1 - rect.y0 + 1), paint:compose(rect))
		return
	end
	local size = paint.size
	local row = self.sweep
	if row then
		local last = math.min(row + ROWS, size) - 1
		image:WritePixelsBuffer(Vector2.new(0, row), Vector2.new(size, last - row + 1), paint:compose({ x0 = 0, y0 = row, x1 = size - 1, y1 = last }))
		self.sweep = if last >= size - 1 then nil else last + 1
	elseif math.abs(self.dirt - paint.dirt) > 0.03 then
		paint:setDirt(self.dirt)
		self.sweep = 0
	end
end

-- As good as new.
function CarDamage.restore(self: CarDamage)
	for _, piece in self.pieces do
		piece.waiting = {}
		if piece.isBent then
			piece.isBent, piece.isStale = false, true
			piece.positions, piece.normals = nil, nil
			enqueue(piece)
		end
	end
	run()
	self.dirt, self.sweep = 0, nil
	if self.paint then
		self.paint:clean()
	end
end

-- For a car that leaves the road. Its parts are not to be used again.
function CarDamage.destroy(self: CarDamage)
	self.isGone = true
	for i = #open, 1, -1 do
		if open[i].owner == self then
			table.remove(open, i)
		end
	end
	for _, piece in self.pieces do
		if piece.live then
			piece.live.mesh:Destroy()
			piece.live = nil
		end
		piece.part:Destroy()
	end
	if self.image then
		pictures -= 1
		self.image:Destroy()
		self.image = nil
	end
end

return CarDamage

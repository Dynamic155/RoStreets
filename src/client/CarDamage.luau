--!strict
-- Bends the meshes of one vehicle and shows its battered paint. The maths is in Shared/Damage.
-- Meshes are rebuilt one after the other in the background, so a crash does not stall the game. The ones hit last
-- stay open for changes, which makes the next dent instant; older ones are closed to save memory.
local AssetService = game:GetService("AssetService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Dent = require(Shared.Damage.Dent)
local Loose = require(Shared.Damage.Loose)
local Paintwork = require(Shared.Damage.Paintwork)
local Shape = require(Shared.Damage.Shape)
local MeshFactory = require("./MeshFactory")

local isPhone = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
local OPEN = if isPhone then 2 else 4 -- meshes left open at most. See MeshFactory for how few fit.
local PICTURES = if isPhone then 3 else 8 -- cars with their own paint picture
local EDGE = { 0.12, 0.17 } -- m, longest edge of a mesh that can bend, for the player and for traffic
local BUDGET = 0.004 -- s of work before giving the game a frame
local ROWS = 14 -- rows of dirt drawn in a frame

type Piece = {
	part: MeshPart,
	group: string,
	material: string,
	text: string,
	center: vector,
	reach: number,
	positions: { vector }?,
	normals: { vector }?,
	waiting: { Dent.Dent },
	hidden: { [number]: vector }, -- points of what came off, folded away
	isBent: boolean,
	isQueued: boolean,
	isBusy: boolean, -- its mesh is being swapped this moment
	isUrgent: boolean, -- something is about to come off it
	isStale: boolean, -- shows a shape it no longer has
	isDressed: boolean, -- wears the picture
	mustReset: boolean, -- a repair came while it was busy
	tries: number, -- failed attempts to show its shape
	original: MeshPart?, -- a copy from before any damage, to go back to
	live: MeshFactory.Live?,
	owner: any,
}
type Options = {
	low: vector, high: vector, -- bounds of the body, m
	wide: number, -- half the width without the mirrors, m
	axles: { number },
	picture: number, -- pixels along each side
	color: Color3,
	rank: number, -- 1 for the player, who goes first; 2 for traffic
	seed: number,
	livery: Paintwork.Livery?,
	finish: Paintwork.Finish?,
}

local CarDamage = {}
CarDamage.__index = CarDamage

-- A blow that may shake something off. wear: how much of it stays behind as damage.
type Shock = { point: vector, speed: number, width: number, wear: number }
-- What comes off: parts in the world, where each belongs, how fast the car goes (m/s, its own frame) and which way out.
export type Throw = (parts: { MeshPart }, frames: { CFrame }, owner: any, out: Vector3) -> ()

CarDamage.throw = nil :: Throw?

local queue: { Piece } = {}
local shocked: { any } = {} -- vehicles with blows still to be judged
local open: { Piece } = {} -- oldest first
local WORKERS = if isPhone then 1 else 3
local workers = 0
local isJudging = false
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

local enqueue: (piece: Piece) -> ()
local run: () -> ()

-- Puts the undamaged mesh back at once, without building anything.
local function renew(piece: Piece)
	local original = piece.original
	if not original then
		piece.isStale = true
		enqueue(piece)
		run()
		return
	end
	local at = table.find(open, piece)
	if at then
		table.remove(open, at)
	end
	MeshFactory.wear(piece.part, original)
	piece.owner:dress(piece)
	piece.isStale, piece.tries = false, 0
	local live = piece.live
	piece.live = nil
	if live then
		MeshFactory.drop(live)
	end
end

-- After any work on a piece: a repair may have been waiting for it to finish.
local function settle(piece: Piece)
	if piece.mustReset and not piece.owner.isGone then
		piece.mustReset = false
		renew(piece)
	end
end

local function close(piece: Piece): boolean
	local live = piece.live
	piece.live = nil
	if live then
		if piece.owner.isGone then
			MeshFactory.drop(live)
		else
			piece.isBusy = true
			local ok, result = pcall(MeshFactory.close, piece.part, live)
			piece.isBusy = false
			piece.owner:dress(piece)
			local isClosed = ok and result == true
			if not isClosed then
				-- Still open, so it must not be forgotten: it is closed another time.
				if piece.owner.isGone then
					MeshFactory.drop(live)
				else
					piece.live = live
					table.insert(open, 1, piece)
				end
			end
			settle(piece)
			return isClosed
		end
	end
	return false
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
	for i, p in piece.hidden do
		positions[i] = p
	end
	local live = piece.live
	if live then
		MeshFactory.bend(live, shape, positions, normals)
		local at = table.find(open, piece)
		if at then
			table.remove(open, at)
		end
	else
		local isWhole = owner.rank == 1 and not piece.original and not piece.isBent and next(piece.hidden) == nil
		local made = MeshFactory.open(piece.part, shape, positions, normals)
		if owner.isGone then
			MeshFactory.drop(made)
			return
		end
		piece.live = made
		piece.tries = 0
		owner:dress(piece)
		if isWhole then
			-- The first time the paint gets its picture. This is what a repair goes back to.
			if close(piece) and not owner.isGone then
				local original = piece.part:Clone()
				original:ClearAllChildren()
				piece.original = original
			end
			return
		end
	end
	table.insert(open, piece)
	while #open > math.min(OPEN, MeshFactory.spare()) do
		if not close(table.remove(open, 1) :: Piece) then
			break
		end
	end
end

-- What can come off is the same for every vehicle of a kind.
local kinds: { [string]: { Loose.Part } } = {}

local function partsOf(owner: any): { Loose.Part }
	-- Cars with other parts fitted have other things to lose.
	local sizes = {}
	for i, piece in owner.pieces do
		sizes[i] = #piece.text
	end
	local key = table.concat(sizes, " ")
	local found = kinds[key]
	if not found then
		local sources: { Loose.Source } = {}
		for i, piece in owner.pieces do
			sources[i] = { material = piece.material, group = piece.group, shape = shapeOf(piece) }
			if i % 4 == 0 then
				task.wait()
			end
		end
		found = Loose.find(sources, owner.options.wide)
		kinds[key] = found
	end
	return found
end

-- The player first, paint before trim, and whatever is about to lose a part before all else.
local function pick(): Piece?
	local best: number?, least = nil, math.huge
	for i, piece in queue do
		if not piece.isBusy then
			local rank = if piece.isUrgent then 0 else piece.owner.rank * 2 + (if piece.material == "Paint" then 0 else 1)
			if rank < least then
				best, least = i, rank
			end
		end
	end
	return if best then table.remove(queue, best) else nil
end

function run()
	while workers < math.min(WORKERS, #queue) do
		workers += 1
		task.spawn(function()
			local start = os.clock()
			while #queue > 0 do
				local piece = pick()
				if piece then
					piece.isQueued, piece.isUrgent = false, false
					if not piece.owner.isGone then
						piece.isBusy = true
						local ok, problem = pcall(work, piece)
						piece.isBusy = false
						if not ok then
							-- Most likely out of memory for a moment. It must not stay the way it looks now.
							piece.isStale = true
							piece.tries += 1
							if piece.tries < 5 then
								task.delay(piece.tries * 0.4, function()
									if piece.isStale and not piece.owner.isGone then
										enqueue(piece)
										run()
									end
								end)
							else
								warn(`Slipstream Streets: a part could not be bent. {problem}`)
							end
						end
						settle(piece)
					end
				end
				if not piece or os.clock() - start > BUDGET then
					task.wait()
					start = os.clock()
				end
			end
			workers -= 1
		end)
	end
end

function enqueue(piece: Piece)
	if not piece.isQueued then
		piece.isQueued = true
		table.insert(queue, piece)
	end
end

-- Cuts a part out of the car's meshes and lets it go.
local function drop(owner: any, loose: Loose.Part)
	local generation = owner.generation
	owner.fallen[loose.name] = true
	local made: { MeshPart }, from: { Piece }, offsets: { vector } = {}, {}, {}
	for _, lump in loose.lumps do
		local piece: Piece = owner.pieces[lump.piece]
		local shape = shapeOf(piece)
		local part, middle = MeshFactory.cut(piece.positions or shape.positions, piece.normals or shape.normals, lump.vertices, lump.faces)
		local like = piece.part
		part.Name = piece.material
		part.Material = if like.Material == Enum.Material.Neon then Enum.Material.SmoothPlastic else like.Material
		part.Color = if piece.material == "Paint" then owner.options.color
			elseif like.Material == Enum.Material.Neon then like.Color:Lerp(Color3.fromRGB(60, 60, 60), 0.6)
			else like.Color
		part.Reflectance = like.Reflectance
		table.insert(made, part)
		table.insert(from, piece)
		table.insert(offsets, middle - (shape.low + shape.high) / 2)
	end
	-- A repair or a goodbye may have come in between.
	if owner.isGone or owner.generation ~= generation then
		for _, part in made do
			part:Destroy()
		end
		return
	end
	for _, lump in loose.lumps do
		local piece: Piece = owner.pieces[lump.piece]
		for _, i in lump.vertices do
			piece.hidden[i] = loose.center
		end
		piece.isStale, piece.isUrgent = true, true
		enqueue(piece)
	end
	run()
	-- It leaves the car the moment its place there is empty.
	for _, piece in from do
		for _ = 1, 60 do
			if owner.isGone or owner.generation ~= generation or not (piece.isQueued or piece.isBusy) then
				break
			end
			task.wait()
		end
	end
	if owner.isGone or owner.generation ~= generation then
		for _, part in made do
			part:Destroy()
		end
		return
	end
	local frames: { CFrame } = {}
	for i, piece in from do
		local at = offsets[i] / 0.28
		frames[i] = piece.part.CFrame * CFrame.new(at.x, at.y, at.z)
	end
	-- Away from the middle of the car, and a little up.
	local c = loose.center
	local out = from[1].part.CFrame:VectorToWorldSpace(Vector3.new(c.x, 0.35, c.z * 0.5).Unit)
	if CarDamage.throw then
		CarDamage.throw(made, frames, owner, out)
	else
		for _, part in made do
			part:Destroy()
		end
	end
end

-- Decides what the last blows have shaken off.
local function judge(owner: any)
	local shocks: { Shock } = owner.shocks
	owner.shocks = {}
	local generation = owner.generation
	if owner.isGone or #owner.pieces == 0 then
		return
	end
	for _, loose in partsOf(owner) do
		for _, shock in shocks do
			if owner.generation ~= generation then
				return -- repaired in the meantime
			elseif owner.isGone or owner.fallen[loose.name] then
				break
			end
			local far = math.max(0, vector.magnitude(loose.center - shock.point) - shock.width)
			-- Right at the blow it takes all of it. The rest of the car just gets a jolt.
			local felt = shock.speed * math.max(1 - far / 0.95, 0.27)
			local worn = owner.worn[loose.name] or 0
			if felt * (0.75 + 0.5 * math.random()) * (if shock.wear < 0.2 then 0.6 else 1) + worn > loose.hold then
				drop(owner, loose)
			else
				owner.worn[loose.name] = worn + felt * shock.wear
			end
		end
	end
end

local function judgeAll()
	if isJudging then
		return
	end
	isJudging = true
	task.spawn(function()
		while #shocked > 0 do
			local owner = table.remove(shocked, 1) :: any
			local ok, problem = pcall(judge, owner)
			if not ok and not owner.isGone then
				warn(`Slipstream Streets: a part could not come off. {problem}`)
			end
		end
		isJudging = false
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
		primed = 0, -- times there was no room for its picture
		generation = 0, -- counts repairs, so that work begun before one knows it is out of date
		velocity = Vector3.zero, -- studs/s; whoever moves the car keeps it up to date
		shocks = {} :: { Shock },
		fallen = {} :: { [string]: boolean }, -- by name, what has come off
		worn = {} :: { [string]: number },
		dirt = 0, -- wanted; the picture follows in steps
		sweep = nil :: number?, -- the row that is being redrawn
	}, CarDamage)
end

export type CarDamage = typeof(CarDamage.new(nil :: any))

-- text: the mesh data the part was made from. group: what it moves with, such as "Hood".
-- Returns what to hand to remove and refit.
function CarDamage.add(self: CarDamage, part: MeshPart, material: string, text: string, group: string): any
	local original: MeshPart? = nil
	if self.rank == 1 and material ~= "Paint" then
		original = part:Clone()
	end
	table.insert(self.pieces, {
		mustReset = false, tries = 0, original = original,
		group = group, hidden = {}, part = part, material = material, text = text, center = vector.zero, reach = 0,
		positions = nil, normals = nil, waiting = {}, isBent = false, isQueued = false, isBusy = false, isUrgent = false, isStale = false, isDressed = false, live = nil, owner = self,
	})
	local piece = self.pieces[#self.pieces]
	if material == "Paint" and self.paint then
		enqueue(piece)
		run()
	end
	return piece
end

-- Takes a part off that stays in the shop. Only for a car that is whole.
function CarDamage.remove(self: CarDamage, piece: any)
	local at = table.find(self.pieces, piece)
	if at then
		table.remove(self.pieces, at)
	end
end

-- Puts such a part back on.
function CarDamage.refit(self: CarDamage, piece: any)
	if not table.find(self.pieces, piece) then
		table.insert(self.pieces, piece)
	end
end

-- A new coat of paint, over whatever was there.
function CarDamage.respray(self: CarDamage, color: Color3, livery: Paintwork.Livery?, finish: Paintwork.Finish?)
	local o = self.options
	o.color, o.livery, o.finish = color, livery, finish
	self.dirt, self.sweep = 0, nil
	if self.paint then
		self.paint:paint({ math.round(color.R * 255), math.round(color.G * 255), math.round(color.B * 255) }, livery, finish)
	else
		for _, piece in self.pieces do
			if piece.material == "Paint" then
				piece.part.Color = color
			end
		end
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
		-- The player's own car must not stay plain. Old dents give up their place, and it is tried again.
		if self.rank == 1 and self.primed < 6 then
			self.primed += 1
			task.spawn(MeshFactory.onPressure :: () -> ())
			task.delay(self.primed * 0.5, function()
				self:prime()
			end)
		end
		return
	end
	pictures += 1
	local color = { math.round(o.color.R * 255), math.round(o.color.G * 255), math.round(o.color.B * 255) }
	local paint = Paintwork.new(o.picture, o.low, o.high, color, o.axles, o.seed, o.livery)
	if o.finish then
		paint:paint(color, o.livery, o.finish)
	end
	self.paint, self.image = paint, image
	image:WritePixelsBuffer(Vector2.zero, image.Size, paint:compose({ x0 = 0, y0 = 0, x1 = o.picture - 1, y1 = o.picture - 1 }))
	for _, piece in self.pieces do
		if piece.material == "Paint" then
			enqueue(piece)
		end
	end
	run()
end

-- A blow in the car's frame that may knock something off. speed in m/s, width in m.
function CarDamage.shake(self: CarDamage, point: vector, speed: number, width: number, wear: number)
	if #self.shocks >= 6 then
		return
	end
	table.insert(self.shocks, { point = point, speed = speed, width = width, wear = wear })
	if not table.find(shocked, self) then
		table.insert(shocked, self)
	end
	judgeAll()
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
	self:shake(point, speed, width, 0.4)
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
	self.generation += 1
	self.shocks, self.fallen, self.worn = {}, {}, {}
	for _, piece in self.pieces do
		piece.waiting = {}
		if piece.isBent or piece.isStale or next(piece.hidden) ~= nil or (piece.isBusy and piece.isDressed) then
			piece.isBent, piece.isUrgent = false, false
			piece.hidden = {}
			piece.positions, piece.normals = nil, nil
			if piece.isBusy then
				piece.mustReset = true
			else
				renew(piece)
			end
		end
	end
	self.dirt, self.sweep = 0, nil
	if self.paint then
		self.paint:clean()
	end
end

-- Whether every part shows what it should.
function CarDamage.isReady(self: CarDamage): boolean
	for _, piece in self.pieces do
		if piece.isQueued or piece.isBusy then
			return false
		end
	end
	return true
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
			MeshFactory.drop(piece.live)
			piece.live = nil
		end
		piece.part:Destroy()
		if piece.original then
			piece.original:Destroy()
		end
	end
	if self.image then
		pictures -= 1
		self.image:Destroy()
		self.image = nil
	end
end

return CarDamage

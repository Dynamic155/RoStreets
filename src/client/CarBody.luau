--!strict
-- Builds a modelled car from its mesh data and moves it with the chassis. Which car: see Shared/Garage/Cars.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local EncodingService = game:GetService("EncodingService")

local Damage = require("./CarDamage")
local Catalog = require(ReplicatedStorage:WaitForChild("Shared").Garage.Catalog)
local Pictures = require("./Pictures")
local Wraps = ReplicatedStorage.Shared:WaitForChild("Wraps")
local MeshFactory = require("./MeshFactory")
local M = 0.28
local BUILDERS = 4 -- meshes in the making at once; editable ones are heavy on memory

type Look = { color: Color3, material: Enum.Material, reflectance: number?, transparency: number? }
local rgb = Color3.fromRGB
local Plastic, Metal = Enum.Material.SmoothPlastic, Enum.Material.Metal

local LOOKS: { [string]: Look } = {
	Paint = { color = rgb(226, 222, 230), material = Plastic, reflectance = 0.1 },
	Glass = { color = rgb(20, 26, 30), material = Enum.Material.Glass, reflectance = 0.1, transparency = 0.62 },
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
	Burnt = { color = rgb(112, 92, 128), material = Metal, reflectance = 0.12 }, -- steel that has glowed
	Rim = { color = rgb(150, 151, 154), material = Metal, reflectance = 0.1 },
	Bottle = { color = rgb(18, 74, 158), material = Metal, reflectance = 0.12 },
	Rubber = { color = rgb(20, 20, 21), material = Enum.Material.Rubber },
	Accent = { color = rgb(206, 70, 132), material = Plastic, reflectance = 0.04 },
	Plate = { color = rgb(225, 225, 218), material = Plastic },
	TailLight = { color = rgb(95, 8, 12), material = Plastic, reflectance = 0.08 },
	IndicatorLeft = { color = rgb(150, 80, 10), material = Plastic, reflectance = 0.08 },
	IndicatorRight = { color = rgb(150, 80, 10), material = Plastic, reflectance = 0.08 },
	ReverseLight = { color = rgb(180, 180, 180), material = Plastic, reflectance = 0.08 },
	Headlight = { color = rgb(200, 205, 210), material = Plastic, reflectance = 0.2 },
	Marker = { color = rgb(168, 96, 18), material = Plastic, reflectance = 0.1 }, -- small amber lamps on a roof
	-- Toys and stickers.
	White = { color = rgb(238, 236, 228), material = Plastic },
	Pink = { color = rgb(244, 136, 176), material = Plastic },
	Red = { color = rgb(204, 34, 30), material = Plastic, reflectance = 0.05 },
	Yellow = { color = rgb(250, 202, 50), material = Plastic },
	Orange = { color = rgb(240, 128, 36), material = Plastic },
	Green = { color = rgb(112, 184, 84), material = Enum.Material.Fabric },
	Purple = { color = rgb(142, 96, 200), material = Enum.Material.Fabric },
	Gold = { color = rgb(224, 178, 84), material = Metal, reflectance = 0.25 },
	Screen2 = { color = rgb(255, 214, 128), material = Enum.Material.Neon },
}

-- How each finish looks. flake and pearl are painted into the picture, the rest is up to the material.
type Finish = { material: Enum.Material, reflectance: number, flake: number?, isPearl: boolean? }
local FINISHES: { [string]: Finish } = {
	["finish.gloss"] = { material = Plastic, reflectance = 0.1 },
	["finish.satin"] = { material = Plastic, reflectance = 0 },
	["finish.matte"] = { material = Enum.Material.Rubber, reflectance = 0 },
	["finish.metallic"] = { material = Metal, reflectance = 0.1, flake = 1 },
	["finish.pearl"] = { material = Metal, reflectance = 0.14, flake = 0.5, isPearl = true },
	["finish.candy"] = { material = Metal, reflectance = 0.24, flake = 1.3 },
	["finish.chrome"] = { material = Metal, reflectance = 0.6 },
}

-- One of each mesh that was made, to copy for the next car of the same kind.
local made: { [string]: { part: MeshPart, center: Vector3 } } = {}
local function meshOf(text: string): (MeshPart, Vector3)
	local known = made[text]
	if known then
		return known.part:Clone(), known.center
	end
	local part, center = MeshFactory.fromText(text)
	made[text] = { part = part:Clone(), center = center }
	return part, center
end

local BLACK, GOLD = rgb(16, 16, 18), rgb(222, 178, 92)

local CarBody = {}
CarBody.__index = CarBody

type Piece = { part: BasePart, offset: CFrame }
-- One mesh of a part that can be fitted: where it goes, and what the damage knows it by.
type Fitted = { pieces: { { group: string, piece: Piece, isLetters: boolean? } }, material: string, damage: any }

-- What a crash can bend. Seats, wheels and dials keep their shape.
local SOFT = { Body = true, DoorLeft = true, DoorRight = true, Hood = true, Boot = true, PopLeft = true, PopRight = true }
local FIRM = { Seat = true, SeatAccent = true, Carpet = true, Gauge = true, GaugeMark = true, Plush = true, Screen = true, Bottle = true, White = true, Pink = true, Red = true, Yellow = true, Orange = true, Green = true, Purple = true, Gold = true, Screen2 = true }

local function toColor(c: { number }): Color3
	return rgb(c[1], c[2], c[3])
end

-- The name of the picture a wrap is, or its number if it was uploaded, if it is one. "image:" and a number is one that is only being tried.
local function pictureOf(wrap: string): (number | string)?
	return Catalog.printed[wrap] or Catalog.pictures[wrap] or tonumber(string.match(wrap, "^image:(%d+)$"))
end

-- The picture, inks and sparkle of a paint job.
local function coat(paint: any): (Color3, any, any)
	-- One of our liveries is laid over a colour of its own, not over what the body had before.
	local under = if Catalog.printed[paint.wrap] and paint.base then paint.base else paint.body
	local livery: any = nil
	local number = pictureOf(paint.wrap)
	local pixels = if number then Pictures.have(number) else nil
	if pixels then
		livery = { size = 1024, pixels = pixels, palette = {}, runs = buffer.create(0), inks = {} }
	end
	local module = if paint.wrap ~= "" then Wraps:FindFirstChild((paint.wrap:gsub("^wrap%.", ""))) else nil
	if module then
		local wrap = (require :: any)(module)
		local second = paint.ink2
		local third = { 0, 0, 0 }
		for i = 1, 3 do
			third[i] = second[i] + (255 - second[i]) * 0.5
		end
		livery = { size = wrap.size, palette = wrap.palette, runs = EncodingService:Base64Decode(buffer.fromstring(wrap.data)), inks = { paint.ink1, second, third, wrap.skin } }
	end
	local finish = FINISHES[paint.finish] or FINISHES["finish.gloss"]
	local sparkle: any = nil
	if finish.flake then
		local pearl: { number }? = nil
		if finish.isPearl then
			-- A third of the way round the colour wheel, and brighter.
			local h, sat, v = toColor(under):ToHSV()
			local other = Color3.fromHSV((h + 0.30) % 1, math.clamp(sat * 0.6 + 0.25, 0, 1), math.clamp(v * 0.7 + 0.4, 0, 1))
			pearl = { math.round(other.R * 255), math.round(other.G * 255), math.round(other.B * 255) }
		end
		sparkle = { flake = finish.flake, pearl = pearl }
	end
	return toColor(under), livery, sparkle
end

-- spec: which car, from Shared/Garage/Cars. garage: which parts are fitted and how it is painted, as in
-- Shared/Garage/Catalog. Yields while the meshes are made.
function CarBody.new(car: Model, wheelNames: { string }, garage: any, spec: any, onProgress: ((number) -> ())?)
	local report: (number) -> () = onProgress or function(_share: number) end
	local source = ReplicatedStorage.Shared:WaitForChild(spec.meshes)
	local manifest = require(source:WaitForChild("Manifest")) :: any
	local folder = Instance.new("Folder")
	folder.Name = "Body"
	local number = pictureOf(garage.paint.wrap)
	if number then
		Pictures.get(number)
	end
	local color, livery, finish = coat(garage.paint)
	local pivots: { [string]: CFrame } = {}
	for group, p in manifest.pivots do
		pivots[group] = CFrame.new(p.x / M, p.y / M, -p.z / M)
	end
	local axles = {}
	for i, axle in spec.settings().axles do
		axles[i] = -axle.position
	end
	local self = setmetatable({
		spec = spec,
		source = source,
		plates = spec.plates,
		folder = folder,
		wheelNames = wheelNames,
		manifest = manifest,
		damage = Damage.new({
			low = spec.low, high = spec.high, wide = spec.wide, axles = axles,
			-- Wraps are drawn for the big picture.
			picture = if garage.isFriend and garage.paint.wrap == "" then 512 else 1024, color = color, rank = if garage.isFriend then 2 else 1, seed = 1, livery = livery, finish = finish,
		}),
		groups = {} :: { [string]: { Piece } },
		byMaterial = {} :: { [string]: { MeshPart } },
		fitted = {} :: { [string]: Fitted }, -- meshes of optional parts made so far, by name
		making = {} :: { [string]: boolean }, -- on the way, so that nobody makes them twice
		isOn = {} :: { [string]: boolean }, -- which of them are on the car
		pivots = pivots,
		parts = {} :: { BasePart },
		frames = {} :: { CFrame },
		plate = { text = "", isGold = false },
		signs = {} :: { any },
		paint = garage.paint,
		shelf = nil :: any, -- the parts it was given last
		isPictured = false, -- whether its wrap is a picture
		sprayed = 0, -- counts paint jobs, so that an old one does not overtake a new one
	}, CarBody)
	self:tint(garage.paint)
	self:make(function(entry)
		return entry.option == nil
	end, function(share: number)
		report(share * 0.7)
	end)
	self:fit(garage.parts)
	report(0.85)
	self.damage:prime()
	-- Shown once the paint is on, so that no one sees a blank car.
	local start = os.clock()
	while not self.damage:isReady() and os.clock() - start < 10 do
		task.wait()
	end
	folder.Parent = car
	return self
end

export type CarBody = typeof(CarBody.new(nil :: any, {}, nil :: any, nil :: any))

local function put(self: any, group: string, piece: Piece)
	piece.part.Parent = self.folder
	self.groups[group] = self.groups[group] or {}
	table.insert(self.groups[group], piece)
end

local function dye(self: any, part: BasePart, material: string)
	local look = LOOKS[material]
	part.Color = self.colors[material] or look.color
	part.Material = look.material
	part.Reflectance = look.reflectance or 0
	if material == "Plate" and self.plate.isGold and self.plates[part.Name] then
		part.Color = BLACK
	end
	if material == "Paint" then
		local finish = FINISHES[self.paint.finish] or FINISHES["finish.gloss"]
		part.Material, part.Reflectance = finish.material, finish.reflectance
		if self.damage.image then
			part.Color = Color3.new(1, 1, 1)
		end
	end
end

-- One mesh out of a manifest: the part, where it belongs, its middle and what it was made from. source: the folder.
function CarBody.shape(source: Instance, entry: any): (MeshPart, CFrame, Vector3, any)
	-- Some meshes are another car's: grown or shrunk, perhaps turned round, and put where they belong in this one.
	local home = if entry.from then ReplicatedStorage.Shared:WaitForChild(entry.from) else source
	local text = (require :: any)(home:WaitForChild(entry.mesh or entry.name))
	local part, center = meshOf(text)
	local at = CFrame.new(center)
	if entry.from then
		local size, move = entry.size, entry.move
		if size then
			part.Size *= Vector3.new(size.x, size.y, size.z)
			center *= Vector3.new(size.x, size.y, size.z)
		end
		if entry.turned then
			center = Vector3.new(-center.X, center.Y, -center.Z)
		end
		if move then
			center += Vector3.new(move.x, move.y, -move.z) / M
		end
		at = CFrame.new(center) * (if entry.turned then CFrame.Angles(0, math.pi, 0) else CFrame.identity)
	end
	part.Name = entry.name
	return part, at, center, text
end

local function build(self: any, entry: any)
	local part, at, center, text = CarBody.shape(self.source, entry)
	local look = LOOKS[entry.material]
	part.Transparency = look.transparency or 0
	part.CastShadow = entry.material ~= "Glass"
	dye(self, part, entry.material)
	local known: any = nil
	if SOFT[entry.group] and not FIRM[entry.material] and not entry.from then
		known = self.damage:add(part, entry.material, text, entry.group)
	end
	self.byMaterial[entry.material] = self.byMaterial[entry.material] or {}
	local all = {}
	if entry.group == "Wheel" or entry.group == "Caliper" then
		for i, wheel in self.wheelNames do
			local copy = if i == 1 then part else part:Clone()
			table.insert(all, { group = entry.group .. wheel, piece = { part = copy, offset = at } })
		end
	else
		table.insert(all, { group = entry.group, piece = { part = part, offset = at } })
	end
	for _, one in all do
		put(self, one.group, one.piece)
		table.insert(self.byMaterial[entry.material], one.piece.part)
	end
	if self.plates[entry.name] then
		local letters = self:sign(entry, center, known)
		if entry.option then
			-- They come off and go on with their plate.
			table.insert(all, letters)
		end
	end
	if entry.option then
		self.fitted[entry.name] = { pieces = all, material = entry.material, damage = known }
		self.isOn[entry.name] = true
	end
end

-- Letters on a plate. They have a flat part of their own: the plate itself is bent in a crash, and grows a wide
-- empty margin while it can be.
local function write(self: any, plate: any): (BasePart, TextLabel)
	local part = Instance.new("Part")
	part.Name = "Letters"
	part.Size = Vector3.new(plate.width, plate.height, 0.004) / M
	part.Transparency = 1
	part.Anchored = true
	part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = false, false, false, false
	local gui = Instance.new("SurfaceGui")
	gui.Face = if plate.way > 0 then Enum.NormalId.Back else Enum.NormalId.Front
	gui.CanvasSize = Vector2.new(plate.width, plate.height) * 1000
	gui.LightInfluence = 1
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.AnchorPoint = Vector2.new(0.5, 0.5)
	label.Position = UDim2.fromScale(0.5, 0.5)
	label.Size = UDim2.fromScale(0.90, 0.92)
	label.TextScaled = true
	label.FontFace = Font.new("rbxasset://fonts/families/TitilliumWeb.json", Enum.FontWeight.Heavy)
	label.Text = self.plate.text
	label.TextColor3 = if self.plate.isGold then GOLD else BLACK
	label.Parent = gui
	gui.Parent = part
	return part, label
end

function CarBody.sign(self: any, entry: any, center: Vector3, known: any)
	local plate = self.plates[entry.name]
	local part, label = write(self, plate)
	local home = CFrame.new(center + Vector3.new(0, 0, plate.way * 0.0075 / M))
	local piece = { part = part, offset = home }
	put(self, entry.group, piece)
	table.insert(self.signs, { label = label, piece = piece, plate = plate, home = home, known = known, seen = nil })
	return { group = entry.group, piece = piece, isLetters = true }
end

-- Where a bent plate has gone, from the middle of its four halves. positions in metres, in the car's frame.
function CarBody.flat(positions: { vector }, way: number): CFrame?
	local all, right, left, top, bottom = vector.zero, vector.zero, vector.zero, vector.zero, vector.zero
	local n, r, l, t, b = #positions, 0, 0, 0, 0
	for _, p in positions do
		all += p
	end
	all /= n
	for _, p in positions do
		if p.x > all.x then
			right += p
			r += 1
		else
			left += p
			l += 1
		end
		if p.y > all.y then
			top += p
			t += 1
		else
			bottom += p
			b += 1
		end
	end
	if r == 0 or l == 0 or t == 0 or b == 0 then
		return nil
	end
	local x, y = right / r - left / l, top / t - bottom / b
	if vector.magnitude(x) < 1e-3 or vector.magnitude(y) < 1e-3 then
		return nil
	end
	x = vector.normalize(x)
	y = vector.normalize(y - x * vector.dot(x, y))
	local z = vector.cross(x, y)
	-- Just in front of the point that sticks out furthest.
	local out = 0
	for _, p in positions do
		out = math.max(out, vector.dot(p - all, z) * way)
	end
	local at = (all + z * way * (out + 0.003)) / M
	return CFrame.fromMatrix(Vector3.new(at.x, at.y, at.z), Vector3.new(x.x, x.y, x.z), Vector3.new(y.x, y.y, y.z), Vector3.new(z.x, z.y, z.z))
end

-- Every now and then: the letters go where the plates have gone.
function CarBody.follow(self: any)
	for _, sign in self.signs do
		local known = sign.known
		if not known then
			continue
		end
		local isGone = next(known.hidden) ~= nil
		sign.label.Visible = not isGone
		if isGone or not known.isBent or not known.positions then
			sign.piece.offset = sign.home
		else
			sign.piece.offset = CarBody.flat(known.positions, sign.plate.way) or sign.home
		end
	end
end

-- The same letters on a plate that has come off. part: the loose plate.
function CarBody.copyLetters(self: any, part: BasePart): BasePart
	-- The one it is most like.
	local plate: any, least = nil, math.huge
	for _, other in self.plates do
		local off = math.abs(other.width - part.Size.X * M) + (if other.way > 0 then 0 else 0.001)
		if off < least then
			plate, least = other, off
		end
	end
	local letters = write(self, plate)
	letters.CFrame = part.CFrame * CFrame.new(0, 0, plate.way * (part.Size.Z / 2 + 0.003 / M))
	letters.Anchored = false
	letters.Massless = true
	local weld = Instance.new("WeldConstraint")
	weld.Part0, weld.Part1 = part, letters
	weld.Parent = letters
	letters.Parent = part
	return letters
end

-- From the driver's seat the glass is next to nothing. Real glass would also hide smoke and lights behind it.
function CarBody.clear(self: any, isClear: boolean)
	if self.isClear == isClear then
		return
	end
	self.isClear = isClear
	local look = LOOKS.Glass
	for _, part in self.byMaterial.Glass or {} do
		part.Material = if isClear then Enum.Material.SmoothPlastic else look.material
		part.Transparency = if isClear then 0.94 else look.transparency
		part.Reflectance = if isClear then 0 else look.reflectance
		part.Color = if isClear then rgb(196, 214, 220) else look.color
	end
end

-- What is written on the plates. isGold: gold on black, instead of black on white.
function CarBody.letter(self: any, text: string, isGold: boolean)
	self.plate = { text = text, isGold = isGold }
	for _, sign in self.signs do
		local label = sign.label
		label.Text = text
		label.TextColor3 = if isGold then GOLD else BLACK
	end
	for _, part in self.byMaterial.Plate or {} do
		dye(self, part, "Plate")
	end
end

-- Builds every mesh that wanted says yes to. Yields.
function CarBody.make(self: any, wanted: (any) -> boolean, onProgress: ((number) -> ())?)
	local todo = {}
	for _, entry in self.manifest.meshes do
		if wanted(entry) then
			self.making[entry.name] = true
			table.insert(todo, entry)
		end
	end
	local next_, left = 0, #todo
	local report: (number) -> () = onProgress or function(_share: number) end
	local problem: string? = nil
	for _ = 1, BUILDERS do
		task.spawn(function()
			while next_ < #todo do
				next_ += 1
				local entry = todo[next_]
				local ok, result = pcall(build, self, entry)
				self.making[entry.name] = nil
				if not ok then
					problem = tostring(result)
				end
				left -= 1
				report(1 - left / #todo)
			end
		end)
	end
	while left > 0 do
		task.wait()
	end
	if problem then
		warn(`Slipstream Streets: some car meshes could not be built. If this is a published game, turn on "Allow Mesh / Image APIs". {problem}`)
	end
end

-- Takes parts off and puts others on. parts: the option for each slot. The car has to be whole. Yields.
function CarBody.fit(self: any, parts: { [string]: string })
	local wanted = Catalog.mounted(self.spec.id, parts)
	self.shelf = parts
	self.isPictured = pictureOf(self.paint.wrap) ~= nil
	if self.isPictured then
		-- Nobody wants checkers across a face.
		wanted["band.squares"] = nil
	end
	self.wanted = wanted
	-- The new ones first, so that nothing is missing for a moment.
	self:make(function(entry)
		return entry.option ~= nil and wanted[entry.option] == true and self.fitted[entry.name] == nil and not self.making[entry.name]
	end)
	-- Somebody else may still be making the rest.
	for _, entry in self.manifest.meshes do
		while entry.option and wanted[entry.option] and self.making[entry.name] and self.wanted == wanted do
			task.wait()
		end
	end
	if self.wanted ~= wanted then
		return -- somebody has chosen something else in the meantime
	end
	for _, entry in self.manifest.meshes do
		local mesh: Fitted? = if entry.option then self.fitted[entry.name] else nil
		if not mesh then
			continue
		end
		local on = wanted[entry.option] == true
		if on == (self.isOn[entry.name] == true) then
			continue
		end
		self.isOn[entry.name] = on
		local same = self.byMaterial[mesh.material]
		for _, one in mesh.pieces do
			if on then
				put(self, one.group, one.piece)
				if not one.isLetters then
					table.insert(same, one.piece.part)
					dye(self, one.piece.part, mesh.material)
				end
			else
				local list = self.groups[one.group]
				table.remove(list, table.find(list, one.piece) :: number)
				if not one.isLetters then
					table.remove(same, table.find(same, one.piece.part) :: number)
				end
				one.piece.part.Parent = nil
			end
		end
		if mesh.damage then
			if on then
				self.damage:refit(mesh.damage)
			else
				self.damage:remove(mesh.damage)
			end
		end
	end
end

-- How a material looks on this car, and what the paint is like, for what it tows.
function CarBody.lookOf(self: any, material: string): Look?
	local look: any = LOOKS[material]
	if material == "Paint" then
		local finish = FINISHES[self.paint.finish] or FINISHES["finish.gloss"]
		look = { material = finish.material, reflectance = finish.reflectance, color = look.color }
	end
	return if look then { color = self.colors[material] or look.color, material = look.material, reflectance = look.reflectance, transparency = look.transparency } else nil
end

-- One more plate with this car's letters, on something it tows. Returns the letters.
function CarBody.addSign(self: any, plate: any): (BasePart, any)
	local part, label = write(self, plate)
	local sign = { label = label, plate = plate, home = CFrame.identity }
	table.insert(self.signs, sign)
	return part, sign
end

-- Works out the colours of everything that is not body paint.
function CarBody.tint(self: any, paint: any)
	local details, glow = toColor(paint.details), toColor(paint.glow)
	local pale = details:Lerp(Color3.new(1, 1, 1), 0.25)
	self.paint = paint
	self.colors = {
		Paint = toColor(paint.body), Rim = toColor(paint.rims), Accent = details, Decal = pale, Film = pale, Glow = glow,
		Screen = glow:Lerp(Color3.fromRGB(16, 16, 24), 0.62), GaugeMark = Color3.fromRGB(246, 244, 240),
	}
	for material in self.colors do
		for _, part in self.byMaterial[material] or {} do
			dye(self, part, material)
		end
	end
end

-- A new paint job.
function CarBody.respray(self: any, paint: any)
	self.sprayed += 1
	self:tint(paint)
	self.damage:respray(coat(paint))
	local number = pictureOf(paint.wrap)
	if self.shelf and self.shelf.band and self.isPictured ~= (number ~= nil) then
		task.spawn(self.fit, self, self.shelf)
	end
	if number and not Pictures.have(number) and not Pictures.isBroken(number) then
		-- It is still on its way. Whoever has painted over it meanwhile has the last word.
		local mine = self.sprayed
		task.spawn(function()
			if Pictures.get(number) and self.sprayed == mine and self.folder.Parent then
				self:respray(paint)
			end
		end)
	end
	-- The clean copies a repair goes back to only lend their shape, so they need no paint.
end

-- For good.
function CarBody.destroy(self: any)
	self.damage:destroy()
	self.folder:Destroy()
end

-- Queues a group at a frame. Everything moves at once in flush.
function CarBody.place(self: any, group: string, frame: CFrame)
	for _, piece in self.groups[group] or {} do
		table.insert(self.parts, piece.part)
		table.insert(self.frames, frame * piece.offset)
	end
end

-- Turns a group about its hinge.
function CarBody.hinge(self: any, group: string, origin: CFrame, turn: CFrame)
	local pivot = self.pivots[group]
	if not pivot then
		return -- this car has none of those
	end
	self:place(group, origin * pivot * turn * pivot:Inverse())
end

function CarBody.flush(self: any)
	workspace:BulkMoveTo(self.parts, self.frames, Enum.BulkMoveMode.FireCFrameChanged)
	table.clear(self.parts)
	table.clear(self.frames)
end

return CarBody

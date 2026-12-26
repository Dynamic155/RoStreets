--!strict
-- Builds the modelled car from the mesh data in Shared/CarMesh and moves it with the chassis.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local EncodingService = game:GetService("EncodingService")

local Damage = require("./CarDamage")
local Catalog = require(ReplicatedStorage:WaitForChild("Shared").Garage.Catalog)
local CarMesh = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("CarMesh")
local Wraps = ReplicatedStorage.Shared:WaitForChild("Wraps")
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

-- The number plates: which side of the mesh faces out, and its size in pixels.
local PLATES: { [string]: { face: Enum.NormalId, size: Vector2 } } = {
	Body_Plate = { face = Enum.NormalId.Back, size = Vector2.new(440, 115) },
	Body_bumper_front_Plate = { face = Enum.NormalId.Front, size = Vector2.new(360, 80) },
}
local BLACK, GOLD = rgb(16, 16, 18), rgb(222, 178, 92)

local CarBody = {}
CarBody.__index = CarBody

type Piece = { part: MeshPart, offset: CFrame }
-- One mesh of a part that can be fitted: where it goes, and what the damage knows it by.
type Fitted = { pieces: { { group: string, piece: Piece } }, material: string, damage: any }

-- What a crash can bend. Seats, wheels and dials keep their shape.
local SOFT = { Body = true, DoorLeft = true, DoorRight = true, Hood = true, Boot = true, PopLeft = true, PopRight = true }
local FIRM = { Seat = true, SeatAccent = true, Carpet = true, Gauge = true, GaugeMark = true, Plush = true, Screen = true, Bottle = true }

local function toColor(c: { number }): Color3
	return rgb(c[1], c[2], c[3])
end

-- The picture, inks and sparkle of a paint job.
local function coat(paint: any): (Color3, any, any)
	local livery: any = nil
	local module = if paint.wrap ~= "" then Wraps:FindFirstChild((paint.wrap:gsub("^wrap%.", ""))) else nil
	if module then
		local wrap = (require :: any)(module)
		local second = paint.ink2
		local third = { 0, 0, 0 }
		for i = 1, 3 do
			third[i] = second[i] + (255 - second[i]) * 0.5
		end
		livery = { size = wrap.size, palette = wrap.palette, runs = EncodingService:Base64Decode(buffer.fromstring(wrap.data)), inks = { paint.ink1, second, third } }
	end
	local finish = FINISHES[paint.finish] or FINISHES["finish.gloss"]
	local sparkle: any = nil
	if finish.flake then
		local pearl: { number }? = nil
		if finish.isPearl then
			-- A third of the way round the colour wheel, and brighter.
			local h, sat, v = toColor(paint.body):ToHSV()
			local other = Color3.fromHSV((h + 0.30) % 1, math.clamp(sat * 0.6 + 0.25, 0, 1), math.clamp(v * 0.7 + 0.4, 0, 1))
			pearl = { math.round(other.R * 255), math.round(other.G * 255), math.round(other.B * 255) }
		end
		sparkle = { flake = finish.flake, pearl = pearl }
	end
	return toColor(paint.body), livery, sparkle
end

-- garage: which parts are fitted and how it is painted, as in Shared/Garage/Catalog. Yields while the meshes are made.
function CarBody.new(car: Model, wheelNames: { string }, garage: any, onProgress: ((number) -> ())?)
	local report: (number) -> () = onProgress or function(_share: number) end
	local manifest = require(CarMesh:WaitForChild("Manifest")) :: any
	local folder = Instance.new("Folder")
	folder.Name = "Body"
	local color, livery, finish = coat(garage.paint)
	local pivots: { [string]: CFrame } = {}
	for group, p in manifest.pivots do
		pivots[group] = CFrame.new(p.x / M, p.y / M, -p.z / M)
	end
	local self = setmetatable({
		folder = folder,
		wheelNames = wheelNames,
		manifest = manifest,
		damage = Damage.new({
			low = vector.create(-1.04, 0.10, -2.40), high = vector.create(1.04, 1.30, 2.21), wide = 0.87, axles = { -1.51, 1.26 },
			picture = 1024, color = color, rank = 1, seed = 1, livery = livery, finish = finish,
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
		signs = {} :: { TextLabel },
		paint = garage.paint,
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

export type CarBody = typeof(CarBody.new(nil :: any, {}, nil :: any))

local function put(self: any, group: string, piece: Piece)
	piece.part.Parent = self.folder
	self.groups[group] = self.groups[group] or {}
	table.insert(self.groups[group], piece)
end

local function dye(self: any, part: MeshPart, material: string)
	local look = LOOKS[material]
	part.Color = self.colors[material] or look.color
	part.Material = look.material
	part.Reflectance = look.reflectance or 0
	if material == "Plate" and self.plate.isGold and PLATES[part.Name] then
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

local function build(self: any, entry: any)
	local text = (require :: any)(CarMesh:WaitForChild(entry.name))
	local part, center = MeshFactory.fromText(text)
	local look = LOOKS[entry.material]
	part.Name = entry.name
	part.Transparency = look.transparency or 0
	part.CastShadow = entry.material ~= "Glass"
	dye(self, part, entry.material)
	local known: any = nil
	if SOFT[entry.group] and not FIRM[entry.material] then
		known = self.damage:add(part, entry.material, text, entry.group)
	end
	if PLATES[entry.name] then
		self:sign(part)
	end
	self.byMaterial[entry.material] = self.byMaterial[entry.material] or {}
	local all = {}
	if entry.group == "Wheel" or entry.group == "Caliper" then
		for i, wheel in self.wheelNames do
			local copy = if i == 1 then part else part:Clone()
			table.insert(all, { group = entry.group .. wheel, piece = { part = copy, offset = CFrame.new(center) } })
		end
	else
		table.insert(all, { group = entry.group, piece = { part = part, offset = CFrame.new(center) } })
	end
	for _, one in all do
		put(self, one.group, one.piece)
		table.insert(self.byMaterial[entry.material], one.piece.part)
	end
	if entry.option then
		self.fitted[entry.name] = { pieces = all, material = entry.material, damage = known }
		self.isOn[entry.name] = true
	end
end

-- Room for the letters on a plate.
function CarBody.sign(self: any, part: MeshPart)
	local plate = PLATES[part.Name]
	local gui = Instance.new("SurfaceGui")
	gui.Name = "Letters"
	gui.Face = plate.face
	gui.CanvasSize = plate.size
	gui.LightInfluence = 1
	gui.ZOffset = 0.02
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.AnchorPoint = Vector2.new(0.5, 0.5)
	label.Position = UDim2.fromScale(0.5, 0.5)
	label.Size = UDim2.fromScale(0.92, 0.94)
	label.TextScaled = true
	label.FontFace = Font.new("rbxasset://fonts/families/TitilliumWeb.json", Enum.FontWeight.Heavy)
	label.Text = self.plate.text
	label.TextColor3 = if self.plate.isGold then GOLD else BLACK
	label.Parent = gui
	gui.Parent = part
	table.insert(self.signs, label)
end

-- What is written on the plates. isGold: gold on black, instead of black on white.
function CarBody.letter(self: any, text: string, isGold: boolean)
	self.plate = { text = text, isGold = isGold }
	for _, label in self.signs do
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
	local wanted = Catalog.mounted(parts)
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
				table.insert(same, one.piece.part)
				dye(self, one.piece.part, mesh.material)
			else
				local list = self.groups[one.group]
				table.remove(list, table.find(list, one.piece) :: number)
				table.remove(same, table.find(same, one.piece.part) :: number)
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
	-- The clean copies a repair goes back to only lend their shape, so they need no paint.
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
	self:place(group, origin * pivot * turn * pivot:Inverse())
end

function CarBody.flush(self: any)
	workspace:BulkMoveTo(self.parts, self.frames, Enum.BulkMoveMode.FireCFrameChanged)
	table.clear(self.parts)
	table.clear(self.frames)
end

return CarBody

--!strict
-- The workshop the menus live in: five corners of one building, each a set of its own, made from plain parts.
-- Sizes are in metres. In every set x is right, y is up and the back wall is at -z.
local Garage = {}

local M = 0.28
local rgb = Color3.fromRGB
local Mat = Enum.Material
local UP = 3200 -- studs above the road, far from everything
local APART = 260 -- studs between the sets

local CONCRETE, PLASTER, BRICK, STEEL, RUST = rgb(112, 108, 102), rgb(150, 146, 134), rgb(104, 62, 48), rgb(92, 95, 98), rgb(112, 66, 40)
local BLACK, WOOD, RED, YELLOW, CREAM, GREEN = rgb(24, 24, 25), rgb(122, 88, 56), rgb(152, 34, 28), rgb(214, 164, 32), rgb(214, 206, 184), rgb(48, 84, 66)

local Set = {}
Set.__index = Set
type Set = any

local function newSet(index: number, name: string): Set
	local folder = Instance.new("Folder")
	folder.Name = name
	return setmetatable({ base = CFrame.new(index * APART, UP, 0), folder = folder, rng = Random.new(index * 7 + 3), lights = {} }, Set)
end

function Set.at(self: Set, x: number, y: number, z: number): CFrame
	return self.base * CFrame.new(x / M, y / M, z / M)
end

-- A block by its middle. turn: degrees about the upright, tip: about x, roll: about z.
function Set.box(self: Set, w: number, h: number, d: number, x: number, y: number, z: number, color: Color3, material: Enum.Material?, turn: number?, tip: number?, roll: number?): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide, p.CanQuery, p.CanTouch = false, false, false
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	p.Size = Vector3.new(w, h, d) / M
	p.CFrame = self:at(x, y, z) * CFrame.Angles(0, math.rad(turn or 0), 0) * CFrame.Angles(math.rad(tip or 0), 0, 0) * CFrame.Angles(0, 0, math.rad(roll or 0))
	p.Color = color
	p.Material = material or Mat.SmoothPlastic
	p.Parent = self.folder
	return p
end

-- A round bar. axis: "x", "y" or "z".
function Set.rod(self: Set, radius: number, length: number, x: number, y: number, z: number, axis: string, color: Color3, material: Enum.Material?, turn: number?, tip: number?): Part
	local p = self:box(length, radius * 2, radius * 2, x, y, z, color, material)
	p.Shape = Enum.PartType.Cylinder
	local lay = if axis == "y" then CFrame.Angles(0, 0, math.rad(90)) elseif axis == "z" then CFrame.Angles(0, math.rad(90), 0) else CFrame.identity
	p.CFrame = self:at(x, y, z) * CFrame.Angles(0, math.rad(turn or 0), 0) * CFrame.Angles(math.rad(tip or 0), 0, 0) * lay
	return p
end

-- Writing or a drawing on the face of a part. Pixels are a millimetre each.
function Set.write(self: Set, part: Part, face: Enum.NormalId, text: string, size: number, color: Color3, font: Enum.Font?, extra: { [string]: any }?): TextLabel
	local gui = Instance.new("SurfaceGui")
	gui.Face = face
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 280
	gui.LightInfluence = 1
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.Font = font or Enum.Font.PermanentMarker
	label.Text = text
	label.TextSize = size
	label.TextColor3 = color
	label.TextWrapped = true
	for key, value in extra or {} do
		(label :: any)[key] = value
	end
	label.Parent = gui
	gui.Parent = part
	return label
end

function Set.glow(self: Set, part: Instance, color: Color3, range: number, brightness: number, shadows: boolean?)
	local l = Instance.new("PointLight")
	l.Color, l.Range, l.Brightness, l.Shadows = color, range / M, brightness, shadows == true
	l.Parent = part
	return l
end

function Set.spot(self: Set, part: Instance, face: Enum.NormalId, color: Color3, range: number, angle: number, brightness: number, shadows: boolean?)
	local l = Instance.new("SpotLight")
	l.Face, l.Color, l.Range, l.Angle, l.Brightness, l.Shadows = face, color, math.min(range / M, 60), angle, brightness, shadows == true
	l.Parent = part
	return l
end

-- ---------------------------------------------------------------- Things that stand about

local BEHIND = 2.8
local WARM, COLD = rgb(255, 214, 160), rgb(226, 238, 255)

function Set.shell(self: Set, w: number, d: number, h: number, floor: Color3, wall: Color3, wallMaterial: Enum.Material, dado: Color3?)
	-- Deeper than it looks: the camera stands in the front part.
	local deep, mid = d + BEHIND, BEHIND / 2
	self.room = { w = w, d = d, h = h }
	self:box(w + 1, 0.2, deep + 1, 0, -0.1, mid, floor, Mat.Concrete)
	self:box(w + 1, 0.2, deep + 1, 0, h + 0.1, mid, rgb(58, 56, 54), Mat.CorrodedMetal)
	self:box(w + 1, h, 0.2, 0, h / 2, -d / 2 - 0.1, wall, wallMaterial)
	self:box(0.2, h, deep + 1, -w / 2 - 0.1, h / 2, mid, wall, wallMaterial)
	self:box(0.2, h, deep + 1, w / 2 + 0.1, h / 2, mid, wall, wallMaterial)
	self:box(w + 1, h, 0.2, 0, h / 2, d / 2 + BEHIND + 0.1, wall, wallMaterial)
	if dado then
		-- Paint up to the shoulder, long ago.
		self:box(w, 1.25, 0.02, 0, 0.625, -d / 2 + 0.01, dado, Mat.Plaster)
		self:box(0.02, 1.25, deep, -w / 2 + 0.01, 0.625, mid, dado, Mat.Plaster)
		self:box(0.02, 1.25, deep, w / 2 - 0.01, 0.625, mid, dado, Mat.Plaster)
		self:box(w, 0.035, 0.024, 0, 1.265, -d / 2 + 0.012, rgb(60, 56, 50), Mat.Plaster)
	end
	-- Roof beams.
	for x = -w / 2 + 1.2, w / 2 - 1, 2.6 do
		self:box(0.09, 0.22, deep, x, h - 0.11, mid, rgb(70, 66, 62), Mat.CorrodedMetal)
	end
end

function Set.stain(self: Set, x: number, z: number, size: number)
	for _ = 1, 3 do
		local s = size * self.rng:NextNumber(0.35, 1)
		local p = self:rod(s, 0.004, x + self.rng:NextNumber(-size, size) * 0.6, 0.003, z + self.rng:NextNumber(-size, size) * 0.6, "y", rgb(34, 32, 30), Mat.SmoothPlastic)
		p.Transparency = self.rng:NextNumber(0.45, 0.7)
		p.CastShadow = false
	end
end

function Set.tube(self: Set, x: number, y: number, z: number, length: number, color: Color3, brightness: number, along: string?)
	local turn = if along == "z" then 90 else 0
	self:box(length + 0.1, 0.05, 0.16, x, y + 0.06, z, rgb(196, 194, 186), Mat.Metal, turn)
	for _, side in { -0.045, 0.045 } do
		local lamp = self:rod(0.017, length, if along == "z" then x + side else x, y + 0.015, if along == "z" then z else z + side, if along == "z" then "z" else "x", color, Mat.Neon)
		lamp.CastShadow = false
	end
	local source = self:box(length, 0.02, 0.10, x, y - 0.02, z, color, Mat.Neon, turn)
	source.Transparency = 1
	source.CastShadow = false
	self:glow(source, color, 10, brightness * 0.62, true)
	for _, side in { -length * 0.35, length * 0.35 } do
		self:rod(0.004, 0.5, if along == "z" then x else x + side, y + 0.33, if along == "z" then z + side else z, "y", BLACK)
	end
end

function Set.tires(self: Set, x: number, z: number, count: number)
	for i = 0, count - 1 do
		local dx, dz = self.rng:NextNumber(-0.03, 0.03), self.rng:NextNumber(-0.03, 0.03)
		local y = 0.105 + i * 0.208
		self:rod(0.32, 0.150, x + dx, y, z + dz, "y", rgb(27, 27, 28), Mat.Rubber)
		self:rod(0.30, 0.200, x + dx, y, z + dz, "y", rgb(22, 22, 23), Mat.Rubber)
		self:rod(0.19, 0.203, x + dx, y, z + dz, "y", rgb(10, 10, 10), Mat.Rubber)
	end
end

function Set.drum(self: Set, x: number, z: number, color: Color3, lying: boolean?)
	local y = if lying then 0.29 else 0.44
	local axis = if lying then "z" else "y"
	self:rod(0.28, 0.88, x, y, z, axis, color, Mat.CorrodedMetal)
	for _, at in { -0.43, -0.15, 0.15, 0.43 } do
		self:rod(0.292, 0.022, x, if lying then y else y + at, if lying then z + at else z, axis, color:Lerp(BLACK, 0.25), Mat.Metal)
	end
end

function Set.chest(self: Set, x: number, z: number, turn: number)
	-- A roller cabinet with a box on top. Drawers never quite shut.
	local lean = CFrame.Angles(0, math.rad(turn), 0)
	local function on(w: number, h: number, d: number, dx: number, y: number, dz: number, color: Color3, material: Enum.Material)
		local p = self:box(w, h, d, x, y, z, color, material)
		p.CFrame = self:at(x, y, z) * lean * CFrame.new(dx / M, 0, dz / M)
	end
	on(0.72, 0.74, 0.46, 0, 0.49, 0, RED, Mat.Metal)
	on(0.66, 0.34, 0.36, 0, 1.03, -0.03, RED, Mat.Metal)
	on(0.74, 0.02, 0.48, 0, 0.87, 0, rgb(40, 40, 42), Mat.Rubber)
	local y = 0.18
	for i, h in { 0.16, 0.13, 0.11, 0.09, 0.09, 0.09 } do
		local out = if i == 4 then 0.12 elseif i == 2 then 0.03 else 0
		on(0.66, h - 0.012, 0.02 + out, 0, y + h / 2, 0.235 + out / 2, RED:Lerp(BLACK, 0.12), Mat.Metal)
		on(0.60, 0.012, 0.018, 0, y + h - 0.022, 0.250 + out, rgb(190, 190, 192), Mat.Metal)
		y += h
	end
	for i = 0, 2 do
		on(0.60, 0.085, 0.02, 0, 0.92 + i * 0.10, 0.155, RED:Lerp(BLACK, 0.12), Mat.Metal)
		on(0.54, 0.010, 0.016, 0, 0.955 + i * 0.10, 0.168, rgb(190, 190, 192), Mat.Metal)
	end
	for _, side in { -0.28, 0.28 } do
		on(0.05, 0.12, 0.12, side, 0.06, 0.15, BLACK, Mat.Rubber)
		on(0.05, 0.12, 0.12, side, 0.06, -0.15, BLACK, Mat.Rubber)
	end
	-- Left on the lid.
	on(0.22, 0.012, 0.028, 0.10, 1.208, 0.02, rgb(170, 172, 176), Mat.Metal)
	on(0.10, 0.12, 0.10, -0.22, 1.26, -0.05, rgb(60, 92, 128), Mat.SmoothPlastic)
end

function Set.bench(self: Set, x: number, z: number, w: number)
	self:box(w, 0.06, 0.70, x, 0.90, z, WOOD, Mat.WoodPlanks)
	self:box(w - 0.1, 0.04, 0.55, x, 0.28, z, WOOD:Lerp(BLACK, 0.3), Mat.WoodPlanks)
	for _, sx in { -1, 1 } do
		for _, sz in { -0.28, 0.28 } do
			self:box(0.07, 0.88, 0.07, x + sx * (w / 2 - 0.08), 0.44, z + sz, STEEL, Mat.CorrodedMetal)
		end
	end
	-- A vise on the corner.
	local vx = x + w / 2 - 0.30
	self:box(0.14, 0.05, 0.20, vx, 0.955, z + 0.22, rgb(58, 82, 104), Mat.Metal)
	self:box(0.11, 0.12, 0.09, vx, 1.03, z + 0.17, rgb(58, 82, 104), Mat.Metal)
	self:box(0.11, 0.11, 0.05, vx, 1.03, z + 0.31, rgb(58, 82, 104), Mat.Metal)
	self:rod(0.014, 0.20, vx, 1.00, z + 0.40, "z", STEEL, Mat.Metal)
	self:rod(0.007, 0.17, vx, 1.00, z + 0.48, "x", STEEL, Mat.Metal)
	-- And what was put down in passing.
	for i = 1, 5 do
		local at = x - w / 2 + 0.2 + (w - 0.8) * i / 6
		local kind = self.rng:NextInteger(1, 4)
		if kind == 1 then
			self:rod(0.045, 0.14, at, 1.0, z + self.rng:NextNumber(-0.2, 0.1), "y", ({ rgb(180, 60, 40), rgb(70, 110, 150), CREAM, rgb(200, 160, 50) })[self.rng:NextInteger(1, 4)], Mat.Metal)
		elseif kind == 2 then
			self:box(0.24, 0.10, 0.17, at, 0.98, z + self.rng:NextNumber(-0.2, 0.1), rgb(166, 128, 84), Mat.Cardboard, self.rng:NextNumber(-25, 25))
		elseif kind == 3 then
			self:box(0.22, 0.014, 0.024, at, 0.938, z + 0.12, rgb(176, 178, 182), Mat.Metal, self.rng:NextNumber(-60, 60))
		else
			self:box(0.30, 0.012, 0.21, at, 0.936, z + 0.05, rgb(196, 188, 170), Mat.Fabric, self.rng:NextNumber(-40, 40))
		end
	end
end

function Set.pegboard(self: Set, x: number, y: number, z: number, w: number)
	self:box(w, 0.95, 0.025, x, y, z, rgb(160, 130, 92), Mat.Cardboard)
	local steel = rgb(178, 180, 184)
	-- Spanners by size, screwdrivers, pliers, a hammer and a saw.
	for i = 0, 8 do
		local h = 0.30 - i * 0.022
		local px = x - w / 2 + 0.12 + i * 0.072
		self:box(0.018, h, 0.012, px, y + 0.32 - h / 2, z + 0.022, steel, Mat.Metal)
		self:rod(0.021, 0.012, px, y + 0.32, z + 0.022, "z", steel, Mat.Metal)
		self:rod(0.019, 0.012, px, y + 0.32 - h, z + 0.022, "z", steel, Mat.Metal)
	end
	for i = 0, 5 do
		local px = x + 0.08 + i * 0.075
		local color = ({ RED, YELLOW, rgb(40, 70, 130) })[i % 3 + 1]
		self:rod(0.016, 0.10, px, y + 0.30, z + 0.026, "y", color, Mat.SmoothPlastic)
		self:rod(0.005, 0.15, px, y + 0.175, z + 0.026, "y", steel, Mat.Metal)
	end
	self:rod(0.016, 0.34, x + w / 2 - 0.16, y + 0.12, z + 0.03, "y", WOOD, Mat.Wood)
	self:box(0.14, 0.045, 0.045, x + w / 2 - 0.16, y + 0.30, z + 0.035, rgb(70, 72, 76), Mat.Metal)
	self:box(0.42, 0.075, 0.006, x - w / 2 + 0.38, y - 0.26, z + 0.02, steel, Mat.Metal, 0, 0, -5)
	self:box(0.12, 0.11, 0.024, x - w / 2 + 0.64, y - 0.27, z + 0.026, WOOD, Mat.Wood, 0, 0, -5)
	for i = 0, 2 do
		self:rod(0.055 - i * 0.008, 0.03, x + 0.14 + i * 0.16, y - 0.25, z + 0.028, "z", ({ BLACK, rgb(190, 180, 150), rgb(120, 40, 36) })[i + 1], Mat.SmoothPlastic)
		self:rod(0.030 - i * 0.005, 0.032, x + 0.14 + i * 0.16, y - 0.25, z + 0.028, "z", rgb(150, 120, 84), Mat.Cardboard)
	end
end

function Set.shelves(self: Set, x: number, z: number, w: number, tall: number, turn: number?)
	local t = turn or 0
	local function on(p: Part, dx: number, y: number, dz: number)
		local cf = p.CFrame - p.CFrame.Position
		p.CFrame = self:at(x, y, z) * CFrame.Angles(0, math.rad(t), 0) * CFrame.new(dx / M, 0, dz / M) * (self.base.Rotation:Inverse() * cf)
	end
	for _, sx in { -1, 1 } do
		for _, sz in { -0.2, 0.2 } do
			on(self:box(0.04, tall, 0.04, x, 0, z, STEEL, Mat.CorrodedMetal), sx * w / 2, tall / 2, sz)
		end
	end
	local levels = math.floor(tall / 0.48)
	for level = 0, levels - 1 do
		local y = 0.14 + level * 0.48
		on(self:box(w, 0.025, 0.44, x, 0, z, STEEL:Lerp(BLACK, 0.2), Mat.Metal), 0, y, 0)
		local at = -w / 2 + 0.12
		while at < w / 2 - 0.16 do
			local kind = self.rng:NextInteger(1, 5)
			if kind <= 2 then
				local color = ({ rgb(188, 58, 40), rgb(56, 96, 140), CREAM, rgb(206, 166, 48), GREEN, rgb(200, 200, 198) })[self.rng:NextInteger(1, 6)]
				on(self:rod(0.075, 0.18, x, 0, z, "y", color, Mat.Metal), at, y + 0.103, self.rng:NextNumber(-0.06, 0.1))
				on(self:rod(0.078, 0.012, x, 0, z, "y", rgb(180, 180, 182), Mat.Metal), at, y + 0.195, 0.02)
				at += 0.19
			elseif kind == 3 then
				local bw, bh = self.rng:NextNumber(0.24, 0.36), self.rng:NextNumber(0.16, 0.30)
				on(self:box(bw, bh, 0.30, x, 0, z, rgb(164, 126, 82), Mat.Cardboard), at + bw / 2 - 0.06, y + 0.013 + bh / 2, 0)
				at += bw + 0.06
			elseif kind == 4 then
				on(self:box(0.17, 0.26, 0.11, x, 0, z, ({ rgb(38, 40, 44), rgb(188, 120, 30), rgb(120, 24, 24) })[self.rng:NextInteger(1, 3)], Mat.SmoothPlastic), at, y + 0.143, 0.02)
				on(self:rod(0.022, 0.05, x, 0, z, "y", YELLOW, Mat.SmoothPlastic), at + 0.04, y + 0.295, 0.02)
				at += 0.24
			else
				at += 0.14
			end
		end
	end
end

function Set.shutter(self: Set, x: number, z: number, w: number, h: number, open: number)
	-- Slats, rolled up as far as open says.
	local slat = 0.105
	local y = h
	while y > open + 0.05 do
		self:box(w, slat - 0.012, 0.03, x, y - slat / 2, z, rgb(134, 132, 124), Mat.Metal, 0, 9)
		y -= slat
	end
	self:box(w, 0.09, 0.06, x, y, z, rgb(80, 78, 74), Mat.CorrodedMetal)
	self:rod(0.20, w + 0.2, x, h + 0.16, z + 0.12, "x", rgb(108, 104, 96), Mat.CorrodedMetal)
	for _, side in { -1, 1 } do
		self:box(0.12, h, 0.14, x + side * (w / 2 + 0.05), h / 2, z, YELLOW:Lerp(RUST, 0.25), Mat.CorrodedMetal)
	end
end

function Set.stand(self: Set, x: number, z: number)
	self:box(0.20, 0.02, 0.20, x, 0.01, z, RED, Mat.Metal)
	for _, sx in { -1, 1 } do
		self:box(0.03, 0.30, 0.03, x + sx * 0.055, 0.15, z, RED, Mat.Metal, 0, 0, sx * 14)
	end
	self:rod(0.022, 0.20, x, 0.32, z, "y", STEEL, Mat.Metal)
	self:box(0.09, 0.03, 0.05, x, 0.43, z, STEEL, Mat.Metal)
end

function Set.jack(self: Set, x: number, z: number, turn: number)
	self:box(0.26, 0.09, 0.62, x, 0.10, z, RED, Mat.Metal, turn)
	self:rod(0.05, 0.30, x, 0.06, z + 0.24, "x", BLACK, Mat.Metal, turn)
	self:rod(0.016, 1.05, x + 0.02, 0.52, z + 0.50, "y", rgb(180, 180, 182), Mat.Metal, turn, 24)
	self:rod(0.022, 0.16, x + 0.02, 0.98, z + 0.71, "y", BLACK, Mat.Rubber, turn, 24)
end

function Set.compressor(self: Set, x: number, z: number)
	self:rod(0.20, 0.95, x, 0.36, z, "x", rgb(36, 74, 122), Mat.Metal)
	self:box(0.34, 0.24, 0.24, x - 0.10, 0.68, z, rgb(60, 62, 64), Mat.Metal)
	self:rod(0.13, 0.05, x + 0.16, 0.70, z, "x", BLACK, Mat.Metal)
	for _, side in { -0.36, 0.36 } do
		self:rod(0.09, 0.05, x + side, 0.09, z + 0.16, "z", BLACK, Mat.Rubber)
	end
	-- Its hose, coiled on the wall side.
	for i = 0, 3 do
		self:rod(0.17 - i * 0.012, 0.018, x + 0.75, 0.012 + i * 0.018, z + 0.10, "y", rgb(196, 116, 30), Mat.Rubber)
		self:rod(0.15 - i * 0.012, 0.0185, x + 0.75, 0.012 + i * 0.018, z + 0.10, "y", CONCRETE:Lerp(BLACK, 0.2), Mat.Concrete)
	end
end

function Set.extinguisher(self: Set, x: number, y: number, z: number)
	self:box(0.30, 0.42, 0.015, x, y + 0.05, z - 0.09, RED, Mat.Metal)
	self:rod(0.075, 0.44, x, y, z, "y", RED, Mat.Metal)
	self:rod(0.03, 0.07, x, y + 0.25, z, "y", BLACK, Mat.Metal)
	self:rod(0.077, 0.10, x, y + 0.02, z, "y", CREAM, Mat.SmoothPlastic)
end

function Set.paper(self: Set, w: number, h: number, x: number, y: number, z: number, text: string, size: number, roll: number, color: Color3?, extra: { [string]: any }?): Part
	local sheet = self:box(w, h, 0.004, x, y, z, color or rgb(228, 222, 206), Mat.SmoothPlastic, 0, 0, roll)
	self:write(sheet, Enum.NormalId.Back, text, size, rgb(28, 27, 26), nil, extra)
	-- A strip of tape at the top.
	self:box(0.07, 0.024, 0.0045, x, y + h / 2 * math.cos(math.rad(roll)), z + 0.001, rgb(212, 190, 128), Mat.SmoothPlastic, 0, 0, roll + 7)
	return sheet
end

function Set.window(self: Set, x: number, y: number, z: number, w: number, h: number, color: Color3)
	local pane = self:box(w, h, 0.03, x, y, z, color, Mat.Neon)
	pane.CastShadow = false
	for i = 0, 4 do
		self:box(0.035, h + 0.06, 0.06, x - w / 2 + w * i / 4, y, z + 0.02, BLACK, Mat.CorrodedMetal)
	end
	for i = 0, 2 do
		self:box(w + 0.06, 0.035, 0.06, x, y - h / 2 + h * i / 2, z + 0.02, BLACK, Mat.CorrodedMetal)
	end
	return pane
end

-- ---------------------------------------------------------------- The five sets

-- Where the camera stands in each: eye and what it looks at, and the angle of the lens. stage: where the car stands.
type Shot = { eye: Vector3, look: Vector3, fov: number }
Garage.shots = {
	Main = { eye = Vector3.new(-1.9, 1.35, 4.5), look = Vector3.new(-0.75, 0.95, -1.2), fov = 50 },
	Play = { eye = Vector3.new(-2.3, 1.75, 5.9), look = Vector3.new(-0.7, 1.15, -3.0), fov = 50 },
	Customize = { eye = Vector3.new(4.2, 1.7, 4.6), look = Vector3.new(0, 0.6, 0), fov = 45 },
	Settings = { eye = Vector3.new(-0.5, 1.62, 2.6), look = Vector3.new(-0.15, 1.18, -1.6), fov = 48 },
	Credits = { eye = Vector3.new(-0.7, 1.6, 3.2), look = Vector3.new(-0.45, 1.6, -1.8), fov = 48 },
	Records = { eye = Vector3.new(0.4, 1.6, 2.4), look = Vector3.new(0.75, 1.55, -1.8), fov = 46 },
	Shop = { eye = Vector3.new(4.2, 1.7, 4.6), look = Vector3.new(0, 0.6, 0), fov = 45 },
	Cars = { eye = Vector3.new(4.2, 1.7, 4.6), look = Vector3.new(0, 0.6, 0), fov = 45 },
	Tuning = { eye = Vector3.new(4.2, 1.7, 4.6), look = Vector3.new(0, 0.6, 0), fov = 45 },
} :: { [string]: Shot }
-- The rooms where one meets others are by the same doors.
local BY_THE_DOORS = { "Rooms", "Join", "Lobby", "Solo", "Story" }
for _, name in BY_THE_DOORS do
	Garage.shots[name] = Garage.shots.Play
end
Garage.shots.Today, Garage.shots.Guide = Garage.shots.Records, Garage.shots.Records
local STAGES: { [string]: { x: number, z: number, turn: number } } = {
	Main = { x = 1.15, z = -0.75, turn = 201 },
	Play = { x = 0.7, z = 0.4, turn = 6 },
	Customize = { x = 0, z = 0, turn = 180 },
	Shop = { x = 0, z = 0, turn = 180 },
	Cars = { x = 0, z = 0, turn = 180 },
	Tuning = { x = 0, z = 0, turn = 180 },
}

local AIR = 0.45 -- m between the camera and a wall
local LONG, HUGE = 1.1, 1.5
local BIG: { [string]: { x: number, z: number, turn: number } } = {
	Main = { x = 1.15, z = -0.15, turn = 194 },
	Play = { x = 1.0, z = 0.1, turn = 6 },
}

for _, name in BY_THE_DOORS do
	STAGES[name], BIG[name] = STAGES.Play, BIG.Play
end

local sets: { [string]: Set } = {}

-- The spray booth, as wide, deep and high as what is painted in it needs.
local function booth(s: any, w: number, d: number, h: number)
	-- The spray booth: pale panels, filters, and light from all sides so that a colour can be judged.
	s:shell(w, d, h, rgb(126, 124, 120), rgb(196, 196, 190), Mat.Metal)
	local side, back = w / 2, d / 2
	for i = -4, 4 do
		for _, z in { 0.02 - back, back - 0.02 } do
			s:box(0.03, h, 0.03, i * w / 9, h / 2, z, rgb(150, 150, 146), Mat.Metal)
		end
		for _, x in { 0.02 - side, side - 0.02 } do
			s:box(0.03, h, 0.03, x, h / 2, i * d * 0.11, rgb(150, 150, 146), Mat.Metal)
		end
	end
	-- Test cards, sprayed and taped up to dry.
	for i, color in { rgb(208, 206, 200), RED, rgb(226, 102, 22), rgb(214, 170, 60), rgb(24, 74, 50), rgb(28, 72, 160), rgb(92, 48, 130), rgb(228, 118, 166), rgb(62, 63, 66) } do
		local z, y, roll = -3.1 + (i - 1) * 0.36, 1.75 + s.rng:NextNumber(-0.05, 0.05), s.rng:NextNumber(-5, 5)
		s:box(0.006, 0.40, 0.27, 0.015 - side, y, z, rgb(206, 178, 132), Mat.Cardboard, 0, roll)
		s:box(0.006, 0.27, 0.23, 0.018 - side, y + 0.03, z, color, Mat.SmoothPlastic, 0, roll)
		s:box(0.007, 0.03, 0.08, 0.019 - side, y + 0.20, z, rgb(212, 190, 128), Mat.SmoothPlastic, 0, roll + 6)
	end
	-- The grating the air is drawn down through.
	for i = -13, 13 do
		s:box(2.5, 0.012, 0.03, 0, 0.006, i * 0.20, rgb(70, 70, 70), Mat.DiamondPlate)
	end
	for _, x in { -1.27, 1.27 } do
		s:box(0.06, 0.016, 5.4, x, 0.008, 0, rgb(96, 96, 94), Mat.Metal)
	end
	s:shelves(0.6 - side, 0.45 - back, 1.1, 2.1)
	s:bench(2.4 - side, 0.55 - back, 1.8)
	s:drum(side - 0.45, 0.55 - back, rgb(190, 188, 180))
	s:rod(0.02, 1.5, side - 1.1, 0.75, 0.4 - back, "y", STEEL, Mat.Metal)
	s:box(0.55, 0.75, 0.05, side - 1.1, 1.35, 0.4 - back, rgb(206, 200, 184), Mat.Fabric, 0, 0, 4)
	s:paper(0.42, 0.30, -0.65, 1.7, 0.04 - back, "MASK UP.\nyes you.", 60, -2)
	for _, x in { -0.644 * side, 0.644 * side } do
		s:tube(x, h - 0.45, 0, d * 0.44, COLD, 0.95, "z")
	end
	for _, k in { -1, 1 } do
		-- Upright lamps in the corners.
		for _, z in { -0.72 * back, 0.72 * back } do
			local strip = s:box(0.06, h * 0.54, 0.10, k * (side - 0.08), h * 0.443, z, COLD, Mat.Neon)
			strip.CastShadow = false
			s:glow(strip, COLD, 7, 0.28)
		end
	end
end

local builders: { [string]: (Set) -> () } = {
	Main = function(s)
		s:shell(12, 8, 3.7, CONCRETE, BRICK, Mat.Brick, GREEN)
		s:shutter(-3.4, -3.86, 3.2, 2.7, 0.35)
		-- What is left of the day, under the door.
		local dusk = s:box(3.1, 0.36, 0.02, -3.4, 0.16, -3.95, rgb(255, 150, 82), Mat.Neon)
		dusk.CastShadow = false
		s:spot(dusk, Enum.NormalId.Back, rgb(255, 150, 86), 7, 110, 5)
		s:pegboard(2.5, 1.85, -3.97, 1.9)
		s:bench(2.6, -3.55, 2.9)
		s:chest(0.25, -3.35, 6)
		s:shelves(5.4, -2.0, 2.4, 2.1, -90)
		s:tires(-5.35, -3.2, 5)
		s:tires(-5.40, -2.45, 3)
		s:drum(-5.45, -1.60, rgb(44, 78, 118))
		s:drum(4.55, -3.55, RUST)
		s:compressor(-0.85, -3.65)
		s:jack(-1.6, -1.0, 24)
		s:stand(-1.15, 0.4)
		s:stand(-0.92, 0.75)
		s:extinguisher(-1.45, 1.35, -3.88)
		s:window(4.75, 2.75, -3.97, 1.7, 0.8, rgb(92, 84, 110))
		local clock = s:rod(0.17, 0.04, 1.02, 2.62, -3.96, "z", CREAM, Mat.SmoothPlastic)
		clock.CastShadow = false
		s:rod(0.185, 0.03, 1.02, 2.62, -3.97, "z", BLACK, Mat.Metal)
		s:box(0.012, 0.10, 0.01, 1.045, 2.66, -3.935, BLACK, nil, 0, 0, -32)
		s:box(0.009, 0.14, 0.01, 0.965, 2.655, -3.934, BLACK, nil, 0, 0, 58)
		s:paper(0.30, 0.40, 0.25, 1.86, -3.985, "BRAKE PADS\nTHURSDAY!!", 42, -3)
		s:paper(0.21, 0.29, 0.60, 1.72, -3.985, "who took the 10mm", 34, 4, rgb(236, 214, 120))
		s:paper(0.42, 0.60, -0.72, 1.90, -3.985, "DECEMBER", 40, 1, nil, { TextYAlignment = Enum.TextYAlignment.Top })
		-- Bay lines, worn through where cars turn in.
		for _, x in { -1.05, 2.95 } do
			for i = 0, 5 do
				local line = s:box(0.09, 0.004, s.rng:NextNumber(0.5, 0.85), x, 0.002, -3.0 + i * 1.05, YELLOW, Mat.Concrete)
				line.Transparency = s.rng:NextNumber(0.1, 0.45)
			end
		end
		s:stain(1.1, 0.6, 0.42)
		s:stain(-2.6, 0.2, 0.30)
		s:stain(3.6, -1.6, 0.25)
		s:tube(0.9, 3.05, -0.6, 2.4, COLD, 1.5)
		s:tube(-2.9, 3.05, -0.9, 2.4, WARM, 0.75)
		s:tube(2.6, 3.0, -3.1, 1.6, WARM, 1.0)
	end,
	Play = function(s)
		-- Two doors side by side. One is open to the street, the other has a chain on it.
		s:shell(10, 9, 3.7, CONCRETE, PLASTER, Mat.Plaster, rgb(86, 70, 58))
		s:shutter(0.7, -4.32, 3.5, 2.9, 2.75)
		s:shutter(-3.05, -4.32, 2.9, 2.9, 0)
		local street = s:box(3.5, 2.85, 0.02, 0.7, 1.42, -4.44, rgb(24, 28, 46), Mat.SmoothPlastic)
		street.CastShadow = false
		-- The street at night: kerb, lit windows and one lamp.
		for i = 0, 11 do
			local lit = s:box(0.13, 0.17, 0.01, -0.75 + (i % 6) * 0.52 + s.rng:NextNumber(-0.04, 0.04), 1.75 + (i // 6) * 0.50, -4.425, if s.rng:NextNumber() < 0.55 then rgb(255, 196, 112) else rgb(44, 48, 66), Mat.Neon)
			lit.CastShadow = false
		end
		s:box(3.5, 0.55, 0.012, 0.7, 0.28, -4.426, rgb(40, 40, 44), Mat.Asphalt)
		s:box(3.5, 0.05, 0.02, 0.7, 0.57, -4.42, rgb(120, 118, 112), Mat.Concrete)
		local lamp = s:box(3.3, 2.5, 0.02, 0.7, 1.4, -4.40, rgb(255, 176, 104), Mat.Neon)
		lamp.Transparency = 1
		lamp.CastShadow = false
		s:spot(lamp, Enum.NormalId.Back, rgb(255, 182, 112), 9, 120, 5, true)
		-- The chain and its sign.
		for i = -6, 6 do
			s:rod(0.020, 0.13, -3.05 + i * 0.115, 1.22 - (1 - (i / 6) ^ 2) * 0.10, -4.24, "x", rgb(150, 150, 152), Mat.Metal, 0, (i % 2) * 90)
		end
		local sign = s:box(1.15, 0.52, 0.02, -3.05, 1.50, -4.22, rgb(178, 140, 94), Mat.Cardboard, 0, 0, 3)
		s:write(sign, Enum.NormalId.Back, "MULTIPLAYER\nnow open", 150, rgb(30, 28, 26))
		s:tires(4.35, -3.6, 4)
		s:drum(4.4, -2.75, YELLOW:Lerp(RUST, 0.4))
		s:shelves(-4.45, -1.2, 2.2, 2.1, 90)
		s:chest(3.6, -3.75, -12)
		s:extinguisher(-1.2, 1.30, -4.38)
		s:stain(0.8, 2.5, 0.35)
		for _, x in { -0.85, 2.25 } do
			for i = 0, 6 do
				local line = s:box(0.09, 0.004, 0.75, x, 0.002, -3.6 + i * 1.05, YELLOW, Mat.Concrete)
				line.Transparency = s.rng:NextNumber(0.1, 0.45)
			end
		end
		s:tube(0.7, 3.1, 1.2, 2.4, COLD, 1.1)
		s:tube(-3.0, 3.1, -2.6, 1.8, WARM, 0.8)
	end,
	Customize = function(s)
		-- Wide enough to walk all the way round a van.
		booth(s, 15.5, 15, 4.6)
		for _, x in { -2.2, 2.2 } do
			s:tube(x, 4.2, 0, 5, COLD, 0.8, "z")
		end
	end,
	-- The same for lorries.
	Hall = function(s)
		booth(s, 26, 26, 7)
		for _, x in { -3.4, 3.4 } do
			for _, z in { -5, 5 } do
				s:tube(x, 6.4, z, 5, COLD, 1.25, "z")
			end
		end
	end,
	-- And for whatever they have in tow.
	Yard = function(s)
		booth(s, 34, 44, 6.4)
		for _, x in { -4.6, 4.6 } do
			for _, z in { -13, -5, 3, 11 } do
				s:tube(x, 5.9, z, 5, COLD, 1.25, "z")
			end
		end
	end,
	Settings = function(s)
		-- The office: where the bills are, and the fuse box.
		s:shell(6, 5.4, 2.9, rgb(98, 82, 64), rgb(158, 150, 126), Mat.Plaster, rgb(96, 84, 62))
		s:box(1.9, 0.05, 0.80, 0.85, 0.76, -2.15, WOOD, Mat.Wood)
		for _, x in { 0.12, 1.58 } do
			s:box(0.42, 0.72, 0.68, x, 0.37, -2.15, rgb(100, 98, 86), Mat.Metal)
			for i = 0, 2 do
				s:box(0.36, 0.20, 0.02, x, 0.15 + i * 0.225, -1.80, rgb(116, 114, 100), Mat.Metal)
				s:box(0.12, 0.018, 0.02, x, 0.20 + i * 0.225, -1.785, rgb(190, 190, 188), Mat.Metal)
			end
		end
		-- An old monitor with something green on it.
		s:box(0.46, 0.40, 0.42, 1.10, 1.02, -2.25, rgb(188, 180, 158), Mat.SmoothPlastic, -14)
		local screen = s:box(0.36, 0.28, 0.01, 1.153, 1.03, -2.028, rgb(24, 44, 34), Mat.SmoothPlastic, -14)
		s:write(screen, Enum.NormalId.Back, "RENT   DUE\nPARTS  DUE\nFUN    PAID", 34, rgb(112, 230, 150), Enum.Font.RobotoMono, { TextXAlignment = Enum.TextXAlignment.Left })
		s:glow(screen, rgb(110, 230, 150), 1.6, 0.6)
		s:box(0.44, 0.03, 0.16, 1.02, 0.80, -1.88, rgb(188, 180, 158), Mat.SmoothPlastic, -10)
		s:rod(0.042, 0.10, 0.45, 0.835, -1.92, "y", rgb(186, 62, 44), Mat.SmoothPlastic)
		for i = 0, 4 do
			s:box(0.21, 0.012, 0.30, 0.20 + i * 0.004, 0.792 + i * 0.012, -2.2, rgb(224, 218, 202), Mat.SmoothPlastic, s.rng:NextNumber(-12, 12))
		end
		-- The fuse box, open.
		s:box(0.74, 0.98, 0.10, -1.35, 1.62, -2.64, rgb(118, 122, 118), Mat.Metal)
		s:box(0.66, 0.90, 0.02, -1.35, 1.62, -2.58, rgb(50, 52, 52), Mat.Metal)
		s:box(0.72, 0.96, 0.03, -2.04, 1.62, -2.36, rgb(118, 122, 118), Mat.Metal, -62)
		for row = 0, 4 do
			for i = 0, 3 do
				s:box(0.12, 0.11, 0.05, -1.60 + i * 0.165, 1.96 - row * 0.165, -2.56, rgb(28, 28, 30), Mat.SmoothPlastic)
				local up = s.rng:NextNumber() < 0.8
				s:box(0.035, 0.045, 0.04, -1.60 + i * 0.165, 1.96 - row * 0.165 + (if up then 0.016 else -0.016), -2.52, if up then rgb(196, 194, 184) else RED, Mat.SmoothPlastic)
			end
		end
		s:rod(0.020, 0.72, -1.50, 2.50, -2.64, "y", STEEL, Mat.Metal)
		s:rod(0.020, 0.72, -1.25, 2.50, -2.64, "y", STEEL, Mat.Metal)
		s:paper(0.24, 0.17, -0.72, 1.72, -2.685, "do NOT touch\nthe third one", 34, -4, rgb(236, 214, 120))
		-- A board full of paper.
		s:box(1.30, 0.82, 0.03, 1.15, 1.92, -2.68, rgb(168, 122, 78), Mat.Cardboard)
		for i, text in { "INVOICE\n#0417", "tyres x4\ncash", "ring Sipho\nabout gearbox", "PAID", "Sat 6am\ntouge" } do
			s:paper(0.20, 0.25, 0.66 + (i - 1) * 0.245, 1.94 + s.rng:NextNumber(-0.14, 0.12), -2.655, text, 28, s.rng:NextNumber(-9, 9), if i % 2 == 0 then rgb(236, 214, 120) else nil)
		end
		s:box(0.46, 1.32, 0.56, 2.60, 0.66, -2.30, rgb(92, 98, 86), Mat.Metal)
		for i = 0, 3 do
			s:box(0.40, 0.29, 0.02, 2.60, 0.18 + i * 0.32, -2.01, rgb(104, 110, 98), Mat.Metal)
			s:box(0.13, 0.03, 0.03, 2.60, 0.23 + i * 0.32, -1.99, rgb(190, 190, 188), Mat.Metal)
		end
		s:tires(-2.45, -1.1, 2)
		s:window(-0.10, 2.32, -2.69, 0.9, 0.55, rgb(70, 84, 124))
		-- A desk lamp does most of the work.
		s:rod(0.08, 0.02, 1.62, 0.80, -2.30, "y", BLACK, Mat.Metal)
		s:rod(0.010, 0.42, 1.62, 0.99, -2.24, "y", BLACK, Mat.Metal, 0, 18)
		local shade = s:rod(0.085, 0.13, 1.60, 1.20, -2.10, "y", GREEN, Mat.Metal, 0, -30)
		s:glow(shade, WARM, 4.2, 1.5, true)
		s:tube(-1.2, 2.62, -0.9, 1.3, WARM, 0.75)
	end,
	Credits = function(s)
		-- The wall everyone who worked here ended up on.
		s:shell(7, 6, 3.4, CONCRETE, BRICK, Mat.Brick)
		local tag = s:box(3.1, 0.75, 0.01, 1.05, 2.62, -2.985, BRICK, Mat.Brick)
		tag.Transparency = 1
		s:write(tag, Enum.NormalId.Back, "SLIPSTREAM STREETS", 240, rgb(236, 230, 214), Enum.Font.PermanentMarker, { TextWrapped = false })
		local cars = { RED, rgb(228, 118, 166), rgb(226, 224, 218), rgb(28, 72, 160), YELLOW, rgb(40, 40, 42), rgb(24, 74, 50) }
		for i, note in { "first start", "it drifts!", "traffic day", "bent it again", "new wing", "3 am", "sold (never)" } do
			local x, y = 0.05 + ((i - 1) % 4) * 0.62 + s.rng:NextNumber(-0.05, 0.05), 1.92 - ((i - 1) // 4) * 0.66 + s.rng:NextNumber(-0.05, 0.05)
			local roll = s.rng:NextNumber(-8, 8)
			s:paper(0.42, 0.50, x, y, -2.985, note, 46, roll, rgb(236, 232, 220), { TextYAlignment = Enum.TextYAlignment.Bottom })
			-- The picture: sky, road and a small car.
			s:box(0.36, 0.34, 0.006, x, y + 0.05, -2.983, rgb(120 + i * 12, 132, 150 - i * 8), Mat.SmoothPlastic, 0, 0, roll)
			s:box(0.36, 0.10, 0.007, x, y - 0.07, -2.983, rgb(58, 58, 60), Mat.SmoothPlastic, 0, 0, roll)
			s:box(0.20, 0.045, 0.009, x, y - 0.025, -2.983, cars[i], Mat.SmoothPlastic, 0, 0, roll)
			s:box(0.10, 0.035, 0.009, x - 0.01, y + 0.015, -2.983, rgb(30, 32, 36), Mat.SmoothPlastic, 0, 0, roll)
		end
		s:bench(1.4, -2.6, 2.6)
		s:tires(3.05, -2.4, 4)
		s:drum(-3.0, -2.5, rgb(44, 78, 118))
		-- A string of bulbs.
		for i = 0, 12 do
			local t = i / 12
			local bulb = s:box(0.045, 0.06, 0.045, -2.6 + 5.6 * t, 3.12 - 0.30 * 4 * t * (1 - t), -2.75, rgb(255, 206, 130), Mat.Neon)
			bulb.CastShadow = false
			if i % 4 == 0 then
				s:glow(bulb, WARM, 3.4, 0.9)
			end
		end
		s:tube(0.6, 3.0, -0.6, 1.8, WARM, 0.8)
	end,
}

-- Builds a set the first time it is needed.
function Garage.open(name: string)
	-- Some rooms are another look at one that is there already.
	local same = ({ Shop = "Customize", Cars = "Customize", Tuning = "Customize", Records = "Credits", Today = "Credits", Guide = "Credits", Rooms = "Play", Solo = "Play", Join = "Play", Lobby = "Play", Story = "Play" } :: { [string]: string })[name]
	if same then
		Garage.open(same)
		sets[name] = sets[same]
		return
	end
	if not sets[name] then
		local index = ({ Main = 0, Play = 1, Customize = 2, Settings = 3, Credits = 4, Hall = 5, Yard = 6 } :: { [string]: number })[name]
		local set = newSet(index, name)
		builders[name](set)
		set.folder.Parent = workspace
		sets[name] = set
	end
end

-- The set that is used for a room, which for a lorry or a trailer is a larger one.
local function setOf(name: string, far: number?, isTowing: boolean?): Set
	local set = sets[name]
	if set == sets.Customize or isTowing then
		if isTowing then
			Garage.open("Yard")
			return sets.Yard
		elseif (far or 1) > HUGE then
			Garage.open("Hall")
			return sets.Hall
		end
	end
	return set
end

Garage.setOf = setOf

-- Keeps the camera between the walls. at and look: metres in the set. Too far out, it comes closer along the same line.
-- Returns where it stands and how much closer that is, 1 for not at all.
local function indoors(set: Set, at: Vector3, look: Vector3): (Vector3, number)
	local room = set.room
	local low = Vector3.new(AIR - room.w / 2, 0.15, AIR - room.d / 2)
	local high = Vector3.new(room.w / 2 - AIR, room.h - AIR - 0.2, room.d / 2 + BEHIND - AIR)
	-- What is being looked at is indoors itself, or nearly.
	look = look:Max(low):Min(high)
	at = Vector3.new(at.X, math.clamp(at.Y, low.Y, high.Y), at.Z) -- floor and ceiling only stop it going further down or up
	local way, share = at - look, 1
	for _, axis in { "X", "Z" } do
		local from, by = (look :: any)[axis], (way :: any)[axis]
		if from + by > (high :: any)[axis] then
			share = math.min(share, ((high :: any)[axis] - from) / by)
		elseif from + by < (low :: any)[axis] then
			share = math.min(share, ((low :: any)[axis] - from) / by)
		end
	end
	return look + way * share, share
end

-- As much as before in the picture from closer by, up to a point. fov: degrees.
function Garage.lens(fov: number, share: number): number
	return math.min(math.deg(2 * math.atan(math.tan(math.rad(fov / 2)) / math.max(share, 0.1))), math.max(fov, 74))
end

-- eye and look: metres in the car's frame, z backwards, for a car on this stage. Returns the camera and what is left of
-- the way to it.
function Garage.view(name: string, far: number?, isTowing: boolean?, eye: Vector3, look: Vector3): (CFrame, number)
	local stage = Garage.stage(name, far, isTowing) :: CFrame
	local set = setOf(name, far, isTowing)
	local base = set:at(0, 0, 0)
	local at = base:PointToObjectSpace((stage * CFrame.new(eye / M)).Position) * M
	local to = base:PointToObjectSpace((stage * CFrame.new(look / M)).Position) * M
	local from, share = indoors(set, at, to)
	return CFrame.lookAt((base * CFrame.new(from / M)).Position, (base * CFrame.new(to / M)).Position), share
end

-- What the camera sees in a set: its frame and lens. Offsets are in metres. far: how much room the car takes, as in
-- Shared/Garage/Cars; a pickup or a lorry is looked at from further back.
function Garage.shot(name: string, eye: Vector3?, look: Vector3?, far: number?): (CFrame, number)
	local set, shot = sets[name], Garage.shots[name]
	if name == "Main" and (far or 1) > LONG then
		eye = if (far or 1) > HUGE then Vector3.new(-2.9, 1.8, 7.6) else Vector3.new(-1.9, 1.5, 6.1)
	end
	local from, to = eye or shot.eye, look or shot.look
	local at, share = indoors(set, from, to)
	return CFrame.lookAt(set:at(at.X, at.Y, at.Z).Position, set:at(to.X, to.Y, to.Z).Position), share
end

-- Where the car stands in a set, on the floor. Nil if there is none in it. A long one stands elsewhere, and one with a
-- trailer behind it in a place of its own.
function Garage.stage(name: string, far: number?, isTowing: boolean?): CFrame?
	if isTowing then
		return setOf(name, far, isTowing):at(0, 0, 6) * CFrame.Angles(0, math.rad(180), 0)
	end
	local at = if (far or 1) > LONG and BIG[name] then BIG[name] else STAGES[name]
	return if at then setOf(name, far):at(at.x, 0, at.z) * CFrame.Angles(0, math.rad(at.turn), 0) else nil
end

return Garage

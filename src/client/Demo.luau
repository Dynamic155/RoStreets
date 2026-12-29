--!strict
-- A little road seen from above on which each lesson is played, over and over, with the buttons that are pressed for it.
-- One's own car is in the accent. Everything is drawn from plain shapes.
local Shapes = require("./Shapes")
local Style = require("./Style")

local Demo = {}
Demo.__index = Demo

local W, H = 252, 116
local LANES = { 36, 80 } -- the middle of each
local CENTER = Enum.TextXAlignment.Center

-- What a scene may set, for one moment of it. x: 0 to W, y: 0 to H, turn: degrees. keys: which are held down.
type Pose = { x: number, y: number, turn: number }
export type Frame = {
	me: Pose, cars: { Pose }, scroll: number, keys: { [string]: boolean }, wake: number?, bar: number?, brake: boolean?, wind: number?, note: string?, spark: number?, skid: boolean?, burst: number?,
}
type Scene = { seconds: number, lanes: string?, hasTruck: boolean?, at: (number) -> Frame }

local function smooth(t: number, a: number, b: number): number
	local k = math.clamp((t - a) / (b - a), 0, 1)
	return k * k * (3 - 2 * k)
end
local function pose(x: number, y: number, turn: number?): Pose
	return { x = x, y = y, turn = turn or 0 }
end

-- t: seconds since it began.
local SCENES: { [string]: Scene } = {
	Go = { seconds = 3.4, at = function(t)
		local go = smooth(t, 0.5, 2.6)
		local weave = smooth(t, 1.5, 1.9) - smooth(t, 2.2, 2.6)
		return { me = pose(54 + go * 70, LANES[1] + 6 + weave * 24, (smooth(t, 1.5, 1.7) - smooth(t, 1.7, 1.9) - smooth(t, 2.2, 2.4) + smooth(t, 2.4, 2.6)) * 14), cars = {}, scroll = go * 230, keys = { gas = t > 0.5, right = t > 1.5 and t < 1.9, left = t > 2.2 and t < 2.6 }, wind = go }
	end },
	Brake = { seconds = 3, at = function(t)
		local slow = smooth(t, 0.8, 2.2)
		return { me = pose(150 - slow * 50, LANES[1], 0), cars = {}, scroll = 230 * (1 - slow * 0.88), keys = { gas = t < 0.7, brake = t > 0.8 }, brake = t > 0.8, wind = 1 - slow }
	end },
	Pass = { seconds = 3.2, at = function(t)
		local k = t / 3.2
		local x = -20 + k * 300
		local near = math.exp(-((x - 130) / 34) ^ 2)
		return { me = pose(x, LANES[1] + 21, 0), cars = { pose(130 - k * 14, LANES[1] - 2, 0) }, scroll = 200, keys = { gas = true }, spark = near, note = if near > 0.35 then "+250" else nil }
	end },
	Tuck = { seconds = 4.2, hasTruck = true, at = function(t)
		local come = smooth(t, 0.2, 1.5)
		return { me = pose(28 + come * 66, LANES[1], 0), cars = { pose(188, LANES[1], 0) }, scroll = 220, keys = { gas = true }, wake = 0.35 + come * 0.65, bar = math.clamp((t - 1.3) / 2.5, 0, 1), wind = come }
	end },
	Sling = { seconds = 3.6, hasTruck = true, at = function(t)
		local out, on = smooth(t, 1.1, 1.7), smooth(t, 1.3, 2.9)
		local turn = (smooth(t, 1.05, 1.3) - smooth(t, 1.45, 1.75)) * 20
		return { me = pose(94 + on * 170, LANES[1] + out * (LANES[2] - LANES[1]), turn), cars = { pose(188 - on * 60, LANES[1], 0) }, scroll = 220 + on * 160, keys = { gas = true, right = t > 1.0 and t < 1.6 }, wake = 1 - out, bar = if t < 1.4 then 0.78 + math.min(t, 1) * 0.22 else math.max(0, 1 - (t - 1.4) / 1.6), wind = 0.6 + out, burst = if t > 1.4 then (t - 1.4) / 0.7 else nil, note = if t > 0.35 and t < 1.3 then "NOW!" else nil }
	end },
	Drift = { seconds = 3.4, at = function(t)
		local k = smooth(t, 0.7, 1.2) - smooth(t, 2.3, 2.9)
		return { me = pose(110 + k * 20, LANES[1] + smooth(t, 0.7, 2.4) * 34 - smooth(t, 2.5, 3.2) * 34, k * 38), cars = {}, scroll = 180, keys = { gas = t > 1, right = t > 0.5 and t < 1.0, drift = t > 0.7 and t < 1.0, left = t > 1.3 and t < 2.3 }, skid = k > 0.3 }
	end },
	Against = { seconds = 3.4, lanes = "Both", at = function(t)
		local out = smooth(t, 0.4, 1) - smooth(t, 2.3, 2.9)
		return { me = pose(80, LANES[1] + out * (LANES[2] - LANES[1]), (smooth(t, 0.4, 0.7) - smooth(t, 0.7, 1) - smooth(t, 2.3, 2.6) + smooth(t, 2.6, 2.9)) * 16), cars = { pose(520 - t * 170, LANES[2], 180) }, scroll = 210, keys = { gas = true, right = t > 0.4 and t < 0.8, left = t > 2.3 and t < 2.7 }, note = if out > 0.9 then "+++" else nil }
	end },
	Combo = { seconds = 4, at = function(t)
		local x = 100
		local a, b = 330 - t * 160, 520 - t * 160
		local near = math.max(math.exp(-((a - x) / 22) ^ 2), math.exp(-((b - x) / 22) ^ 2))
		return { me = pose(x, 58, 0), cars = { pose(a, LANES[1] - 4, 0), pose(b, LANES[2] + 4, 0) }, scroll = 240, keys = { gas = true }, spark = near, note = if t < 1.3 then "x1" elseif t < 2.5 then "x2" else "x3" }
	end },
	Cash = { seconds = 3, at = function(t)
		return { me = pose(110, 58, 0), cars = {}, scroll = 160, keys = {}, note = if t < 1.4 then "10,000 points" else "= $1,000" }
	end },
}
Demo.scenes = SCENES

local function rounded(parent: Instance, props: { [string]: any }, radius: number): any
	local frame = Style.make("Frame", parent, props)
	Style.make("UICorner", frame, { CornerRadius = UDim.new(0, radius) })
	return frame
end

-- A car from above, nose to the right.
local function carOf(parent: Instance, color: Color3, z: number, isTruck: boolean?): any
	local car = rounded(parent, { AnchorPoint = Vector2.new(0.5, 0.5), Size = if isTruck then UDim2.fromOffset(74, 27) else UDim2.fromOffset(46, 21), BackgroundColor3 = color, ZIndex = z }, 6)
	if isTruck then
		-- A box, and the cab ahead of it.
		Style.make("Frame", car, { Position = UDim2.fromOffset(3, 3), Size = UDim2.fromOffset(46, 21), BackgroundColor3 = Style.chalk, ZIndex = z + 1 })
		rounded(car, { Position = UDim2.fromOffset(62, 4), Size = UDim2.fromOffset(6, 19), BackgroundColor3 = Style.ink, ZIndex = z + 1 }, 2)
		return { frame = car, lamps = {} }
	end
	rounded(car, { Position = UDim2.fromOffset(27, 3), Size = UDim2.fromOffset(7, 15), BackgroundColor3 = Style.ink, ZIndex = z + 1 }, 2)
	rounded(car, { Position = UDim2.fromOffset(9, 4), Size = UDim2.fromOffset(4, 13), BackgroundColor3 = Style.ink, ZIndex = z + 1 }, 2)
	local lamps = {}
	for i, y in { 2, 14 } do
		lamps[i] = Style.make("Frame", car, { Position = UDim2.fromOffset(0, y), Size = UDim2.fromOffset(3, 5), BackgroundColor3 = Style.red, ZIndex = z + 1 })
	end
	return { frame = car, lamps = lamps }
end

function Demo.new(parent: Instance, props: { [string]: any }): any
	local view = Style.make("Frame", parent, { Size = UDim2.fromOffset(W, H), BackgroundColor3 = Color3.fromRGB(38, 38, 40), ClipsDescendants = true, ZIndex = 3 })
	for name, value in props do
		view[name] = value
	end
	local z = view.ZIndex
	for _, y in { 8, H - 11 } do
		Style.make("Frame", view, { Position = UDim2.fromOffset(0, y), Size = UDim2.new(1, 0, 0, 3), BackgroundColor3 = Style.chalk, BackgroundTransparency = 0.35, ZIndex = z })
	end
	local middle = Style.make("Frame", view, { Position = UDim2.fromOffset(0, 57), Size = UDim2.new(1, 0, 0, 3), BackgroundColor3 = Style.accent, Visible = false, ZIndex = z })
	local dashes, winds, wakes, sparks, skids = {}, {}, {}, {}, {}
	for i = 1, 6 do
		dashes[i] = Style.make("Frame", view, { Size = UDim2.fromOffset(24, 3), BackgroundColor3 = Style.chalk, BackgroundTransparency = 0.3, ZIndex = z })
	end
	for i = 1, 5 do
		winds[i] = Style.make("Frame", view, { Size = UDim2.fromOffset(34, 2), BackgroundColor3 = Style.chalk, ZIndex = z + 1 })
		wakes[i] = Shapes.image(view, "right", Style.accent, { AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(18, 24), ZIndex = z + 1 })
		sparks[i] = Style.make("Frame", view, { Size = UDim2.fromOffset(12, 2), BackgroundColor3 = Style.accent, ZIndex = z + 4 })
	end
	for i = 1, 2 do
		skids[i] = Style.make("Frame", view, { AnchorPoint = Vector2.new(1, 0.5), Size = UDim2.fromOffset(70, 4), BackgroundColor3 = Color3.fromRGB(14, 14, 15), ZIndex = z + 1 })
	end
	local cars = { carOf(view, Style.grey, z + 2), carOf(view, Style.grey, z + 2) }
	local truck = carOf(view, Style.grey, z + 2, true)
	local ring = Style.make("Frame", view, { AnchorPoint = Vector2.new(0.5, 0.5), BackgroundTransparency = 1, ZIndex = z + 3 })
	Style.make("UICorner", ring, { CornerRadius = UDim.new(0.5, 0) })
	local rim = Style.make("UIStroke", ring, { Color = Style.accent, Thickness = 3 })
	local me = carOf(view, Style.accent, z + 4)
	-- The bar, as it will be on the screen, with the part from which on it is time to go.
	local bar = Style.make("Frame", view, { Position = UDim2.fromOffset(12, 94), Size = UDim2.fromOffset(120, 9), BackgroundColor3 = Style.ink, ZIndex = z + 5 })
	Style.make("Frame", bar, { Position = UDim2.fromScale(0.75, 0), Size = UDim2.fromScale(0.25, 1), BackgroundColor3 = Style.accent, BackgroundTransparency = 0.6, ZIndex = z + 5 })
	local fill = Style.make("Frame", bar, { Size = UDim2.fromScale(0, 1), BackgroundColor3 = Style.accent, ZIndex = z + 6 })
	local note = Style.words(view, "", 25, Style.bold, Style.chalk, 0, 0, 160, { AnchorPoint = Vector2.new(0.5, 0.5), TextXAlignment = CENTER, ZIndex = z + 7 })
	Style.edge(note, 3)
	return setmetatable({
		view = view, middle = middle, dashes = dashes, winds = winds, wakes = wakes, sparks = sparks, skids = skids, cars = cars, truck = truck, me = me, ring = ring, rim = rim, bar = bar, fill = fill, note = note,
		scene = nil :: Scene?, time = 0, way = 0, keys = {},
	}, Demo)
end

function Demo.play(self: any, name: string)
	self.scene, self.time, self.way = SCENES[name], 0, 0
	self.middle.Visible = SCENES[name].lanes == "Both"
	for _, dash in self.dashes do
		dash.Visible = not self.middle.Visible
	end
end

-- Every frame. Returns which buttons are held down in the picture just now.
function Demo.update(self: any, dt: number): { [string]: boolean }
	local scene = self.scene
	if not scene then
		return {}
	end
	self.time += dt
	if self.time > scene.seconds + 0.25 then
		self.time = 0 -- with a breath in between
	end
	local t = math.min(self.time, scene.seconds)
	local f: Frame = scene.at(t)
	self.way = (self.way + f.scroll * dt) % 48
	for i, dash in self.dashes do
		dash.Position = UDim2.fromOffset((i - 1) * 48 - self.way, 57)
	end
	self.me.frame.Position, self.me.frame.Rotation = UDim2.fromOffset(f.me.x, f.me.y), f.me.turn
	for _, lamp in self.me.lamps do
		lamp.BackgroundColor3 = if f.brake then Color3.fromRGB(255, 70, 56) else Color3.fromRGB(110, 26, 20)
		lamp.Size = UDim2.fromOffset(if f.brake then 6 else 3, 5)
	end
	local isTruck = scene.hasTruck == true
	self.truck.frame.Visible = isTruck
	if isTruck then
		self.truck.frame.Position = UDim2.fromOffset(f.cars[1].x, f.cars[1].y)
	end
	for i, car in self.cars do
		local p = if isTruck then nil else f.cars[i]
		car.frame.Visible = p ~= nil
		if p then
			car.frame.Position, car.frame.Rotation = UDim2.fromOffset(p.x, p.y), p.turn
		end
	end
	-- Wind over the picture, thicker the faster it goes.
	local wind = f.wind or 0
	for i, line in self.winds do
		line.BackgroundTransparency = 1 - math.min(wind, 1) * 0.4
		line.Position = UDim2.fromOffset(W + 30 - (self.time * (300 + i * 60) + i * 83) % (W + 80), 14 + (i * 37) % 90)
	end
	-- The wake between the two, running towards the one ahead.
	local lead = f.cars[1]
	for i, mark in self.wakes do
		local wake = f.wake or 0
		mark.Visible = wake > 0.02 and lead ~= nil
		if mark.Visible and lead then
			local k = ((i - 1) / #self.wakes + self.time * 0.7) % 1
			local from, to = f.me.x + 28, lead.x - 40
			mark.Position = UDim2.fromOffset(from + (to - from) * k, lead.y)
			mark.ImageTransparency = 1 - wake * math.min(k, 1 - k) * 2 * 0.95
		end
	end
	for i, mark in self.skids do
		mark.Visible = f.skid == true
		if mark.Visible then
			mark.Position = UDim2.fromOffset(f.me.x - 6, f.me.y + (if i == 1 then -8 else 8))
		end
	end
	local spark = f.spark or 0
	for i, line in self.sparks do
		line.Visible = spark > 0.1
		if line.Visible then
			line.BackgroundTransparency = 1 - spark
			line.Position = UDim2.fromOffset(f.me.x - 26 - (self.time * 190 + i * 17) % 60, f.me.y - 13 + (i * 7) % 11 - 4)
		end
	end
	local burst = f.burst
	self.ring.Visible = burst ~= nil and burst < 1
	if burst and burst < 1 then
		local size = 30 + burst * 110
		self.ring.Position, self.ring.Size = UDim2.fromOffset(f.me.x, f.me.y), UDim2.fromOffset(size, size)
		self.rim.Transparency = burst
	end
	self.bar.Visible = f.bar ~= nil
	if f.bar then
		self.fill.Size = UDim2.fromScale(f.bar, 1)
		self.fill.BackgroundColor3 = if f.bar >= 0.75 and self.time * 8 % 2 < 1 then Style.chalk else Style.accent
	end
	self.note.Text = f.note or ""
	self.note.Position = UDim2.fromOffset(math.clamp(f.me.x, 60, W - 60), if f.me.y > 60 then f.me.y - 28 else f.me.y + 30)
	return f.keys
end

return Demo

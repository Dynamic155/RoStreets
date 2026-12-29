--!strict
-- Shows on the road itself what to do. A ghost of the player's car drives the move ahead of them, over and over; long chevrons
-- run along the way it takes; and an arrow hangs over whoever it is about. Behind somebody the chevrons are the bar as well:
-- they light up one after the other as the slipstream fills.
local Draft = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared").Scoring.Draft)
local Shapes = require("./Shapes")
local Style = require("./Style")

local Coach = {}
Coach.__index = Coach

local M = 0.28
local COUNT = 7 -- chevrons
local ARM, THICK, POINT = 2.7, 0.42, 26 -- m, each half of one, and how pointed they are, deg: they are seen from low down, so they are long
local SPOT = 7 -- m behind somebody: the best place
local HIGH = 0.09 -- m over the road
local OUT_OF_SIGHT = CFrame.new(0, -900, 0)

-- What it can show. Follow: the wake behind somebody. Out: the way past them. Pass: close along their side.
export type Show = { mode: string, car: any?, side: number, charge: number, text: string?, isUrgent: boolean? }

local function ghost(name: string, size: Vector3): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored, part.Size = true, size
	part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = false, false, false, false
	part.CFrame = OUT_OF_SIGHT
	return part
end

function Coach.new()
	local folder = Instance.new("Folder")
	folder.Name = "Coach"
	local arms: { Part } = {}
	for i = 1, COUNT * 2 do
		local arm = ghost("Chevron", Vector3.new(THICK, 0.05, ARM) / M)
		arm.Material = Enum.Material.Neon
		arm.Transparency = 1
		arm.Parent = folder
		arms[i] = arm
	end
	-- The ghost: floor, cabin and two lamps, as large as the player's car.
	local ghosts: { Part } = {}
	for i = 1, 4 do
		local piece = ghost("Ghost", Vector3.one)
		piece.Material = Enum.Material.Neon
		piece.Transparency = 1
		piece.Parent = folder
		ghosts[i] = piece
	end
	-- Over the roof: what to do with them, how far away they are, and an arrow that hops.
	local pin = ghost("Pin", Vector3.one)
	pin.Transparency = 1
	pin.Parent = folder
	local gui = Style.make("BillboardGui", pin, { AlwaysOnTop = true, LightInfluence = 0, MaxDistance = 1500, Size = UDim2.fromOffset(230, 104), StudsOffsetWorldSpace = Vector3.new(0, 1, 0), Enabled = false })
	local plate = Style.make("Frame", gui, { BackgroundTransparency = 1, Position = UDim2.fromOffset(15, 4), Size = UDim2.fromOffset(200, 34) })
	Shapes.slant(plate, Style.ink, 34, { Size = UDim2.fromScale(1, 1) })
	local edge = Shapes.slant(plate, Style.accent, 34, { Size = UDim2.fromScale(1, 1) }, 2)
	local text = Style.words(plate, "", 21, Style.bold, Style.chalk, 0, 4, 200, { TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 2 })
	local away = Style.words(gui, "", 18, Style.bold, Style.chalk, 15, 38, 200, { TextXAlignment = Enum.TextXAlignment.Center })
	Style.edge(away)
	local arrow = Shapes.image(gui, "down", Style.accent, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromOffset(115, 62), Size = UDim2.fromOffset(36, 36) })
	return setmetatable({
		folder = folder, arms = arms, ghosts = ghosts, seen = 0, lap = 0, sized = 0, pin = pin, gui = gui, plate = plate, edge = edge, text = text, away = away, arrow = arrow,
		shown = 0, -- how much of the chevrons can be seen, 0 to 1
		run = 0, time = 0, mode = "", frames = table.create(COUNT * 2, OUT_OF_SIGHT), last = nil :: Show?,
	}, Coach)
end

-- A point on the way, in metres of the traffic, and which way it leads there. t: 0 to 1, from the player on.
local function along(show: Show, me: any, t: number): (number, number, number, number)
	local car = show.car
	if show.mode == "Follow" and car then
		-- From the player's nose to the tail ahead, round the bend if there is one.
		local sin, cos = math.sin(car.h), math.cos(car.h)
		local tailX, tailZ = car.x - sin * (car.half + 1), car.z - cos * (car.half + 1)
		local noseX, noseZ = me.x + math.sin(me.h) * (me.half + 1.2), me.z + math.cos(me.h) * (me.half + 1.2)
		local gap = math.sqrt((tailX - noseX) ^ 2 + (tailZ - noseZ) ^ 2)
		local reach = Draft.reach(car)
		if gap > reach then
			-- Not there yet: the wake where it lies.
			local d = reach * (1 - t)
			return tailX - sin * d, tailZ - cos * d, car.y, car.h
		end
		local midX, midZ = tailX - sin * gap * 0.5, tailZ - cos * gap * 0.5
		local a, b, c = (1 - t) ^ 2, 2 * t * (1 - t), t * t
		local x, z = a * noseX + b * midX + c * tailX, a * noseZ + b * midZ + c * tailZ
		local dx, dz = (1 - t) * (midX - noseX) + t * (tailX - midX), (1 - t) * (midZ - noseZ) + t * (tailZ - midZ)
		return x, z, me.y + (car.y - me.y) * t, if math.abs(dx) + math.abs(dz) > 0.01 then math.atan2(dx, dz) else car.h
	elseif show.mode == "Pass" and car then
		-- A hand's breadth beside them, from behind their tail to ahead of their nose.
		local sin, cos = math.sin(car.h), math.cos(car.h)
		local off = show.side * (car.width / 2 + me.width / 2 + 0.45)
		local d = -(car.half + 13) + t * (car.half * 2 + 19)
		return car.x + sin * d + cos * off, car.z + cos * d - sin * off, car.y, car.h
	end
	-- Out: over to the next lane, then on.
	local sin, cos = math.sin(me.h), math.cos(me.h)
	local d = me.half + 2 + t * (18 + me.v * 0.35)
	local over = math.clamp(t / 0.6, 0, 1)
	local bend = over * over * (3 - 2 * over)
	local lean = 6 * over * (1 - over) / 0.6 * 3.5 / (18 + me.v * 0.35)
	local off = show.side * 3.5 * bend
	return me.x + sin * d + cos * off, me.z + cos * d - sin * off, me.y, me.h + show.side * math.atan(lean)
end

-- What to show about a slipstream: along the wake while it fills, and out of it as soon as there is enough and a way out.
-- car: whoever it is about. The side is put on the draft, for the bar on the screen.
function Coach.slip(draft: any, me: any, traffic: any, car: any, text: string?): Show
	local isReady = draft.charge >= Draft.READY and draft.lead ~= nil
	local side = 0
	if isReady then
		-- The side it was a moment ago, as long as that is still free. Otherwise the better one.
		local old = draft.side
		if old ~= 0 and traffic:beside(me, old) > 0 then
			side = old
		else
			local left, right = traffic:beside(me, -1), traffic:beside(me, 1)
			side = if left == 0 and right == 0 then 0 elseif left > right then -1 else 1
		end
	end
	draft.side = side
	if side ~= 0 then
		return { mode = "Out", car = car, side = side, charge = 1, text = nil, isUrgent = true }
	end
	return { mode = "Follow", car = car, side = 0, charge = draft.charge, text = text }
end

-- Drives the ghost. place: from metres to where it is.
function Coach.haunt(self: any, dt: number, show: Show?, me: any, place: (number, number, number, number) -> CFrame)
	local ghosts: { Part } = self.ghosts
	if self.sized ~= me.half then
		self.sized = me.half
		ghosts[1].Size = Vector3.new(me.width, 0.62, me.half * 2) / M
		ghosts[2].Size = Vector3.new(me.width * 0.78, 0.5, me.half * 0.95) / M
		ghosts[3].Size, ghosts[4].Size = Vector3.new(0.42, 0.16, 0.08) / M, Vector3.new(0.42, 0.16, 0.08) / M
	end
	local solid, frame = 0, OUT_OF_SIGHT
	if show and show.mode == "Follow" and show.car then
		-- It waits in the best place, and is gone once the player is in it.
		local car = show.car
		local d = car.half + SPOT + me.half
		local x, z = car.x - math.sin(car.h) * d, car.z - math.cos(car.h) * d
		local off = math.sqrt((x - me.x) ^ 2 + (z - me.z) ^ 2)
		solid = math.clamp((off - 4) / 7, 0, 1) * (0.7 + 0.3 * math.sin(self.time * 5))
		frame = place(x, car.y, z, car.h)
	elseif show and show.mode ~= "Pin" then
		-- It drives the move: quickly when it is urgent, and with a breath in between.
		self.lap = (self.lap + dt / (if show.mode == "Pass" then 2.2 else 1.15)) % 1.15
		local t = math.min(self.lap, 1)
		local eased = if show.mode == "Pass" then t else t * t * (3 - 2 * t)
		local x, z, y, h = along(show, me, eased)
		solid = math.clamp(math.min(t * 7, (1 - t) * 4), 0, 1)
		frame = place(x, y, z, h)
	end
	self.seen += (solid - self.seen) * (1 - math.exp(-16 * dt))
	local color = if show and show.isUrgent then Style.chalk else Style.accent
	local floor, long, wide = 0.28, me.half, me.width
	local offsets = {
		CFrame.new(0, (floor + 0.31) / M, 0), CFrame.new(0, (floor + 0.86) / M, long * 0.12 / M),
		CFrame.new(-(wide / 2 - 0.3) / M, (floor + 0.4) / M, (long + 0.03) / M), CFrame.new((wide / 2 - 0.3) / M, (floor + 0.4) / M, (long + 0.03) / M),
	}
	for i, piece in ghosts do
		piece.Color = if i > 2 then Style.red else color
		piece.Transparency = 1 - self.seen * (if i > 2 then 0.95 elseif i == 2 then 0.34 else 0.5)
		piece.CFrame = if self.seen > 0.01 then frame * offsets[i] else OUT_OF_SIGHT
	end
end

-- Every frame. show: nil for nothing. me: as traffic knows it. origin: the world, for its place.
function Coach.update(self: any, dt: number, show: Show?, me: any, world: any, isMph: boolean?)
	self.time += dt
	local wanted = if show and show.mode ~= "Pin" then 1 else 0
	if show and self.last and show.mode ~= self.last.mode then
		-- The old way goes out before the new one comes in.
		self.shown, self.lap, self.seen = 0, 0, 0
	end
	self.shown += (wanted - self.shown) * (1 - math.exp(-(if wanted == 1 then 7 else 12) * dt))
	local now: Show? = show or (if self.shown > 0.03 then self.last else nil)
	self.last = now
	if not now then
		if self.folder.Parent then
			self.folder.Parent = nil
			self.gui.Enabled = false
		end
		return
	end
	if not self.folder.Parent then
		self.folder.Parent = workspace
	end
	local isUrgent = now.isUrgent == true
	self.run = (self.run + dt * (if isUrgent then 2.4 else 1.1)) % 1

	local function place(x: number, y: number, z: number, h: number): CFrame
		return CFrame.new((x - world.originX) / M, (y + HIGH) / M, -(z - world.originZ) / M) * CFrame.Angles(0, -h, 0)
	end
	-- Chevrons. They run ahead, and are cut in two halves that lean together.
	local pulse = 0.5 + 0.5 * math.sin(self.time * 11)
	for i = 1, COUNT do
		local t = (i - 1 + self.run) / COUNT
		local x, z, y, h = along(now, me, t)
		local frame = place(x, y, z, h)
		-- Soft at both ends, so that none of them pops up.
		local ends = math.clamp(math.min(t, 1 - t) * 6, 0, 1)
		local isLit = isUrgent or now.mode == "Pass" or t <= now.charge
		local color = if not isLit then Style.chalk elseif isUrgent then Style.accent:Lerp(Style.chalk, pulse * 0.6) else Style.accent
		local solid = ends * self.shown * (if isLit then 0.92 else 0.45)
		for side = 0, 1 do
			local way = side * 2 - 1
			local arm: Part = self.arms[i * 2 - 1 + side]
			arm.Color = color
			arm.Transparency = 1 - solid
			self.frames[i * 2 - 1 + side] = frame * CFrame.Angles(0, way * math.rad(POINT), 0) * CFrame.new(0, 0, ARM / 2 / M)
		end
	end
	workspace:BulkMoveTo(self.arms, self.frames, Enum.BulkMoveMode.FireCFrameChanged)

	self:haunt(dt, if show then now else nil, me, place)

	-- The sign over them.
	local car = if show then show.car else nil
	self.gui.Enabled = car ~= nil and show ~= nil and show.text ~= nil
	if car and show and show.text then
		self.pin.CFrame = CFrame.new((car.x - world.originX) / M, (car.y + car.kind.height + 0.7) / M, -(car.z - world.originZ) / M)
		self.text.Text = show.text:upper()
		local wide = Style.wide(self.text.Text, 21) + 44
		self.plate.Size, self.plate.Position = UDim2.fromOffset(wide, 34), UDim2.fromOffset(115 - wide / 2, 4)
		self.text.Size = UDim2.fromOffset(wide, 27)
		local metres = math.max(0, math.sqrt((car.x - me.x) ^ 2 + (car.z - me.z) ^ 2) - car.half - me.half)
		self.away.Text = if metres < 8 then "" elseif isMph then `{metres * 3.28 // 10 * 10} ft` else `{metres // 5 * 5} m`
		-- Hops: quick down, slow up.
		local hop = math.abs(math.sin(self.time * 4))
		self.arrow.Position = UDim2.fromOffset(115, 74 - hop * 12)
	end
end

-- The world has moved, studs. Everything is placed anew each frame, so nothing has to be done.
function Coach.hide(self: any)
	self.shown, self.last, self.seen = 0, nil, 0
	self.gui.Enabled = false
	self.folder.Parent = nil
end

return Coach

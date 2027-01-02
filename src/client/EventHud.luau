--!strict
-- What an event shows: big letters that swing down over the road ahead, a sign over whoever is to be stopped, and a small
-- board at the top of the screen with the time and how far it has got.
local Players = game:GetService("Players")
local Shapes = require("./Shapes")
local Style = require("./Style")

local EventHud = {}
EventHud.__index = EventHud

local M = 0.28
local CENTER = Enum.TextXAlignment.Center
local GOLD, GREEN = Color3.fromRGB(255, 206, 74), Color3.fromRGB(96, 214, 112)
local AHEAD, HIGH, LASTS = 34, 7.5, 2.6 -- m ahead of the car and over the road, and s it hangs there

local function ghost(name: string, size: Vector3): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored, part.Transparency, part.Size = true, 1, size
	part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = false, false, false, false
	return part
end

function EventHud.new()
	local folder = Instance.new("Folder")
	folder.Name = "Event"
	-- Over the road.
	local wall = ghost("Letters", Vector3.new(20, 6, 0.1) / M)
	local gui = Style.make("SurfaceGui", wall, { Face = Enum.NormalId.Back, SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud, PixelsPerStud = 12, LightInfluence = 0, Brightness = 1.6, MaxDistance = 900 })
	local tape = Style.strip(gui, Style.ink, 31, { Position = UDim2.fromScale(0.03, 0.12), Size = UDim2.fromScale(0.94, 0.5) })
	local title = Style.make("TextLabel", gui, { Position = UDim2.fromScale(0.06, 0.12), Size = UDim2.fromScale(0.88, 0.5), TextScaled = true, FontFace = Style.black, TextColor3 = GOLD, ZIndex = 3 })
	local call = Style.make("TextLabel", gui, { Position = UDim2.fromScale(0.1, 0.65), Size = UDim2.fromScale(0.8, 0.26), TextScaled = true, FontFace = Style.marker, TextColor3 = Style.chalk, ZIndex = 3 })
	Style.edge(call, 6)
	wall.Parent = folder
	-- Over the car to be stopped.
	local pin = ghost("Pin", Vector3.one)
	local over = Style.make("BillboardGui", pin, { AlwaysOnTop = true, LightInfluence = 0, MaxDistance = 3000, Size = UDim2.fromOffset(190, 74), StudsOffsetWorldSpace = Vector3.new(0, 1, 0) })
	local name = Style.make("TextLabel", over, { Size = UDim2.new(1, 0, 0, 28), FontFace = Style.black, TextSize = 24, TextColor3 = GOLD })
	Style.edge(name, 2)
	local back = Style.make("Frame", over, { Position = UDim2.fromOffset(10, 31), Size = UDim2.fromOffset(170, 14), BackgroundColor3 = Style.ink, BackgroundTransparency = 0.2 })
	local late = Style.make("Frame", back, { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Style.chalk, ZIndex = 2 }) -- follows a moment later
	local health = Style.make("Frame", back, { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Style.red, ZIndex = 3 })
	local away = Style.make("TextLabel", over, { Position = UDim2.fromOffset(0, 47), Size = UDim2.new(1, 0, 0, 24), FontFace = Style.bold, TextSize = 19 })
	Style.edge(away)
	pin.Parent = folder
	-- An arrow that turns over it, and a beam that shows from far off where it is.
	local arrow = ghost("Arrow", Vector3.one)
	local way = Style.make("BillboardGui", arrow, { AlwaysOnTop = true, LightInfluence = 0, MaxDistance = 3000, Size = UDim2.fromOffset(44, 44) })
	Shapes.image(way, "down", GOLD, { Size = UDim2.fromScale(1, 1) })
	arrow.Parent = folder
	-- Two strips of light that fade upwards, rather than a pole.
	local beam = ghost("Beam", Vector3.one)
	local foot, top = Instance.new("Attachment"), Instance.new("Attachment")
	top.Position = Vector3.new(0, 46 / M, 0)
	foot.Parent, top.Parent = beam, beam
	local rays = {}
	for i, wide in { 3.4, 1.1 } do
		local ray = Instance.new("Beam")
		ray.Attachment0, ray.Attachment1 = foot, top
		ray.Width0, ray.Width1 = wide / M * 0.6, wide / M
		ray.FaceCamera = true
		ray.Color = ColorSequence.new(GOLD)
		ray.LightEmission, ray.LightInfluence = 1, 0
		ray.Parent = beam
		rays[i] = ray
	end
	beam.Parent = folder

	-- On the screen.
	local screen = Style.screen("EventHud", 7, { Enabled = false })
	local board = Style.corner(screen, 0.5, 0, 520, 130)
	local head = Style.words(board, "", 34, Style.black, GOLD, 0, 12, 520, { TextXAlignment = CENTER })
	Style.edge(head, 2)
	local time = Style.words(board, "", 21, Style.bold, Style.chalk, 0, 52, 520, { TextXAlignment = CENTER })
	Style.edge(time)
	local under = Style.make("Frame", board, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromOffset(260, 82), Size = UDim2.fromOffset(280, 10), BackgroundColor3 = Style.ink, BackgroundTransparency = 0.35 })
	local fill = Style.make("Frame", under, { Size = UDim2.fromScale(1, 1), BackgroundColor3 = GOLD, ZIndex = 2 })
	local grow = Style.make("UIScale", head, {})
	screen.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	return setmetatable({
		folder = folder, wall = wall, title = title, call = call, tape = tape, pin = pin, name = name, late = late, health = health, away = away, arrow = arrow, beam = beam, rays = rays, ray = -1,
		gui = screen, head = head, time = time, fill = fill, grow = grow, age = LASTS, spin = 0, lag = 1, last = 0,
	}, EventHud)
end

-- Swings big letters down over the road.
function EventHud.announce(self: any, title: string, call: string, isGood: boolean?)
	self.title.Text, self.call.Text = title, call
	self.title.TextColor3 = if isGood then GREEN else GOLD
	self.age = 0
end

-- frame: of the car. Every frame while anything of it shows.
function EventHud.fly(self: any, dt: number, at: Vector3, way: Vector3)
	if self.age >= LASTS then
		self.wall.Parent = nil
		return
	end
	self.age += dt
	local t = self.age
	-- Down from above, a little too far, and away upwards at the end.
	local down = 1 - math.min(t / 0.45, 1)
	local tilt = down * down * 95 + (if t > 0.45 then math.sin((t - 0.45) * 14) * 9 * math.exp(-(t - 0.45) * 5) else 0)
	local up = math.max(0, (t - (LASTS - 0.4)) / 0.4)
	local place = at + way * (AHEAD / M) + Vector3.new(0, (HIGH + up * up * 14) / M, 0)
	-- It hangs from its upper edge.
	self.wall.CFrame = CFrame.lookAt(place, place + way) * CFrame.new(0, 3 / M, 0) * CFrame.Angles(math.rad(-tilt), 0, 0) * CFrame.new(0, -3 / M, 0)
	self.wall.Parent = self.folder
	if self.folder.Parent == nil then
		self.folder.Parent = workspace
	end
end

-- Over somebody's roof. at: the roof, studs. share: what is left of them. metres: how far away they are.
function EventHud.mark(self: any, dt: number, at: Vector3?, title: string, share: number, metres: number, isMph: boolean)
	local isShown = at ~= nil
	self.pin.Parent, self.arrow.Parent, self.beam.Parent = if isShown then self.folder else nil, if isShown then self.folder else nil, if isShown then self.folder else nil
	if not at then
		self.lag = 1
		return
	end
	self.folder.Parent = workspace
	self.spin += dt
	self.lag += (share - self.lag) * (1 - math.exp(-3 * dt))
	local bob = math.sin(self.spin * 4) * 0.25
	self.pin.CFrame = CFrame.new(at + Vector3.new(0, 3.2 / M, 0))
	self.arrow.CFrame = CFrame.new(at + Vector3.new(0, (1.3 + bob) / M, 0))
	self.beam.CFrame = CFrame.new(at + Vector3.new(0, 1 / M, 0))
	-- Up close it would only be in the way.
	local strong = math.floor(math.clamp((metres - 30) / 130, 0, 1) * 10) / 10
	if strong ~= self.ray then
		self.ray = strong
		for i, ray in self.rays do
			local a = 1 - strong * (if i == 1 then 0.22 else 0.5)
			ray.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, a), NumberSequenceKeypoint.new(0.5, 1 - (1 - a) * 0.5), NumberSequenceKeypoint.new(1, 1) })
		end
	end
	self.name.Text = title
	self.health.Size, self.late.Size = UDim2.fromScale(math.clamp(share, 0, 1), 1), UDim2.fromScale(math.clamp(self.lag, 0, 1), 1)
	self.away.Text = if isMph then string.format("%d ft", metres * 3.28 // 10 * 10) else string.format("%d m", metres // 5 * 5)
end

-- The board. left: s, share: of the bar, text: what is written beside the time.
function EventHud.board(self: any, title: string, left: number, text: string, share: number)
	self.gui.Enabled = true
	self.head.Text = title
	local second = math.ceil(left)
	self.time.Text = `{text}     {second // 60}:{string.format("%02d", second % 60)}`
	self.time.TextColor3 = if left < 10 then Color3.fromRGB(240, 92, 76) else Style.chalk
	self.fill.Size = UDim2.fromScale(math.clamp(share, 0, 1), 1)
	if second ~= self.last and left < 10 then
		self.grow.Scale = 1.12
		Style.move(self.grow, 0.25, { Scale = 1 })
	end
	self.last = second
end

function EventHud.bump(self: any)
	self.grow.Scale = 1.25
	Style.move(self.grow, 0.25, { Scale = 1 })
end

function EventHud.hide(self: any)
	self.gui.Enabled = false
	self:mark(0, nil, "", 1, 0, false)
end

return EventHud

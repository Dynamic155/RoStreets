--!strict
-- What makes fast feel fast besides the camera: streaks at the edge of the eye, dust in the air that rushes by, and
-- edges that close in. Everything grows with speed, and the nitrous adds to it.
local Players = game:GetService("Players")
local Lighting = game:GetService("Lighting")
local UserInputService = game:GetService("UserInputService")
local Style = require("./Style")

local SpeedEffects = {}
SpeedEffects.__index = SpeedEffects

local isPhone = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
local STREAKS = if isPhone then 10 else 26
local FROM, FULL = 24, 68 -- m/s: where it begins and where there is no more
local EDGES = { { 0, 0, 0.16, 1, 0 }, { 0.84, 0, 0.16, 1, 180 }, { 0, 0, 1, 0.20, 90 }, { 0, 0.80, 1, 0.20, 270 } }

function SpeedEffects.new()
	local gui = Style.make("ScreenGui", nil, { Name = "Speed", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = -5 })
	local edges = {}
	for i, e in EDGES do
		local frame = Style.make("Frame", gui, { Position = UDim2.fromScale(e[1], e[2]), Size = UDim2.fromScale(e[3], e[4]), BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 1 })
		Style.make("UIGradient", frame, { Rotation = e[5], Transparency = NumberSequence.new(0, 1) })
		edges[i] = frame
	end
	local streaks = {}
	for i = 1, STREAKS do
		local frame = Style.make("Frame", gui, { AnchorPoint = Vector2.new(0.5, 0.5), BackgroundColor3 = Color3.fromRGB(236, 240, 246), BackgroundTransparency = 1 })
		Style.make("UIGradient", frame, { Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.7, 0), NumberSequenceKeypoint.new(1, 0.6) }) })
		streaks[i] = { frame = frame, at = math.random(), angle = math.random() * 2 * math.pi, pace = 0.8 + math.random() * 0.8, long = 0.5 + math.random() }
	end
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")

	-- Hangs in the air in front of the car; the car does the moving.
	local cloud = Instance.new("Part")
	cloud.Name = "Air"
	cloud.Size = Vector3.new(110, 26, 70)
	cloud.Transparency = 1
	cloud.Anchored = true
	cloud.CanCollide, cloud.CanQuery, cloud.CanTouch, cloud.CastShadow = false, false, false, false
	local motes = Instance.new("ParticleEmitter")
	motes.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	motes.Rate = 0
	motes.Lifetime = NumberRange.new(1.2, 2.0)
	motes.Speed = NumberRange.new(0.5, 3)
	motes.SpreadAngle = Vector2.new(180, 180)
	motes.Size = NumberSequence.new(0.10, 0.16)
	motes.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.2, 0.45), NumberSequenceKeypoint.new(1, 0.7) })
	motes.Color = ColorSequence.new(Color3.fromRGB(226, 220, 204))
	motes.LightInfluence = 1
	motes.Parent = cloud
	cloud.Parent = workspace
	return setmetatable({
		gui = gui, edges = edges, streaks = streaks, cloud = cloud, motes = motes,
		amount = 1, -- as set by the player
		level = 0,
		kick = 0, -- a moment more after a close pass
		grade = nil :: any,
	}, SpeedEffects)
end

-- A close pass, or a shove.
function SpeedEffects.flash(self: any, strength: number)
	self.kick = math.max(self.kick, strength)
end

-- Every frame. velocity: of the car, studs/s. rush: 0 to 1, the nitrous.
function SpeedEffects.update(self: any, dt: number, at: Vector3, velocity: Vector3, rush: number, isInside: boolean)
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
	local speed = velocity.Magnitude * 0.28
	self.kick *= math.exp(-4 * dt)
	local wanted = math.clamp((speed - FROM) / (FULL - FROM), 0, 1) ^ 1.3 + rush * 0.45 + self.kick * 0.5
	self.level += (math.min(wanted, 1.25) * self.amount - self.level) * (1 - math.exp(-6 * dt))
	local level = self.level
	for _, edge in self.edges do
		edge.BackgroundTransparency = 1 - 0.50 * math.min(level, 1)
	end

	-- Streaks run out from where the car is going.
	local screen = camera.ViewportSize
	local ahead = if speed > 5 then velocity.Unit else camera.CFrame.LookVector
	local spot = camera:WorldToViewportPoint(camera.CFrame.Position + ahead * 500)
	local isAhead = spot.Z > 0
	local cx = if isAhead then math.clamp(spot.X, screen.X * 0.2, screen.X * 0.8) else screen.X / 2
	local cy = if isAhead then math.clamp(spot.Y, screen.Y * 0.25, screen.Y * 0.65) else screen.Y / 2
	local far = screen.Magnitude * 0.62
	local shown = if isInside then level * 0.35 else level
	for i, s in self.streaks do
		s.at += dt * s.pace * (1.1 + speed * 0.028)
		if s.at >= 1 then
			s.at -= math.floor(s.at)
			s.angle = math.random() * 2 * math.pi
			s.pace = 0.8 + math.random() * 0.8
		end
		local isOn = shown > 0.02 and i <= #self.streaks * math.min(shown + 0.25, 1)
		s.frame.Visible = isOn
		if isOn then
			-- Never over the middle, where the road is.
			local out = far * (0.52 + 0.55 * s.at * s.at)
			s.frame.Position = UDim2.fromOffset(cx + math.cos(s.angle) * out, cy + math.sin(s.angle) * out * 0.8)
			s.frame.Size = UDim2.fromOffset(screen.Y * (0.05 + 0.20 * s.at) * s.long * (0.6 + shown * 0.6), 1 + 1.6 * s.at)
			s.frame.Rotation = math.deg(math.atan2(math.sin(s.angle) * 0.8, math.cos(s.angle)))
			s.frame.BackgroundTransparency = 1 - math.sin(s.at * math.pi) * 0.42 * math.min(shown, 1)
		end
	end

	self.cloud.CFrame = CFrame.new(at + Vector3.new(0, 9, 0) + velocity * 0.75)
	self.motes.Rate = if speed > 9 then self.amount * math.min(speed, 60) * (if isPhone then 0.6 else 1.8) else 0

	-- The nitrous drains the colour a little and hardens what is left.
	local grade = self.grade
	if not grade then
		grade = Instance.new("ColorCorrectionEffect")
		grade.Name = "Rush"
		grade.Parent = Lighting
		self.grade = grade
	end
	local push = rush * self.amount
	grade.Contrast = 0.08 * push
	grade.Saturation = -0.12 * push
	grade.TintColor = Color3.new(1, 1, 1):Lerp(Color3.fromRGB(222, 234, 255), push)
end

function SpeedEffects.hide(self: any, isHidden: boolean)
	self.gui.Enabled = not isHidden
	if isHidden then
		self.motes.Rate = 0
		self.level, self.kick = 0, 0
		if self.grade then
			self.grade.Contrast, self.grade.Saturation, self.grade.TintColor = 0, 0, Color3.new(1, 1, 1)
		end
	end
end

return SpeedEffects

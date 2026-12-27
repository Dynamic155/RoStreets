--!strict
-- What a run against the clock or from the police adds to the screen: the time left, or the stars, and a line below.
local Players = game:GetService("Players")
local Style = require("./Style")

local ModeHud = {}
ModeHud.__index = ModeHud

local CENTER = Enum.TextXAlignment.Center
local STARS = 5
local COP = Color3.fromRGB(64, 116, 255)

function ModeHud.new()
	local gui = Style.screen("ModeHud", 6, { Enabled = false })
	local board = Style.corner(gui, 0.5, 0, 520, 170)
	local clock = Style.words(board, "", 66, Style.black, Style.chalk, 0, 12, 520, { TextXAlignment = CENTER })
	Style.edge(clock, 2)
	local grow = Style.make("UIScale", clock, {})
	local gain = Style.words(board, "", 28, Style.marker, Style.tape, 366, 34, 150)
	Style.edge(gain, 2)
	local stars = {}
	for i = 1, STARS do
		local star = Style.make("Frame", board, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(260 + (i - 3) * 46, 48), Size = UDim2.fromOffset(24, 24), Rotation = 45, BackgroundColor3 = Style.ink, BackgroundTransparency = 0.5 })
		stars[i] = star
	end
	local note = Style.words(board, "", 21, Style.bold, Style.chalk, 0, 88, 520, { TextXAlignment = CENTER })
	Style.edge(note)
	local back = Style.make("Frame", board, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromOffset(260, 118), Size = UDim2.fromOffset(240, 8), BackgroundColor3 = Style.ink, BackgroundTransparency = 0.35 })
	local fill = Style.make("Frame", back, { Size = UDim2.fromScale(0, 1), BackgroundColor3 = Style.tape, ZIndex = 2 })
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	return setmetatable({ gui = gui, clock = clock, grow = grow, gain = gain, stars = stars, note = note, back = back, fill = fill, blink = 0, last = 0 }, ModeHud)
end

local function bar(self: any, share: number, color: Color3)
	self.back.Visible = share > 0
	self.fill.Size = UDim2.fromScale(math.clamp(share, 0, 1), 1)
	self.fill.BackgroundColor3 = color
end

-- left: s on the clock. away: m to the next gate, share: how much of the way there is done.
function ModeHud.time(self: any, left: number, gate: number, away: number, share: number, isMph: boolean)
	self.gui.Enabled = true
	for _, star in self.stars do
		star.Visible = false
	end
	self.clock.Visible = true
	self.clock.Text = if left < 10 then string.format("%.1f", left) else string.format("%d:%02d", left // 60, left % 60)
	self.clock.TextColor3 = if left < 10 then Color3.fromRGB(240, 92, 76) else Style.chalk
	local second = math.ceil(left)
	if left < 10 and second ~= self.last then
		self.grow.Scale = 1.18
		Style.move(self.grow, 0.25, { Scale = 1 })
	end
	self.last = second
	self.note.Text = `Checkpoint {gate}   ` .. (if isMph then string.format("%d ft", away * 3.28 // 50 * 50) else string.format("%d m", away // 10 * 10))
	bar(self, math.max(share, 0.001), Style.tape)
end

function ModeHud.more(self: any, seconds: number)
	self.gain.Text = `+{seconds} s`
	self.gain.TextTransparency = 0
	local edge = self.gain:FindFirstChildOfClass("UIStroke")
	edge.Transparency = 0.25
	Style.move(self.gain, 0.5, { TextTransparency = 1 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In, 0.9)
	Style.move(edge, 0.5, { Transparency = 1 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In, 0.9)
end

-- heat: stars. lost, caught: 0 to 1.
function ModeHud.chase(self: any, dt: number, heat: number, lost: number, caught: number)
	self.gui.Enabled = true
	self.clock.Visible = false
	self.gain.TextTransparency = 1
	self.blink = (self.blink + dt) % 0.8
	for i, star in self.stars do
		star.Visible = true
		local isLit = i <= heat
		star.BackgroundTransparency = if isLit then 0 else 0.55
		star.BackgroundColor3 = if not isLit then Style.ink elseif (self.blink < 0.4) == (i % 2 == 0) then Style.red else COP
	end
	if caught > 0.05 then
		self.note.Text = "Get moving!"
		bar(self, caught, Style.red)
	elseif lost > 0 then
		self.note.Text = "Out of sight. Stay away from them"
		bar(self, lost, Style.tape)
	else
		self.note.Text = if heat == 0 then "All quiet, for now" else "Lose them, or knock them out"
		bar(self, 0, Style.tape)
	end
end

function ModeHud.hide(self: any)
	self.gui.Enabled = false
end

return ModeHud

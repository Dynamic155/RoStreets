--!strict
-- A race with somebody met on the road, on the screen: who it is and how to challenge them, three, two, one, and then who
-- is in front and how far it still is.
local Players = game:GetService("Players")
local Shapes = require("./Shapes")
local Sounds = require("./Sounds")
local Style = require("./Style")

local RaceHud = {}
RaceHud.__index = RaceHud

local CENTER, RIGHT = Enum.TextXAlignment.Center, Enum.TextXAlignment.Right
local AWAY, HERE = UDim2.new(0, 210, 0, -130), UDim2.fromOffset(210, 62)
local OUT, IN = Enum.EasingDirection.Out, Enum.EasingDirection.In

-- onRace: the card was pressed.
function RaceHud.new(onRace: () -> ())
	local gui = Style.screen("RaceHud", 8, { Enabled = false })
	-- The challenge: a card that drops in from above. On a phone it is the button as well.
	local place = Style.corner(gui, 0.5, 0, 420, 130)
	local card = Style.make("TextButton", place, { AnchorPoint = Vector2.new(0.5, 0.5), Position = AWAY, Size = UDim2.fromOffset(400, 84), Text = "", AutoButtonColor = false, BackgroundTransparency = 1 })
	Shapes.panel(card, Style.ink, 14, { Size = UDim2.fromScale(1, 1), ZIndex = 1 })
	local picture = Style.make("Frame", card, { Position = UDim2.fromOffset(14, 10), Size = UDim2.fromOffset(104, 64), BackgroundTransparency = 1, ZIndex = 2 })
	local who = Style.words(card, "", 25, Style.black, Style.chalk, 128, 8, 180, { ZIndex = 3 })
	local says = Style.words(card, "", 16, Style.marker, Style.grey, 128, 36, 262, { ZIndex = 3 })
	local how = Style.words(card, "", 17, Style.bold, Style.tape, 128, 57, 262, { ZIndex = 3 })
	local prize = Style.words(card, "", 24, Style.black, Style.tape, 280, 8, 106, { TextXAlignment = RIGHT, ZIndex = 3 })
	card.Activated:Connect(onRace)
	-- Three, two, one.
	local middle = Style.make("TextLabel", gui, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.36), Size = UDim2.fromOffset(600, 150), Text = "", TextSize = 120, FontFace = Style.black, TextColor3 = Style.chalk, Visible = false })
	Style.edge(middle, 3)
	local grow = Style.make("UIScale", middle, {})
	-- Under way.
	local board = Style.corner(gui, 0.5, 0, 560, 130)
	local rank = Style.words(board, "", 44, Style.black, Style.chalk, 20, 14, 150)
	local gap = Style.words(board, "", 24, Style.bold, Style.chalk, 130, 32, 300, { TextXAlignment = CENTER })
	local far = Style.words(board, "", 24, Style.bold, Style.chalk, 390, 32, 150, { TextXAlignment = RIGHT })
	for _, label in { rank, gap, far } do
		Style.edge(label, 2)
	end
	local line = Style.make("Frame", board, { Position = UDim2.fromOffset(20, 78), Size = UDim2.fromOffset(520, 6), BackgroundColor3 = Style.ink, BackgroundTransparency = 0.35 })
	local function marker(color: Color3, z: number): Frame
		return Style.make("Frame", line, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0, 0.5), Size = UDim2.fromOffset(14, 14), Rotation = 45, BackgroundColor3 = color, ZIndex = z })
	end
	local other, mine = marker(Style.red, 3), marker(Style.tape, 4)
	local flag = Shapes.image(board, "checkers", Style.chalk, { Position = UDim2.fromOffset(530, 64), Size = UDim2.fromOffset(28, 28), ZIndex = 4 })
	place.Visible, board.Visible = true, false
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	return setmetatable({
		gui = gui, card = card, picture = picture, who = who, says = says, how = how, prize = prize, middle = middle, grow = grow, board = board, rank = rank, gap = gap, far = far, mine = mine, other = other, flag = flag,
		isOffering = false, shown = "", car = nil :: any, number = -1, isFirst = nil :: boolean?,
	}, RaceHud)
end

-- racer: from Shared/Scoring/Racers, or nil to take the card away. key: what to press.
function RaceHud.offer(self: any, racer: any?, key: string?)
	local wanted = racer ~= nil
	if racer and self.shown ~= racer.id then
		self.shown = racer.id
		self.who.Text, self.says.Text, self.prize.Text = racer.name, racer.meet, `${Style.count(racer.cash)}`
		if self.car then
			self.car:Destroy()
		end
		self.car = Shapes.car(self.picture, racer.car, { Size = UDim2.fromScale(1, 1), ZIndex = 3 })
	end
	if racer then
		self.how.Text = if key then `{key}   Race` else "Tap to race"
		self.gui.Enabled = true
	end
	if wanted ~= self.isOffering then
		self.isOffering = wanted
		if wanted then
			Style.move(self.card, 0.32, { Position = HERE }, Enum.EasingStyle.Back, OUT)
			Sounds.play("tick", nil, 0.8, 1.2)
		else
			Style.move(self.card, 0.16, { Position = AWAY }, Enum.EasingStyle.Quad, IN)
		end
	end
end

local function big(self: any, text: string, color: Color3, stays: number)
	self.middle.Text, self.middle.TextColor3 = text, color
	self.middle.Visible, self.middle.TextTransparency = true, 0
	local edge = self.middle:FindFirstChildOfClass("UIStroke")
	edge.Transparency = 0.25
	self.grow.Scale = 1.5
	Style.move(self.grow, 0.22, { Scale = 1 }, Enum.EasingStyle.Quart, OUT)
	Style.move(self.middle, 0.2, { TextTransparency = 1 }, Enum.EasingStyle.Quad, IN, stays)
	Style.move(edge, 0.2, { Transparency = 1 }, Enum.EasingStyle.Quad, IN, stays)
end
RaceHud.big = big

-- race: from Shared/Scoring/Racers. mine, theirs: m along the road.
function RaceHud.race(self: any, race: any, mine: number, theirs: number, isMph: boolean)
	self.gui.Enabled, self.board.Visible = true, true
	local number = math.ceil(race.count)
	if number ~= self.number then
		if number > 0 then
			big(self, tostring(number), Style.chalk, 0.55)
			Sounds.play("tick", nil, 1, 0.9)
		elseif self.number > 0 then
			big(self, "Go!", Style.tape, 0.5)
			Sounds.play("bank", nil, 0.9)
		end
		self.number = number
	end
	local ahead = mine - theirs
	local isFirst = ahead >= 0
	if isFirst ~= self.isFirst then
		self.isFirst = isFirst
		self.rank.Text, self.rank.TextColor3 = if isFirst then "1st" else "2nd", if isFirst then Style.tape else Style.chalk
	end
	local function length(m: number): string
		return if isMph then `{math.floor(m * 3.28)} ft` else `{math.floor(m)} m`
	end
	self.gap.Text = (if isFirst then "+" else "-") .. length(math.abs(ahead))
	local left = math.max(race.goal - mine, 0)
	self.far.Text = if isMph then string.format("%.1f mi", left / 1609) elseif left < 1000 then `{left // 10 * 10} m` else string.format("%.1f km", left / 1000)
	self.mine.Position = UDim2.fromScale(math.clamp((mine - race.from) / race.metres, 0, 1), 0.5)
	self.other.Position = UDim2.fromScale(math.clamp((theirs - race.from) / race.metres, 0, 1), 0.5)
end

-- It is decided.
function RaceHud.finish(self: any, isWon: boolean)
	self.board.Visible = false
	self.number, self.isFirst = -1, nil
	big(self, if isWon then "You win!" else "Second", if isWon then Style.tape else Style.chalk, 1.5)
end

function RaceHud.hide(self: any)
	self.board.Visible, self.middle.Visible = false, false
	self.number, self.isFirst = -1, nil
	self:offer(nil)
	self.gui.Enabled = false
end

return RaceHud

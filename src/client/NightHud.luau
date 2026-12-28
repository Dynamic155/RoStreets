--!strict
-- What a job of Night Shift adds to the screen: the passenger's face with what they say, hearts, how far it still is, and
-- in the end a card with the stars. Rounder than the rest of the game, because it is the soft side of it.
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local People = require(Shared.Story.People)
local Portrait = require("./Portrait")
local Sounds = require("./Sounds")
local Style = require("./Style")

local NightHud = {}
NightHud.__index = NightHud

local CENTER, RIGHT = Enum.TextXAlignment.Center, Enum.TextXAlignment.Right
local rgb = Color3.fromRGB
local HEART, EMPTY, GOLD, CREAM = rgb(255, 104, 136), rgb(214, 204, 212), rgb(255, 196, 70), rgb(255, 250, 242)
local HEARTS = 5
local W = 560

local function round(target: any, by: number)
	Style.make("UICorner", target, { CornerRadius = UDim.new(0, by) })
	return target
end

-- A heart out of two circles and a square. size: px.
local function heart(parent: any, x: number, y: number, size: number, z: number): (Color3) -> ()
	local box = Style.make("Frame", parent, { BackgroundTransparency = 1, Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(size, size), ZIndex = z })
	local parts = {}
	for i, side in { -1, 1 } do
		parts[i] = round(Style.make("Frame", box, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5 + side * 0.22, 0.36), Size = UDim2.fromScale(0.52, 0.52), ZIndex = z }), 99)
	end
	parts[3] = Style.make("Frame", box, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.53), Size = UDim2.fromScale(0.54, 0.54), Rotation = 45, ZIndex = z })
	return function(color: Color3)
		for _, part in parts do
			part.BackgroundColor3 = color
		end
	end
end

-- A star: five points, each a stack of strips that get shorter towards the tip, round a disc.
local function star(parent: any, x: number, y: number, size: number, z: number): (any, (Color3) -> ())
	local box = Style.make("Frame", parent, { AnchorPoint = Vector2.new(0.5, 0.5), BackgroundTransparency = 1, Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(size, size), ZIndex = z })
	local parts = {}
	local steps = if size > 60 then 12 else 5
	local from, tip, base = 0.17, 0.52, 0.31
	for i = 0, 4 do
		local a = i / 5 * 2 * math.pi
		for k = 1, steps do
			local r = from + (tip - from) * (k - 0.5) / steps
			local strip = Style.make("Frame", box, {
				AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5 + math.sin(a) * r, 0.53 - math.cos(a) * r), Size = UDim2.fromScale(base * (1 - (k - 0.8) / steps), (tip - from) / steps * 1.5), Rotation = i * 72, ZIndex = z,
			})
			round(strip, math.ceil(size * 0.02))
			table.insert(parts, strip)
		end
	end
	table.insert(parts, round(Style.make("Frame", box, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.53), Size = UDim2.fromScale(0.45, 0.45), ZIndex = z }), 99))
	return box, function(color: Color3)
		for _, part in parts do
			part.BackgroundColor3 = color
		end
	end
end
NightHud.star = star

-- on: again(), phone(), garage().
function NightHud.new(on: any)
	local isTouch = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
	local gui = Style.screen("Night", 8, { Enabled = false })
	-- On a phone the dials are at the top, so it hangs a little lower there.
	local top = if isTouch then 120 else 12
	local board = Style.corner(gui, 0.5, 0, W, top + 190)
	local bubble = round(Style.make("Frame", board, { Position = UDim2.fromOffset(86, top + 4), Size = UDim2.fromOffset(W - 86, 74), BackgroundColor3 = CREAM }), 22)
	local tail = Style.make("Frame", board, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(92, top + 44), Size = UDim2.fromOffset(18, 18), Rotation = 45, BackgroundColor3 = CREAM })
	local words = Style.words(bubble, "", 21, Style.bold, Style.ink, 24, 8, W - 86 - 44, { Size = UDim2.fromOffset(W - 86 - 44, 58), TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Center, ZIndex = 2 })
	local grow = Style.make("UIScale", bubble, {})
	local ring = round(Style.make("Frame", board, { Position = UDim2.fromOffset(-6, top - 6), Size = UDim2.fromOffset(96, 96), BackgroundColor3 = CREAM, ZIndex = 2 }), 99)
	-- Below: hearts on the left, the way on the right.
	local low = round(Style.make("Frame", board, { Position = UDim2.fromOffset(94, top + 86), Size = UDim2.fromOffset(W - 94, 34), BackgroundColor3 = Style.ink, BackgroundTransparency = 0.35 }), 17)
	local hearts = {}
	for i = 1, HEARTS do
		hearts[i] = heart(low, 12 + (i - 1) * 27, 5, 24, 3)
	end
	local count = Style.words(low, "", 20, Style.bold, Style.chalk, 14, 4, 190, { ZIndex = 3 })
	local far = Style.words(low, "", 20, Style.bold, Style.chalk, 0, 4, W - 94 - 16, { TextXAlignment = RIGHT, ZIndex = 3 })
	local back = round(Style.make("Frame", low, { Position = UDim2.fromOffset(164, 14), Size = UDim2.fromOffset(200, 7), BackgroundColor3 = rgb(110, 104, 112), ZIndex = 3 }), 4)
	local fill = round(Style.make("Frame", back, { Size = UDim2.fromScale(0, 1), BackgroundColor3 = GOLD, ZIndex = 4 }), 4)
	local other = round(Style.make("Frame", back, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0, 0.5), Size = UDim2.fromOffset(13, 13), BackgroundColor3 = Style.red, ZIndex = 5, Visible = false }), 99)

	-- The card at the end.
	local card = round(Style.make("Frame", gui, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(620, 520), BackgroundColor3 = CREAM, Visible = false, ZIndex = 10 }), 34)
	Style.fit(gui, card)
	local title = Style.words(card, "", 32, Style.black, Style.ink, 0, 24, 620, { TextXAlignment = CENTER, ZIndex = 11 })
	local stars = {}
	for i = 1, 3 do
		local box, paint = star(card, 310 + (i - 2) * 120, if i == 2 then 118 else 128, if i == 2 then 112 else 92, 11)
		stars[i] = { box = box, paint = paint, scale = Style.make("UIScale", box, {}) }
	end
	local said = round(Style.make("Frame", card, { Position = UDim2.fromOffset(150, 196), Size = UDim2.fromOffset(430, 84), BackgroundColor3 = Color3.new(1, 1, 1), ZIndex = 11 }), 22)
	local saying = Style.words(said, "", 21, Style.bold, Style.ink, 20, 8, 390, { Size = UDim2.fromOffset(390, 68), TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Center, ZIndex = 12 })
	local goals = {}
	for i = 1, 3 do
		local y = 296 + (i - 1) * 30
		local dot = round(Style.make("Frame", card, { Position = UDim2.fromOffset(150, y + 5), Size = UDim2.fromOffset(18, 18), BackgroundColor3 = EMPTY, ZIndex = 11 }), 99)
		goals[i] = { dot = dot, text = Style.words(card, "", 20, Style.text, Style.ink, 180, y, 380, { ZIndex = 11 }) }
	end
	local pay = Style.words(card, "", 30, Style.marker, Style.blue, 0, 392, 620, { TextXAlignment = CENTER, ZIndex = 11 })
	local buttons = {}
	for i, item in { { "Again", "again", rgb(255, 214, 120), "R" }, { "Back to the phone", "phone", HEART, "Enter" }, { "Garage", "garage", rgb(206, 198, 222), "G" } } do
		local wide = if i == 2 then 230 else 150
		local button = round(Style.make("TextButton", card, { Position = UDim2.fromOffset(({ 30, 194, 438 })[i], 446), Size = UDim2.fromOffset(wide, 50), BackgroundTransparency = 0, BackgroundColor3 = item[3], ZIndex = 11 }), 25)
		Style.words(button, item[1] :: string, 21, Style.black, if i == 2 then Style.chalk else Style.ink, 0, 11, wide, { TextXAlignment = CENTER, ZIndex = 12 })
		button.Activated:Connect(function()
			Sounds.play("click")
			on[item[2] :: string]()
		end)
		buttons[i] = button
	end
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	return setmetatable({
		gui = gui, board = board, bubble = bubble, tail = tail, words = words, grow = grow, ring = ring, low = low, hearts = hearts, count = count, far = far, back = back, fill = fill, other = other,
		card = card, title = title, stars = stars, said = said, saying = saying, goals = goals, pay = pay,
		who = "", face = nil :: any, look = nil :: any, saidFor = 0, mood = -1, cardFace = nil :: any, isMph = false, shows = 0,
	}, NightHud)
end

-- Somebody new is on the back seat, or in the other car.
function NightHud.meet(self: any, who: string, isRace: boolean)
	if self.who ~= who then
		self.who = who
		if self.face then
			self.face:Destroy()
		end
		self.face, self.look = Portrait.new(self.ring, who, 84, { Position = UDim2.fromOffset(6, 6), ZIndex = 3 })
		local c = People[who].color
		self.face.BackgroundColor3 = rgb(c[1], c[2], c[3])
	end
	self.mood = -1
	for _, paint in self.hearts do
		paint(EMPTY)
	end
	for _, child in self.low:GetChildren() do
		if child:IsA("Frame") and child ~= self.back then
			child.Visible = not isRace
		end
	end
	self.count.Text = ""
	self.other.Visible = isRace
	self.card.Visible = false
	self.shows += 1
	self.bubble.Visible, self.tail.Visible = false, false
	self.board.Visible = true
	self.gui.Enabled = true
end

function NightHud.say(self: any, text: string, face: string?)
	self.words.Text = text
	self.saidFor = 2.2 + #text * 0.045
	self.bubble.Visible, self.tail.Visible = true, true
	self.grow.Scale = 0.7
	Style.move(self.grow, 0.35, { Scale = 1 }, Enum.EasingStyle.Back)
	if face then
		self.look(face)
	end
	Sounds.play("tick", nil, 0.5, 1.25 + math.random() * 0.2)
end

-- Every frame. shift: from Shared/Story/Shift. ahead: m between the player and the rival, or nil.
function NightHud.update(self: any, dt: number, shift: any, rivalShare: number?, ahead: number?)
	self.saidFor -= dt
	if self.saidFor <= 0 and self.bubble.Visible then
		self.bubble.Visible, self.tail.Visible = false, false
	end
	local share = 1 - shift.left / shift.metres
	self.fill.Size = UDim2.fromScale(math.clamp(share, 0, 1), 1)
	self.far.Text = if self.isMph then string.format("%.1f mi", shift.left / 1609.344) else string.format("%.1f km", shift.left / 1000)
	if rivalShare then
		self.other.Position = UDim2.fromScale(math.clamp(rivalShare, 0, 1), 0.5)
		local far = ahead or 0
		self.count.Text = if far >= 0 then `1st   +{math.floor(far)} m` else `2nd   {math.ceil(far)} m`
		self.count.TextColor3 = if far >= 0 then GOLD else Style.chalk
		self.look(if self.saidFor > 0 then (if far >= 0 then "wow" else "happy") else "calm")
		return
	end
	-- Hearts fill from the left; the last one may be half empty, which shows as a lighter one.
	local mood = math.floor(shift.mood / 100 * HEARTS * 2 + 0.5)
	if mood ~= self.mood then
		self.mood = mood
		for i, paint in self.hearts do
			local full = math.clamp(mood / 2 - (i - 1), 0, 1)
			paint(EMPTY:Lerp(HEART, full))
		end
	end
	self.look(if shift.mood > 66 then "happy" elseif shift.mood > 33 then "calm" else "sad")
end

-- It is over. says: what they say about it. Yields until everything is on the card.
function NightHud.finish(self: any, job: any, stars: number, goals: { any }, says: string, pay: () -> string)
	self.shows += 1
	local mine = self.shows
	self.board.Visible = false
	self.title.Text = if stars == 0 then "So close!" elseif stars == 3 then "Perfect!" elseif stars == 2 then "Well done!" else "It is done!"
	self.saying.Text, self.pay.Text = says, ""
	if self.cardFace then
		self.cardFace:Destroy()
	end
	local look
	self.cardFace, look = Portrait.new(self.card, job.who, 110, { Position = UDim2.fromOffset(26, 184), ZIndex = 12 })
	local c = People[job.who].color
	self.cardFace.BackgroundColor3 = rgb(c[1], c[2], c[3])
	look(if stars == 0 then "sad" elseif stars == 1 then "calm" else "happy")
	for i, goal in self.goals do
		goal.text.Text = goals[i].text
		goal.dot.BackgroundColor3 = if goals[i].isDone then rgb(120, 206, 130) else EMPTY
	end
	for _, one in self.stars do
		one.paint(EMPTY)
		one.scale.Scale = 0.8
	end
	self.card.Position = UDim2.fromScale(0.5, 1.6)
	self.card.Visible, self.gui.Enabled = true, true
	Style.move(self.card, 0.55, { Position = UDim2.fromScale(0.5, 0.5) }, Enum.EasingStyle.Back)
	local text: string? = nil
	task.spawn(function()
		text = pay()
	end)
	task.wait(0.6)
	for i = 1, stars do
		if self.shows ~= mine then
			return
		end
		local one = self.stars[i]
		one.paint(GOLD)
		one.scale.Scale = 1.7
		Style.move(one.scale, 0.35, { Scale = 1 }, Enum.EasingStyle.Back)
		Sounds.play("bank", nil, 0.8, 0.9 + i * 0.18)
		task.wait(0.32)
	end
	local start = os.clock()
	while not text and os.clock() - start < 8 do
		task.wait()
	end
	if self.shows == mine then
		self.pay.Text = text or ""
		if stars > 0 then
			Sounds.play("buy")
		end
	end
end

function NightHud.hide(self: any)
	self.shows += 1
	self.gui.Enabled = false
	self.card.Visible = false
end

return NightHud

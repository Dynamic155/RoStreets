--!strict
-- What a job of Night Shift adds to the screen: the passenger's face with what they say, hearts, how far it still is, and
-- in the end a job card with the stars. Snapshots, tape and paper, like everything else in the workshop.
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local People = require(Shared.Story.People)
local Burst = require("./Burst")
local Portrait = require("./Portrait")
local Sounds = require("./Sounds")
local Style = require("./Style")

local NightHud = {}
NightHud.__index = NightHud

local CENTER, RIGHT = Enum.TextXAlignment.Center, Enum.TextXAlignment.Right
local rgb = Color3.fromRGB
local HEART, EMPTY, GOLD = rgb(214, 52, 56), rgb(92, 86, 80), rgb(238, 176, 52)
local HEARTS = 5
local W, PAGE = 580, 440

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
NightHud.star, NightHud.heart = star, heart

-- on: again(), phone(), garage().
function NightHud.new(on: any)
	local isTouch = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
	local gui = Style.screen("Night", 8, { Enabled = false })
	-- On a phone the dials are at the top, so it hangs a little lower there.
	local top = if isTouch then 120 else 12
	local board = Style.corner(gui, 0.5, 0, W, top + 170)
	local holder = Style.make("Frame", board, { BackgroundTransparency = 1, Position = UDim2.fromOffset(4, top + 2), Size = UDim2.fromOffset(100, 110), Rotation = -4, ZIndex = 4 })
	-- What they say, on a strip of torn paper.
	local bubble = Style.make("Frame", board, { BackgroundTransparency = 1, AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.fromOffset(94, top + 40), Size = UDim2.fromOffset(W - 100, 68), Rotation = 0.6, ZIndex = 2 })
	Style.strip(bubble, Style.shade, 23, { Position = UDim2.fromOffset(4, 5), Size = UDim2.fromScale(1, 1), ZIndex = 1 })
	Style.strip(bubble, Style.paper, 22, { Size = UDim2.fromScale(1, 1), ZIndex = 2 })
	local words = Style.words(bubble, "", 22, Style.bold, Style.ink, 30, 5, W - 152, { Size = UDim2.fromOffset(W - 152, 58), TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Center, ZIndex = 3 })
	local grow = Style.make("UIScale", bubble, {})
	-- Below: hearts on the left, the way on the right.
	local low = Style.make("Frame", board, { BackgroundTransparency = 1, Position = UDim2.fromOffset(122, top + 82), Size = UDim2.fromOffset(W - 128, 34) })
	local hearts = {}
	for i = 1, HEARTS do
		heart(low, (i - 1) * 28 - 2, 1, 28, 2)(Style.ink)
		hearts[i] = heart(low, (i - 1) * 28, 3, 24, 3)
	end
	local count = Style.words(low, "", 24, Style.marker, Style.chalk, 0, 0, 190, { ZIndex = 3 })
	Style.edge(count)
	local far = Style.words(low, "", 21, Style.bold, Style.chalk, 0, 2, W - 128, { TextXAlignment = RIGHT, ZIndex = 3 })
	Style.edge(far)
	local back = Style.make("Frame", low, { Position = UDim2.fromOffset(158, 11), Size = UDim2.fromOffset(210, 10), BackgroundColor3 = Style.ink, BackgroundTransparency = 0.35, ZIndex = 3 })
	local fill = Style.make("Frame", back, { Size = UDim2.fromScale(0, 1), BackgroundColor3 = Style.tape, ZIndex = 4 })
	local other = Style.make("Frame", back, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0, 0.5), Size = UDim2.fromOffset(15, 15), Rotation = 45, BackgroundColor3 = Style.red, ZIndex = 5, Visible = false })

	-- The card at the end: the same job card as after any other run.
	local card = Style.make("Frame", gui, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(PAGE + 72, 620), BackgroundColor3 = Style.paper, Rotation = -1.4, Visible = false, ZIndex = 10 })
	Style.fit(gui, card)
	Style.make("Frame", card, { ZIndex = 8, Position = UDim2.fromOffset(7, 8), Size = UDim2.fromScale(1, 1), BackgroundColor3 = Style.shade, Rotation = 1.1 })
	Style.make("Frame", card, { ZIndex = 9, Size = UDim2.fromScale(1, 1), BackgroundColor3 = Style.paper })
	local function rule(y: number, thick: number, color: Color3)
		Style.make("Frame", card, { Position = UDim2.fromOffset(36, y), Size = UDim2.fromOffset(PAGE, thick), BackgroundColor3 = color, ZIndex = 11 })
	end
	local title = Style.words(card, "", 44, Style.black, Style.ink, 36, 18, 330, { ZIndex = 11 })
	local number = Style.words(card, "", 18, Style.text, Style.ink, 36, 32, PAGE, { TextXAlignment = RIGHT, ZIndex = 11 })
	rule(78, 4, Style.ink)
	local stars = {}
	for i = 1, 3 do
		local box, paint = star(card, 256 + (i - 2) * 118, if i == 2 then 140 else 146, if i == 2 then 108 else 90, 11)
		box.Rotation = (i - 2) * 9
		stars[i] = { box = box, paint = paint, scale = Style.make("UIScale", box, {}) }
	end
	local saying = Style.words(card, "", 23, Style.marker, Style.blue, 164, 214, 312, { Size = UDim2.fromOffset(312, 96), TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Center, ZIndex = 12 })
	local goals = {}
	for i = 1, 3 do
		local y = 334 + (i - 1) * 27
		rule(y - 3, 1, Style.shade)
		goals[i] = { text = Style.words(card, "", 19, Style.text, Style.ink, 36, y, 300, { ZIndex = 11 }), mark = Style.words(card, "", 21, Style.marker, Style.red, 36, y - 1, PAGE, { TextXAlignment = RIGHT, ZIndex = 11 }) }
	end
	rule(416, 4, Style.ink)
	local stamp = Style.make("Frame", card, { BackgroundTransparency = 1, Position = UDim2.fromOffset(38, 432), Size = UDim2.fromOffset(180, 56), Rotation = -6, Visible = false, ZIndex = 12 })
	Style.make("UIStroke", stamp, { Color = Style.red, Thickness = 4, LineJoinMode = Enum.LineJoinMode.Miter })
	local press = Style.make("UIScale", stamp, {})
	local pay = Style.words(stamp, "", 36, Style.black, Style.red, 0, 5, 180, { TextXAlignment = CENTER, ZIndex = 12 })
	local note = Style.words(card, "", 18, Style.text, Style.ink, 236, 432, 240, { Size = UDim2.fromOffset(240, 56), TextWrapped = true, TextXAlignment = RIGHT, TextYAlignment = Enum.TextYAlignment.Center, ZIndex = 11 })
	local self: any = {}
	local function press_(what: string)
		Sounds.play("click")
		on[what]()
	end
	local main = Style.make("TextButton", card, { Position = UDim2.fromOffset(36, 504), Size = UDim2.fromOffset(PAGE, 58), ZIndex = 11 })
	local strip = Style.strip(main, Style.ink, 9, { Size = UDim2.fromScale(1, 1), ZIndex = 11 })
	local mainText = Style.words(main, "", 29, Style.black, Style.chalk, 26, 9, 320, { ZIndex = 12 })
	local mainKey = Style.words(main, "", 21, Style.bold, Style.tape, 26, 16, PAGE - 52, { TextXAlignment = RIGHT, ZIndex = 12 })
	main.MouseEnter:Connect(function()
		Style.paint(strip, Style.red)
	end)
	main.MouseLeave:Connect(function()
		Style.paint(strip, Style.ink)
	end)
	main.Activated:Connect(function()
		press_(if self.isLost then "again" else "phone")
	end)
	local function link(x: number, align: Enum.TextXAlignment, run: () -> ()): any
		local label = Style.make("TextButton", card, { Position = UDim2.fromOffset(x, 572), Size = UDim2.fromOffset(200, 34), TextSize = 19, TextColor3 = Style.ink, TextXAlignment = align, ZIndex = 11 })
		label.MouseEnter:Connect(function()
			label.TextColor3 = Style.red
		end)
		label.MouseLeave:Connect(function()
			label.TextColor3 = Style.ink
		end)
		label.Activated:Connect(run)
		return label
	end
	local second = link(36, Enum.TextXAlignment.Left, function()
		press_(if self.isLost then "phone" else "again")
	end)
	link(276, RIGHT, function()
		press_("garage")
	end).Text = if isTouch then "Garage" else "Garage   G"
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	for key, value in {
		gui = gui, board = board, bubble = bubble, words = words, grow = grow, holder = holder, low = low, hearts = hearts, count = count, far = far, back = back, fill = fill, other = other,
		card = card, title = title, number = number, stars = stars, saying = saying, goals = goals, pay = pay, stamp = stamp, press = press, note = note, mainText = mainText, mainKey = mainKey, second = second,
		who = "", saidFor = 0, mood = -1, isMph = false, isLost = false, isTouch = isTouch, shows = 0,
	} :: { [string]: any } do
		self[key] = value
	end
	return setmetatable(self, NightHud)
end

-- Somebody new is on the back seat, or in the other car.
function NightHud.meet(self: any, who: string, isRace: boolean)
	if self.who ~= who then
		self.who = who
		if self.face then
			self.face:Destroy()
		end
		self.face, self.look = Portrait.photo(self.holder, who, 82, People[who].color, { ZIndex = 5 }, true)
	end
	self.mood = -1
	for _, child in self.low:GetChildren() do
		if child:IsA("Frame") and child ~= self.back then
			child.Visible = not isRace
		end
	end
	self.count.Text = ""
	self.other.Visible = isRace
	self.card.Visible = false
	self.shows += 1
	self.bubble.Visible = false
	self.board.Visible = true
	self.gui.Enabled = true
	-- The snapshot is stuck on with a slap.
	self.holder.Rotation = 14
	Style.move(self.holder, 0.4, { Rotation = -4 }, Enum.EasingStyle.Back)
end

function NightHud.say(self: any, text: string, face: string?)
	self.words.Text = text
	self.saidFor = 2.2 + #text * 0.045
	self.bubble.Visible = true
	self.grow.Scale = 0.8
	Style.move(self.grow, 0.3, { Scale = 1 }, Enum.EasingStyle.Back)
	self.holder.Rotation = 2
	Style.move(self.holder, 0.35, { Rotation = -4 }, Enum.EasingStyle.Back)
	if face then
		self.look(face)
	end
	Sounds.play("tick", nil, 0.5, 1.25 + math.random() * 0.2)
end

-- Every frame. shift: from Shared/Story/Shift. ahead: m between the player and the rival, or nil.
function NightHud.update(self: any, dt: number, shift: any, rivalShare: number?, ahead: number?)
	self.saidFor -= dt
	if self.saidFor <= 0 and self.bubble.Visible then
		self.bubble.Visible = false
	end
	local share = 1 - shift.left / shift.metres
	self.fill.Size = UDim2.fromScale(math.clamp(share, 0, 1), 1)
	self.far.Text = if self.isMph then string.format("%.1f mi", shift.left / 1609.344) else string.format("%.1f km", shift.left / 1000)
	if rivalShare then
		self.other.Position = UDim2.fromScale(math.clamp(rivalShare, 0, 1), 0.5)
		local far = ahead or 0
		self.count.Text = if far >= 0 then `1st   +{math.floor(far)} m` else `2nd   {math.ceil(far)} m`
		self.count.TextColor3 = if far >= 0 then Style.tape else Style.chalk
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

-- It is over. says: what they say about it. pay: yields, and gives what goes on the stamp and what is written beside it.
function NightHud.finish(self: any, job: any, stars: number, goals: { any }, says: string, pay: () -> (string, string))
	self.shows += 1
	local mine = self.shows
	self.board.Visible = false
	self.isLost = stars == 0
	self.title.Text = if stars == 0 then "So close" elseif stars == 3 then "Perfect" elseif stars == 2 then "Well done" else "It is done"
	self.number.Text = `{job.kind} for {People[job.who].name}`
	self.saying.Text, self.pay.Text, self.note.Text = says, "", ""
	self.stamp.Visible = false
	local again, phone = "Once more", "Back to the phone"
	self.mainText.Text = if stars == 0 then again else phone
	self.mainKey.Text = if self.isTouch then "" else "Enter"
	self.second.Text = if self.isTouch then (if stars == 0 then phone else again) elseif stars == 0 then phone else `{again}   R`
	if self.cardFace then
		self.cardFace:Destroy()
	end
	local look
	self.cardFace, look = Portrait.photo(self.card, job.who, 90, People[job.who].color, { Position = UDim2.fromOffset(42, 206), Rotation = -4, ZIndex = 13 }, true)
	look(if stars == 0 then "sad" elseif stars == 1 then "calm" else "happy")
	for i, goal in self.goals do
		goal.text.Text, goal.mark.Text = goals[i].text, ""
	end
	for _, one in self.stars do
		one.paint(Style.shade)
		one.scale.Scale = 0.85
	end
	self.card.Position, self.card.Rotation = UDim2.fromScale(0.5, 1.6), 7
	self.card.Visible, self.gui.Enabled = true, true
	Style.move(self.card, 0.5, { Position = UDim2.fromScale(0.5, 0.5), Rotation = -1.4 })
	local text: string?, note = nil, ""
	task.spawn(function()
		text, note = pay()
	end)
	task.wait(0.5)
	for i = 1, stars do
		if self.shows ~= mine then
			return
		end
		local one = self.stars[i]
		one.paint(GOLD)
		one.scale.Scale = 1.7
		Style.move(one.scale, 0.35, { Scale = 1 }, Enum.EasingStyle.Back)
		Sounds.play("bank", nil, 0.8, 0.9 + i * 0.18)
		Burst.play(0.5 + (i - 2) * 0.09, 0.32, if i == 3 then 26 else 8)
		task.wait(0.3)
	end
	-- Ticked off by hand.
	for i, goal in self.goals do
		if self.shows ~= mine then
			return
		end
		goal.mark.Text = if goals[i].isDone then "yes" else "no"
		goal.mark.TextColor3 = if goals[i].isDone then Style.blue else Style.red
		Sounds.play("tick", nil, 0.7, 0.95 + math.random() * 0.1)
		task.wait(0.12)
	end
	local start = os.clock()
	while not text and os.clock() - start < 8 do
		task.wait()
	end
	if self.shows ~= mine then
		return
	end
	self.note.Text = note
	if text and text ~= "" then
		self.pay.Text = text
		self.press.Scale = 1.7
		self.stamp.Visible = true
		Style.move(self.press, 0.14, { Scale = 1 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		task.delay(0.1, function()
			Sounds.play("stamp")
		end)
	end
end

function NightHud.hide(self: any)
	self.shows += 1
	self.gui.Enabled = false
	self.card.Visible = false
end

return NightHud

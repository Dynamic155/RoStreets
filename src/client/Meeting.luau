--!strict
-- The moment somebody meets the owner: headlights in the dark, a card with who it was, and what it unlocked.
local AssetService = game:GetService("AssetService")
local EncodingService = game:GetService("EncodingService")
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Owner = require(Shared.Scoring.Owner)
local Unpack = require(Shared.Damage.Unpack)
local Kit = require("./Kit")
local Motion = require("./Motion")
local Shapes = require("./Shapes")
local Sounds = require("./Sounds")
local Style = require("./Style")

local Meeting = {}
Meeting.isOn = false

local LONGEST = 30 -- s, if nobody ever presses a button
local W, H = 1180, 664
local CARD_W, CARD_H = 356, 446
local Back, Quad, Linear = Enum.EasingStyle.Back, Enum.EasingStyle.Quad, Enum.EasingStyle.Linear
local In, Out = Enum.EasingDirection.In, Enum.EasingDirection.Out

-- The owner as drawn for this, or the picture that Roblox has of them if this device has no room for ours.
-- Returns it, and what to destroy afterwards.
local function picture(parent: Instance, props: { [string]: any }): (any, any)
	local label = Style.make("ImageLabel", parent, props)
	label.BackgroundTransparency = 1
	local made: any = nil
	local ok = pcall(function()
		local data = require(Shared.Interface.OwnerPicture) :: any
		local size = Vector2.new(data.wide, data.tall)
		local image = assert(AssetService:CreateEditableImage({ Size = size }), "no memory left for pictures")
		image:WritePixelsBuffer(Vector2.zero, size, Unpack.open(EncodingService:Base64Decode(buffer.fromstring(data.data)), data.wide * data.tall))
		made = image
		local content = Content.fromObject(image)
		label.ImageContent = content
		label:SetAttribute("Owner", true)
	end)
	if not ok then
		label.Image = `rbxthumb://type=AvatarBust&id={Owner.id}&w=420&h=420`
	end
	return label, made
end

-- Yields until it was sent away. cash: what the badge paid.
function Meeting.play(cash: number)
	if Meeting.isOn then
		return
	end
	Meeting.isOn = true
	local rng = Random.new()
	local isCalm = Motion.isCalm
	local isDone = false
	local gui = Style.screen("Meeting", 60, { ScreenInsets = Enum.ScreenInsets.None })
	-- Swallows every click, so that nothing behind it is pressed.
	local over = Style.make("TextButton", gui, { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(), BackgroundTransparency = 1, ClipsDescendants = true })
	local start = os.clock()
	local function finish()
		-- Not by a key that was still held down from driving.
		if os.clock() - start > 0.9 then
			isDone = true
		end
	end
	local keys = UserInputService.InputBegan:Connect(function(input: InputObject)
		if input.KeyCode == Enum.KeyCode.Return or input.KeyCode == Enum.KeyCode.Space or input.KeyCode == Enum.KeyCode.ButtonA then
			finish()
		end
	end)
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	local function rest(untilTime: number)
		while not isDone and os.clock() - start < untilTime do
			task.wait()
		end
	end

	-- The night falls, and two headlights come out of it.
	Style.move(over, 0.3, { BackgroundTransparency = 0.22 })
	local wall = Style.make("Frame", over, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(W, H), BackgroundTransparency = 1 })
	Style.fit(gui, wall)
	if not isCalm then
		Sounds.play("gust", nil, 0.7, 0.75)
		for i = 1, 12 do
			local y = (i - 0.5) / 12
			local streak = Shapes.slant(over, if i % 3 == 0 then Style.chalk else Style.accent, rng:NextInteger(3, 9), { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.fromScale(1.05 + rng:NextNumber(0, 0.4), y), Size = UDim2.new(rng:NextNumber(0.15, 0.5), 0, 0, 8), Rotation = -8 })
			Style.move(streak, rng:NextNumber(0.4, 0.7), { Position = UDim2.fromScale(-0.8, y + 0.2) }, Quad, In, i * 0.015)
		end
		for _, side in { -1, 1 } do
			local lamp = Shapes.image(over, "disc", Style.chalk, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5 + side * 0.03, 0.55), Size = UDim2.fromOffset(12, 12), ZIndex = 8 })
			Style.move(lamp, 0.55, { Size = UDim2.fromOffset(1100, 1100), Position = UDim2.fromScale(0.5 + side * 0.4, 0.55), ImageTransparency = 1 }, Quad, In)
		end
		rest(0.45)
	end

	-- The card. It hangs from its middle, so it can swing.
	local home = UDim2.fromOffset(268, 332)
	local card = Style.make("Frame", wall, { BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = home, Size = UDim2.fromOffset(CARD_W, CARD_H), Rotation = -6, ZIndex = 3 })
	Shapes.panel(card, Style.accent, 30, { Position = UDim2.fromOffset(-10, -10), Size = UDim2.new(1, 20, 1, 20), ZIndex = 3 }, 3)
	Shapes.panel(card, Style.chalk, 26, { Size = UDim2.fromScale(1, 1), ZIndex = 3 })
	local photo = Style.make("Frame", card, { Position = UDim2.fromOffset(18, 28), Size = UDim2.fromOffset(320, 300), BackgroundTransparency = 1, ZIndex = 4 })
	Shapes.panel(photo, Style.accent, 20, { Size = UDim2.fromScale(1, 1), ZIndex = 4 })
	-- Streaks behind them. They stay inside, because a turned frame does not cut anything off.
	for _, s in { { 34, 40, 150, 20 }, { 150, 74, 140, 30 }, { 14, 150, 120, 26 }, { 190, 196, 110, 18 }, { 40, 250, 170, 22 } } do
		Shapes.slant(photo, Style.accent:Lerp(Style.ink, 0.55), s[4], { Position = UDim2.fromOffset(s[1], s[2]), Size = UDim2.fromOffset(s[3], s[4]), ZIndex = 5 })
	end
	local who, print_ = picture(photo, { Position = UDim2.fromOffset(0, -20), Size = UDim2.fromOffset(320, 320), ZIndex = 6 })
	Shapes.image(card, "checkers", Style.shade, { Position = UDim2.fromOffset(20, 346), Size = UDim2.fromOffset(74, 22), ZIndex = 4 })
	Style.heavy(Style.words(card, Owner.name:upper(), 60, Style.bold, Style.ink, 18, 324, CARD_W - 36, { TextXAlignment = Kit.CENTER, ZIndex = 5 }), 1.6)
	Shapes.slant(card, Style.ink, 30, { Position = UDim2.fromOffset(74, 394), Size = UDim2.fromOffset(208, 30), ZIndex = 5 })
	Style.words(card, "G A M E   O W N E R", 21, Style.bold, Style.accent, 74, 396, 208, { TextXAlignment = Kit.CENTER, ZIndex = 6 })
	for i = 0, 2 do
		Shapes.image(card, "slash", Style.ink, { Position = UDim2.fromOffset(284 + i * 14, 394), Size = UDim2.fromOffset(13, 30), ZIndex = 5 })
	end
	local function shake(by: number)
		if not isCalm then
			wall.Position = UDim2.new(0.5, rng:NextNumber(-by, by), 0.5, by)
			Style.move(wall, 0.3, { Position = UDim2.fromScale(0.5, 0.5) }, Enum.EasingStyle.Elastic)
		end
	end
	if not isCalm then
		card.Position, card.Rotation = home - UDim2.fromOffset(820, 60), -24
		Style.move(card, 0.5, { Position = home, Rotation = -6 }, Back)
		-- They lean into the picture a moment after the card has stopped.
		who.Position = UDim2.fromOffset(-30, 6)
		Style.move(who, 0.7, { Position = UDim2.fromOffset(0, -20) }, Enum.EasingStyle.Quint, Out, 0.12)
		rest(0.45 + 0.24)
		Sounds.play("drop", nil, 0.6, 0.75)
		shake(8)
	end

	-- What happened. Two halves come past each other like two cars, and stop in line.
	local X = 548
	local function from(target: any, way: number, wait: number, seconds: number?)
		if not isCalm then
			local at = target.Position
			target.Position = at + UDim2.fromOffset(way * 1100, 0)
			Style.move(target, seconds or 0.42, { Position = at }, Enum.EasingStyle.Quint, Out, wait)
		end
	end
	local function group(y: number, h: number): any
		return Style.make("Frame", wall, { BackgroundTransparency = 1, Position = UDim2.fromOffset(X, y), Size = UDim2.fromOffset(600, h), ZIndex = 4 })
	end
	local top = group(84, 34)
	for i = 0, 2 do
		Shapes.image(top, "slash", Style.accent, { Position = UDim2.fromOffset(i * 16, 3), Size = UDim2.fromOffset(14, 26), ImageTransparency = 0.5 - i * 0.25, ZIndex = 4 })
	end
	Shapes.slant(top, Style.ink, 32, { Position = UDim2.fromOffset(52, 0), Size = UDim2.fromOffset(238, 32), ZIndex = 4 })
	Shapes.slant(top, Style.accent, 32, { Position = UDim2.fromOffset(52, 0), Size = UDim2.fromOffset(238, 32), ZIndex = 4 }, 1.5)
	Style.words(top, "O W N E R   E N C O U N T E R", 18, Style.bold, Style.chalk, 52, 5, 238, { TextXAlignment = Kit.CENTER, ZIndex = 5 })
	Style.make("Frame", top, { Position = UDim2.fromOffset(300, 15), Size = UDim2.fromOffset(230, 2), BackgroundColor3 = Style.accent, ZIndex = 4 })
	from(top, 1, 0.1)
	local first = group(122, 80)
	Style.heavy(Style.words(first, "YOU MET", 96, Style.bold, Style.chalk, 8, -16, 420, { ZIndex = 5 }), 2.6)
	Shapes.image(first, "checkers", Style.accent, { Position = UDim2.fromOffset(16 + Style.wide("YOU MET", 96) + 34, 18), Size = UDim2.fromOffset(120, 35), ImageTransparency = 0.25, ZIndex = 5 })
	from(first, 1, 0)
	local second = group(194, 84)
	Style.heavy(Style.words(second, "THE OWNER", 108, Style.bold, Style.accent, 0, -18, 640, { ZIndex = 5 }), 3)
	from(second, -1, 0.05)
	local line = group(286, 40)
	Style.words(line, "You met the creator of Slipstream Streets.", 27, Style.text, Style.chalk, 4, 0, 560, { ZIndex = 5 })
	Style.make("Frame", line, { Position = UDim2.fromOffset(4, 38), Size = UDim2.fromOffset(500, 2), BackgroundColor3 = Style.chalk, ZIndex = 4 })
	from(line, 1, 0.16)
	task.delay(if isCalm then 0 else 0.22, function()
		Sounds.play("drop", nil, 0.4, 1.15)
	end)

	-- What it is worth: this one is bolted on, after everything else is still.
	rest(if isCalm then 0 else 1.25)
	local prize = group(344, 104)
	prize.Size = UDim2.fromOffset(560, 104)
	Shapes.panel(prize, Style.ink, 22, { Size = UDim2.fromScale(1, 1), ZIndex = 4 })
	Shapes.panel(prize, Style.accent, 22, { Size = UDim2.fromScale(1, 1), ZIndex = 4 }, 2)
	Shapes.image(prize, "garage", Style.chalk, { Position = UDim2.fromOffset(38, 12), Size = UDim2.fromOffset(80, 80), ZIndex = 5 })
	Style.make("Frame", prize, { Position = UDim2.fromOffset(142, 22), Size = UDim2.fromOffset(2, 60), BackgroundColor3 = Style.accent, ZIndex = 5 })
	Style.heavy(Style.words(prize, "SPECIAL CAR UNLOCKED", 34, Style.bold, Style.chalk, 164, 16, 380, { ZIndex = 5 }), 0.8)
	Style.words(prize, "Your reward is waiting in the garage.", 22, Style.text, Style.chalk, 164, 57, 380, { ZIndex = 5 })
	if cash > 0 then
		local pay = Kit.badge(prize, { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -20, 0, 0), Size = UDim2.fromOffset(100, 28), ZIndex = 7 })
		pay.set(`Badge  +${Style.count(cash)}`)
	end
	if isDone then
		Sounds.play("buy", nil, 0.8)
	else
		Motion.bolt(prize, "buy")
	end

	rest(if isCalm then 0 else 1.5)
	local go = Kit.button(wall, "", 736, 474, 372, 66, "main", finish, { ZIndex = 5 })
	local isTouch = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
	if not isTouch then
		Shapes.panel(go.press, Style.ink, 6, { Position = UDim2.fromOffset(44, 16), Size = UDim2.fromOffset(84, 34), ZIndex = 6 })
		Style.words(go.press, "ENTER", 21, Style.bold, Style.chalk, 44, 20, 84, { TextXAlignment = Kit.CENTER, ZIndex = 7 })
		Style.make("Frame", go.press, { Position = UDim2.fromOffset(146, 15), Size = UDim2.fromOffset(2, 36), BackgroundColor3 = Style.ink, ZIndex = 6 })
	end
	Style.heavy(Style.words(go.press, "CONTINUE", 42, Style.bold, Style.ink, if isTouch then 0 else 160, 7, if isTouch then 372 else 190, { TextXAlignment = Kit.CENTER, ZIndex = 6 }), 1.2)
	from(go.press, 1, 0, 0.3)

	-- And paper comes down like after a race that was won.
	local colors = { Style.accent, Style.chalk, Style.accent:Lerp(Style.ink, 0.4) }
	for i = 1, if isDone or isCalm then 0 else 34 do
		local x = rng:NextNumber(0, 1)
		local bit = Shapes.slant(over, colors[i % #colors + 1], 10, { ZIndex = 9, Position = UDim2.fromScale(x, -0.06), Size = UDim2.fromOffset(rng:NextInteger(10, 20), 10), Rotation = rng:NextInteger(0, 360) })
		Style.move(bit, rng:NextNumber(2.2, 4), { Position = UDim2.fromScale(x + rng:NextNumber(-0.12, 0.12), 1.1), Rotation = rng:NextInteger(-720, 720) }, Linear, nil, rng:NextNumber(0, 1.1))
	end
	rest(LONGEST)

	-- Off it goes, quicker than it came: the card one way, the words the other.
	Sounds.play("gust", nil, 0.5, 1.2)
	if not isCalm then
		Style.move(card, 0.22, { Position = home - UDim2.fromOffset(900, 0), Rotation = -20 }, Quad, In)
		for _, piece in { top, first, second, line, prize, go.press } do
			Style.move(piece, 0.22, { Position = piece.Position + UDim2.fromOffset(1100, 0) }, Quad, In)
		end
	end
	Style.move(over, 0.3, { BackgroundTransparency = 1 }, Quad, In)
	task.wait(if isCalm then 0 else 0.3)
	keys:Disconnect()
	gui:Destroy()
	if print_ then
		print_:Destroy()
	end
	Meeting.isOn = false
end

return Meeting

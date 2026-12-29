--!strict
-- The moment somebody meets the owner: headlights, a photograph slapped on the wall, and a stamp to prove it.
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Owner = require(Shared.Scoring.Owner)
local Sounds = require("./Sounds")
local Style = require("./Style")

local Meeting = {}
Meeting.isOn = false

local LASTS = 7.5 -- s
local W, H = 1000, 620
local CENTER = Enum.TextXAlignment.Center
local Back, Quad, In = Enum.EasingStyle.Back, Enum.EasingStyle.Quad, Enum.EasingDirection.In

-- Lands on the wall with a thump: large and see-through at first, then its own size.
local function slap(target: any, scale: UIScale, seconds: number)
	target.Visible = true
	scale.Scale = 2.6
	Style.move(scale, seconds, { Scale = 1 }, Quad, In)
end

local function round(parent: Instance, size: number, props: any): any
	local dot = Style.make("Frame", parent, { AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(size, size), BackgroundColor3 = Style.chalk })
	Style.make("UICorner", dot, { CornerRadius = UDim.new(1, 0) })
	for name, value in props do
		dot[name] = value
	end
	return dot
end

-- Yields until it is over or was tapped away. cash: what the badge paid.
function Meeting.play(cash: number)
	if Meeting.isOn then
		return
	end
	Meeting.isOn = true
	local rng = Random.new()
	local gui = Style.screen("Meeting", 60, { ScreenInsets = Enum.ScreenInsets.None })
	local isSkipped = false
	local over = Style.make("TextButton", gui, { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Style.ink, BackgroundTransparency = 1, ClipsDescendants = true })
	local start = os.clock()
	local function skip()
		if os.clock() - start > 1.2 then
			isSkipped = true
		end
	end
	over.Activated:Connect(skip)
	local keys = UserInputService.InputBegan:Connect(function(input: InputObject)
		if input.UserInputType == Enum.UserInputType.Keyboard or input.UserInputType == Enum.UserInputType.Gamepad1 then
			skip()
		end
	end)
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")

	-- Waits, unless it was tapped away.
	local function rest(untilTime: number)
		while not isSkipped and os.clock() - start < untilTime do
			task.wait()
		end
	end

	-- The night falls, and two headlights come out of it.
	Style.move(over, 0.25, { BackgroundTransparency = 0.12 })
	Sounds.play("gust", nil, 0.8, 0.7)
	local stripes: { any } = {}
	for i = 1, 16 do
		local stripe = Style.make("Frame", over, {
			AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.fromScale(1.05 + rng:NextNumber(0, 0.5), (i - 0.5) / 16), Rotation = -6, Size = UDim2.new(rng:NextNumber(0.2, 0.6), 0, 0, rng:NextInteger(2, 7)),
			BackgroundColor3 = if i % 4 == 0 then Style.red elseif i % 3 == 0 then Style.tape else Style.chalk, BackgroundTransparency = rng:NextNumber(0.35, 0.75),
		})
		stripes[i] = stripe
		Style.move(stripe, rng:NextNumber(0.45, 0.9), { Position = UDim2.fromScale(-1, (i - 0.5) / 16 + 0.1) }, Quad, In, i * 0.02)
	end
	for _, side in { -1, 1 } do
		local lamp = round(over, 10, { Position = UDim2.fromScale(0.5 + side * 0.03, 0.5), BackgroundTransparency = 0.05 })
		Style.move(lamp, 0.75, { Size = UDim2.fromOffset(900, 900), Position = UDim2.fromScale(0.5 + side * 0.42, 0.5), BackgroundTransparency = 1 }, Quad, In)
	end
	rest(0.62)
	local flash = Style.make("Frame", over, { ZIndex = 9, Size = UDim2.fromScale(1, 1), BackgroundColor3 = Style.chalk })
	Style.move(flash, 0.5, { BackgroundTransparency = 1 })

	-- Everything that stays hangs on this, so that it can shake and be swept off in one piece.
	local wall = Style.make("Frame", over, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(W, H), BackgroundTransparency = 1 })
	Style.fit(gui, wall)
	local function shake(by: number)
		wall.Position = UDim2.new(0.5, rng:NextNumber(-by, by), 0.5, by)
		Style.move(wall, 0.35, { Position = UDim2.fromScale(0.5, 0.5) }, Enum.EasingStyle.Elastic)
	end
	-- The marks of two tires, right across.
	for i, y in { 470, 520 } do
		local mark = Style.make("Frame", wall, { Position = UDim2.fromOffset(-300, y + 40), Size = UDim2.fromOffset(0, 26), BackgroundColor3 = Style.ink, Rotation = -4, AnchorPoint = Vector2.new(0, 0.5) })
		Style.move(mark, 0.5, { Size = UDim2.fromOffset(W + 600, 26) }, Quad, Enum.EasingDirection.Out, i * 0.05)
	end

	-- The photograph.
	local photo = Style.make("Frame", wall, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(240, -420), Size = UDim2.fromOffset(340, 400), BackgroundColor3 = Style.paper, Rotation = -22 })
	Style.make("Frame", photo, { ZIndex = 0, Position = UDim2.fromOffset(9, 11), Size = UDim2.fromScale(1, 1), BackgroundColor3 = Style.ink, BackgroundTransparency = 0.5, Rotation = 1 })
	Style.make("Frame", photo, { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Style.paper })
	local print_ = Style.make("ImageLabel", photo, {
		ZIndex = 2, Position = UDim2.fromOffset(20, 20), Size = UDim2.fromOffset(300, 300), BackgroundColor3 = Style.tape, BackgroundTransparency = 0,
		Image = `rbxthumb://type=AvatarHeadShot&id={Owner.id}&w=420&h=420`, ScaleType = Enum.ScaleType.Crop,
	})
	Style.words(photo, Owner.name, 44, Style.marker, Style.ink, 0, 330, 340, { ZIndex = 2, TextXAlignment = CENTER, Rotation = -2 })
	Style.strip(photo, Style.tape, 5, { ZIndex = 3, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(170, 2), Size = UDim2.fromOffset(130, 34), Rotation = 3 })
	Style.move(photo, 0.55, { Position = UDim2.fromOffset(240, 290), Rotation = -6 }, Back)
	-- As if somebody had taken it just now.
	local develop = Style.make("Frame", print_, { ZIndex = 3, Size = UDim2.fromScale(1, 1), BackgroundColor3 = Style.chalk })
	Style.move(develop, 1.1, { BackgroundTransparency = 1 }, Quad, Enum.EasingDirection.Out, 0.45)
	rest(1.0)
	Sounds.play("drop", nil, 0.7, 0.8)
	shake(9)

	-- What happened, one word after another.
	local at = { { "You", 470, 96, 88, Style.chalk }, { "met", 672, 96, 88, Style.chalk }, { "the", 470, 192, 88, Style.chalk }, { "owner", 636, 180, 108, Style.tape } }
	for i, word in at do
		if isSkipped then
			break
		end
		local label = Style.words(wall, word[1] :: string, word[4] :: number, Style.marker, word[5] :: Color3, word[2] :: number, word[3] :: number, 420, { Rotation = -4, Visible = false, ZIndex = 4 })
		Style.edge(label, 3)
		slap(label, Style.make("UIScale", label, {}), 0.14)
		rest(1.35 + i * 0.24 - 0.1)
		Sounds.play("drop", nil, 0.45 + i * 0.1, 1.1 + i * 0.08)
		shake(4 + i * 2)
	end
	local line = Style.words(wall, "The one who built all this. There is a car for you in the garage", 26, Style.text, Style.chalk, 476, 326, 480, { TextTransparency = 1 })
	Style.edge(line)
	Style.move(line, 0.4, { TextTransparency = 0 })
	rest(2.9)

	-- The stamp, with the day on it.
	if not isSkipped then
		local stamp = Style.make("Frame", wall, { ZIndex = 6, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(330, 368), Size = UDim2.fromOffset(230, 80), BackgroundColor3 = Style.paper, BackgroundTransparency = 0.12, Rotation = -13, Visible = false })
		Style.make("UIStroke", stamp, { Color = Style.red, Thickness = 6, LineJoinMode = Enum.LineJoinMode.Miter })
		Style.words(stamp, "In person", 35, Style.black, Style.red, 0, 4, 230, { ZIndex = 7, TextXAlignment = CENTER })
		Style.words(stamp, os.date("%d %B %Y") :: string, 21, Style.bold, Style.red, 0, 48, 230, { ZIndex = 7, TextXAlignment = CENTER })
		slap(stamp, Style.make("UIScale", stamp, {}), 0.18)
		rest(3.08)
		Sounds.play("crash2", nil, 0.35, 0.7)
		shake(14)
	end
	local badge = Style.words(wall, "New badge", 26, Style.marker, Style.tape, 476, 396, 300, { Rotation = -2 })
	Style.edge(badge)
	local pay = Style.words(wall, `+${Style.count(cash)}`, 64, Style.marker, Style.chalk, 476, 420, 460, { Rotation = -2 })
	Style.edge(pay, 2)
	Sounds.play("buy", nil, 0.8)

	-- And paper comes down like after a race that was won.
	local colors = { Style.red, Style.tape, Color3.fromRGB(84, 176, 255), Style.chalk }
	for i = 1, if isSkipped then 0 else 46 do
		local x = rng:NextNumber(0, 1)
		local bit = Style.make("Frame", over, { ZIndex = 8, Position = UDim2.fromScale(x, -0.06), Size = UDim2.fromOffset(rng:NextInteger(8, 16), rng:NextInteger(12, 24)), BackgroundColor3 = colors[i % #colors + 1], Rotation = rng:NextInteger(0, 360) })
		Style.move(bit, rng:NextNumber(2.2, 4), { Position = UDim2.fromScale(x + rng:NextNumber(-0.12, 0.12), 1.1), Rotation = rng:NextInteger(-720, 720) }, Enum.EasingStyle.Linear, nil, rng:NextNumber(0, 1.1))
	end
	rest(LASTS)

	-- Off it goes, the way the traffic went.
	Sounds.play("gust", nil, 0.6, 1)
	Style.move(wall, 0.4, { Position = UDim2.fromScale(-1, 0.6), Rotation = -8 }, Quad, In)
	Style.move(over, 0.45, { BackgroundTransparency = 1 }, Quad, In)
	task.wait(0.5)
	keys:Disconnect()
	gui:Destroy()
	Meeting.isOn = false
end

return Meeting

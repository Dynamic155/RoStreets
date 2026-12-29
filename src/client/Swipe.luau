--!strict
-- What hides a change of place. Between the garage and the road the steel shutter of the workshop comes down and goes up
-- again. Between two corners of the workshop the camera dashes through the dark and arrives in the other.
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local Motion = require("./Motion")
local Sounds = require("./Sounds")
local Style = require("./Style")

local Swipe = {}

local DOWN, UP = 0.32, 0.42 -- s, the shutter
local AWAY, HERE = 0.34, 0.85 -- s, the dash: leaving is quicker than arriving
local SLATS = 13
local BLUR = 22
local gui: ScreenGui? = nil
local shutter: any, note: any, dark: any, blur: any = nil, nil, nil, nil
local dashes = 0
Swipe.isBusy = false

local function build()
	local screen = Style.make("ScreenGui", nil, { Name = "Swipe", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 100, Enabled = false })
	dark = Style.make("Frame", screen, { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(), BackgroundTransparency = 1, Visible = false })
	-- A little higher than the screen, for the bounce when it lands.
	shutter = Style.make("Frame", screen, { AnchorPoint = Vector2.new(0, 1), Size = UDim2.fromScale(1, 1.06), BackgroundColor3 = Style.ink, Visible = false })
	for i = 0, SLATS - 1 do
		local slat = Style.make("Frame", shutter, { Position = UDim2.fromScale(0, i / SLATS), Size = UDim2.fromScale(1, 1 / SLATS), BackgroundColor3 = Color3.new(1, 1, 1) })
		-- Each one is bent, so it catches the light at the top and loses it below.
		Style.make("UIGradient", slat, { Rotation = 90, Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, Color3.fromRGB(62, 62, 61)), ColorSequenceKeypoint.new(0.16, Color3.fromRGB(40, 40, 40)), ColorSequenceKeypoint.new(0.88, Color3.fromRGB(27, 27, 27)), ColorSequenceKeypoint.new(1, Color3.fromRGB(10, 10, 10)) }) })
	end
	Style.make("Frame", shutter, { AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.new(1, 0, 0, 30), BackgroundColor3 = Style.metal, ZIndex = 2 })
	Style.make("Frame", shutter, { AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 0, 1, -30), Size = UDim2.new(1, 0, 0, 6), BackgroundColor3 = Style.accent, ZIndex = 3 })
	note = Style.words(shutter, "", 34, Style.bold, Style.chalk, 0, 0, 700, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.52), TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 4 })
	screen.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	gui = screen
end

-- What takes so long, for a change that does.
function Swipe.tell(text: string)
	if note then
		note.Text = text:upper()
	end
end

local function try(change: () -> ())
	local ok, problem = pcall(change)
	Swipe.tell("")
	if not ok then
		warn(`Slipstream Streets: something went wrong between two screens. {problem}`)
	end
end

-- Runs step with 0 to 1 over so many seconds. Yields. Stops when another dash has begun.
local function over(seconds: number, mine: number, step: (number) -> ()): boolean
	local start = os.clock()
	while dashes == mine do
		local t = math.min((os.clock() - start) / seconds, 1)
		step(t)
		if t >= 1 then
			return true
		end
		task.wait()
	end
	return false
end

-- Faster and faster into the dark, then slower and slower out of it. Whoever arrives can press things at once.
local function dash(change: () -> (), camera: any)
	dashes += 1
	local mine = dashes
	local isCalm = Motion.isCalm
	if not blur then
		blur = Instance.new("BlurEffect")
		blur.Name, blur.Size, blur.Enabled = "Dash", 0, false
		blur.Parent = Lighting
	end
	local from, shade = camera.push, 1 - dark.BackgroundTransparency
	dark.Visible, blur.Enabled = true, not isCalm
	Sounds.play("gust", nil, 0.45, 1.25)
	over(if isCalm then 0.15 else AWAY, mine, function(t)
		local eased = t * t
		dark.BackgroundTransparency = 1 - (shade + (1 - shade) * eased)
		if not isCalm then
			camera.push = from + (1 - from) * eased
			blur.Size = BLUR * eased
		end
	end)
	try(change)
	camera.push = if isCalm then 0 else -1
	Swipe.isBusy = false
	task.spawn(function()
		local isDone = over(if isCalm then 0.2 else HERE, mine, function(t)
			local rest = (1 - t) ^ 4
			dark.BackgroundTransparency = 1 - (1 - t) ^ 2.2
			if not isCalm then
				camera.push = -rest
				blur.Size = BLUR * rest
			end
		end)
		if isDone then
			dark.Visible, blur.Enabled, camera.push = false, false, 0
			if gui and not shutter.Visible then
				gui.Enabled = false
			end
		end
	end)
end

-- Covers the screen, runs change (which may yield) and uncovers it again. Yields.
-- camera: for a change within the workshop, which the camera dashes through instead.
function Swipe.run(change: () -> (), _back: boolean?, camera: any?)
	if Swipe.isBusy then
		return
	end
	Swipe.isBusy = true
	if not gui then
		build()
	end
	local screen = gui :: ScreenGui
	screen.Enabled = true
	if camera and camera.push then
		dash(change, camera)
		return
	end
	shutter.Position = UDim2.fromScale(0, 0)
	shutter.Visible = true
	Sounds.play("swipe", nil, 0.6, 0.8)
	-- It falls, so it is fastest when it lands. The clang comes then, not before.
	Style.move(shutter, DOWN, { Position = UDim2.fromScale(0, 1.03) }, Enum.EasingStyle.Quad, Enum.EasingDirection.In).Completed:Wait()
	Sounds.play("drop", nil, 0.4, 0.7)
	Style.move(shutter, 0.07, { Position = UDim2.fromScale(0, 1.012) }, Enum.EasingStyle.Quad, Enum.EasingDirection.Out).Completed:Wait()
	Style.move(shutter, 0.08, { Position = UDim2.fromScale(0, 1.03) }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	try(change)
	-- A frame or two for the new picture to settle.
	task.wait(0.06)
	Sounds.play("swipe", nil, 0.5, 0.95)
	Style.move(shutter, UP, { Position = UDim2.fromScale(0, 0) }, Enum.EasingStyle.Quad, Enum.EasingDirection.In).Completed:Wait()
	shutter.Visible = false
	screen.Enabled = false
	Swipe.isBusy = false
end

return Swipe

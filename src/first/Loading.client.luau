--!strict
-- What a player sees while the game is still arriving. It runs before everything else, so it cannot use any other
-- script of the game: colours and typefaces are written out again here. The game reports how far it is through two
-- attributes of the player, Loading (0 to 1) and LoadingText, and ends this by setting Loading to 1.
local Players = game:GetService("Players")
local ReplicatedFirst = game:GetService("ReplicatedFirst")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local INK, METAL, LIME, CHALK, GREY, RED = Color3.fromRGB(20, 20, 20), Color3.fromRGB(52, 52, 52), Color3.fromRGB(217, 246, 74), Color3.fromRGB(245, 239, 223), Color3.fromRGB(166, 163, 153), Color3.fromRGB(222, 58, 44)
local TYPE, LEANS = "rbxasset://fonts/families/TitilliumWeb.json", Enum.FontStyle.Italic
local BOLD, TEXT = Font.new(TYPE, Enum.FontWeight.Bold, LEANS), Font.new(TYPE, Enum.FontWeight.SemiBold, LEANS)
local SLOW, STUCK = 25, 75 -- s
local EACH = 4.5 -- s a tip stays
local TIPS = {
	"Tuck in close behind a car, then pull out for a slingshot.",
	"Near misses build your combo. Touching anything loses it.",
	"The wrong side of the road pays more. There is a reason for that.",
	"Runs at night pay a tenth more.",
	"Tricks fill the nitrous. So does patience, but slower.",
	"A push bar takes the bumper off. The insurance as well.",
	"Hold the handbrake into a bend and steer out of it.",
	"The cat on the rear shelf has never been scared. Try harder.",
}

local player = Players.LocalPlayer
local gui = Instance.new("ScreenGui")
gui.Name, gui.DisplayOrder, gui.IgnoreGuiInset, gui.ResetOnSpawn = "Loading", 1000, true, false

local function make(class: string, parent: Instance, props: { [string]: any }): any
	local made: any = Instance.new(class :: any)
	if made:IsA("GuiObject") then
		made.BorderSizePixel = 0
	end
	for name, value in props do
		made[name] = value
	end
	made.Parent = parent
	return made
end

local back = make("Frame", gui, { Size = UDim2.fromScale(1, 1), BackgroundColor3 = INK })
-- Road markings that run past behind the words, for as long as something is going on.
local road = make("Frame", back, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1.7, 1.7), BackgroundTransparency = 1, Rotation = 12, ClipsDescendants = false })
local dashes = {}
for i = 1, 7 do
	dashes[i] = make("Frame", road, { AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.new(0.12, 0, 0, 14), BackgroundColor3 = CHALK, BackgroundTransparency = 0.92 })
end
local sheet = make("Frame", back, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(760, 420), BackgroundTransparency = 1 })
local scale = make("UIScale", sheet, {})
local function words(text: string, size: number, font: Font, color: Color3, x: number, y: number, props: { [string]: any }?): any
	local label = make("TextLabel", sheet, {
		BackgroundTransparency = 1, Text = text, TextSize = size, FontFace = font, TextColor3 = color, Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(640, math.ceil(size * 1.3)), TextXAlignment = Enum.TextXAlignment.Left,
	})
	for name, value in props or {} do
		label[name] = value
	end
	return label
end
for i, name in { "SLIPSTREAM", "STREETS" } do
	-- Thicker letters than the typeface has.
	make("UIStroke", words(name, 104, BOLD, CHALK, 58, 34 + (i - 1) * 82), { Color = CHALK, Thickness = 3 })
end
local bar = make("Frame", sheet, { Position = UDim2.fromOffset(60, 262), Size = UDim2.fromOffset(640, 12), BackgroundColor3 = METAL })
local fill = make("Frame", bar, { Size = UDim2.fromScale(0, 1), BackgroundColor3 = LIME })
local doing = words("Opening the workshop", 24, BOLD, CHALK, 60, 294)
local share = words("0%", 24, BOLD, LIME, 60, 294, { TextXAlignment = Enum.TextXAlignment.Right })
local tip = words(TIPS[math.random(#TIPS)], 22, TEXT, GREY, 60, 344, { TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top, Size = UDim2.fromOffset(640, 64) })

local function fit()
	local size = gui.AbsoluteSize
	scale.Scale = math.clamp(math.min(size.X / 860, size.Y / 480), 0.4, 1.5)
end
gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
gui.Parent = player:WaitForChild("PlayerGui")
fit()
ReplicatedFirst:RemoveDefaultLoadingScreen()

local began, shown, tipIn, moved, turn = os.clock(), 0, EACH, 0, 0
local steps: RBXScriptConnection
steps = RunService.RenderStepped:Connect(function(dt)
	local done = (player:GetAttribute("Loading") :: number?) or 0
	local text = player:GetAttribute("LoadingText") :: string?
	-- Creeps on a little within a step, so that it never looks frozen, but never past what is really done.
	local goal = math.max(done, math.min(done + 0.05, shown + dt * 0.004))
	shown = math.max(shown, shown + (goal - shown) * (1 - math.exp(-6 * dt)))
	if done >= 1 and shown > 0.985 then
		shown = 1
	end
	fill.Size = UDim2.fromScale(shown, 1)
	share.Text = `{math.floor(shown * 100)}%`
	local waited = os.clock() - began
	if waited > STUCK and done < 1 then
		doing.Text, doing.TextColor3 = "This is taking far too long. Leaving and joining again often helps.", RED:Lerp(CHALK, 0.35)
	elseif waited > SLOW and done < 1 then
		doing.Text = `{text or "Opening the workshop"}. The first time takes longest`
	else
		doing.Text = text or "Opening the workshop"
	end
	moved = (moved + dt * 0.22) % 1
	for i, dash in dashes do
		dash.Position = UDim2.fromScale(((i - 1) / 7 + moved) % 1, 0.72)
	end
	tipIn -= dt
	if tipIn <= 0 then
		tipIn = EACH
		turn += 1
		local last = tip.Text
		repeat
			tip.Text = TIPS[math.random(#TIPS)]
		until tip.Text ~= last
	end
	if shown < 1 then
		return
	end
	steps:Disconnect()
	-- Off to the side, the way every other screen of the game goes.
	local out = TweenInfo.new(0.55, Enum.EasingStyle.Cubic, Enum.EasingDirection.In, 0, false, 0.25)
	local leave = TweenService:Create(back, out, { Position = UDim2.fromScale(-1.15, 0), Rotation = -3 })
	leave.Completed:Connect(function()
		gui:Destroy()
	end)
	leave:Play()
end)

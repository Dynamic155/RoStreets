--!strict
-- What is written over the opening film: the name of the game, which lands exactly where the main menu has it, and a
-- small button to skip all of it. Nothing here runs by itself; where things are follows from the time of the film.
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Timeline = require(ReplicatedStorage:WaitForChild("Shared").Film.Timeline)
local Kit = require("../Kit")
local Style = require("../Style")

local Title = {}
Title.__index = Title

-- When what happens. The words come one after the other and go a little past their place.
Title.SHADE, Title.FIRST, Title.SECOND, Title.LINE, Title.SETTLE, Title.MENU = 17.3, 17.42, 17.56, 17.86, 18.28, 18.5
local BIG = 1.28 -- how much larger the name is until it settles

local shade = Timeline.line({ { Title.SHADE, 0 }, { 17.9, 1 } })
local first = Timeline.line({ { Title.FIRST, 0 }, { Title.FIRST + 0.34, 1, "over" } })
local second = Timeline.line({ { Title.SECOND, 0 }, { Title.SECOND + 0.34, 1, "over" } })
local accent = Timeline.line({ { Title.LINE, 0 }, { Title.LINE + 0.26, 1, "hard" } })
local settle = Timeline.line({ { Title.SETTLE, 0 }, { Title.MENU, 1 } })

-- run: when somebody wants to skip it.
function Title.new(skip: () -> ())
	-- As the menu is, so that both have the same measure.
	local gui = Style.screen("Film", 60)
	local self: any = setmetatable({ gui = gui }, Title)
	-- The same shade behind the writing as in the main menu.
	self.shade = Style.make("Frame", gui, { Position = UDim2.fromScale(-0.1, -0.1), Size = UDim2.fromScale(1.2, 1.2), BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 1, ZIndex = 0 })
	local dark = 1 - Title.DARK
	Style.make("UIGradient", self.shade, { Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, dark), NumberSequenceKeypoint.new(0.45, dark + (1 - dark) * 0.55), NumberSequenceKeypoint.new(1, 0.92) }) })
	-- Streaks that run ahead of the words.
	self.runs = {}
	for i, run in { { 17.3, 0.09, 520, 7 }, { 17.36, 0.31, 380, 4 }, { 17.4, 0.17, 640, 10 }, { 17.5, 0.62, 440, 5 }, { 17.55, 0.24, 300, 4 } } do
		self.runs[i] = { at = run[1], y = run[2], line = Kit.icon(gui, "streak", 0, 0, 1, Style.accent, { Size = UDim2.fromOffset(run[3], run[4]), Visible = false, ZIndex = 2 }) }
	end
	local corner = Style.corner(gui, 0, 0, 560, 720)
	self.name = Style.make("Frame", corner, { BackgroundTransparency = 1, Position = UDim2.fromOffset(50, 34), Size = UDim2.fromOffset(460, 160) })
	self.scale = Style.make("UIScale", self.name, { Scale = BIG })
	self.words = {
		Style.heavy(Style.words(self.name, "SLIPSTREAM", 68, Style.bold, Style.chalk, 0, 0, 460, { ZIndex = 3 }), 2),
		Style.heavy(Style.words(self.name, "STREETS", 68, Style.bold, Style.chalk, 0, 52, 360, { ZIndex = 3 }), 2),
	}
	local at = Style.wide("STREETS", 68) + 14
	self.lines = {
		{ x = at, y = 78, w = 110, h = 11, icon = Kit.icon(self.name, "streak", at, 78, 1, Style.accent, { Size = UDim2.fromOffset(110, 11), ZIndex = 3 }) },
		{ x = at - 6, y = 92, w = 76, h = 9, icon = Kit.icon(self.name, "streak", at - 6, 92, 1, Style.accent, { Size = UDim2.fromOffset(76, 9), ZIndex = 3 }) },
	}
	local low = Style.corner(gui, 1, 1, 220, 80)
	self.skip = Style.make("TextButton", low, { AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -30, 1, -24), Size = UDim2.fromOffset(130, 34), ZIndex = 5, Visible = false })
	local isTouch = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
	self.label = Style.words(self.skip, if isTouch then "SKIP" else "SKIP  [SPACE]", 17, Style.bold, Style.chalk, 0, 6, 104, { TextXAlignment = Enum.TextXAlignment.Right, TextTransparency = 0.45, ZIndex = 6 })
	self.arrow = Kit.icon(self.skip, "right", 112, 9, 15, Style.accent, { ImageTransparency = 0.35, ZIndex = 6 })
	self.skip.MouseEnter:Connect(function()
		self.label.TextTransparency, self.arrow.ImageTransparency = 0, 0
	end)
	self.skip.MouseLeave:Connect(function()
		self.label.TextTransparency, self.arrow.ImageTransparency = 0.45, 0.35
	end)
	self.skip.Activated:Connect(skip)
	-- For a moment, when it is cut short.
	self.cover = Style.make("Frame", gui, { Position = UDim2.fromScale(-0.2, -0.2), Size = UDim2.fromScale(1.4, 1.4), BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 1, ZIndex = 50 })
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	return self
end
Title.DARK = 0.86 -- as in Menu

-- after: s from which on the button is there.
function Title.update(self: any, t: number, after: number)
	self.skip.Visible = t > after and t < Title.SHADE
	-- Out of the black.
	self.cover.BackgroundTransparency = math.clamp(t / 0.7, 0, 1) ^ 0.6
	self.shade.BackgroundTransparency = 1 - shade(t)
	self.shade.Visible = t >= Title.SHADE
	for _, run in self.runs do
		local share = (t - run.at) / 0.42
		run.line.Visible = share > 0 and share < 1
		run.line.Position = UDim2.new(share * 1.3 - 0.1, -run.line.Size.X.Offset, run.y, 0)
	end
	local a, b, line = first(t), second(t), accent(t)
	self.name.Visible = t >= Title.FIRST
	self.words[1].Position = UDim2.fromOffset(-760 * (1 - a), 0)
	self.words[2].Position = UDim2.fromOffset(-760 * (1 - b), 52)
	for i, one in self.lines do
		local share = math.clamp(line * 1.25 - (i - 1) * 0.25, 0, 1)
		one.icon.Visible = share > 0.02
		one.icon.Size = UDim2.fromOffset(one.w * share, one.h)
	end
	self.scale.Scale = BIG + (1 - BIG) * settle(t)
end

-- Black at once, and what is behind it after that.
function Title.cut(self: any, change: () -> ())
	self.shade.Visible, self.name.Visible, self.skip.Visible = false, false, false
	for _, run in self.runs do
		run.line.Visible = false
	end
	self.cover.BackgroundTransparency = 0
	change()
	Style.move(self.cover, 0.35, { BackgroundTransparency = 1 })
	task.delay(0.4, function()
		self.gui:Destroy()
	end)
end

function Title.destroy(self: any)
	self.gui:Destroy()
end

return Title

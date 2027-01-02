--!strict
-- What a drift run and gymkhana show at the top of the screen: points and the chain that is going on, or the time and the
-- next task; what has just happened; and an arrow to where it goes on.
local Players = game:GetService("Players")
local Shapes = require("./Shapes")
local Style = require("./Style")

local CourseHud = {}
CourseHud.__index = CourseHud

local M = 0.28
local CENTER = Enum.TextXAlignment.Center
local GREEN = Color3.fromRGB(96, 222, 120)
CourseHud.medals = { [0] = Style.grey, Color3.fromRGB(205, 133, 78), Color3.fromRGB(198, 206, 214), Color3.fromRGB(255, 206, 74) } :: { [number]: Color3 }

function CourseHud.new()
	local gui = Style.screen("CourseHud", 6, { Enabled = false })
	local board = Style.corner(gui, 0.5, 0, 620, 200)
	local main = Style.words(board, "", 62, Style.black, Style.chalk, 0, 10, 620, { TextXAlignment = CENTER })
	local grow = Style.make("UIScale", main, {})
	local left = Style.words(board, "", 22, Style.bold, Style.chalk, 20, 34, 170)
	local right = Style.words(board, "", 22, Style.bold, Style.chalk, 430, 34, 170, { TextXAlignment = Enum.TextXAlignment.Right })
	local note = Style.words(board, "", 25, Style.bold, Style.tape, 0, 82, 620, { TextXAlignment = CENTER })
	local back = Style.make("Frame", board, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromOffset(310, 118), Size = UDim2.fromOffset(280, 8), BackgroundColor3 = Style.ink, BackgroundTransparency = 0.35 })
	local fill = Style.make("Frame", back, { Size = UDim2.fromScale(0, 1), BackgroundColor3 = Style.tape, ZIndex = 2 })
	local pop = Style.words(board, "", 30, Style.marker, Style.tape, 0, 134, 620, { TextXAlignment = CENTER, TextTransparency = 1 })
	local lift = Style.make("UIScale", pop, {})
	for _, label in { main, left, right, note, pop } do
		Style.edge(label, 2)
	end
	local edge = pop:FindFirstChildOfClass("UIStroke") :: UIStroke
	edge.Transparency = 1
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	-- Over the next place to go to.
	local pin = Instance.new("Part")
	pin.Name = "Next"
	pin.Anchored, pin.Transparency, pin.Size = true, 1, Vector3.one
	pin.CanCollide, pin.CanQuery, pin.CanTouch, pin.CastShadow = false, false, false, false
	local sign = Style.make("BillboardGui", pin, { AlwaysOnTop = true, LightInfluence = 0, MaxDistance = 2000, Size = UDim2.fromOffset(120, 84) })
	Shapes.image(sign, "down", Style.tape, { Position = UDim2.fromOffset(38, 34), Size = UDim2.fromOffset(44, 44) })
	local far = Style.make("TextLabel", sign, { Size = UDim2.fromOffset(120, 30), FontFace = Style.bold, TextSize = 21, TextColor3 = Style.chalk })
	Style.edge(far, 2)
	return setmetatable({ gui = gui, main = main, grow = grow, left = left, right = right, note = note, back = back, fill = fill, pop = pop, lift = lift, pin = pin, far = far, time = 0, tick = 0 }, CourseHud)
end

-- Says what has just happened.
function CourseHud.shout(self: any, text: string, color: Color3?)
	local pop, edge = self.pop, self.pop:FindFirstChildOfClass("UIStroke")
	pop.Text, pop.TextColor3, pop.TextTransparency, edge.Transparency = text, color or Style.tape, 0, 0.25
	self.lift.Scale = 1.35
	Style.move(self.lift, 0.2, { Scale = 1 }, Enum.EasingStyle.Back)
	Style.move(pop, 0.4, { TextTransparency = 1 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In, 1)
	Style.move(edge, 0.4, { Transparency = 1 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In, 1)
end

local function bar(self: any, share: number, color: Color3)
	self.back.Visible = share > 0.001
	self.fill.Size = UDim2.fromScale(math.clamp(share, 0, 1), 1)
	self.fill.BackgroundColor3 = color
end

-- drift: from Shared/Scoring/Drift. goal: points for the next medal, or nil with all of them won.
function CourseHud.drift(self: any, drift: any, laps: number, goal: number?)
	self.gui.Enabled = true
	self.main.Text = Style.count(drift.total)
	self.left.Text = `Lap {math.min(drift.laps + 1, laps)} of {laps}`
	self.right.Text = if goal then `Next {Style.count(goal)}` else "Gold"
	if drift.chain * drift.mult >= 1 then
		self.note.Text = string.format("%s   x%g   %d°", Style.count(drift.chain * drift.mult), drift.mult, if drift.isDrifting then drift.angle else 0)
		self.note.TextColor3 = if drift.isDrifting then Style.tape else Style.chalk
		-- What is left of the chain, when nobody is sideways.
		bar(self, 1 - drift.quiet / 1.6, if drift.isDrifting then Style.tape else Style.chalk)
	else
		self.note.Text, self.note.TextColor3 = "Get it sideways", Style.chalk
		bar(self, 0, Style.tape)
	end
end

-- run: from Shared/Scoring/Gymkhana.
function CourseHud.gymkhana(self: any, run: any, isWaiting: boolean)
	self.gui.Enabled = true
	local seconds = run:time()
	self.main.Text = string.format("%d:%04.1f", seconds // 60, seconds % 60)
	self.left.Text = `{math.min(run.at, #run.tasks)} of {#run.tasks}`
	self.right.Text = if run.cones > 0 then `{run.cones} cone{if run.cones == 1 then "" else "s"}` else ""
	local task_ = run:task()
	self.note.Text = if isWaiting then "The clock starts when you do" elseif task_ then task_.text else ""
	self.note.TextColor3 = Style.tape
	bar(self, if task_ and task_.kind ~= "Gate" then run:share() else 0, GREEN)
end

-- Where it goes on. at: studs, or nil for nowhere. metres: how far that is.
function CourseHud.point(self: any, dt: number, at: Vector3?, metres: number, isMph: boolean)
	if not at or metres < 9 then
		self.pin.Parent = nil
		return
	end
	self.time += dt
	self.pin.CFrame = CFrame.new(at + Vector3.new(0, (4.4 + math.sin(self.time * 4) * 0.3) / M, 0))
	self.far.Text = if isMph then `{math.floor(metres * 3.28)} ft` else `{math.floor(metres)} m`
	self.pin.Parent = workspace
end

function CourseHud.hide(self: any)
	self.gui.Enabled = false
	self.pin.Parent = nil
end

return CourseHud

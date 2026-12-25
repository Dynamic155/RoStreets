--!strict
-- The score while driving, and the report when a run is over.
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Style = require("./Style")

local ScoreHud = {}
ScoreHud.__index = ScoreHud

local POPUPS = 4
local ROWS = {
	{ "distance", "Distance" }, { "speed", "High speed" }, { "near", "Near misses" }, { "oncoming", "Oncoming traffic" }, { "drift", "Drifting" },
}

local function ease(target: Instance, seconds: number, goal: { [string]: any }, style: Enum.EasingStyle?, way: Enum.EasingDirection?): Tween
	local tween = TweenService:Create(target, TweenInfo.new(seconds, style or Enum.EasingStyle.Quint, way or Enum.EasingDirection.Out), goal)
	tween:Play()
	return tween
end

function ScoreHud.new(onAgain: () -> ())
	local isTouch = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
	local gui = Style.make("ScreenGui", nil, {
		Name = "ScoreHud", ResetOnSpawn = false, ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets, DisplayOrder = 5,
	})
	-- On a phone the speed sits in the middle, so the score goes to the right.
	local x = if isTouch then 1 else 0.5
	local align = if isTouch then Enum.TextXAlignment.Right else Enum.TextXAlignment.Center
	local board = Style.make("Frame", gui, {
		BackgroundTransparency = 1, AnchorPoint = Vector2.new(x, 0), Position = UDim2.new(x, if isTouch then -20 else 0, 0, 14), Size = UDim2.fromOffset(420, 260),
	})
	Style.fit(gui, board)
	local total = Style.make("TextLabel", board, {
		Size = UDim2.new(1, 0, 0, 54), FontFace = Style.heavy, TextSize = 52, Text = "0", TextXAlignment = align, TextStrokeTransparency = 0.8,
	})
	local combo = Style.make("Frame", board, {
		BackgroundTransparency = 1, AnchorPoint = Vector2.new(x, 0), Position = UDim2.new(x, 0, 0, 56), Size = UDim2.fromOffset(150, 40),
	})
	local grow = Style.make("UIScale", combo, {})
	local times = Style.make("TextLabel", combo, {
		Size = UDim2.new(1, 0, 0, 30), FontFace = Style.heavy, TextSize = 28, TextColor3 = Style.amber, TextXAlignment = align, TextStrokeTransparency = 0.8, TextTransparency = 1,
	})
	local track = Style.make("Frame", combo, {
		Position = UDim2.fromOffset(0, 33), Size = UDim2.new(1, 0, 0, 4), BackgroundColor3 = Style.ink, BackgroundTransparency = 1,
	})
	local fuse = Style.make("Frame", track, {
		AnchorPoint = Vector2.new(x, 0), Position = UDim2.fromScale(x, 0), Size = UDim2.fromScale(0, 1), BackgroundColor3 = Style.amber,
	})
	local popups = {}
	for i = 1, POPUPS do
		popups[i] = Style.make("TextLabel", board, {
			Position = UDim2.fromOffset(0, 104), Size = UDim2.new(1, 0, 0, 26), FontFace = Style.bold, TextSize = 21, TextXAlignment = align, TextTransparency = 1, TextStrokeTransparency = 1,
		})
	end

	-- The report: a job card that slides in from the right.
	local card = Style.make("CanvasGroup", gui, {
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(500, 560), BackgroundColor3 = Style.panel, GroupTransparency = 1, Visible = false,
	})
	Style.fit(gui, card)
	Style.round(card, 6)
	Style.make("Frame", card, { Size = UDim2.new(1, 0, 0, 6), BackgroundColor3 = Style.amber })
	local title = Style.make("TextLabel", card, {
		Position = UDim2.fromOffset(32, 26), Size = UDim2.new(1, -64, 0, 40), FontFace = Style.heavy, TextSize = 36, TextXAlignment = Enum.TextXAlignment.Left,
	})
	local facts = Style.make("TextLabel", card, {
		Position = UDim2.fromOffset(32, 68), Size = UDim2.new(1, -64, 0, 22), TextSize = 15, TextColor3 = Style.dim, TextXAlignment = Enum.TextXAlignment.Left,
	})
	local rows = {}
	for i, row in ROWS do
		local line = Style.make("Frame", card, { BackgroundTransparency = 1, Position = UDim2.fromOffset(32, 78 + i * 38), Size = UDim2.new(1, -64, 0, 34) })
		Style.make("TextLabel", line, { Size = UDim2.fromScale(0.6, 1), Text = row[2], TextSize = 18, TextColor3 = Style.dim, TextXAlignment = Enum.TextXAlignment.Left })
		local value = Style.make("TextLabel", line, {
			AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0), Size = UDim2.fromScale(0.4, 1), Text = "0", FontFace = Style.bold, TextSize = 18, TextXAlignment = Enum.TextXAlignment.Right,
		})
		Style.make("Frame", line, { Position = UDim2.new(0, 0, 1, 1), Size = UDim2.new(1, 0, 0, 1), BackgroundColor3 = Style.line })
		rows[i] = { frame = line, value = value, key = row[1] }
	end
	Style.make("TextLabel", card, {
		Position = UDim2.fromOffset(32, 324), Size = UDim2.fromOffset(200, 40), Text = "Score", FontFace = Style.bold, TextSize = 22, TextXAlignment = Enum.TextXAlignment.Left,
	})
	local sum = Style.make("TextLabel", card, {
		AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -32, 0, 320), Size = UDim2.fromOffset(280, 46), FontFace = Style.heavy, TextSize = 42, TextXAlignment = Enum.TextXAlignment.Right,
	})
	local record = Style.make("TextLabel", card, {
		AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -32, 0, 366), Size = UDim2.fromOffset(300, 22), TextSize = 16, TextColor3 = Style.dim, TextXAlignment = Enum.TextXAlignment.Right,
	})
	local cash = Style.make("TextLabel", card, {
		Position = UDim2.fromOffset(32, 404), Size = UDim2.fromOffset(220, 40), FontFace = Style.heavy, TextSize = 32, TextColor3 = Style.green, TextXAlignment = Enum.TextXAlignment.Left,
	})
	local balance = Style.make("TextLabel", card, {
		AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -32, 0, 412), Size = UDim2.fromOffset(240, 26), TextSize = 17, TextColor3 = Style.dim, TextXAlignment = Enum.TextXAlignment.Right,
	})
	local again = Style.make("TextButton", card, {
		Position = UDim2.new(0, 32, 1, -92), Size = UDim2.new(1, -64, 0, 60), BackgroundColor3 = Style.amber, AutoButtonColor = false,
		Text = if isTouch then "Drive again" else "Drive again   [R]", FontFace = Style.bold, TextSize = 22, TextColor3 = Style.ink,
	})
	Style.round(again, 4)
	again.MouseEnter:Connect(function()
		ease(again, 0.15, { BackgroundColor3 = Style.white })
	end)
	again.MouseLeave:Connect(function()
		ease(again, 0.15, { BackgroundColor3 = Style.amber })
	end)
	again.Activated:Connect(onAgain)

	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	return setmetatable({
		gui = gui, board = board, total = total, combo = combo, grow = grow, times = times, track = track, fuse = fuse,
		popups = popups, nextPopup = 1, shown = 0, lastCombo = 1,
		card = card, title = title, facts = facts, rows = rows, sum = sum, record = record, cash = cash, balance = balance,
		report = 0, -- counts reports, so that an old one stops when a new one opens
	}, ScoreHud)
end

local COLORS: { [string]: Color3 } = {
	["Very close"] = Style.amber, ["Combo lost"] = Style.red,
}

-- A trick: slides in under the combo, pushes the older ones down and fades.
function ScoreHud.pop(self: any, kind: string, points: number)
	for i = 1, POPUPS do
		local other = self.popups[i]
		if other.TextTransparency < 1 then
			ease(other, 0.25, { Position = other.Position + UDim2.fromOffset(0, 27) })
		end
	end
	local label = self.popups[self.nextPopup]
	self.nextPopup = self.nextPopup % POPUPS + 1
	label.Text = if points > 0 then `{kind}  +{Style.count(points)}` else kind
	label.TextColor3 = COLORS[kind] or Style.white
	label.Position = UDim2.fromOffset(46, 104)
	label.TextTransparency = 0
	label.TextStrokeTransparency = 0.8
	ease(label, 0.3, { Position = UDim2.fromOffset(0, 104) })
	TweenService:Create(label, TweenInfo.new(0.5, Enum.EasingStyle.Quad, Enum.EasingDirection.In, 0, false, 1.1), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
end

-- Every frame of a run.
function ScoreHud.update(self: any, score: any, dt: number)
	-- The number runs after the real one, so it always counts.
	self.shown += (score.total - self.shown) * (1 - math.exp(-14 * dt))
	if score.total - self.shown < 1 then
		self.shown = score.total
	end
	self.total.Text = Style.count(self.shown)
	local combo = score.combo
	if combo ~= self.lastCombo then
		if combo > self.lastCombo then
			self.grow.Scale = 1.35
			ease(self.grow, 0.35, { Scale = 1 }, Enum.EasingStyle.Back)
		end
		self.times.Text = if combo % 1 == 0 then `x{combo}` else string.format("x%.1f", combo)
		local hidden = if combo > 1 then 0 else 1
		ease(self.times, 0.2, { TextTransparency = hidden, TextStrokeTransparency = if hidden == 1 then 1 else 0.8 })
		ease(self.track, 0.2, { BackgroundTransparency = if hidden == 1 then 1 else 0.5 })
		self.fuse.Visible = hidden == 0
		self.lastCombo = combo
	end
	self.fuse.Size = UDim2.fromScale(score:fuse(), 1)
	for _, event in score.events do
		self:pop(event.kind, event.points)
	end
	table.clear(score.events)
end

-- Before a new run.
function ScoreHud.reset(self: any)
	self.report += 1
	self.card.Visible = false
	self.shown, self.lastCombo = 0, 1
	self.total.Text = "0"
	self.times.TextTransparency, self.times.TextStrokeTransparency = 1, 1
	self.track.BackgroundTransparency = 1
	self.fuse.Visible = false
	for _, label in self.popups do
		label.TextTransparency, label.TextStrokeTransparency = 1, 1
	end
	self.board.Visible = true
end

-- Shows the report of a run. pay: waits for the server's answer, or nil when there was none. Yields until all is counted.
function ScoreHud.show(self: any, score: any, title: string, pay: () -> any)
	self.report += 1
	local mine = self.report
	local function isOld(): boolean
		return self.report ~= mine
	end
	self.board.Visible = false
	self.title.Text = title
	self.facts.Text = string.format("%.1f km in %s     top speed %d km/h     best combo x%g", score.metres / 1000, Style.time(score.seconds), score.top * 3.6, score.best)
	self.sum.Text, self.cash.Text, self.balance.Text, self.record.Text = "0", "", "", ""
	for i, row in self.rows do
		row.value.Text = "0"
		row.frame.Position = UDim2.fromOffset(92, 78 + i * 38)
	end
	self.card.Position = UDim2.new(0.5, 260, 0.5, 0)
	self.card.GroupTransparency = 1
	self.card.Visible = true
	ease(self.card, 0.55, { Position = UDim2.fromScale(0.5, 0.5), GroupTransparency = 0 })

	local answer: any, isBack = nil, false
	task.spawn(function()
		answer = pay()
		isBack = true
	end)
	local function countUp(label: TextLabel, value: number, seconds: number, before: string?)
		local start = os.clock()
		while not isOld() do
			local t = math.min((os.clock() - start) / seconds, 1)
			label.Text = (before or "") .. Style.count(value * (1 - (1 - t) ^ 3))
			if t >= 1 then
				break
			end
			task.wait()
		end
	end
	for i, row in self.rows do
		TweenService:Create(row.frame, TweenInfo.new(0.45, Enum.EasingStyle.Quint, Enum.EasingDirection.Out, 0, false, 0.1 + i * 0.06), { Position = UDim2.fromOffset(32, 78 + i * 38) }):Play()
	end
	task.wait(0.35)
	for _, row in self.rows do
		if isOld() then
			return
		end
		task.spawn(countUp, row.value, score.parts[row.key], 0.6)
		task.wait(0.09)
	end
	countUp(self.sum, score.total, 0.8)
	local waited = os.clock()
	while not isBack and os.clock() - waited < 8 and not isOld() do
		task.wait()
	end
	if isOld() then
		return
	end
	if not answer then
		self.record.Text = "This run could not be paid out"
		return
	end
	self.record.Text = if answer.isBest then "New personal best" else `Personal best {Style.count(answer.best)}`
	self.record.TextColor3 = if answer.isBest then Style.amber else Style.dim
	self.balance.Text = `Balance ${Style.count(answer.cash)}`
	countUp(self.cash, answer.earned, 0.6, "+$")
end

return ScoreHud

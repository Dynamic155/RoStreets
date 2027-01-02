--!strict
-- The score while driving, and the job card when a run is over.
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local Burst = require("./Burst")
local Kit = require("./Kit")
local Motion = require("./Motion")
local Sounds = require("./Sounds")
local Style = require("./Style")

local ScoreHud = {}
ScoreHud.__index = ScoreHud

local POPUPS = 4
local ROWS = {
	{ "distance", "Distance" }, { "speed", "Speed" }, { "near", "Near misses" }, { "oncoming", "Wrong side of the road" }, { "drift", "Going sideways" }, { "draft", "Slipstream" }, { "extra", "Bonus" },
}
local LEFT, PAGE = Enum.TextXAlignment.Left, 440

function ScoreHud.new(onAgain: () -> (), onGarage: () -> ())
	local isTouch = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
	local gui = Style.screen("ScoreHud", 5)
	-- On a phone the buttons are on the left, so the score goes to the right.
	local side = if isTouch then 1 else 0
	local align = if isTouch then Enum.TextXAlignment.Right else LEFT
	local board = Style.corner(gui, side, 0, 480, 300)
	local x, w = 40, 400
	local total = Style.words(board, "0", 62, Style.black, Style.chalk, x, 20, w, { TextXAlignment = align })
	Style.edge(total, 2)
	-- The combo is written on a bit of tape that gets shorter as it runs out.
	local combo = Style.make("Frame", board, {
		BackgroundTransparency = 1, AnchorPoint = Vector2.new(side, 0), Position = UDim2.fromOffset(if isTouch then x + w else x, 98), Size = UDim2.fromOffset(150, 38), Visible = false,
	})
	local grow = Style.make("UIScale", combo, {})
	local fuse = Style.strip(combo, Style.tape, 4, { Size = UDim2.fromScale(1, 1) })
	local times = Style.words(combo, "", 28, Style.marker, Style.ink, 14, 2, 120, { ZIndex = 2 })
	local popups = {}
	for i = 1, POPUPS do
		popups[i] = Style.words(board, "", 22, Style.bold, Style.chalk, x, 146, w, { TextXAlignment = align, TextTransparency = 1 })
		Style.edge(popups[i]).Transparency = 1
	end

	-- What the player is saving for, and how far this run has brought them.
	local goal = Style.make("Frame", board, { BackgroundTransparency = 1, Position = UDim2.fromOffset(x, 262), Size = UDim2.fromOffset(w, 34), Visible = false })
	local goalText = Style.words(goal, "", 17, Style.bold, Style.chalk, 0, 0, w, { TextXAlignment = align })
	Style.edge(goalText)
	local goalBack = Style.make("Frame", goal, { AnchorPoint = Vector2.new(side, 0), Position = UDim2.new(side, 0, 0, 24), Size = UDim2.fromOffset(180, 5), BackgroundColor3 = Style.ink, BackgroundTransparency = 0.35 })
	local goalFill = Style.make("Frame", goalBack, { Size = UDim2.fromScale(0, 1), BackgroundColor3 = Style.tape, ZIndex = 2 })

	-- How the run went.
	local card = Style.make("Frame", gui, {
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(PAGE + 72, 676), BackgroundTransparency = 1, Visible = false,
	})
	Style.fit(gui, card)
	Style.sheet(card)
	local number = Style.words(card, "", 18, Style.text, Style.chalk, 36, 30, PAGE, { TextXAlignment = Enum.TextXAlignment.Right })
	local title = Style.words(card, "", 46, Style.black, Style.chalk, 36, 16, 330)
	Style.make("Frame", card, { Position = UDim2.fromOffset(36, 78), Size = UDim2.fromOffset(PAGE, 2), BackgroundColor3 = Style.line })
	local facts = {}
	for i, name in { "Distance", "Time", "Top speed", "Best combo" } do
		local at = 36 + (i - 1) * PAGE / 4
		Style.words(card, name, 15, Style.text, Style.chalk, at, 90, 110, { TextTransparency = 0.35 })
		facts[i] = Style.words(card, "", 24, Style.bold, Style.chalk, at, 106, 110)
	end
	local rows = {}
	for i, row in ROWS do
		local y = 143 + i * 26
		Style.make("Frame", card, { Position = UDim2.fromOffset(36, y - 4), Size = UDim2.fromOffset(PAGE, 1), BackgroundColor3 = Style.metal })
		Style.words(card, row[2], 19, Style.text, Style.chalk, 36, y, 260)
		rows[i] = { key = row[1], value = Style.words(card, "", 22, Style.marker, Style.accent, 36, y - 1, PAGE, { TextXAlignment = Enum.TextXAlignment.Right }) }
	end
	Style.make("Frame", card, { Position = UDim2.fromOffset(36, 348), Size = UDim2.fromOffset(PAGE, 2), BackgroundColor3 = Style.line })
	Style.words(card, "Total", 28, Style.black, Style.chalk, 36, 364, 160)
	local sum = Style.words(card, "", 46, Style.black, Style.chalk, 36, 350, PAGE, { TextXAlignment = Enum.TextXAlignment.Right })
	local record = Style.words(card, "", 18, Style.text, Style.chalk, 36, 410, PAGE, { TextXAlignment = Enum.TextXAlignment.Right })
	local balance = Style.words(card, "", 18, Style.text, Style.chalk, 36, 432, PAGE, { TextXAlignment = Enum.TextXAlignment.Right })
	-- Stamped once the money is in.
	local stamp = Style.make("Frame", card, { BackgroundTransparency = 1, Position = UDim2.fromOffset(38, 414), Size = UDim2.fromOffset(196, 62), Rotation = 0, Visible = false })
	Style.make("UIStroke", stamp, { Color = Style.accent, Thickness = 3, LineJoinMode = Enum.LineJoinMode.Miter })
	local press = Style.make("UIScale", stamp, {})
	local paid = Style.words(stamp, "", 38, Style.black, Style.accent, 0, 6, 196, { TextXAlignment = Enum.TextXAlignment.Center })

	local again = Style.make("TextButton", card, { Position = UDim2.fromOffset(36, 500), Size = UDim2.fromOffset(PAGE, 66) })
	local mark = Style.strip(again, Style.accent, 9, { Size = UDim2.fromScale(1, 1) })
	Style.words(again, "Drive again", 32, Style.black, Style.ink, 26, 11, 300, { ZIndex = 2 })
	Style.words(again, if isTouch then "" else "R", 22, Style.bold, Style.ink, 26, 19, PAGE - 52, { ZIndex = 2, TextXAlignment = Enum.TextXAlignment.Right })
	again.MouseEnter:Connect(function()
		Style.paint(mark, Style.chalk)
	end)
	again.MouseLeave:Connect(function()
		Style.paint(mark, Style.accent)
	end)
	again.Activated:Connect(onAgain)
	local garage = Style.make("TextButton", card, {
		Position = UDim2.fromOffset(36, 580), Size = UDim2.fromOffset(200, 34), Text = if isTouch then "Back to garage" else "Back to garage   G", TextSize = 19, TextColor3 = Style.chalk, TextXAlignment = LEFT, FontFace = Style.text,
	})
	garage.MouseEnter:Connect(function()
		garage.TextColor3 = Style.accent
	end)
	garage.MouseLeave:Connect(function()
		garage.TextColor3 = Style.chalk
	end)
	garage.Activated:Connect(onGarage)
	-- What the run has done to the car, and two ways out of it.
	local state = Style.words(card, "", 17, Style.bold, Style.tape, 36, 620, 220)
	local board_: any = nil
	local pay_ = Kit.button(card, "", 236, 576, 240, 36, "quiet", function()
		board_:mend(false)
	end, { Visible = false })
	local free_ = Kit.button(card, "", 236, 620, 240, 32, "quiet", function()
		board_:mend(true)
	end, { Visible = false })

	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	board_ = setmetatable({
		state = state, payFix = pay_, freeFix = free_, isMending = false,
		offer = nil :: any, onMend = nil :: any, -- from Main: what there is to repair, and doing it
		gui = gui, board = board, total = total, combo = combo, grow = grow, times = times, fuse = fuse,
		popups = popups, nextPopup = 1, shown = 0, lastCombo = 1,
		goal = goal, goalText = goalText, goalFill = goalFill, wants = nil :: any, goalIn = 0,
		card = card, title = title, number = number, facts = facts, rows = rows, sum = sum, record = record, stamp = stamp, press = press, cash = paid, balance = balance,
		report = 0, -- counts reports, so that an old one stops when a new one opens
		isMph = false,
	}, ScoreHud)
	return board_
end

local function offered(self: any): any
	local ask: () -> any = self.offer
	return if self.onMend then ask() else nil
end

-- What there is to repair, once the money is in. offer: words, cost, canPay, isPoor.
function ScoreHud.look(self: any)
	local offer = offered(self)
	self.state.Text = if offer then offer.words else ""
	self.payFix.press.Visible = offer ~= nil and offer.cost > 0
	self.freeFix.press.Visible = offer ~= nil and offer.isPoor
	if offer then
		local key = if UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled then "" else "   F"
		self.payFix.set(`Repair ${Style.count(offer.cost)}{if offer.canPay then key else ""}`, offer.canPay)
		self.freeFix.set(`Used tires, free{if offer.canPay then "" else key}`, true)
	end
end

-- isFree: nil for whichever can be had.
function ScoreHud.mend(self: any, isFree: boolean?)
	local offer = offered(self)
	if not self.card.Visible or not offer or self.isMending then
		return
	end
	local free = if isFree == nil then not offer.canPay and offer.isPoor else isFree
	if if free then not offer.isPoor else not offer.canPay or offer.cost <= 0 then
		Sounds.play("no", nil, 0.5)
		return
	end
	self.isMending = true
	local isDone = self.onMend(free)
	self.isMending = false
	Sounds.play(if isDone then "fit" else "no", nil, 0.7)
	self:look()
end

local COLORS: { [string]: Color3 } = {
	["Very close"] = Style.tape, ["Slingshot"] = Style.tape, ["Checkpoint"] = Style.tape, ["Lane split"] = Style.tape, ["Money truck"] = Style.tape, ["Runaway"] = Style.tape, ["Demolition"] = Style.tape, ["Close calls"] = Style.tape, ["Takedown"] = Style.tape, ["Got away"] = Style.tape, ["Combo lost"] = Color3.fromRGB(240, 92, 76),
}

-- A trick: written under the combo, pushes the older ones down and fades.
function ScoreHud.pop(self: any, kind: string, points: number)
	if kind == "Combo lost" then
		Sounds.play("lose", nil, 0.7)
	end
	for i = 1, POPUPS do
		local other = self.popups[i]
		if other.TextTransparency < 1 then
			Style.move(other, 0.2, { Position = other.Position + UDim2.fromOffset(0, 28) })
		end
	end
	local label = self.popups[self.nextPopup]
	self.nextPopup = self.nextPopup % POPUPS + 1
	label.Text = if points > 0 then `{kind}  +{Style.count(points)}` else kind
	label.TextColor3 = COLORS[kind] or (if string.find(kind, "^Lane split") then Style.tape else Style.chalk)
	label.Position = UDim2.fromOffset(16, 146)
	label.TextTransparency = 0
	local edge = label:FindFirstChildOfClass("UIStroke")
	edge.Transparency = 0.25
	Style.move(label, 0.22, { Position = UDim2.fromOffset(40, 146) })
	Style.move(label, 0.4, { TextTransparency = 1 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In, 1.2)
	Style.move(edge, 0.4, { Transparency = 1 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In, 1.2)
end

-- Every frame of a run.
function ScoreHud.update(self: any, score: any, dt: number)
	-- The number runs after the real one, so it always counts.
	self.shown += (score.total - self.shown) * (1 - math.exp(-14 * dt))
	if score.total - self.shown < 1 then
		self.shown = score.total
	end
	self.total.Text = Style.count(self.shown)
	self.goalIn -= dt
	if self.goalIn <= 0 then
		self.goalIn = 0.25
		-- wants: what for, its price, and what is in the pocket already.
		local wants = self.wants
		self.goal.Visible = wants ~= nil
		if wants then
			local left = wants.price - wants.cash - score.total / 10 * (wants.more or 1)
			self.goalText.Text = if left <= 0 then `{wants.name}: you can afford it` else `{wants.name}: ${Style.count(left)} to go`
			self.goalFill.Size = UDim2.fromScale(math.clamp(1 - left / wants.price, 0, 1), 1)
		end
	end
	local combo = score.combo
	if combo ~= self.lastCombo then
		if combo > self.lastCombo then
			Sounds.play("bank", nil, 0.55, 0.84 + math.min(combo, 8) * 0.07)
			self.grow.Scale = 1.3
			Style.move(self.grow, 0.25, { Scale = 1 })
		end
		self.times.Text = `x{string.format("%g", combo)}`
		self.combo.Visible = combo > 1
		self.lastCombo = combo
	end
	self.fuse.Size = UDim2.new(0.52 + 0.48 * score:fuse(), 0, 1, 0)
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
	self.combo.Visible = false
	for _, label in self.popups do
		label.TextTransparency = 1
		label:FindFirstChildOfClass("UIStroke").Transparency = 1
	end
	self.board.Visible = true
end

-- Shows the card of a run. pay: waits for the server's answer, or nil when there was none. Yields until all is counted.
function ScoreHud.show(self: any, score: any, title: string, pay: () -> any)
	self.report += 1
	local mine = self.report
	local function isOld(): boolean
		return self.report ~= mine
	end
	self.board.Visible = false
	self.title.Text = title
	local speed = score.top * 3.6 * (if self.isMph then 0.621371 else 1)
	self.facts[1].Text = string.format("%.1f km", score.metres / 1000)
	self.facts[2].Text = Style.time(score.seconds)
	self.facts[3].Text = string.format("%d %s", speed, if self.isMph then "mph" else "km/h")
	self.facts[4].Text = string.format("x%g", score.best)
	self.number.Text, self.sum.Text, self.cash.Text, self.balance.Text, self.record.Text = "Job card", "0", "", "", ""
	self.stamp.Visible = false
	for _, row in self.rows do
		row.value.Text = ""
	end
	self.state.Text, self.payFix.press.Visible, self.freeFix.press.Visible = "", false, false
	self.card.Visible = true
	Motion.land(self.card)

	local answer: any, isBack = nil, false
	task.spawn(function()
		answer = pay()
		isBack = true
	end)
	task.wait(0.4)
	-- Filled in line by line, as by hand.
	for _, row in self.rows do
		if isOld() then
			return
		end
		row.value.Text = Style.count(score.parts[row.key])
		Sounds.play("tick", nil, 0.7, 0.95 + math.random() * 0.1)
		task.wait(0.11)
	end
	local start = os.clock()
	while not isOld() do
		local t = math.min((os.clock() - start) / 0.7, 1)
		self.sum.Text = Style.count(score.total * (1 - (1 - t) ^ 3))
		if t >= 1 then
			break
		end
		task.wait()
	end
	local waited = os.clock()
	while not isBack and os.clock() - waited < 8 and not isOld() do
		task.wait()
	end
	if isOld() then
		return
	end
	self:look()
	if not answer then
		self.record.Text = "Could not be paid out"
		return
	end
	self.number.Text = string.format("Job card %04d", answer.runs or 1)
	self.record.Text = if answer.isBest then "Best run yet" elseif answer.kind == "Clock" then string.format("Furthest %.1f km", answer.clock / 1000) elseif answer.kind == "Chase" then `Longest chase {Style.time(answer.chase)}` elseif answer.kind == "Drift" then `Best drift run {Style.count(answer.loop)}` elseif answer.kind == "Gymkhana" then (if answer.yard > 0 then string.format("Best time %d:%04.1f", answer.yard // 60, answer.yard % 60) else "No time yet") elseif answer.kind == "Highway" then `Best on the highway {Style.count(answer.highway)}` else `Best run {Style.count(answer.best)}`
	self.balance.Text = `You have ${Style.count(answer.cash)}` .. (if (answer.more or 1) > 1 then string.format("   paid x%g", answer.more) else "") .. (if (answer.prizes or 0) > 0 then `   ${Style.count(answer.prizes)} from racing` else "")
	self.cash.Text = `+${Style.count(answer.earned)}`
	self.press.Scale = 1.7
	task.delay(0.1, function()
		Sounds.play("stamp")
	end)
	if answer.isBest then
		task.delay(0.35, function()
		Sounds.play("buy")
		Burst.play(0.5, 0.3, 50)
	end)
	end
	self.stamp.Visible = true
	Style.move(self.press, 0.14, { Scale = 1 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
end

return ScoreHud

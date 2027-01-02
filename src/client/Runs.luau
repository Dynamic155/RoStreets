--!strict
-- One run after another: it begins when the car sets off, and ends with a wreck or a reset.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Passes = require(Shared.Scoring.Passes)
local Score = require(Shared.Scoring.Score)
local Modes = require(Shared.Scoring.Modes)
local ChanceCard = require("./ChanceCard")
local ScoreHud = require("./ScoreHud")
local Style = require("./Style")
local Swipe = require("./Swipe")

local Runs = {}
Runs.__index = Runs

local SET_OFF = 12 / 3.6 -- m/s
local LINGER = 1.7 -- s to look at the wreck
local ENDS = 1.1 -- s from the end of the time to the report
local WORTH = 200 -- points; a shorter run is not worth a word
local WORTH_SAVING = 1500 -- points; below that nobody is asked whether to carry on
local CLOCK_COSTS = 2.5 -- s a wreck costs against the clock
local SQUEEZE, SPLITTING = 1.1, 60 / 3.6 -- s between the car on the left and the one on the right, and m/s, for going between them
local PATIENCE = 20 -- s for a second chance that was paid for to arrive

-- parts: hud, camera, restart (puts a fresh car on the road; true: for another run, not the one going on).
function Runs.new(parts: any)
	local self: any = setmetatable({
		hud = parts.hud,
		camera = parts.camera,
		restart = parts.restart,
		-- Out with others there is another way home. Returns whether it was taken.
		onLeave = parts.onLeave or function(): boolean
			return false
		end,
		garage = parts.garage or function() end, -- goes into the garage; called behind the swipe
		onPaid = parts.onPaid or function() end, -- with the new balance
		onNear = parts.onNear or function() end,
		onSplit = parts.onSplit or function(_: number) end, -- how many in a row
		squeezed = 0, squeezedAt = 0, -- which side the last close one was on: -1, 1, or 0 for none
		-- Second chances: left() how many there are, price() in Robux or nil, buy() and use(), which yield and say whether it worked.
		chance = parts.chance,
		-- In a race a wreck only costs time: how many seconds, or nil outside of one.
		penalty = parts.penalty or function(): number?
			return nil
		end,
		-- Whether the wreck must not end in a report: there is more to see in this room.
		staysOut = parts.staysOut or function(): boolean
			return false
		end,
		-- Asks first when the car is in no state to drive, and calls go once the driver is sure.
		holds = parts.holds or function(_go: () -> ()): boolean
			return false
		end,
		replay = parts.replay or function() end, -- shows the crash once more; yields
		kind = Modes.ENDLESS,
		escapes = 0, -- from the police
		mark = 0, -- points of a drift run, or the time of gymkhana
		beaten = {} :: { string }, -- the racers, by their names in Shared/Scoring/Racers
		isEnded = false, -- by the clock or the police
		isOffering = false,
		isBuying = false,
		isRevived = false, -- once a run
		isWreck = false, -- how it ended
		isTest = false, -- helped along by an admin's switch
		rained = 0, -- s of this run in the rain
		isRaining = parts.isRaining or function(): boolean
			return false
		end,
		helped = parts.helped or function(): boolean
			return false
		end,
		begin = ReplicatedStorage:WaitForChild("BeginRun") :: RemoteEvent,
		finish = ReplicatedStorage:WaitForChild("FinishRun") :: RemoteFunction,
		state = "Waiting", -- then Driving, then Over
		score = Score.new(),
		passes = Passes.new(),
		isReported = false, -- the report is on the screen, and the run paid
		pay = 1,
		againstIn = 0,
		isAgainst = false,
	}, Runs)
	self.board = ScoreHud.new(function()
		self:again()
	end, function()
		self:leave()
	end)
	self.board:reset()
	self.card = ChanceCard.new(function()
		self:carryOn()
	end, function()
		self:decline()
	end)
	return self
end

-- Sends the run to the server and returns what it paid. Yields.
local function settle(self: any, score: any): any
	local ok, answer = pcall(function()
		return self.finish:InvokeServer({
			total = score.total, metres = score.metres, combo = score.best, drift = score.longest, seconds = score.seconds, top = score.top, misses = score.misses, slings = score.slings,
			sideways = score.sideways, against = score.against, rain = self.rained, kind = self.kind, escapes = self.escapes, isWreck = self.isWreck, isTest = self.isTest, beaten = self.beaten, mark = self.mark,
		})
	end)
	if not ok then
		warn(`Slipstream Streets: the run could not be sent. {answer}`)
		return nil
	end
	if answer then
		self.onPaid(answer.cash)
	end
	return answer
end

local function report(self: any, score: any, title: string?)
	self.isReported = true
	self.board:show(score, title or "Wrecked", function()
		return settle(self, score)
	end)
end

-- Every frame. body: the car as traffic sees it. traffic: nil on the test track.
function Runs.update(self: any, dt: number, body: any, vehicle: any, traffic: any, pay: number)
	if self.state == "Over" or Swipe.isBusy then
		return
	end
	local speed = math.sqrt(body.vx * body.vx + body.vz * body.vz)
	if self.state == "Waiting" then
		if speed < SET_OFF then
			return
		end
		self.state = "Driving"
		self.begin:FireServer()
	end
	self.pay = pay
	self.rained += if self.isRaining() then dt else 0
	self.isTest = self.isTest or self.helped()
	local score = self.score
	local wheels = 0
	for _, wheel in vehicle.wheels do
		wheels += if wheel.isGrounded then 1 else 0
	end
	self.againstIn -= dt
	if traffic and self.againstIn <= 0 then
		self.againstIn = 0.15
		self.isAgainst = pay > 0.3 and traffic:isAgainst(body)
	end
	score:step(dt, {
		speed = speed, slide = vehicle.slideAngle, isGrounded = wheels >= 2, isOncoming = self.isAgainst, x = body.x, z = body.z, pay = pay, draft = vehicle.wake,
	})
	if traffic then
		self.passes:step(dt, body, traffic.cars, function(gap: number, passing: number, car: any)
			score:near(gap, passing, pay)
			-- One on the left and one on the right, right after each other: that was between the lanes.
			local aside = (car.x - body.x) * math.cos(body.h) - (car.z - body.z) * math.sin(body.h)
			local side = if aside > 0 then 1 else -1
			if self.squeezed == -side and score.seconds - self.squeezedAt < SQUEEZE and speed > SPLITTING then
				self.squeezed = 0
				self.onSplit(score:split(pay))
			else
				self.squeezed, self.squeezedAt = side, score.seconds
			end
			self.onNear(gap, car)
		end)
	end
	self.board:update(score, dt)
end

-- Something beside the road gave way. Returns the points for it.
function Runs.smash(self: any, worth: number): number
	return if self.state == "Driving" and self.kind ~= Modes.STORY then self.score:smash(worth, self.pay) else 0
end

-- Pulled out of a slipstream.
function Runs.sling(self: any, charge: number)
	if self.state == "Driving" then
		self.score:sling(charge, self.pay)
	end
end

-- The car touched something.
function Runs.bump(self: any)
	if self.state == "Driving" then
		self.score:bump()
		self.passes:clear()
	end
end

-- The car is done for.
function Runs.wreck(self: any)
	if self.state ~= "Driving" then
		return
	end
	self.state = "Over"
	local score = self.score
	local penalty = self.penalty() or (if self.kind == Modes.CLOCK or self.kind == Modes.STORY or Modes.isCourse(self.kind) then CLOCK_COSTS else nil)
	if penalty then
		task.delay(penalty, function()
			if self.score == score and self.state == "Over" and not self.isEnded and not Swipe.isBusy then
				self.restart()
				score:bump()
				self.passes:clear()
				self.state = "Driving"
			end
		end)
		return
	end
	self.isWreck = true
	score:finish()
	self.camera:show(true)
	self.hud:hide(true)
	self.board.board.Visible = false
	if self.staysOut() then
		return
	end
	task.delay(LINGER, function()
		if self.score == score and not Swipe.isBusy then
			self.replay()
		end
		if self.score == score and not Swipe.isBusy then
			local chance = self.chance
			local left, price = if chance then chance.left() else 0, if chance then chance.price() else nil
			if (self.kind == Modes.ENDLESS or self.kind == Modes.HIGHWAY) and not self.isRevived and score.total >= WORTH_SAVING and (left > 0 or price) then
				self.isOffering = true
				self.card:show(score.total, if left > 0 then `Carry on   {left} left` else `Carry on   R$ {price}`)
			else
				report(self, score)
			end
		end
	end)
end

-- Ends without a wreck: the time is up, or the police have them.
function Runs.over(self: any, title: string)
	if self.state == "Waiting" or self.isEnded or self.isWreck then
		return
	end
	self.state, self.isEnded = "Over", true
	local score = self.score
	score:finish()
	self.camera:show(true)
	self.hud:hide(true)
	self.board.board.Visible = false
	task.delay(ENDS, function()
		if self.score == score and not Swipe.isBusy then
			report(self, score, title)
		end
	end)
end

-- Out of it while the others go on. Main decides what comes next; the run is paid by close.
function Runs.halt(self: any)
	if self.state == "Driving" then
		self.state, self.isEnded = "Over", true
		self.score:finish()
		self.camera:show(true)
		self.hud:hide(true)
		self.board.board.Visible = false
	end
end

-- No, thank you: on to the job card.
function Runs.decline(self: any)
	if self.isOffering and not self.isBuying then
		self.isOffering = false
		self.card:hide()
		report(self, self.score)
	end
end

-- The same run goes on with a fresh car. Yields.
function Runs.carryOn(self: any, isSure: boolean?)
	if not self.isOffering or self.isBuying then
		return
	end
	if not isSure and self.holds(function()
		task.spawn(self.carryOn, self, true)
	end) then
		return
	end
	local chance, score = self.chance, self.score
	self.isBuying = true
	self.card:say("One moment")
	if chance.left() < 1 and chance.buy() then
		-- The server hands it over once Roblox has told it.
		local start = os.clock()
		while chance.left() < 1 and os.clock() - start < PATIENCE do
			task.wait(0.1)
		end
	end
	local isFine = chance.left() > 0 and chance.use()
	self.isBuying = false
	if self.score ~= score or not self.isOffering then
		return
	end
	if not isFine or Swipe.isBusy then
		local left, price = chance.left(), chance.price()
		self.card:say(if left > 0 then `Carry on   {left} left` elseif price then `Carry on   R$ {price}` else "Not this time")
		return
	end
	self.isOffering, self.isRevived, self.isWreck = false, true, false
	Swipe.run(function()
		self.card:hide()
		self.restart()
		score:bump()
		table.clear(score.events)
		self.passes:clear()
		self.camera:show(false)
		self.hud:hide(false)
		self.board.board.Visible = true
	end)
	self.state = "Driving"
end

-- Ends whatever is going on, pays for it and does what comes next behind the swipe.
local function wrapUp(self: any, next_: () -> (), back: boolean?)
	if Swipe.isBusy or self.isBuying then
		return
	end
	self.isOffering = false
	local old = self.score
	-- A run cut short still pays. The report has already done it for the others.
	local isOwed = self.state ~= "Waiting" and not self.isReported
	local answer: any, isBack = nil, false
	if isOwed then
		self.state = "Over"
		old:finish()
		task.spawn(function()
			answer = settle(self, old)
			isBack = true
		end)
	end
	Swipe.run(function()
		self.restart(true)
		self.score = Score.new()
		self.passes:clear()
		self.isReported, self.isAgainst, self.isRevived = false, false, false
		self.isWreck, self.isTest, self.rained, self.isEnded, self.escapes = false, false, 0, false, 0
		self.beaten, self.mark = {}, 0
		self.card:hide()
		self.camera:show(false)
		self.hud:hide(false)
		self.board:reset()
		next_()
	end, back)
	self.state = "Waiting"
	if isOwed and old.total >= WORTH then
		local start = os.clock()
		while not isBack and os.clock() - start < 4 do
			task.wait()
		end
		if answer then
			self.hud:say(`Last run   {Style.count(old.total)} points   +${Style.count(answer.earned)}`, 3)
		end
	end
end

-- Starts afresh. In a race that puts the car back on the road, for the same price as a wreck.
function Runs.again(self: any, isSure: boolean?)
	if self.penalty() then
		if self.state == "Driving" then
			self:wreck()
		end
		return
	end
	-- After a wreck, or whenever a run is over.
	if not isSure and self.state == "Over" and not Swipe.isBusy and self.holds(function()
		self:again(true)
	end) then
		return
	end
	wrapUp(self, function() end)
end

-- Calls it a day.
function Runs.leave(self: any)
	if self.onLeave() then
		return
	end
	wrapUp(self, self.garage, true)
end

-- Pays for the run that is going on and clears the board, where nobody can see it. Yields.
function Runs.close(self: any)
	local old = self.score
	local isOwed = self.state ~= "Waiting" and not self.isReported
	self.state, self.isOffering = "Over", false
	self.card:hide()
	if isOwed then
		old:finish()
		settle(self, old)
	end
	self.score = Score.new()
	self.passes:clear()
	self.isReported, self.isAgainst, self.isRevived, self.isWreck, self.isTest = false, false, false, false, false
	self.rained, self.isEnded, self.escapes = 0, false, 0
	self.beaten, self.mark = {}, 0
	self.camera:show(false)
	self.board:reset()
	self.state = "Waiting"
end

-- Whether the driver may drive.
function Runs.isLocked(self: any): boolean
	return self.state == "Over" or Swipe.isBusy
end

return Runs

--!strict
-- One run after another: it begins when the car sets off, and ends with a wreck or a reset.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Passes = require(Shared.Scoring.Passes)
local Score = require(Shared.Scoring.Score)
local ScoreHud = require("./ScoreHud")
local Style = require("./Style")
local Swipe = require("./Swipe")

local Runs = {}
Runs.__index = Runs

local SET_OFF = 12 / 3.6 -- m/s
local LINGER = 1.7 -- s to look at the wreck
local WORTH = 200 -- points; a shorter run is not worth a word

-- parts: hud, camera, restart (puts a fresh car on the road).
function Runs.new(parts: any)
	local self: any = setmetatable({
		hud = parts.hud,
		camera = parts.camera,
		restart = parts.restart,
		garage = parts.garage or function() end, -- goes into the garage; called behind the swipe
		onPaid = parts.onPaid or function() end, -- with the new balance
		onNear = parts.onNear or function() end,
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
	return self
end

-- Sends the run to the server and returns what it paid. Yields.
local function settle(self: any, score: any): any
	local ok, answer = pcall(function()
		return self.finish:InvokeServer({ total = score.total, metres = score.metres, combo = score.best, drift = score.longest })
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
			self.onNear(gap, car)
		end)
	end
	self.board:update(score, dt)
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
	score:finish()
	self.camera:show(true)
	self.hud:hide(true)
	self.board.board.Visible = false
	task.delay(LINGER, function()
		if self.score == score and not Swipe.isBusy then
			self.isReported = true
			self.board:show(score, "Wrecked", function()
				return settle(self, score)
			end)
		end
	end)
end

-- Ends whatever is going on, pays for it and does what comes next behind the swipe.
local function wrapUp(self: any, next_: () -> (), back: boolean?)
	if Swipe.isBusy then
		return
	end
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
		self.restart()
		self.score = Score.new()
		self.passes:clear()
		self.isReported, self.isAgainst = false, false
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

-- Starts afresh.
function Runs.again(self: any)
	wrapUp(self, function() end)
end

-- Calls it a day.
function Runs.leave(self: any)
	wrapUp(self, self.garage, true)
end

-- Whether the driver may drive.
function Runs.isLocked(self: any): boolean
	return self.state == "Over" or Swipe.isBusy
end

return Runs

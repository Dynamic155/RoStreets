--!strict
-- Runs with a twist, alone: against the clock from gate to gate, away from the police, or on a course for points or time.
-- The rules are in Shared/Scoring/Modes, Drift and Gymkhana and in Shared/Traffic/Chase; this gives them the road, the screen and the sound.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Rules = require(Shared.Scoring.Modes)
local Chase = require(Shared.Traffic.Chase)
local Courses = require(Shared.Road.Courses)
local Drift = require(Shared.Scoring.Drift)
local Gymkhana = require(Shared.Scoring.Gymkhana)
local CourseHud = require("./CourseHud")
local ModeHud = require("./ModeHud")
local Sounds = require("./Sounds")
local Style = require("./Style")

local Modes = {}
Modes.__index = Modes

local M = 0.28
local isPhone = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
local NEAR, VERY_NEAR, SLING = 1, 2, 2 -- s that tricks give on the clock
local HEARD = 220 -- m

-- parts: hud, runs.
function Modes.new(parts: any)
	return setmetatable({
		hud = parts.hud,
		runs = parts.runs,
		board = ModeHud.new(),
		kind = Rules.ENDLESS,
		onGate = function(_place: CFrame, _half: number) end, -- driven through
		score = nil :: any, -- of the run that this belongs to
		clock = nil :: Rules.Clock?,
		chase = nil :: any,
		course = nil :: any, -- the rules of the course that is being driven
		courseBoard = nil :: any,
		onCheer = function() end,
		view = nil :: any,
		gate = nil :: any,
		siren = nil :: any,
		wail = 0,
	}, Modes)
end

function Modes.set(self: any, kind: string)
	self:quit()
	self.kind = kind
	self.runs.kind = kind
end

-- Off the road, or the end of a run.
function Modes.quit(self: any)
	if self.chase then
		self.chase:clear()
		self.chase = nil
	end
	self.clock, self.score, self.course = nil, nil, nil
	if self.courseBoard then
		self.courseBoard:hide()
	end
	if self.gate then
		self.gate.folder.Parent = nil
		self.gate.at = -1
	end
	if self.siren then
		self.siren:set(0)
	end
	self.board:hide()
end

-- What the police add to the pay.
function Modes.pay(self: any): number
	return if self.chase and self.chase.heat > 0 then 1.2 + 0.1 * self.chase.heat else 1
end

function Modes.near(self: any, gap: number)
	if self.clock and self.runs.state == "Driving" then
		local more = if gap < 0.45 then VERY_NEAR else NEAR
		self.clock:add(more)
		self.board:more(more)
	end
end
function Modes.sling(self: any, charge: number)
	if self.clock and charge > 0.5 then
		self.clock:add(SLING)
		self.board:more(SLING)
	end
end

-- Two posts and a strip across the road, where the next gate is.
local function gateOf(self: any): any
	if self.gate then
		return self.gate
	end
	local folder = Instance.new("Folder")
	folder.Name = "Gate"
	local function part(name: string, size: Vector3, color: Color3, material: Enum.Material): Part
		local p = Instance.new("Part")
		p.Name, p.Size, p.Color, p.Material = name, size, color, material
		p.Anchored = true
		p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = false, false, false, false
		p.Parent = folder
		return p
	end
	self.gate = {
		folder = folder, at = -1,
		left = part("Post", Vector3.new(0.8, 24, 0.8), Style.ink, Enum.Material.SmoothPlastic), right = part("Post", Vector3.new(0.8, 24, 0.8), Style.ink, Enum.Material.SmoothPlastic),
		strip = part("Strip", Vector3.new(1, 3.4, 0.5), Style.tape, Enum.Material.Neon), line = part("Line", Vector3.new(1, 0.08, 2.2), Style.tape, Enum.Material.Neon),
	}
	return self.gate
end

local function stand(self: any, world: any, at: number)
	local gate = gateOf(self)
	local place, wide = world:along(at)
	if not place then
		gate.folder.Parent = nil
		return
	end
	local half = wide / 2 / M
	gate.left.CFrame, gate.right.CFrame = place * CFrame.new(-half, 12, 0), place * CFrame.new(half, 12, 0)
	gate.strip.Size, gate.line.Size = Vector3.new(half * 2, 3.4, 0.5), Vector3.new(half * 2, 0.08, 2.2)
	gate.strip.CFrame, gate.line.CFrame = place * CFrame.new(0, 22.3, 0), place * CFrame.new(0, 0.1, 0)
	gate.folder.Parent = workspace
end

Modes.stand = stand

-- The gate that has just been driven through goes off.
function Modes.boom(self: any)
	local gate = self.gate
	if gate and gate.folder.Parent then
		self.onGate(gate.line.CFrame, gate.line.Size.X / 2)
	end
end

local function beat(self: any, dt: number, world: any, progress: number)
	local clock = self.clock :: Rules.Clock
	local before = clock.left
	local given, points = clock:step(dt, progress)
	if given and points then
		self.board:more(given)
		self.runs.score:bonus("Checkpoint", points)
		self:boom()
		Sounds.play("buy", nil, 0.7)
	elseif clock.left < 10 and math.ceil(clock.left) < math.ceil(before) then
		Sounds.play("tick", nil, 1, if clock.left < 4 then 1.25 else 1)
	end
	if clock.isOver then
		self.runs:over("Out of time")
		Sounds.play("no")
		self:quit()
		return
	end
	local goal = clock:nextGate()
	stand(self, world, goal)
	self.board:time(clock.left, clock.gates + 1, math.max(goal - clock.far, 0), 1 - (goal - clock.far) / Rules.EVERY, self.runs.board.isMph)
end

-- ---------------------------------------------------------------- On a course

local MEDAL = { [0] = "No medal", "Bronze", "Silver", "Gold" }

-- Done with it. mark: what goes into the records.
local function finish(self: any, medal: number, points: number, mark: number, text: string)
	local runs = self.runs
	runs.mark = mark
	if points > 0 then
		runs.score:bonus(if medal > 0 then MEDAL[medal] else "Finished", points)
	end
	runs:over(if medal > 0 then `{MEDAL[medal]}   {text}` else text)
	if medal > 0 then
		Sounds.play("buy")
		self.onCheer()
	else
		Sounds.play("bank")
	end
	self.courseBoard:hide()
end

-- How far the car points away from where it goes, degrees.
local function slideOf(me: any, speed: number): number
	if speed < 2 then
		return 0
	end
	return math.abs(math.deg((math.atan2(me.vx, me.vz) - me.h + math.pi) % (2 * math.pi) - math.pi))
end

local function slither(self: any, dt: number, world: any, me: any)
	local plan, board = world.plan, self.courseBoard
	self.course = self.course or Drift.new(plan.length, plan.half, plan.corners)
	local drift = self.course
	local speed = math.sqrt(me.vx * me.vx + me.vz * me.vz)
	local s, d = Courses.project(plan, me.x, me.z)
	if self.runs.state == "Driving" then
		drift:step(dt, { s = s, d = d, slide = slideOf(me, speed), speed = speed, isOn = math.abs(d) < plan.half + Courses.KERB + 0.6 })
	end
	for _, news in drift.news do
		if news.kind == "Banked" and news.points >= 100 then
			board:shout(`+{Style.count(news.points)}`)
			Sounds.play("tick", nil, 0.9, 1.1)
		elseif news.kind == "Lost" then
			board:shout("Multiplier lost", Style.red)
			Sounds.play("no", nil, 0.6)
		elseif news.kind == "Clip" then
			board:shout(`Clip   +{Style.count(news.points)}`)
			Sounds.play("tick", nil, 0.8, 1.35)
		elseif news.kind == "Lap" and not drift.isOver then
			board:shout(`Lap   {Style.count(news.points)}`)
			Sounds.play("bank", nil, 0.8)
		end
	end
	table.clear(drift.news)
	if drift.isOver then
		local points = math.floor(drift.total)
		local medal = Drift.medal(points)
		finish(self, medal, if medal > 0 then Drift.PAYS[medal] else 0, points, `{Style.count(points)} points`)
		return
	end
	local goal: number? = nil
	for i = #Drift.MEDALS, 1, -1 do
		goal = if drift.total < Drift.MEDALS[i] then Drift.MEDALS[i] else goal
	end
	board:drift(drift, Drift.LAPS, goal)
end

local function perform(self: any, dt: number, world: any, me: any)
	local board = self.courseBoard
	if not self.course then
		self.course = Gymkhana.new(world.plan.tasks)
		world:tidy()
	end
	local run = self.course
	local speed = math.sqrt(me.vx * me.vx + me.vz * me.vz)
	local isDriving = self.runs.state == "Driving"
	if isDriving then
		run:step(dt, { x = me.x, z = me.z, slide = slideOf(me, speed), speed = speed })
	end
	for _, news in run.news do
		if news.kind == "Done" and not run.isOver then
			board:shout(({ "Nice", "Good", "Clean", "Next" })[run.at % 4 + 1])
			Sounds.play("bank", nil, 0.8, 0.95 + run.at * 0.02)
			-- From here it goes on after a wreck.
			local last = run.tasks[run.at - 1]
			if last.kind == "Gate" or last.kind == "Slide" then
				world.safe = { x = last.x, z = last.z, h = last.h }
			end
		elseif news.kind == "Cone" then
			board:shout(`Cone   {news.text}`, Style.red)
		end
	end
	table.clear(run.news)
	if run.isOver then
		world:mark(dt, nil, 0)
		if run.isLate then
			self.runs:over("Lights out")
			Sounds.play("no")
			board:hide()
		else
			local seconds = math.floor(run:time() * 10 + 0.5) / 10
			local medal = Gymkhana.medal(seconds)
			finish(self, medal, if medal > 0 then Gymkhana.PAYS[medal] else Gymkhana.FINISH, seconds, string.format("%d:%04.1f", seconds // 60, seconds % 60))
		end
		return
	end
	board:gymkhana(run, not isDriving)
	local task_ = run:task()
	world:mark(dt, task_, if task_.kind == "Gate" then 0 else run:share())
	local away = math.sqrt((task_.x - me.x) ^ 2 + (task_.z - me.z) ^ 2)
	board:point(dt, Vector3.new(task_.x / M, 0, -task_.z / M), away, self.runs.board.isMph)
end

-- The car touched something that does not give way.
function Modes.bump(self: any)
	if self.kind == Rules.DRIFT and self.course then
		self.course:lose()
	end
end

-- And something that does.
function Modes.smashed(self: any, name: string)
	if self.kind == Rules.GYMKHANA and self.course and self.runs.state == "Driving" then
		self.course:smash(name)
	end
end

local SAID: { [string]: string } = {
	Police = "You have company", Star = "They are sending more",
}

local function flee(self: any, dt: number, world: any, view: any, me: any)
	local chase = self.chase
	if not chase then
		chase = Chase.new(view.traffic, function(x: number, z: number): (number, boolean)
			local height, _, rolling = world:ground(x - world.originX, z - world.originZ)
			return height, rolling > 0.005
		end, if isPhone then 2 else 4)
		self.chase = chase
	end
	chase:step(dt, me)
	for _, unit in chase.units do
		if unit.car.state == "Chase" and unit.car.v > 3 then
			view:ram(unit.car, math.min(dt, 0.1) + 1 / 60)
		end
	end
	local runs = self.runs
	for _, event in chase.events do
		if event.points > 0 then
			runs.score:bonus(event.kind, event.points)
			runs.escapes += if event.kind == "Got away" then 1 else 0
			Sounds.play("buy", nil, 0.7)
		elseif event.kind == "Busted" then
			runs:over("Busted")
			Sounds.play("no")
			break
		end
		if SAID[event.kind] then
			self.hud:say(SAID[event.kind], 2.5)
		end
	end
	table.clear(chase.events)
	self.board:chase(dt, chase.heat, chase.lost, chase.caught)
	-- One siren, of whoever is nearest, going up and down.
	self.siren = self.siren or Sounds.loop("siren", "World")
	self.wail += dt
	local slow = 0.5 - 0.5 * math.cos(self.wail * (if self.wail % 14 > 9 then 9 else 1.7))
	local near = if chase.heat > 0 then math.clamp(1 - chase.nearest / HEARD, 0, 1) else 0
	self.siren:set(near * near * 0.5, 0.78 + 0.62 * slow)
end

-- Every frame on the road alone. progress: how far along the road the car is.
function Modes.update(self: any, dt: number, world: any, view: any, me: any, progress: number)
	if self.kind == Rules.ENDLESS or self.kind == Rules.HIGHWAY or self.kind == Rules.STORY then
		return
	end
	local runs = self.runs
	if self.score ~= runs.score or self.view ~= view then
		-- Another run.
		self:quit()
		self.score, self.view = runs.score, view
	end
	if runs.isEnded or runs.isWreck then
		if self.siren then
			self.siren:set(0)
		end
		self.board:hide()
		if self.courseBoard then
			self.courseBoard:hide()
		end
		if self.chase then
			self.chase.isCaught = true
			self.chase:step(dt, me)
		end
		return
	elseif Rules.isCourse(self.kind) then
		if not world.plan then
			return -- still on the road
		end
		self.courseBoard = self.courseBoard or CourseHud.new()
		if runs.state == "Over" then
			self:bump() -- a wreck; it goes on in a moment
		elseif self.kind == Rules.DRIFT then
			slither(self, dt, world, me)
		else
			perform(self, dt, world, me)
		end
	elseif self.kind == Rules.CLOCK then
		if runs.state == "Waiting" then
			self.board:time(Rules.clock(0).left, 1, Rules.EVERY, 0, runs.board.isMph)
			return
		end
		self.clock = self.clock or Rules.clock(progress)
		beat(self, dt, world, progress)
	elseif view and view.isReady then
		if runs.state == "Driving" then
			flee(self, dt, world, view, me)
		else
			self.board:chase(dt, 0, 0, 0)
		end
	end
end

return Modes

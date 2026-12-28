--!strict
-- A job of Night Shift on the road: tells the rules in Shared/Story/Shift what the car does, shows what the passenger
-- thinks of it, drives Slash's car, and puts the gate where it ends.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Jobs = require(Shared.Story.Jobs)
local Rival = require(Shared.Story.Rival)
local Shift = require(Shared.Story.Shift)
local NightHud = require("./NightHud")
local Remote = require("./Remote")
local Sounds = require("./Sounds")
local StoryLine = require("./StoryLine")
local Style = require("./Style")

local Night = {}
Night.__index = Night

local Key = Enum.KeyCode
local LINE = 4 -- m, how far apart two in a race are when neither is ahead
-- What Slash drives: the coupe, with everything on it that looks fast.
local SLASH = {
	serial = 90, name = "Slash",
	look = { car = "coupe", plate = "SLASH", isVip = false, parts = {}, paint = { wrap = "wrap.Slash" } },
}

-- parts: hud, runs, modes, stock, onCash, again(id), phone(), garage().
function Night.new(parts: any)
	local self: any = setmetatable({
		hud = parts.hud, runs = parts.runs, modes = parts.modes, stock = parts.stock, onCash = parts.onCash or function() end, parts = parts,
		job = nil :: any, metres = 0, shift = nil :: any, rival = nil :: any, friend = nil :: any, folder = nil :: any, clock = 0, isLeft = true,
		vx = 0, vz = 0, along = 0, side = 0, wasAhead = nil :: boolean?, isShown = false, isTaken = false,
		fx = nil :: any, felt = 0, heartIn = 0,
	}, Night)
	self.screen = NightHud.new({
		again = function()
			self:again()
		end,
		phone = parts.phone,
		garage = parts.garage,
	})
	return self
end

-- Another job, on a road that has just been laid. metres: from the beginning of that road.
function Night.take(self: any, id: string, metres: number, isLeft: boolean)
	self:quit()
	self.job, self.metres, self.isLeft = Jobs.find(id), metres, isLeft
	self.shift, self.isTaken, self.wasAhead = nil, false, nil
	task.spawn(function()
		local job = self.job
		local isFine = StoryLine.ask("take", id) == true
		if self.job == job then
			self.isTaken = isFine
		end
	end)
end

function Night.quit(self: any)
	self.job, self.shift, self.rival = nil, nil, nil
	self.isShown = false
	if self.friend then
		self.friend:destroy()
		self.friend = nil
	end
	self.screen:hide()
end

function Night.again(self: any)
	local job = self.job
	if job then
		self.parts.again(job.id)
	end
end

-- Whether the card with the stars is up.
function Night.isDone(self: any): boolean
	return self.isShown
end

-- For the card. Returns whether the key was meant for it.
function Night.key(self: any, key: Enum.KeyCode): boolean
	if not self.isShown then
		return false
	end
	if key == Key.R or key == Key.ButtonSelect or key == Key.ButtonX then
		self:again()
	elseif key == Key.Return or key == Key.Space or key == Key.ButtonA then
		if self.screen.isLost == true then
			self:again()
		else
			self.parts.phone()
		end
	elseif key == Key.G or key == Key.M or key == Key.B or key == Key.ButtonB then
		self.parts.garage()
	end
	return true
end

-- What happens to the car, from Main.
function Night.knock(self: any, strength: number)
	if self.shift and self.runs.state == "Driving" then
		self.shift:knock(strength)
	end
end
function Night.near(self: any)
	if self.shift and self.runs.state == "Driving" then
		self.shift:near()
	end
end
function Night.wreck(self: any)
	if self.shift then
		self.shift:wreck()
	end
end

-- Lines up: once the road is there and the car stands on it.
local function begin(self: any, world: any, progress: number)
	local job = self.job
	self.shift = Shift.new(job, progress, self.metres - progress)
	self.vx, self.vz, self.along, self.side = 0, 0, 0, 0
	self.felt, self.heartIn = self.shift.mood, 0
	self.screen:meet(job.who, job.kind == "Race")
	self.screen:say(job.begin, if job.kind == "Race" then "wow" else "happy")
	if job.kind == "Race" then
		local rival = Rival.new(world.root.piece, self.isLeft, (job.pace or 100) / 3.6, progress)
		-- In the lane beside.
		rival:line(2)
		self.rival = rival
		if not self.folder then
			local folder = Instance.new("Folder")
			folder.Name = "Rival"
			folder.Parent = workspace
			self.folder = folder
		end
		self.friend = Remote.new(SLASH, self.folder, self.isLeft)
	end
end

-- Tells the car of the rival where to be, as if it came over the line.
local function show(self: any, dt: number, world: any, me: any)
	local rival, friend = self.rival, self.friend
	self.clock += dt
	local half = -rival.h / 2
	local gear = math.clamp(math.floor(rival.v / 11) + 1, 1, 5)
	local springs = { 0.3, 0.3, 0.3, 0.3 }
	if friend.vehicle then
		for i, wheel in friend.vehicle.wheels do
			springs[i] = wheel.axle.rest
		end
	end
	friend:hear({
		time = self.clock, x = rival.x, y = rival.y, z = rival.z, turn = { x = 0, y = math.sin(half), z = 0, w = math.cos(half) },
		vx = math.sin(rival.h) * rival.v, vy = 0, vz = math.cos(rival.h) * rival.v, yaw = -rival.yaw,
		steer = math.clamp(rival.yaw * 2.6 / math.max(rival.v, 4), -0.5, 0.5), throttle = if rival.a > 0.2 then 0.9 elseif rival.a < -1 then 0 else 0.4, brake = if rival.a < -1.5 then 0.6 else 0,
		rpm = 1100 + 5600 * math.clamp((rival.v - (gear - 1) * 11) / 13 + 0.12, 0, 1), gear = gear, lights = true, left = false, right = false, horn = false, nitro = rival.a > 2 and rival.v > 30,
		sliding = false, out = false, parked = false, springs = springs, doors = { 0, 0, 0, 0 }, score = 0, metres = 0,
	})
	friend:update(dt, self.clock, world, me, true)
end

local function finish(self: any)
	local shift, job, runs = self.shift, self.job, self.runs
	local stars = shift:stars()
	if stars > 0 then
		self.modes:boom()
	end
	runs:halt()
	self.isShown = true
	self.modes:quit() -- the gate
	Sounds.play(if stars > 0 then "bank" else "no")
	task.spawn(function()
		self.screen:finish(job, stars, shift:goals(), if stars > 0 then job.bye[stars] else job.lost, function(): (string, string)
			if stars == 0 then
				return "", "Nobody pays for that. Once more?"
			elseif runs.isTest or not self.isTaken then
				return "", if runs.isTest then "Not counted, admin help was on" else "Not saved, the company could not be reached"
			end
			local answer = StoryLine.ask("done", job.id, stars)
			if not answer then
				return "", "Not saved, the company could not be reached"
			end
			self.stock.cash = answer.cash
			self.onCash()
			if answer.gift then
				task.spawn(self.stock.ask, self.stock, "look")
				return `+${Style.count(answer.earned)}`, "And his design for the coupe. It is in the paint booth"
			end
			return `+${Style.count(answer.earned)}`, if answer.isNew then `You have ${Style.count(answer.cash)}` else "New stars pay more"
		end)
	end)
end

-- Every frame on the road. progress: m from the beginning of it. isHorn: is being pressed.
function Night.update(self: any, dt: number, world: any, view: any, me: any, progress: number, isHorn: boolean)
	local runs, screen = self.runs, self.screen
	if not self.job or not view then
		return
	end
	runs.board.board.Visible = false -- nobody counts points here
	screen.isMph = runs.board.isMph
	if not self.shift then
		begin(self, world, progress)
	end
	local shift, rival = self.shift, self.rival
	local isDriving = runs.state == "Driving"
	if rival then
		if isDriving and not shift.isOver or rival.v > 0 then
			local cars = table.clone(view.traffic.cars)
			table.insert(cars, me)
			rival:step(dt, progress - rival.way, cars)
		else
			rival:place(dt)
		end
		show(self, dt, world, me)
	end
	if self.isShown then
		return
	end
	-- What a passenger feels, without the shaking of the springs.
	if isDriving and dt > 0 then
		local ax, az = (me.vx - self.vx) / dt, (me.vz - self.vz) / dt
		local soft = 1 - math.exp(-dt * 9)
		self.along += (math.clamp(ax * math.sin(me.h) + az * math.cos(me.h), -25, 25) - self.along) * soft
		self.side += (math.clamp(ax * math.cos(me.h) - az * math.sin(me.h), -25, 25) - self.side) * soft
	else
		self.along, self.side = 0, 0
	end
	self.vx, self.vz = me.vx, me.vz
	if isDriving then
		if rival then
			local ahead = progress - rival.way
			if math.abs(ahead) > LINE then
				local isAhead = ahead > 0
				if self.wasAhead ~= nil and isAhead ~= self.wasAhead then
					shift:say(if isAhead then "ahead" else "behind", true)
				end
				self.wasAhead = isAhead
			end
			local goal = shift.from + shift.metres
			if rival.way >= goal and progress < goal then
				shift.isOver, shift.isLost, shift.isWon = true, true, false
			else
				shift.isWon = true
			end
		end
		shift:step(dt, { speed = math.sqrt(me.vx * me.vx + me.vz * me.vz), along = self.along, side = self.side, isHorn = isHorn, at = progress })
	end
	-- Hearts out of the roof as they like it more, and grey ones as they like it less.
	if self.fx and not rival then
		self.heartIn -= dt
		local by = shift.mood - self.felt
		if math.abs(by) >= 4 and self.heartIn <= 0 then
			self.fx:heart(by > 0)
			self.heartIn, self.felt = 0.45, shift.mood
		end
	end
	-- One thing at a time; the newest counts.
	local line = shift.said[#shift.said]
	if line then
		screen:say(line)
		table.clear(shift.said)
	end
	self.modes:stand(world, shift.from + shift.metres)
	screen:update(dt, shift, if rival then (rival.way - shift.from) / shift.metres else nil, if rival then progress - rival.way else nil)
	if shift.isOver then
		finish(self)
	end
end

-- The other car, for the traffic to see. Nil when there is none.
function Night.body(self: any): any
	return if self.friend and self.friend:isHere() then self.friend.body else nil
end

-- Before every step of the physics.
function Night.push(self: any, world: any, gravity: number)
	if self.friend and world then
		self.friend:push(self.clock, world, gravity)
	end
end

function Night.shiftWorld(self: any, move: Vector3)
	if self.friend then
		self.friend:shift(move)
	end
end

return Night

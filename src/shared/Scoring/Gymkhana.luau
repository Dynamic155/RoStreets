--!strict
-- The rules of gymkhana: one task after the other against the clock, and a little more time for every cone. The tasks are
-- in Shared/Road/Courses. No Roblox calls.
local Gymkhana = {}
Gymkhana.__index = Gymkhana

Gymkhana.MEDALS = { 150, 115, 90 } -- s for bronze, silver and gold
Gymkhana.PAYS = { 4000, 8000, 12000 } -- points of the run that these are worth
Gymkhana.FINISH = 2500 -- for getting to the end at all
Gymkhana.CONE = 2 -- s for a cone
Gymkhana.MOST = 300 -- s, then the lights go out

local ANGLE, SPEED = 12, 3 -- of a slide, degrees and m/s
local STOPPED, STAYS = 0.7, 0.4 -- m/s, and s it has to last

export type News = { kind: string, text: string } -- Done, Cone, Over or Late

function Gymkhana.new(tasks: { any })
	return setmetatable({
		tasks = tasks, at = 1, done = 0, seconds = 0, cones = 0, isOver = false, isLate = false,
		lastX = nil :: number?, lastZ = 0, angle = nil :: number?, smashed = 0, still = 0, news = {} :: { News },
	}, Gymkhana)
end
export type Gymkhana = typeof(Gymkhana.new({}))

-- What is to be done now, or nil at the end.
function Gymkhana.task(self: Gymkhana): any
	return self.tasks[self.at]
end

-- 0 to 1, how far the task has got.
function Gymkhana.share(self: Gymkhana): number
	local task = self:task()
	return if task then math.clamp(self.done / task.count, 0, 1) else 1
end

-- The time with everything that was knocked over.
function Gymkhana.time(self: Gymkhana): number
	return self.seconds + self.cones * Gymkhana.CONE
end

local function go(self: Gymkhana)
	table.insert(self.news, { kind = "Done", text = self:task().text })
	self.at += 1
	self.done, self.angle, self.still = 0, nil, 0
	if self.at > #self.tasks then
		self.isOver = true
		table.insert(self.news, { kind = "Over", text = "" })
	end
end

-- Something was run over.
function Gymkhana.smash(self: Gymkhana, name: string)
	if self.isOver then
		return
	end
	local task = self:task()
	if name == "CourseCone" then
		self.cones += 1
		table.insert(self.news, { kind = "Cone", text = `+{Gymkhana.CONE} s` })
	elseif task.kind == "Smash" and (name == "CrateStack" or name == "PalletStack") then
		self.done += 1
		if self.done >= task.count then
			go(self)
		end
	end
end

-- Where a place is, seen from a task: to its right, and ahead.
local function seen(task: any, x: number, z: number): (number, number)
	local dx, dz = x - task.x, z - task.z
	local s, c = math.sin(task.h), math.cos(task.h)
	return dx * c - dz * s, dx * s + dz * c
end

function Gymkhana.step(self: Gymkhana, dt: number, now: { x: number, z: number, slide: number, speed: number })
	if self.isOver then
		return
	end
	self.seconds += dt
	local lastX, lastZ = self.lastX or now.x, self.lastZ
	if not self.lastX then
		lastZ = now.z
	end
	self.lastX, self.lastZ = now.x, now.z
	if self:time() > Gymkhana.MOST then
		self.isOver, self.isLate = true, true
		table.insert(self.news, { kind = "Late", text = "" })
		return
	end
	local task = self:task()
	local isSliding = now.slide > ANGLE and now.speed > SPEED
	local right, ahead = seen(task, now.x, now.z)
	if task.kind == "Gate" then
		local wasRight, wasAhead = seen(task, lastX, lastZ)
		-- Over the line between the cones, whichever way.
		if (wasAhead < 0) ~= (ahead < 0) and math.abs(ahead - wasAhead) < 8 then
			local t = wasAhead / (wasAhead - ahead)
			if math.abs(wasRight + (right - wasRight) * t) < task.wide / 2 + 0.4 then
				go(self)
			end
		end
	elseif task.kind == "Donut" then
		local away = math.sqrt(right * right + ahead * ahead)
		local angle = math.atan2(right, ahead)
		if away < task.wide and isSliding and self.angle then
			local by = (angle - self.angle + math.pi) % (2 * math.pi) - math.pi
			-- Round the other way takes it back.
			self.still += by / (2 * math.pi)
			self.done = math.abs(self.still)
			if self.done >= task.count then
				self.angle = nil
				go(self)
				return
			end
		end
		self.angle = angle
	elseif task.kind == "Slide" then
		if isSliding and math.abs(right) < task.wide / 2 and math.abs(ahead) < task.long / 2 then
			self.done += now.speed * dt
			if self.done >= task.count then
				go(self)
			end
		end
	elseif task.kind == "Stop" then
		local isIn = math.abs(right) < task.wide / 2 and math.abs(ahead) < task.long / 2
		self.still = if isIn and now.speed < STOPPED then self.still + dt else 0
		self.done = self.still / STAYS
		if self.still >= STAYS then
			go(self)
		end
	end
end

-- 0 for none, then bronze, silver and gold.
function Gymkhana.medal(seconds: number): number
	local medal = 0
	for i, most in Gymkhana.MEDALS do
		medal = if seconds <= most then i else medal
	end
	return medal
end

-- seconds: what the clock said. real: how long the run was.
function Gymkhana.isPlausible(seconds: number, real: number): boolean
	return seconds == seconds and seconds >= 35 and seconds <= Gymkhana.MOST + 10 and real >= seconds * 0.6
end

return Gymkhana

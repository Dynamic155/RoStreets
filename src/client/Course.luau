--!strict
-- A place to drive that is no road: the drift track or the yard for gymkhana. It stands in for client/World, so it knows
-- the same words: where the ground is, where to put the car, how far along it is. It never moves and never grows.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Courses = require(Shared.Road.Courses)
local CourseBuild = require("./CourseBuild")
local Lamps = require("./Lamps")

local Course = {}
Course.__index = Course

local M = 0.28
local rgb = Color3.fromRGB
local DROP = 0.07 -- m from the asphalt down to the grass
local frameOf = CourseBuild.frameOf

function Course.new(id: string, leftHand: boolean): any
	local plan = Courses.get(id) :: Courses.Course
	local folder = Instance.new("Folder")
	folder.Name = "Course"
	folder.Parent = workspace
	-- What gives way is found where that of a road is, see Smash.
	local node = { breaks = {} :: { any }, lights = {} :: { Light }, fine = {}, lamps = {} :: { BasePart }, shown = 0, isNear = true, piece = { id = 0, profile = "Course", path = { length = plan.length } } }
	local self: any = setmetatable({
		plan = plan, folder = folder, leftHand = leftHand, only = id, originX = 0, originZ = 0, isNight = false, wet = 0, wasWet = -1,
		current = node, root = node, active = { [node] = true }, done = 0, isBuilt = false, isGone = false, problem = nil :: string?,
		safe = nil :: Courses.Spot?, -- where a wreck is put back
	}, Course)
	task.spawn(function()
		local ok, built: any = pcall(CourseBuild.build, plan, folder, function(share: number)
			self.done = share
		end)
		if ok then
			node.breaks, node.lamps = built.breaks, built.lamps
			self.isLit = nil
		else
			self.problem = tostring(built)
			warn(`Slipstream Streets: part of the course could not be built. {built}`)
		end
		self.done, self.isBuilt = 1, true
	end)
	return self
end

function Course.destroy(self: any)
	self.isGone = true
	for _, light in self.current.lights do
		Lamps.remove(light)
	end
	self.folder:Destroy()
end

function Course.share(self: any): number
	return self.done
end
function Course.isReady(self: any): boolean
	return self.isBuilt
end

-- Height, grip and drag of the ground, in metres of the physics.
function Course.ground(self: any, x: number, z: number): (number, number, number)
	local _, grip, rolling, isOn = Courses.ground(self.plan, x, z)
	if isOn then
		return 0, grip, rolling
	end
	local out = 1
	if self.plan.half > 0 then
		local _, d = Courses.project(self.plan, x, z)
		out = math.clamp((math.abs(d) - self.plan.half - Courses.KERB) / 0.6, 0, 1)
	end
	return -DROP * out, grip, rolling
end

function Course.start(self: any): CFrame
	local spot = self.plan.start
	self.safe = nil
	return frameOf(spot.x, 0, spot.z, spot.h)
end

-- A place to put the car, near where it is now.
function Course.spawn(self: any, x: number, z: number): CFrame
	local plan = self.plan
	if plan.half > 0 then
		local px, pz, h = Courses.at(plan, (Courses.project(plan, x, z)), 0)
		return frameOf(px, 0, pz, h)
	end
	local spot = self.safe or plan.start
	return frameOf(spot.x, 0, spot.z, spot.h)
end

function Course.progress(self: any, x: number, z: number): number
	return (Courses.project(self.plan, x, z))
end

function Course.profile(_self: any): string
	return "Course"
end
function Course.scene(_self: any): (string?, string?)
	return nil, nil
end
function Course.isUnder(_self: any, _x: number, _z: number): boolean
	return false
end
function Course.seek(_self: any, _x: number, _z: number): boolean
	return false
end
function Course.along(_self: any, _way: number): (CFrame?, number)
	return nil, 0
end
function Course.stretch(_self: any, _way: number): (any, number)
	return nil, 0
end
function Course.place(_self: any): any
	return nil
end
-- There is an end to it, so nothing has to come back to the middle.
function Course.shift(_self: any, _x: number, _z: number): Vector3?
	return nil
end
function Course.updateSignals(_self: any, _now: number) end

function Course.update(self: any, _x: number, _z: number)
	local wet = math.floor(self.wet * 6 + 0.5) / 6
	if wet ~= self.wasWet and self.isBuilt then
		self.wasWet = wet
		for _, part in self.folder:GetChildren() do
			if part.Name == "Asphalt" or part.Name == "Floor" then
				part.Color = rgb(70, 70, 73):Lerp(rgb(36, 37, 41), wet)
				part.Reflectance = 0.16 * wet
			end
		end
	end
end

function Course.updateNight(self: any)
	local night = self.isNight
	if self.isLit == night or not self.isBuilt then
		return
	end
	self.isLit = night
	local node = self.current
	for _, part in node.lamps do
		part.Material = if night then Enum.Material.Neon else Enum.Material.SmoothPlastic
		part.Color = if night then rgb(246, 240, 222) else rgb(226, 226, 214)
		if night then
			local light = Instance.new("SpotLight")
			light.Face, light.Angle, light.Range, light.Brightness = Enum.NormalId.Front, 120, 60, 4
			light.Color = rgb(255, 244, 222)
			light.Parent = part
			Lamps.add(light, part)
			table.insert(node.lights, light)
		end
	end
	if not night then
		for _, light in node.lights do
			Lamps.remove(light)
			light:Destroy()
		end
		table.clear(node.lights)
	end
end

-- Puts back what was knocked over, for another go.
function Course.tidy(self: any)
	local node = self.current
	local there: { [string]: boolean } = {}
	for _, one in node.breaks do
		there[`{one.x} {one.z}`] = true
	end
	for _, item in self.plan.things do
		if not there[`{item.x} {item.z}`] and self.isBuilt then
			CourseBuild.thing(self.folder, item, node.breaks)
		end
	end
end

-- ---------------------------------------------------------------- What is to be done next

local BITS = 26
-- task: from Shared/Road/Courses, or nil to take the marks away. share: how far it has got. at: the car, in metres.
function Course.mark(self: any, dt: number, task_: Courses.Task?, share: number)
	if not task_ then
		if self.marks then
			self.marks.folder.Parent = nil
		end
		return
	end
	local marks = self.marks
	if not marks then
		local folder = Instance.new("Folder")
		folder.Name = "Marks"
		local bits = {}
		for i = 1, BITS do
			local part = Instance.new("Part")
			part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = true, false, false, false, false
			part.Material = Enum.Material.Neon
			part.Parent = folder
			bits[i] = part
		end
		marks = { folder = folder, bits = bits, time = 0 }
		self.marks = marks
	end
	marks.time += dt
	marks.folder.Parent = self.folder
	local accent, done = rgb(255, 196, 60), rgb(96, 222, 120)
	local at = frameOf(task_.x, 0.03, task_.z, task_.h)
	local pulse = 0.25 + 0.2 * math.sin(marks.time * 5)
	for i, part in marks.bits do
		local isShown, size, cf = true, Vector3.new(0.3, 0.06, 1), CFrame.identity
		if task_.kind == "Donut" then
			-- A ring that fills up as one goes round.
			local angle = (i - 1) / BITS * 2 * math.pi
			size, cf = Vector3.new(1.3, 0.06, 0.28), CFrame.Angles(0, -angle, 0) * CFrame.new(0, 0, -9 / M)
		elseif task_.kind == "Gate" then
			isShown = i <= 8
			size, cf = Vector3.new(task_.wide / 8 * 0.7, 0.06, 0.6), CFrame.new(((i - 4.5) * task_.wide / 8) / M, 0, 0)
		else
			-- Four sides in dashes.
			local wide, long = task_.wide, task_.long
			local side, k = (i - 1) % 4, (i - 1) // 4
			local n = 6
			isShown = k < n
			local t = (k + 0.5) / n - 0.5
			if side < 2 then
				size, cf = Vector3.new(wide / n * 0.6, 0.06, 0.25), CFrame.new(t * wide / M, 0, (if side == 0 then long / 2 else -long / 2) / M)
			else
				size, cf = Vector3.new(0.25, 0.06, long / n * 0.6), CFrame.new((if side == 2 then wide / 2 else -wide / 2) / M, 0, t * long / M)
			end
		end
		part.Size = size / M
		part.CFrame = at * (cf :: CFrame)
		part.Transparency = if isShown then pulse else 1
		part.Color = if task_.kind ~= "Gate" and (i - 1) / BITS < share then done else accent
	end
end

return Course

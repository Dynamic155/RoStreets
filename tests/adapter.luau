-- Checks the bridge between the car physics and Roblox: units, axes and signs.
-- Uses Lune's Roblox datatypes. Run from the repo root: lune run tests/adapter
local fs, luau, roblox = require("@lune/fs"), require("@lune/luau"), require("@lune/roblox")
local Vector3, CFrame = roblox.Vector3, roblox.CFrame

local STUD, GRAVITY = 0.28, 9.81 / 0.28
local floor = { Anchored = true, IsA = function() return true end }
local rays = 0
local workspace = { Gravity = GRAVITY }
function workspace.Raycast(_, origin, direction)
	local t = -origin.Y / direction.Y
	if t < 0 or t > 1 then return nil end
	rays += 1
	return { Distance = direction.Magnitude * t, Position = origin + direction * t, Normal = Vector3.new(0, 1, 0),
		Material = roblox.Enum.Material.Asphalt, Instance = floor }
end

local cache = {}
local function load(path: string): any
	if cache[path] == nil then
		local env = {
			workspace = workspace, Vector3 = Vector3, CFrame = CFrame, Enum = roblox.Enum,
			RaycastParams = { new = function() return {} end },
			require = function(name: string) return load((path:match("^(.*)/") :: string) .. "/" .. name:gsub("^%./", "")) end,
		}
		cache[path] = luau.load(fs.readFile(path .. ".luau"), { debugName = path, environment = env :: any, injectGlobals = true })()
	end
	return cache[path]
end
local RobloxBody = load("src/shared/RobloxBody")
local Settings = load("src/shared/Vehicle/Settings")
local Vehicle = load("src/shared/Vehicle/Vehicle")

-- ground: the exact road surface, as the game uses it. Without one the wheels cast rays at the floor.
local function newCar(ground: any)
	local settings = Settings.coupe()
	local b = settings.inertiaBox
	local size = Vector3.new(b.x, b.y, b.z) / STUD
	local mass = size.X * size.Y * size.Z
	local force, torque = { Force = Vector3.zero }, { Torque = Vector3.zero }
	local chassis: any = {
		CFrame = CFrame.new(0, 0.42 / STUD, -0.125 / STUD), AssemblyMass = mass,
		AssemblyLinearVelocity = Vector3.zero, AssemblyAngularVelocity = Vector3.zero,
		FindFirstChild = function(_, name) return if name == "DriveForce" then force else torque end,
	}
	local inertia = Vector3.new(size.Y ^ 2 + size.Z ^ 2, size.X ^ 2 + size.Z ^ 2, size.X ^ 2 + size.Y ^ 2) * (mass / 12)
	local vehicle = Vehicle.new(RobloxBody.new(chassis, {}, settings, ground), settings, Settings.fullAssists())
	local function run(seconds: number)
		for _ = 1, seconds * 60 do
			vehicle:simulate(1 / 60)
			for _ = 1, 4 do
				local h = 1 / 240
				chassis.AssemblyLinearVelocity += (force.Force / mass - Vector3.new(0, GRAVITY, 0)) * h
				local cf = chassis.CFrame
				local t = cf:VectorToObjectSpace(torque.Torque)
				chassis.AssemblyAngularVelocity += cf:VectorToWorldSpace(t / inertia) * h
				local w = chassis.AssemblyAngularVelocity * h
				local turned = if w.Magnitude > 1e-9 then CFrame.fromAxisAngle(w.Unit, w.Magnitude) else CFrame.new()
				local position = cf.Position + chassis.AssemblyLinearVelocity * h
				chassis.CFrame = CFrame.new(position) * turned * (cf - cf.Position)
			end
		end
	end
	run(1)
	return vehicle, chassis, run
end

local function check(name: string, ok: boolean, value: number)
	print(string.format("%-4s %-46s %.3f", if ok then "ok" else "FAIL", name, value))
	assert(ok, name)
end

local vehicle, chassis, run = newCar()
check("stands level, height of centre of mass in m", math.abs(chassis.CFrame.Position.Y * STUD - 0.42) < 0.03, chassis.CFrame.Position.Y * STUD)
check("stands still, m/s", chassis.AssemblyLinearVelocity.Magnitude * STUD < 0.01, chassis.AssemblyLinearVelocity.Magnitude * STUD)
vehicle.input.throttle = 1
run(4)
local speed = -chassis.AssemblyLinearVelocity.Z * STUD * 3.6
check("throttle drives towards -Z, km/h after 4 s", speed > 65 and speed < 95, speed)
check("drives straight, sideways m", math.abs(chassis.CFrame.Position.X) * STUD < 0.05, chassis.CFrame.Position.X * STUD)
vehicle.input.throttle, vehicle.input.steer = 0.2, 1
run(1)
check("steer right moves right (+X), m/s", chassis.AssemblyLinearVelocity.X > 5, chassis.AssemblyLinearVelocity.X * STUD)
check("steer right yaws clockwise, rad/s", chassis.AssemblyAngularVelocity.Y < -0.2, chassis.AssemblyAngularVelocity.Y)
check("body rolls out of the corner (left side down)", chassis.CFrame.RightVector.Y > 0.003, chassis.CFrame.RightVector.Y)

vehicle, chassis, run = newCar()
vehicle.input.throttle = 1
run(3)
check("nose lifts under power", chassis.CFrame.LookVector.Y > 0.001, chassis.CFrame.LookVector.Y)
vehicle.input.throttle, vehicle.input.brake = 0, 1
run(0.5)
check("nose dives under braking", chassis.CFrame.LookVector.Y < -0.005, chassis.CFrame.LookVector.Y)

-- The same drive on the exact surface must match the drive on rays.
local function sprint(ground: any): (number, number)
	local v, c, go = newCar(ground)
	v.input.throttle = 1
	go(4)
	return -c.AssemblyLinearVelocity.Z * STUD * 3.6, c.CFrame.Position.Y * STUD
end
local raySpeed, rayHeight = sprint(nil)
local roadSpeed, roadHeight = sprint(function() return 0, 1, 0 end)
check("exact road and rays agree, km/h apart", math.abs(raySpeed - roadSpeed) < 0.5, math.abs(raySpeed - roadSpeed))
check("exact road and rays agree, mm apart", math.abs(rayHeight - roadHeight) < 0.003, math.abs(rayHeight - roadHeight) * 1000)

-- Up the steepest hill in the game, through a pothole, and across a kerb.
vehicle, chassis, run = newCar(function(_, z)
	local t = math.clamp((z - 20) / 140, 0, 1)
	return 7 * t * t * (3 - 2 * t), 1, 0
end)
vehicle.input.throttle = 1
run(9)
check("climbs the hill, m up", math.abs(chassis.CFrame.Position.Y * STUD - 7.42) < 0.15, chassis.CFrame.Position.Y * STUD)
local lowest, highest = math.huge, -math.huge
vehicle, chassis, run = newCar(function(x, z)
	local r2 = ((x - 0.74) ^ 2 + (z - 60) ^ 2) / 0.36
	local kerb = math.clamp((z - 90) / 0.22, 0, 1) * 0.13
	return (if r2 < 1 then -0.07 * (1 - r2) ^ 1.5 else 0) + kerb, 1, 0
end)
vehicle.input.throttle = 1
for _ = 1, 60 * 6 do
	run(1 / 60)
	local y = chassis.CFrame.Position.Y * STUD
	lowest, highest = math.min(lowest, y), math.max(highest, y)
end
check("pothole and kerb: stays upright", chassis.CFrame.UpVector.Y > 0.99, chassis.CFrame.UpVector.Y)
check("pothole and kerb: no wild jumps, m", lowest > 0.25 and highest < 1.0, highest)
print("all checks passed")

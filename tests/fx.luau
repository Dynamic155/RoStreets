-- The effects round the car: what flies, rings, trails and hearts, for every car, and that nothing is left behind.
local fake = require("./fake")
local load, roblox = fake.load, fake.roblox
local CFrame, Vector3 = roblox.CFrame, roblox.Vector3
local rings, cleared = 0, 0
roblox.implementMethod("ParticleEmitter", "Emit", function() rings += 1 end)
roblox.implementMethod("ParticleEmitter", "Clear", function() end)
roblox.implementMethod("Trail", "Clear", function() cleared += 1 end)
local Fx, Cars = load("src/client/Fx"), load("src/shared/Garage/Cars")
local M, DT = 0.28, 1 / 60
local function check(name, ok, value)
	print((if ok then "ok   " else "FAIL ") .. name, value or "")
	assert(ok, name)
end
local fx = Fx.new()
local chassis = roblox.Instance.new("Part")
local state = { cf = CFrame.new(0, 2, 0), v = Vector3.new(0, 0, -30 / M) }
local sparks = 0
local function drive(spec, seconds, more)
	local wheel = { isGrounded = true, springLength = 0.3, side = 1, axle = { shortest = 0.2, longest = 0.4, position = 1 } }
	if more.isLow then wheel.springLength = 0.201 end
	for _ = 1, seconds * 60 do
		state.cf += state.v * DT
		;(chassis :: any).CFrame, (chassis :: any).AssemblyLinearVelocity = state.cf, state.v
		fx:update(DT, {
			chassis = chassis, visuals = { spec = spec, origin = CFrame.new(0, -1.5, 0), headlights = more.lights == true }, vehicle = { wake = more.wake or 0, sling = 0, nitro = 0, wheels = { wheel } },
			isInside = more.inside == true, profile = more.profile or "Highway", isUnder = false, isRaining = more.rain == true, isNight = more.night == true, combo = more.combo or 1, isLocked = false, effects = { sparkle = function() sparks += 1 end },
		})
		for _, s in fx.scraps do assert(s.at == s.at and s.at.Magnitude < 1e6) end
	end
end
local function flying() local n = 0 for _, s in fx.scraps do if s.age < s.lasts then n += 1 end end return n end
local function on(list) local n = 0 for _, t in list do n += if t.trail.Enabled then 1 else 0 end return n end
for _, spec in Cars.list do
	drive(spec, 0.2, {})
	assert(#fx.wind == 4 and #fx.tails == 6, spec.id)
	for _, t in fx.tails do
		local p = t.one.Position + Vector3.new(0, 1.5, 0)
		assert(p.Z * M > spec.shell.z * 0.8 and p.Z * M < spec.shell.z * 1.3 and p.Y * M > 0.35 and p.Y * M < 1.9 and math.abs(p.X) * M < spec.shell.x, `{spec.id} {p * M}`)
	end
end
check("trails sit on every car", #chassis:GetChildren() == 10 * 3, #chassis:GetChildren())
local coupe = Cars.find("coupe")
drive(coupe, 1, {})
check("nothing by day on the highway", flying() == 0 and on(fx.wind) == 0 and on(fx.tails) == 0)
drive(coupe, 1, { wake = 0.9, lights = true })
check("wind in somebody's wake, no light behind at 108 km/h", on(fx.wind) == 4 and on(fx.tails) == 0)
state.v *= 2
drive(coupe, 1, { wake = 0.9, lights = true })
check("but there is at 216", on(fx.wind) == 4 and on(fx.tails) == 6)
drive(coupe, 0.1, { wake = 0.9, lights = true, inside = true })
check("not in front of the driver's eyes", on(fx.wind) == 0 and on(fx.tails) == 0)
state.v /= 2
drive(coupe, 2, { profile = "City" })
check("leaves fly up in town", flying() >= 3, flying())
fx:clear()
drive(coupe, 2, { profile = "City", rain = true })
check("not in the rain", flying() == 0)
drive(coupe, 2, { profile = "Rural", night = true })
check("fireflies in the country", flying() >= 8, flying())
fx:clear()
drive(coupe, 0.1, { combo = 4.5 })
local before = rings
drive(coupe, 0.1, { combo = 5.5 })
check("a combo is celebrated", rings == before + 1 and flying() > 8, flying())
drive(coupe, 4, { combo = 6 })
check("once", rings == before + 1 and flying() == 0)
drive(coupe, 1, { isLow = true })
check("sparks when the floor touches", sparks > 8 and sparks < 20, sparks)
fx:slivers(1, 9) fx:slivers(0, 12) fx:hoopla(roblox.Color3.new(1, 1, 1), 1)
fx:cheer(CFrame.new(state.cf.Position) , 20)
local many = flying()
check("a gate goes off", many > 60 and #fx.scraps <= 90, many)
for i = 1, 12 do fx:heart(i % 2 == 0) end
drive(coupe, 0.3, {})
local at = fx.scraps[30].at
fx:shift(Vector3.new(500, 0, 0))
state.cf += Vector3.new(500, 0, 0)
check("it moves with the world", math.abs((fx.scraps[30].at - at).X - 500) < 1 and cleared >= 6)
drive(coupe, 5, {})
local left = 0
for _, n in fx.notes do left += if n.gui.Enabled then 1 else 0 end
check("and all of it is gone again", flying() == 0 and left == 0 and #fx.notes == 8 and #fx.folder:GetChildren() <= 1 + 90 + 8, #fx.folder:GetChildren())
fx.amount = 0
fx:confetti(state.cf.Position, state.v, 40) fx:slivers(0, 20) fx:hoopla(roblox.Color3.new(1, 1, 1), 1)
drive(coupe, 1, { profile = "City", wake = 1, lights = true })
check("and none when speed effects are off", flying() == 0 and on(fx.wind) == 0 and on(fx.tails) == 0)
print("all checks passed")

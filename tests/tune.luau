-- What engine parts do on the road. Run from the repo root: luau tests/tune.luau
local Rig = require("./rig")
local Settings = require("../src/shared/Vehicle/Settings")
local Tune = require("../src/shared/Vehicle/Tune")
local function check(name, ok, value) print((if ok then "ok   " else "FAIL ") .. name, value or "") assert(ok, name) end
local ENGINE = Settings.coupe().engine

local function car(parts)
	local c = Rig.car(60, { ground = function() return 0 end })
	for _ = 1, 60 do c.step() end
	c.v.drive:fit(Tune.of(parts))
	return c
end
local function sprint(parts)
	local c = car(parts)
	local from, hundred, spin = c.t, nil, 0
	c.v.input.throttle = 1
	while c.t < from + 90 do
		c.step()
		hundred = hundred or (if c.kmh() >= 100 then c.t - from else nil)
		assert(math.abs(c.b.com.x) < 3, "it wanders off")
	end
	return hundred, c.kmh(), Tune.horsepower(ENGINE, Tune.of(parts))
end

local list = {
	{ "stock", {} },
	{ "bolt-ons", { intake = "intake.cone", exhaust = "exhaust.cannon", cooling = "cooling.race" } },
	{ "trumpets, built", { intake = "intake.trumpets", exhaust = "exhaust.titan", cooling = "cooling.race", tune = "tune.race" } },
	{ "street turbo", { charger = "turbo.street" } },
	{ "supercharger", { charger = "blower.roots" } },
	{ "big single", { charger = "turbo.big" } },
	{ "everything", { charger = "turbo.big", intake = "intake.cone", exhaust = "exhaust.titan", cooling = "cooling.race", tune = "tune.race" } },
}
local result = {}
for _, entry in list do
	local hundred, top, power = sprint(entry[2])
	result[entry[1]] = { hundred = hundred, top = top, power = power }
	print(string.format("     %-16s %4d hp   0 to 100 in %.2f s   %.0f km/h", entry[1], power, hundred, top))
end
local stock, all = result.stock, result.everything
for name, r in result do
	if name ~= "stock" then assert(r.hundred < stock.hundred + 0.03 and r.top > stock.top and r.power > stock.power, name) end
end
check("every part makes it quicker and faster", true)
check("all of it together stays a car", all.top > 285 and all.top < 330 and all.hundred > 3, all.top)
check("a supercharger is quicker off the line than a street turbo", result.supercharger.hundred < result["street turbo"].hundred)

-- How the boost comes and goes, on a held gear.
local function rise(id)
	local c = car({ charger = id })
	c.v.input.throttle = 1
	local from = c.t
	while c.v.drive.boost < 0.5 and c.t < from + 10 do c.step() end
	return c.t - from, c
end
local quick, late = rise("blower.roots"), rise("turbo.big")
check("a big turbo keeps you waiting, a supercharger does not", quick < 0.15 and late > 0.4, late)
local _, c = rise("turbo.big")
c.v.input.throttle = 0
for _ = 1, 30 do c.step() end
check("lifting off lets the boost go", c.v.drive.boost < 0.05, c.v.drive.boost)
c.v.drive:fit(Tune.of({}))
check("and all of it comes off again", c.v.drive.charger == nil and c.v.drive.engine.maxTorque == ENGINE.maxTorque and math.abs(c.v.drive.gearbox.finalDrive - c.v.drive.stockBox.finalDrive) < 1e-9)
print("all checks passed")

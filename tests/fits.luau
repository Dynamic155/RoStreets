-- Tires, gearboxes and steering to choose from, and what repairs cost. Run from the repo root: luau tests/fits.luau
local Rig = require("./rig")
local Cars = require("../src/shared/Garage/Cars")
local Fits = require("../src/shared/Garage/Fits")
local Wear = require("../src/shared/Garage/Wear")
local Catalog = require("../src/shared/Garage/Catalog")
local function check(name, ok, value)
	print((if ok then "ok   " else "FAIL ") .. name, value or "")
	assert(ok, name)
end
local function measure(car, parts)
	local all = table.clone(Catalog.new(car).parts)
	for k, v in parts do all[k] = v end
	local c = Rig.car(60, { ground = function() return 0 end, settings = Cars.find(car).settings(all) })
	local function run(s, fn) local stop = c.t + s while c.t < stop do if fn and fn() then return true end c.step() end return false end
	run(1)
	local out, from = {}, c.t
	c.v.input.throttle = 1
	run(40, function() return c.kmh() >= 100 end)
	out.sprint = c.t - from
	run(70) out.top = c.kmh()
	c.setSpeed(100) c.v.input.throttle = 0 c.v.input.brake = 1
	local at = c.b.com
	run(10, function() return c.v.speedForward < 0.1 end)
	out.stop = vector.magnitude(c.b.com - at)
	return out
end
local stock = measure("coupe", {})
local function show(o) return string.format("0-100 %.1f s, top %.0f, stops in %.1f m", o.sprint, o.top, o.stop) end
print("stock", show(stock))
local got = {}
for _, shelf in Fits.shelves do for _, one in shelf.slot.items do if one.id ~= "" then
	got[one.id] = measure("coupe", { [shelf.slot.id] = one.id })
	print(one.id, show(got[one.id]))
end end end
check("slicks stop sooner", got["rubber.race"].stop < stock.stop - 2)
check("drag tires are quicker off the line", got["rubber.drag"].sprint < stock.sprint - 0.1)
check("a race box is quicker to 100", got["box.race"].sprint <= stock.sprint)
check("long legs go faster in the end or as fast, short ones do not", got["box.long"].top > got["box.drag"].top - 1)
for _, car in Cars.list do
	for _, shelf in Fits.shelves do for _, one in shelf.slot.items do
		if one.id ~= "" then
			local parts = table.clone(Catalog.new(car.id).parts) parts[shelf.slot.id] = one.id
			local made = car.settings(parts)
			assert(Catalog.book(car.id).items[one.id], car.id .. one.id)
			for i = 2, #made.gearbox.ratios do assert(made.gearbox.ratios[i] < made.gearbox.ratios[i - 1], car.id .. one.id) end
			assert(#made.gearbox.ratios == #car.settings(Catalog.new(car.id).parts).gearbox.ratios)
		end
	end end
end
check("every car can have all of them", true)
check("rain tires in the wet, slicks in the wet", Fits.hold("rubber.rain", 1, 0.78) > 0.9 and Fits.hold("rubber.race", 1, 0.78) < 0.6 and Fits.hold(nil, 1, 0.78) == 0.78)
check("all-terrain on grass", Fits.hold("rubber.trail", 0.6, 1) > 0.8 and Fits.hold("", 0.6, 1) == 0.6)
-- Repairs.
local w = Wear.read({ front = 0.8, rear = 1, engine = 0.5 })
for _, car in Cars.list do local t, e = Wear.cost(w, car.price, car.pass ~= nil) print(car.id, t, e) end
check("nothing to pay for a car that is fine", select(1, Wear.cost(Wear.read(nil), 9000)) == 0 and Wear.words(Wear.read(nil)) == "")
local p = Wear.patch(w)
check("used tires will do for a run", p.front == Wear.USED and p.rear == Wear.USED and p.engine == Wear.PATCHED and Wear.isPoor(w) and not Wear.isPoor(p))
check("driving never mends", Wear.more(w, { front = 0, rear = -4, engine = 0 / 0 }).front == 0.8 and Wear.read({ engine = 0 / 0 }).engine == 0)
local g = Catalog.read({ wear = { rear = 0.3 } }, {}, "coupe")
check("it is saved with the car", g.wear.rear == 0.3 and g.wear.front == 0)
-- The engine counts only for whoever wants that.
do
	local Options = require("../src/shared/Garage/Options")
	check("somebody new has no engine damage", Options.read(nil).harm == 0 and Options.read({}).harm == 0 and Options.read(nil).wear == 1)
	check("who played before keeps what they had", Options.read({ wear = 1 }).harm == 1 and Options.read({ wear = 0 }).harm == 0 and Options.read({ wear = 1, harm = 0 }).harm == 0)
	local worn = { front = 0.2, rear = 0.3, engine = 0.9 }
	check("without it there is nothing to pay or to ask", select(2, Wear.cost(Wear.seen(worn, false), 20000)) == 0 and not Wear.isIll(Wear.seen(worn, false)) and not Wear.isPoor(Wear.seen(worn, false)))
	check("with it there is, and free help as well", Wear.isIll(Wear.seen(worn, true)) and Wear.isPoor(Wear.seen(worn, true)))
	check("a quick fix is enough not to be asked again", not Wear.isIll(Wear.patch(worn)))
	for e = 0, 1, 0.01 do assert(not Wear.isIll({ front = 0, rear = 0, engine = e }) or Wear.isPoor({ front = 0, rear = 0, engine = e })) end
end
print("all checks passed")

--!strict
-- What is bolted on to change how a car drives rather than how it looks: the rubber on the wheels, the gearbox, and how
-- far the front wheels turn. No Roblox calls.
local Settings = require("../Vehicle/Settings")

type Item = { id: string, name: string, price: number, note: string? }

local Fits = {}

local function item(id: string, name: string, price: number, note: string): Item
	return { id = id, name = name, price = price, note = note }
end

-- Shelves that every car gets, and the page they are on.
Fits.shelves = {
	{ page = "wheels", slot = { id = "rubber", name = "Tires", items = {
		{ id = "", name = "Stock tires", price = 0, note = "A bit of everything" } :: Item,
		item("rubber.drift", "Drift tires", 900, "The front bites, the back lets go. They last longer"),
		item("rubber.race", "Race slicks", 2600, "A tenth more grip. Wear fast, hate rain"),
		item("rubber.drag", "Drag tires", 1800, "Huge pull off the line, lazy in bends"),
		item("rubber.rain", "Rain tires", 1100, "Hardly notice a wet road"),
		item("rubber.trail", "All-terrain", 1200, "Grass and dirt count as road, nearly"),
	} } },
	{ page = "engine", slot = { id = "box", name = "Gearbox", items = {
		{ id = "", name = "Stock gearbox", price = 0, note = "How it left the factory" } :: Item,
		item("box.close", "Close ratio", 2200, "Gears nearer together, quicker shifts"),
		item("box.drift", "Drift box", 2600, "Short, so the revs stay up sideways"),
		item("box.race", "Race box", 5200, "Very close gears, shifts in a blink"),
		item("box.drag", "Drag box", 3800, "Everything for the sprint, less top speed"),
		item("box.long", "Long legs", 1800, "Calm revs on the highway, a little lazier"),
	} } },
	{ page = "wheels", slot = { id = "angle", name = "Steering", items = {
		{ id = "", name = "Stock steering", price = 0, note = "Turns like it always did" } :: Item,
		item("angle.quick", "More lock", 700, "The front wheels turn 15% further"),
		item("angle.kit", "Angle kit", 1900, "35% further, for big drifts"),
	} } },
}

-- front and rear: grip along and across, as a share. slide: what is left of it in a slide, added. wear: how fast they go.
-- wet and loose: how much of what rain and soft ground take they feel, as a share.
type Rubber = { front: { number }, rear: { number }, slide: number, angle: number, wear: number, roll: number, wet: number, loose: number }
local STOCK: Rubber = { front = { 1, 1 }, rear = { 1, 1 }, slide = 0, angle = 1, wear = 1, roll = 1, wet = 1, loose = 1 }
local RUBBER: { [string]: Rubber } = {
	["rubber.drift"] = { front = { 1, 1.03 }, rear = { 0.95, 0.9 }, slide = 0.08, angle = 1.15, wear = 0.65, roll = 1, wet = 1.05, loose = 1 },
	["rubber.race"] = { front = { 1.1, 1.1 }, rear = { 1.1, 1.1 }, slide = -0.03, angle = 0.9, wear = 1.8, roll = 1.05, wet = 1.9, loose = 1.25 },
	["rubber.drag"] = { front = { 0.95, 0.93 }, rear = { 1.3, 0.96 }, slide = 0.02, angle = 1.1, wear = 1.5, roll = 1.25, wet = 1.8, loose = 1.3 },
	["rubber.rain"] = { front = { 0.97, 0.97 }, rear = { 0.97, 0.97 }, slide = 0.01, angle = 1.05, wear = 1.25, roll = 1.05, wet = 0.3, loose = 0.9 },
	["rubber.trail"] = { front = { 0.94, 0.93 }, rear = { 0.94, 0.93 }, slide = 0.04, angle = 1.2, wear = 0.9, roll = 1.2, wet = 0.75, loose = 0.35 },
}

-- even: how close together the gears are, 1 as they came. final: times as short. cut: s without full power in a shift.
local BOXES: { [string]: { even: number, final: number, cut: number } } = {
	["box.close"] = { even = 0.88, final = 1.05, cut = 0.08 },
	["box.drift"] = { even = 0.86, final = 1.14, cut = 0.07 },
	["box.race"] = { even = 0.80, final = 1.09, cut = 0.04 },
	["box.drag"] = { even = 0.82, final = 1.16, cut = 0.03 },
	["box.long"] = { even = 1, final = 0.86, cut = 0.11 },
}
local LOCKS: { [string]: number } = { ["angle.quick"] = 1.15, ["angle.kit"] = 1.35 }

-- Changes a car that was made for this alone, and returns it.
function Fits.apply(vehicle: Settings.Vehicle, parts: { [string]: string }?): Settings.Vehicle
	if not parts then
		return vehicle
	end
	local rubber = RUBBER[parts.rubber or ""]
	if rubber then
		for i, axle in vehicle.axles do
			local tire, grip = axle.tire, if i == #vehicle.axles then rubber.rear else rubber.front
			tire.gripAlong *= grip[1]
			tire.gripAcross *= grip[2]
			tire.slideGrip = math.min(tire.slideGrip + rubber.slide, 0.95)
			tire.peakAngle *= rubber.angle
			tire.rollingResistance *= rubber.roll
			tire.wearRate = rubber.wear
		end
	end
	local box = BOXES[parts.box or ""]
	if box then
		local gears = vehicle.gearbox
		local last = gears.ratios[#gears.ratios]
		local ratios = {}
		for i, ratio in gears.ratios do
			ratios[i] = last * (ratio / last) ^ box.even
		end
		vehicle.gearbox = {
			ratios = ratios, reverseRatio = gears.reverseRatio, finalDrive = gears.finalDrive * box.final, shiftUpRpm = gears.shiftUpRpm, shiftDownRpm = gears.shiftDownRpm, cut = box.cut,
		}
	end
	vehicle.turningCircle /= LOCKS[parts.angle or ""] or 1
	return vehicle
end

-- What is left of the grip of a piece of ground. grip: of the ground itself when dry. weather: what rain leaves of it.
function Fits.hold(id: string?, grip: number, weather: number): number
	local rubber = RUBBER[id or ""] or STOCK
	local dry = if grip < 1 then 1 - (1 - grip) * rubber.loose else grip
	return math.max(dry, 0.08) * math.clamp(1 - (1 - weather) * rubber.wet, 0.4, 1)
end

-- Puts the shelves into the book of a car.
function Fits.add(book: any)
	for _, shelf in Fits.shelves do
		book.slots[shelf.slot.id] = shelf.slot
		for _, one in shelf.slot.items do
			if one.id ~= "" then
				book.unseen[one.id] = true
			end
		end
		for k, page in book.pages do
			if page.id == shelf.page then
				local list = table.clone(page.slots)
				table.insert(list, shelf.slot.id)
				book.pages[k] = { id = page.id, name = page.name, slots = list }
			end
		end
	end
end

return Fits

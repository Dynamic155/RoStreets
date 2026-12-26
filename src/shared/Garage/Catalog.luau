--!strict
-- Everything the garage sells, and what is true of one player's car. No Roblox calls: colours are { r, g, b }.
export type Item = { id: string, name: string, price: number, note: string?, pass: string? } -- pass: comes with one, instead of a price
export type Slot = { id: string, name: string, needed: string?, items: { Item } } -- needed: what is on the car if nothing else is
export type Page = { id: string, name: string, slots: { string } }
export type Rgb = { number }
export type Paint = {
	body: Rgb, rims: Rgb, details: Rgb, glow: Rgb, -- colours
	under: Rgb, -- the light under the car, black for none
	finish: string, wrap: string,
	ink1: Rgb, ink2: Rgb, -- what the wrap is printed in
}
export type Garage = { parts: { [string]: string }, paint: Paint, owned: { [string]: boolean }, passes: { [string]: boolean } }

local Catalog = {}

Catalog.start = 1500 -- dollars a new player has

local function item(id: string, name: string, price: number, note: string?): Item
	return { id = id, name = name, price = price, note = note }
end

local function vip(id: string, name: string, note: string?): Item
	return { id = id, name = name, price = 0, note = note, pass = "vip" }
end

local function none(name: string): Item
	return item("", name, 0)
end

Catalog.slots = {
	bar = { id = "bar", name = "Push bar", items = {
		none("Bumper on"), item("bar.v", "Straight bar", 400, "Bumper off, one long tube and a V"), item("bar.hoop", "Hoop bar", 450, "Bumper off, one loop of tube"), item("bar.bash", "Bash bar", 650, "Bumper off, two rails across"), item("bar.lamps", "Lamp bar", 1100, "Bumper off, a wide loop with two spots"),
	} },
	splitter = { id = "splitter", name = "Splitter", items = {
		none("No splitter"), item("splitter.lip", "Chin lip", 300, "Needs the bumper"), item("splitter.race", "Race splitter", 900, "A flat blade, needs the bumper"),
	} },
	hood = { id = "hood", name = "Hood", items = {
		none("Flat hood"), item("hood.vents", "Vents", 350), item("hood.scoop", "Scoop", 800),
	} },
	fenders = { id = "fenders", name = "Fenders", items = {
		none("Stock fenders"), item("fenders.flares", "Bolt-on flares", 1400, "Cut, drilled and bolted"),
	} },
	skirts = { id = "skirts", name = "Side skirts", items = {
		none("No skirts"), item("skirts.street", "Street skirts", 700),
	} },
	spoiler = { id = "spoiler", name = "Spoiler", items = {
		none("No spoiler"), item("spoiler.duck", "Ducktail", 600, "Painted with the body"), item("spoiler.street", "Street wing", 900), item("spoiler.gt", "GT wing", 2200, "Hung from swan necks"),
	} },
	diffuser = { id = "diffuser", name = "Diffuser", needed = "diffuser.stock", items = {
		item("diffuser.stock", "Stock panel", 0), item("diffuser.race", "Finned tray", 850),
	} },
	rearbar = { id = "rearbar", name = "Rear bar", items = {
		none("No bar"), item("rearbar.hoop", "Rear hoop", 400),
	} },
	wheels = { id = "wheels", name = "Wheels", needed = "wheels.stock", items = {
		item("wheels.stock", "Factory five", 0), item("wheels.steel", "Steelies", 250, "Cheap, heavy, honest"), item("wheels.aero", "Aero cover", 650, "Slots and a dome, for less drag"), item("wheels.tri", "Fat three", 1100, "Straight out of the nineties"), item("wheels.mesh", "Cross mesh", 1500), item("wheels.split", "Split five", 1700, "Five pairs of thin spokes"), item("wheels.drift", "Deep six", 1900, "Six spokes, a lot of lip"), item("wheels.turbine", "Turbine", 2300, "Thirteen blades that pull air through the brakes"), vip("wheels.crown", "Crown", "Seven forged forks and 28 bolts"),
	} },
	cage = { id = "cage", name = "Roll cage", items = { none("No cage"), item("cage.half", "Half cage", 950) } },
	harness = { id = "harness", name = "Belts", items = { none("Stock belts"), item("harness.race", "Race harness", 350) } },
	banner = { id = "banner", name = "Window banner", items = { none("No banner"), item("banner.tint", "Sun strip", 100, "Just the dark strip"), item("banner.drift", "Drift", 200, "It says drift"), item("banner.touge", "Touge", 250, "For the mountain pass"), item("banner.slip", "Slipstream", 250), item("banner.night", "Night run", 250), item("banner.send", "Full send", 250), item("banner.checker", "Checkers", 300) } },
	plush = { id = "plush", name = "Passenger", items = { none("Nobody"), item("plush.cat", "Shelf cat", 150, "Rides on the rear shelf") } },
	charger = { id = "charger", name = "Boost", items = {
		none("No boost"), item("turbo.street", "Street turbo", 3500, "A quarter more pull, awake early"), item("turbo.big", "Big single", 8000, "Half as much again, once it wakes up"), item("blower.roots", "Supercharger", 9500, "Pull from the first rev, straight through the hood"),
	} },
	intake = { id = "intake", name = "Intake", needed = "intake.stock", items = {
		item("intake.stock", "Stock airbox", 0), item("intake.cone", "Cone filter", 450, "You will hear it breathe"), item("intake.trumpets", "Open trumpets", 2400, "One throttle each, no room for boost"),
	} },
	exhaust = { id = "exhaust", name = "Exhaust", needed = "exhaust.stock", items = {
		item("exhaust.stock", "Stock pipes", 0), item("exhaust.cannon", "Cannon", 900, "Tubular headers and one very big pipe"), item("exhaust.titan", "Burnt twins", 2600, "Light, blue and loud"),
	} },
	cooling = { id = "cooling", name = "Cooling", needed = "cooling.stock", items = {
		item("cooling.stock", "Stock radiator", 0), item("cooling.race", "Race radiator", 700, "Alloy core, two fans, coloured hoses"),
	} },
	tune = { id = "tune", name = "Tune", needed = "tune.stock", items = {
		item("tune.stock", "Stock tune", 0), item("tune.street", "Street tune", 1500, "Coil packs and a computer, 200 more revs"), item("tune.race", "Built engine", 6000, "Billet head and open cam gears, 600 more revs"),
	} },
	nitro = { id = "nitro", name = "Nitrous", items = {
		none("No nitrous"), item("nitro.single", "One bottle", 2500, "3 seconds of push"), item("nitro.twin", "Two bottles", 5500, "6 seconds of push"),
	} },
} :: { [string]: Slot }

Catalog.pages = {
	{ id = "paint", name = "Paint", slots = {} },
	{ id = "wraps", name = "Wraps", slots = {} },
	{ id = "wheels", name = "Wheels", slots = { "wheels" } },
	{ id = "front", name = "Front", slots = { "bar", "splitter", "hood" } },
	{ id = "sides", name = "Sides", slots = { "fenders", "skirts" } },
	{ id = "rear", name = "Rear", slots = { "spoiler", "diffuser", "rearbar" } },
	{ id = "cabin", name = "Cabin", slots = { "cage", "harness", "banner", "plush" } },
	{ id = "engine", name = "Engine", slots = { "charger", "intake", "exhaust", "cooling", "tune" } },
	{ id = "nitro", name = "Nitrous", slots = { "nitro" } },
} :: { Page }

-- s a full tank lasts.
Catalog.tanks = { ["nitro.single"] = 3, ["nitro.twin"] = 6 } :: { [string]: number }

Catalog.finishes = {
	item("finish.gloss", "Gloss", 0), item("finish.satin", "Satin", 300), item("finish.matte", "Matte", 500), item("finish.metallic", "Metallic", 800), item("finish.pearl", "Pearl", 2000, "Shifts colour from the sills to the roof"), item("finish.chrome", "Chrome", 5000), vip("finish.candy", "Candy", "Deep colour over metal flake"),
} :: { Item }

Catalog.wraps = {
	none("No wrap"), item("wrap.Stripes", "Twin stripes", 700), item("wrap.TwoTone", "Two-tone", 800), item("wrap.Project", "Project car", 400, "Doors from one donor, a hood from another"), item("wrap.Slash", "Street slash", 1200), item("wrap.Checkers", "Checkers", 1200), item("wrap.Camo", "Camo", 1000), item("wrap.Sakura", "Sakura", 2500), item("wrap.Kaze", "Kaze", 3500, "A girl in goggles, and a lot of wind"), vip("wrap.Royal", "Royal", "Fans in gold leaf"),
} :: { Item }

-- What each wrap comes printed in. The same as INKS in tools/livery.py.
Catalog.inks = {
	["wrap.Kaze"] = { { 28, 26, 32 }, { 226, 74, 128 } },
	["wrap.Royal"] = { { 28, 28, 30 }, { 204, 160, 72 } },
	["wrap.Stripes"] = { { 28, 28, 30 }, { 196, 44, 36 } }, ["wrap.TwoTone"] = { { 28, 28, 30 }, { 214, 206, 188 } }, ["wrap.Slash"] = { { 28, 28, 30 }, { 214, 62, 40 } },
	["wrap.Checkers"] = { { 28, 28, 30 }, { 214, 62, 40 } }, ["wrap.Camo"] = { { 58, 62, 48 }, { 104, 98, 72 } }, ["wrap.Project"] = { { 52, 88, 120 }, { 128, 126, 122 } }, ["wrap.Sakura"] = { { 30, 28, 34 }, { 226, 132, 176 } },
} :: { [string]: { Rgb } }

-- Colours that cost nothing.
Catalog.colors = {
	{ "Fridge white", { 208, 206, 200 } }, { "Primer grey", { 138, 138, 134 } }, { "Asphalt", { 62, 63, 66 } }, { "Black", { 20, 20, 22 } },
	{ "Red", { 178, 26, 26 } }, { "Rust", { 150, 68, 32 } }, { "Orange", { 226, 102, 22 } }, { "Taxi yellow", { 236, 184, 28 } },
	{ "Lime", { 142, 184, 40 } }, { "Bottle green", { 24, 74, 50 } }, { "Mint", { 142, 202, 178 } }, { "Sky", { 104, 164, 206 } },
	{ "Blue", { 28, 72, 160 } }, { "Midnight", { 26, 32, 66 } }, { "Purple", { 92, 48, 130 } }, { "Pink", { 228, 118, 166 } },
} :: { { any } }

-- Any colour at all, for whoever has bought the mixer.
Catalog.mixer = item("mixer", "Colour mixer", 500, "Mix any colour, for every part of the car")

local items: { [string]: Item } = { [Catalog.mixer.id] = Catalog.mixer }
local slotOf: { [string]: string } = {}
for name, slot in Catalog.slots do
	for _, thing in slot.items do
		if thing.id ~= "" then
			items[thing.id] = thing
			slotOf[thing.id] = name
		end
	end
end
for _, list in { Catalog.finishes, Catalog.wraps } do
	for _, thing in list do
		if thing.id ~= "" then
			items[thing.id] = thing
		end
	end
end

function Catalog.find(id: string): Item?
	return items[id]
end

-- A car as it comes: plain, and a little tired.
function Catalog.new(): Garage
	local parts = {}
	for name, slot in Catalog.slots do
		parts[name] = slot.needed or ""
	end
	return {
		parts = parts,
		paint = {
			body = { 208, 206, 200 }, rims = { 150, 151, 154 }, details = { 44, 44, 47 }, glow = { 255, 176, 92 }, under = { 20, 20, 22 },
			finish = "finish.gloss", wrap = "", ink1 = { 28, 28, 30 }, ink2 = { 196, 44, 36 },
		},
		owned = {},
		passes = {},
	}
end

function Catalog.owns(garage: Garage, id: string): boolean
	local thing = items[id]
	if thing and thing.pass then
		return garage.passes[thing.pass] == true
	end
	return id == "" or (thing ~= nil and (thing.price == 0 or garage.owned[id] == true))
end

local function rgb(value: any): Rgb?
	if type(value) ~= "table" then
		return nil
	end
	local out = {}
	for i = 1, 3 do
		local v = value[i]
		if type(v) ~= "number" or v ~= v then
			return nil
		end
		out[i] = math.clamp(math.round(v), 0, 255)
	end
	return out
end

function Catalog.isFree(color: Rgb): boolean
	for _, entry in Catalog.colors do
		local c = entry[2]
		if c[1] == color[1] and c[2] == color[2] and c[3] == color[3] then
			return true
		end
	end
	return false
end

local COLORS = { "body", "rims", "details", "glow", "under", "ink1", "ink2" }

-- Makes a paint job out of whatever was sent or saved. Anything not owned or not understood stays as it was.
function Catalog.paint(garage: Garage, sent: any): Paint
	local old: any = garage.paint
	local new: any = table.clone(old)
	if type(sent) ~= "table" then
		return new
	end
	if type(sent.finish) == "string" and string.find(sent.finish :: string, "^finish%.") and Catalog.owns(garage, sent.finish) then
		new.finish = sent.finish
	end
	if type(sent.wrap) == "string" and (sent.wrap == "" or string.find(sent.wrap :: string, "^wrap%.")) and Catalog.owns(garage, sent.wrap) then
		new.wrap = sent.wrap
	end
	local fresh: any = Catalog.new().paint
	for _, name in COLORS do
		local color = rgb(sent[name])
		if name == "under" and not garage.passes.glow then
			new.under = fresh.under
		elseif color then
			local start = fresh[name]
			local isStart = color[1] == start[1] and color[2] == start[2] and color[3] == start[3]
			local isInk = false
			local inks = Catalog.inks[new.wrap]
			if inks and (name == "ink1" or name == "ink2") then
				local c = inks[if name == "ink1" then 1 else 2]
				isInk = c[1] == color[1] and c[2] == color[2] and c[3] == color[3]
			end
			if isStart or isInk or Catalog.isFree(color) or garage.owned.mixer then
				new[name] = color
			end
		end
	end
	return new
end

-- Whether there is any light in this colour.
function Catalog.isLit(color: Rgb): boolean
	return math.max(color[1], color[2], color[3]) > 24
end

-- Reads a saved garage, however old or broken. passes: what the player owns on Roblox; anything that needs another comes off.
function Catalog.read(saved: any, passes: any): Garage
	local garage = Catalog.new()
	if type(passes) == "table" then
		for key, has in passes do
			garage.passes[key] = has == true or nil
		end
	end
	if type(saved) ~= "table" then
		return garage
	end
	if type(saved.owned) == "table" then
		for id, has in saved.owned do
			if has == true and items[id] then
				garage.owned[id] = true
			end
		end
	end
	if type(saved.parts) == "table" then
		for name in Catalog.slots do
			local id = saved.parts[name]
			if type(id) == "string" then
				Catalog.fit(garage, name, id)
			end
		end
	end
	garage.paint = Catalog.paint(garage, saved.paint)
	return garage
end

-- Everything that is on the car with these parts: a push bar takes the place of the bumper, and shows what was behind it.
-- A supercharger does not fit under a whole hood.
Catalog.derived = { ["bumper.front"] = true, ["bumper.none"] = true, ["panel.whole"] = true, ["panel.cut"] = true }
function Catalog.mounted(parts: { [string]: string }): { [string]: boolean }
	local on = {}
	for _, id in parts do
		on[id] = true
	end
	on[if (parts.bar or "") == "" then "bumper.front" else "bumper.none"] = true
	on[if parts.charger == "blower.roots" then "panel.cut" else "panel.whole"] = true
	return on
end

-- What cannot go together: a splitter hangs from the bumper, a scoop sits where a supercharger comes out, and open
-- trumpets have nothing to blow into. slot: what was put on last.
function Catalog.settle(parts: { [string]: string }, slot: string)
	if slot == "bar" and parts.bar ~= "" then
		parts.splitter = ""
	elseif slot == "splitter" and parts.splitter ~= "" then
		parts.bar = ""
	elseif slot == "charger" and parts.charger ~= "" then
		if parts.intake == "intake.trumpets" then
			parts.intake = "intake.stock"
		end
		if parts.charger == "blower.roots" and parts.hood == "hood.scoop" then
			parts.hood = ""
		end
	elseif slot == "intake" and parts.intake == "intake.trumpets" then
		parts.charger = ""
	elseif slot == "hood" and parts.hood == "hood.scoop" and parts.charger == "blower.roots" then
		parts.charger = ""
	end
end

-- Puts a part on, if it is owned and belongs there.
function Catalog.fit(garage: Garage, slot: string, id: string): boolean
	local place = Catalog.slots[slot]
	if not place or not Catalog.owns(garage, id) or (id == "" and place.needed) or (id ~= "" and slotOf[id] ~= slot) then
		return false
	end
	garage.parts[slot] = id
	Catalog.settle(garage.parts, slot)
	return true
end

-- Returns whether it was bought, and what it cost.
function Catalog.buy(garage: Garage, cash: number, id: string): (boolean, number)
	local thing = items[id]
	if not thing or thing.pass or Catalog.owns(garage, id) or cash < thing.price then
		return false, 0
	end
	garage.owned[id] = true
	return true, thing.price
end

return Catalog

--!strict
-- Everything the garage sells, and what is true of one player's car. No Roblox calls: colours are { r, g, b }.
local CustomWraps = require("./CustomWraps")
local Fits = require("./Fits")
local FleetBooks = require("./FleetBooks")
local Mods = require("./Mods")
local Setup = require("./Setup")
local Trailers = require("./Trailers")
local Wear = require("./Wear")

export type Item = { id: string, name: string, price: number, note: string?, pass: string? } -- pass: comes with one, instead of a price
export type Slot = { id: string, name: string, needed: string?, items: { Item } } -- needed: what is on the car if nothing else is
export type Page = { id: string, name: string, slots: { string } }
export type Rgb = { number }
export type Paint = {
	body: Rgb, rims: Rgb, details: Rgb, glow: Rgb, -- colours
	under: Rgb, -- the light under the car, black for none
	finish: string, wrap: string,
	ink1: Rgb, ink2: Rgb, -- what the wrap is printed in
	base: Rgb, -- behind a livery in full colour, where it leaves the car bare
}
-- What can be done to one of the cars.
export type Book = {
	slots: { [string]: Slot }, pages: { Page }, wraps: { Item },
	unseen: { [string]: boolean }, -- parts that nobody sees on the car itself
	derived: { [string]: boolean }, -- modelled, but never sold: they come and go with other parts
	mounted: (parts: { [string]: string }, on: { [string]: boolean }) -> (),
	settle: (parts: { [string]: string }, slot: string) -> (),
	show: { wrap: string, wheels: string }, -- what VIP is shown with
	paint: Paint, -- as it comes
	items: { [string]: Item }, slotOf: { [string]: string },
}
export type Garage = { car: string, parts: { [string]: string }, paint: Paint, owned: { [string]: boolean }, passes: { [string]: boolean }, setup: Setup.Setup?, wear: Wear.Wear }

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

local coupe = {} :: Book
coupe.slots = {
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

coupe.pages = {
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

coupe.wraps = {
	none("No wrap"), item("wrap.Stripes", "Racer girl", 2400, "She saw you brake"), item("wrap.TwoTone", "Graffiti", 2500, "He is always this cheeky"), item("wrap.Project", "Works racing", 1600, "Factory team, no factory"), item("wrap.Camo", "Midnight lights", 1700, "The city, a little blurred"), item("wrap.Slash", "Street slash", 1200, "The sign on the hood says fast"), item("wrap.Sakura", "Sakura", 2500, "Cherry blossom, and somebody who likes it"), item("wrap.Hazard", "Hazard", 3000, "Headphones on, tape everywhere"), item("wrap.Neko", "Neko", 3000, "Nine lives. Mind the traffic anyway"), item("wrap.Samurai", "Street samurai", 3500, "One man, one sword, one red sun"), item("wrap.Dragon", "Midnight dragon", 4000, "It goes all the way round the car"), item("wrap.Butterfly", "Blue butterfly", 4000, "They glow a little at night, or so it seems"), item("wrap.CoupeAnime", "Neon ronin", 2800, "He gave up the sword for a gearbox"), item("wrap.CoupeCute", "Bunny club", 2200, "Members get a carrot"), vip("wrap.Royal", "Royal", "Gold leaf and cherry blossom"),
} :: { Item }

-- What each wrap comes printed in. The same as INKS in tools/livery.py and truck_livery.py.
Catalog.inks = {
} :: { [string]: { Rgb } }

-- These are pictures in full colour. Only what is behind the drawing can be changed: Paint.base. They are in src/art, from tools/livery_pack.py, and server/Art sends them.
Catalog.printed = {
	["wrap.Royal"] = "Royal", ["wrap.Slash"] = "Slash", ["wrap.Samurai"] = "Samurai", ["wrap.Dragon"] = "Dragon", ["wrap.Butterfly"] = "Butterfly",
	["wrap.Sakura"] = "Sakura", ["wrap.Hazard"] = "Hazard", ["wrap.Neko"] = "Neko", ["wrap.Stripes"] = "Stripes", ["wrap.TwoTone"] = "TwoTone",
	["wrap.Project"] = "Project", ["wrap.Camo"] = "Camo", ["wrap.TruckTwoTone"] = "TruckTwoTone", ["wrap.TruckFlames"] = "TruckFlames", ["wrap.TruckBarn"] = "TruckBarn",
	["wrap.TruckDesert"] = "TruckDesert", ["wrap.TruckLowrider"] = "TruckLowrider", ["wrap.TruckRetro"] = "TruckRetro", ["wrap.TruckCamo"] = "TruckCamo", ["wrap.HatchTwoTone"] = "HatchTwoTone",
	["wrap.HatchStripes"] = "HatchStripes", ["wrap.HatchCheckers"] = "HatchCheckers", ["wrap.HatchRally"] = "HatchRally", ["wrap.HatchGold"] = "HatchGold", ["wrap.MuscleTwoTone"] = "MuscleTwoTone",
	["wrap.MuscleStripes"] = "MuscleStripes", ["wrap.MuscleHockey"] = "MuscleHockey", ["wrap.MuscleCheckers"] = "MuscleCheckers", ["wrap.MuscleGold"] = "MuscleGold", ["wrap.SuperTwoTone"] = "SuperTwoTone",
	["wrap.SuperStripes"] = "SuperStripes", ["wrap.SuperBlades"] = "SuperBlades", ["wrap.SuperRally"] = "SuperRally", ["wrap.SuperGold"] = "SuperGold", ["wrap.OffroadTwoTone"] = "OffroadTwoTone",
	["wrap.OffroadSafari"] = "OffroadSafari", ["wrap.OffroadRally"] = "OffroadRally", ["wrap.OffroadStripes"] = "OffroadStripes", ["wrap.OffroadGold"] = "OffroadGold", ["wrap.VanTwoTone"] = "VanTwoTone",
	["wrap.VanPanelled"] = "VanPanelled", ["wrap.VanStripes"] = "VanStripes", ["wrap.VanCheckers"] = "VanCheckers", ["wrap.VanGold"] = "VanGold", ["wrap.LorryTwoTone"] = "LorryTwoTone",
	["wrap.LorryHaul"] = "LorryHaul", ["wrap.LorryCheckers"] = "LorryCheckers", ["wrap.LorryStripes"] = "LorryStripes", ["wrap.LorryGold"] = "LorryGold", ["wrap.CruiserTwoTone"] = "CruiserTwoTone",
	["wrap.CruiserHockey"] = "CruiserHockey", ["wrap.CruiserStripes"] = "CruiserStripes", ["wrap.CruiserPanelled"] = "CruiserPanelled", ["wrap.CruiserGold"] = "CruiserGold", ["wrap.NeonBlades"] = "NeonBlades",
	["wrap.NeonTwoTone"] = "NeonTwoTone", ["wrap.NeonStripes"] = "NeonStripes", ["wrap.NeonRally"] = "NeonRally", ["wrap.NeonGold"] = "NeonGold", ["wrap.KeiTwoTone"] = "KeiTwoTone",
	["wrap.KeiPanelled"] = "KeiPanelled", ["wrap.KeiStripes"] = "KeiStripes", ["wrap.KeiCheckers"] = "KeiCheckers", ["wrap.KeiGold"] = "KeiGold", ["wrap.WagonTwoTone"] = "WagonTwoTone",
	["wrap.WagonPanelled"] = "WagonPanelled", ["wrap.WagonStripes"] = "WagonStripes", ["wrap.WagonHockey"] = "WagonHockey", ["wrap.WagonGold"] = "WagonGold", ["wrap.RallyRally"] = "RallyRally",
	["wrap.RallyTwoTone"] = "RallyTwoTone", ["wrap.RallyBlades"] = "RallyBlades", ["wrap.RallyStripes"] = "RallyStripes", ["wrap.RallyGold"] = "RallyGold", ["wrap.SedanTwoTone"] = "SedanTwoTone",
	["wrap.SedanBlades"] = "SedanBlades", ["wrap.SedanHockey"] = "SedanHockey", ["wrap.SedanStripes"] = "SedanStripes", ["wrap.SedanGold"] = "SedanGold", ["wrap.RoadsterTwoTone"] = "RoadsterTwoTone",
	["wrap.RoadsterStripes"] = "RoadsterStripes", ["wrap.RoadsterRally"] = "RoadsterRally", ["wrap.RoadsterBlades"] = "RoadsterBlades", ["wrap.RoadsterGold"] = "RoadsterGold", ["wrap.TaxiTwoTone"] = "TaxiTwoTone",
	["wrap.TaxiStripes"] = "TaxiStripes", ["wrap.TaxiHockey"] = "TaxiHockey", ["wrap.TaxiPanelled"] = "TaxiPanelled", ["wrap.TaxiGold"] = "TaxiGold",
	["wrap.CoupeAnime"] = "CoupeAnime", ["wrap.CoupeCute"] = "CoupeCute", ["wrap.TruckAnime"] = "TruckAnime", ["wrap.TruckCute"] = "TruckCute", ["wrap.HatchAnime"] = "HatchAnime",
	["wrap.HatchCute"] = "HatchCute", ["wrap.MuscleAnime"] = "MuscleAnime", ["wrap.MuscleCute"] = "MuscleCute", ["wrap.SuperAnime"] = "SuperAnime", ["wrap.SuperCute"] = "SuperCute",
	["wrap.OffroadAnime"] = "OffroadAnime", ["wrap.OffroadCute"] = "OffroadCute", ["wrap.VanAnime"] = "VanAnime", ["wrap.VanCute"] = "VanCute", ["wrap.LorryAnime"] = "LorryAnime",
	["wrap.LorryCute"] = "LorryCute", ["wrap.CruiserAnime"] = "CruiserAnime", ["wrap.CruiserCute"] = "CruiserCute", ["wrap.NeonAnime"] = "NeonAnime", ["wrap.NeonCute"] = "NeonCute",
	["wrap.KeiAnime"] = "KeiAnime", ["wrap.KeiCute"] = "KeiCute", ["wrap.WagonAnime"] = "WagonAnime", ["wrap.WagonCute"] = "WagonCute", ["wrap.RallyAnime"] = "RallyAnime",
	["wrap.RallyCute"] = "RallyCute", ["wrap.SedanAnime"] = "SedanAnime", ["wrap.SedanCute"] = "SedanCute", ["wrap.RoadsterAnime"] = "RoadsterAnime", ["wrap.RoadsterCute"] = "RoadsterCute",
	["wrap.TaxiAnime"] = "TaxiAnime", ["wrap.TaxiCute"] = "TaxiCute",
} :: { [string]: string }

-- No longer sold, and what it cost. Whoever still had one gets the money back the next time they play, see server/Save.
Catalog.retired = { ["wrap.Checkers"] = 1200 } :: { [string]: number }

-- Colours that cost nothing.
Catalog.colors = {
	{ "Fridge white", { 208, 206, 200 } }, { "Primer grey", { 138, 138, 134 } }, { "Asphalt", { 62, 63, 66 } }, { "Black", { 20, 20, 22 } },
	{ "Red", { 178, 26, 26 } }, { "Rust", { 150, 68, 32 } }, { "Orange", { 226, 102, 22 } }, { "Taxi yellow", { 236, 184, 28 } },
	{ "Lime", { 142, 184, 40 } }, { "Bottle green", { 24, 74, 50 } }, { "Mint", { 142, 202, 178 } }, { "Sky", { 104, 164, 206 } },
	{ "Blue", { 28, 72, 160 } }, { "Midnight", { 26, 32, 66 } }, { "Purple", { 92, 48, 130 } }, { "Pink", { 228, 118, 166 } },
} :: { { any } }

-- Any colour at all, for whoever has bought the mixer.
Catalog.mixer = item("mixer", "Colour mixer", 500, "Mix any colour, for every part of the car")

coupe.unseen = {}
coupe.show = { wrap = "wrap.Royal", wheels = "wheels.crown" }
coupe.paint = {
	body = { 208, 206, 200 }, rims = { 150, 151, 154 }, details = { 44, 44, 47 }, glow = { 255, 176, 92 }, under = { 20, 20, 22 },
	finish = "finish.gloss", wrap = "", ink1 = { 28, 28, 30 }, ink2 = { 196, 44, 36 }, base = { 20, 20, 22 },
}
-- A push bar takes the place of the bumper, and shows what was behind it. A supercharger does not fit under a whole hood.
coupe.derived = { ["bumper.front"] = true, ["bumper.none"] = true, ["panel.whole"] = true, ["panel.cut"] = true }
function coupe.mounted(parts, on)
	on[if (parts.bar or "") == "" then "bumper.front" else "bumper.none"] = true
	on[if parts.charger == "blower.roots" then "panel.cut" else "panel.whole"] = true
end
-- A splitter hangs from the bumper, a scoop sits where a supercharger comes out, and open trumpets have nothing to blow into.
function coupe.settle(parts, slot)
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

local truck = {} :: Book
truck.slots = {
	wheels = { id = "wheels", name = "Wheels", needed = "wheels.stock", items = {
		item("wheels.stock", "Factory six", 0), item("wheels.wagon", "Farm steel", 300, "Bent back straight more than once"), item("wheels.mags", "Slot mags", 900, "Straight out of the seventies"), item("wheels.brute", "Brute eight", 1500, "Fat forks and a row of rivets"), item("wheels.bead", "Beadlocks", 2100, "24 bolts hold the tyre on"), item("wheels.dually", "Big rig", 2600, "Deep, with ten holes, off a much bigger truck"), vip("wheels.saw", "Saw", "Nine teeth and a spike"),
	} },
	nose = { id = "nose", name = "Bumper", needed = "face.stock", items = {
		item("face.stock", "Chrome bumper", 0), item("nose.bull", "Bull bar", 700, "Over the bumper, up past the lamps"), item("nose.tube", "Desert tube", 1300, "Bent tube, three lamps and a skid plate"), item("nose.winch", "Winch bumper", 2200, "Folded steel, a winch and two hooks"),
	} },
	hood = { id = "hood", name = "Hood", items = { none("Flat hood"), item("hood.louvres", "Louvres", 400), item("hood.cowl", "Cowl scoop", 850, "Breathes from the foot of the windscreen") } },
	roof = { id = "roof", name = "Roof", items = { none("Bare roof"), item("roof.markers", "Marker lamps", 250, "Five small amber ones"), item("roof.bar", "Light bar", 900, "One long lamp across the roof"), item("roof.rack", "Roof rack", 1100, "With four lamps") } },
	steps = { id = "steps", name = "Steps", items = { none("No steps"), item("steps.tube", "Side tubes", 450), item("steps.board", "Running boards", 600) } },
	arches = { id = "arches", name = "Arches", needed = "arches.stock", items = { item("arches.stock", "Chrome lips", 0), item("arches.flares", "Bolt-on flares", 1300, "Wide, black and full of bolts") } },
	load = { id = "load", name = "Load", items = {
		none("Empty bed"), item("load.crates", "Crates", 100, "Seven of them, one on top"), item("load.barrels", "Barrels", 200, "Six, a third full"), item("load.logs", "Logs", 250, "Nine, stacked"), item("load.rubble", "Rubble", 300, "Half a ton of somebody's wall"), item("load.mixed", "Bit of everything", 350),
	} },
	bed = { id = "bed", name = "Bed", items = {
		none("Open bed"), item("bed.cover", "Hard cover", 700, "Shuts the bed, so nothing goes in"), item("bed.box", "Tool box", 650, "Takes the front of the bed"), item("bed.bar", "Sport bar", 1200, "With four lamps on it"), item("bed.wing", "Bed wing", 2400, "Nobody needs one on a pickup"),
	} },
	tow = { id = "tow", name = "Tow bar", items = { none("No tow bar"), item("tow.ball", "Tow ball", 350, "Hitch up a trailer at the workshop"), item("tow.pintle", "Drop hitch", 800, "Five heights, for serious trailers") } },
	seats = { id = "seats", name = "Seats", needed = "seats.bench", items = { item("seats.bench", "Soft seats", 0), item("seats.bucket", "Racing buckets", 1200, "One piece, no comfort") } },
	harness = { id = "harness", name = "Belts", items = { none("Stock belts"), item("belts.race", "Race harness", 350, "Needs the buckets") } },
	cage = { id = "cage", name = "Roll cage", items = { none("No cage"), item("cage.cab", "Cab cage", 950) } },
	plush = { id = "plush", name = "Passenger", items = { none("Nobody"), item("plush.dog", "Dashboard dog", 150, "Agrees with everything") } },
	charger = { id = "charger", name = "Boost", items = {
		none("No boost"), item("turbo.twins", "Twin turbos", 6500, "One small one on each side"), item("turbo.diesel", "Bucket turbo", 9000, "Slow to wake, then hold on"), item("blower.roots", "Supercharger", 9500, "Pull from the first rev, straight through the hood"),
	} },
	intake = { id = "intake", name = "Intake", needed = "air.stock", items = { item("air.stock", "Round air box", 0), item("air.cold", "Cold air pipe", 500, "You will hear it breathe"), item("air.snorkel", "Snorkel", 900, "Up the pillar, for rivers and for looks") } },
	exhaust = { id = "exhaust", name = "Exhaust", needed = "pipes.stock", items = {
		item("pipes.stock", "Stock pipe", 0), item("pipes.twin", "Dual twins", 1000, "Headers and four tips under the bumper"), item("pipes.side", "Side pipes", 2300, "Along the sills, right by your feet"), item("pipes.stacks", "Stacks", 2900, "Two chimneys through the bed"),
	} },
	cooling = coupe.slots.cooling,
	tune = coupe.slots.tune,
	drive = { id = "drive", name = "Drive", needed = "drive.rear", items = { item("drive.rear", "Rear wheels", 0, "Slides when you ask it to"), item("drive.all", "All four", 4800, "Pulls away harder and holds on longer") } },
	ride = { id = "ride", name = "Height", needed = "ride.stock", items = { item("ride.stock", "Stock height", 0), item("ride.low", "Lowered", 1100, "6 cm down and stiffer. Leans less"), item("ride.lift", "Lift kit", 1600, "8 cm up") } },
	nitro = coupe.slots.nitro,
} :: { [string]: Slot }
truck.pages = {
	{ id = "paint", name = "Paint", slots = {} }, { id = "wraps", name = "Wraps", slots = {} }, { id = "wheels", name = "Wheels", slots = { "wheels" } },
	{ id = "front", name = "Front", slots = { "nose", "hood", "roof" } }, { id = "sides", name = "Sides", slots = { "steps", "arches" } }, { id = "bed", name = "Bed", slots = { "load", "bed", "tow", "trailer" } },
	{ id = "cabin", name = "Cabin", slots = { "seats", "harness", "cage", "plush" } }, { id = "engine", name = "Engine", slots = { "charger", "intake", "exhaust", "cooling", "tune" } }, { id = "chassis", name = "Chassis", slots = { "drive", "ride", "nitro" } },
} :: { Page }
truck.wraps = {
	none("No wrap"), item("wrap.TruckBarn", "Rust rooster", 2600, "Up before you"), item("wrap.TruckTwoTone", "Dust devil", 1400, "There is sand in everything"), item("wrap.TruckRetro", "Sunset rows", 1500, "Same stripes as grandpa had"), item("wrap.TruckCamo", "Splinter", 1600, "They will see you anyway"), item("wrap.TruckDesert", "Dune runner", 2700, "No map, no problem"), item("wrap.TruckFlames", "Hellfire", 1500, "Keep the windows shut"), item("wrap.TruckAnime", "Storm rider", 2800, "The weather follows her"), item("wrap.TruckCute", "Little farm", 2200, "Mind the ducklings"), vip("wrap.TruckLowrider", "Candy rose", "Roses, gold and candy paint"),
} :: { Item }
truck.unseen = { ["drive.rear"] = true, ["ride.stock"] = true, ["ride.low"] = true, ["ride.lift"] = true, ["load.crates"] = true, ["load.barrels"] = true, ["load.logs"] = true, ["load.rubble"] = true, ["load.mixed"] = true }
truck.show = { wrap = "wrap.TruckLowrider", wheels = "wheels.saw" }
truck.paint = {
	body = { 26, 32, 66 }, rims = { 176, 178, 182 }, details = { 62, 63, 66 }, glow = { 255, 176, 92 }, under = { 20, 20, 22 },
	finish = "finish.gloss", wrap = "", ink1 = { 28, 28, 30 }, ink2 = { 196, 44, 36 }, base = { 20, 20, 22 },
}
truck.derived = { ["panel.whole"] = true, ["panel.cut"] = true }
function truck.mounted(parts, on)
	if parts.nose == "nose.bull" then
		on["face.stock"] = true
	end
	local isBlown = parts.charger == "blower.roots"
	on[if isBlown then "panel.cut" else "panel.whole"] = true
	if isBlown then
		-- It sits where the rest of the intake was, and draws straight from the open air.
		on[parts.intake or ""] = nil
	end
end
function truck.settle(parts, slot)
	if slot == "charger" and parts.charger == "blower.roots" then
		parts.hood = ""
	elseif slot == "hood" and parts.hood ~= "" and parts.charger == "blower.roots" then
		parts.charger = ""
	elseif slot == "seats" and parts.seats == "seats.bench" then
		parts.harness = ""
	elseif slot == "harness" and parts.harness ~= "" then
		parts.seats = "seats.bucket"
	elseif slot == "load" and parts.load ~= "" and parts.bed == "bed.cover" then
		parts.bed = ""
	elseif slot == "bed" then
		if parts.bed == "bed.cover" then
			parts.load = ""
		end
		if (parts.bed == "bed.cover" or parts.bed == "bed.box" or parts.bed == "bed.bar") and parts.exhaust == "pipes.stacks" then
			parts.exhaust = "pipes.stock"
		end
	elseif slot == "exhaust" and parts.exhaust == "pipes.stacks" and (parts.bed == "bed.cover" or parts.bed == "bed.box" or parts.bed == "bed.bar") then
		parts.bed = ""
	end
end

Catalog.books = { coupe = coupe, truck = truck } :: { [string]: Book }
for id, book in FleetBooks.build(coupe, truck) do
	Catalog.books[id] = book :: any
end
for id, inks in FleetBooks.inks do
	Catalog.inks[id] = inks
end
-- Whatever is towed. It brings a tow ball along if there is none, and has models of its own.
for id, book in Catalog.books do
	local isLorry = id == "lorry"
	if not book.slots.tow and not isLorry then
		continue
	end
	local items = { none("Nothing in tow") }
	for _, one in Trailers.list do
		if one.isSemi == isLorry then
			table.insert(items, item(one.id, one.name, one.price, one.note))
			book.unseen[one.id] = true
		end
	end
	book.slots.trailer = { id = "trailer", name = "Trailer", items = items }
	if not isLorry then
		local mounted = book.mounted
		book.mounted = function(parts, on)
			mounted(parts, on)
			if (parts.trailer or "") ~= "" and (parts.tow or "") == "" then
				on["tow.ball"] = true
			end
		end
	end
end
for id, book in Catalog.books do
	Mods.add(id, book)
	Fits.add(book)
end
-- Liveries of our own, which are pictures on Roblox. By the wrap's id: the number of the picture.
Catalog.pictures = {} :: { [string]: number }
function Catalog.addPictures(list: { CustomWraps.CustomWrap })
	for _, one in list do
		local book, id = Catalog.books[one.car], `wrap.{one.id}`
		if not book or not string.find(one.id, "^%w+$") or Catalog.pictures[id] or Catalog.printed[id] or Catalog.inks[id] or one.image <= 0 then
			warn(`Slipstream Streets: the livery "{one.id}" is left out. Check its car, that its id is letters and digits and not used twice, and its image.`)
			continue
		end
		Catalog.pictures[id] = one.image
		local new = item(id, one.name, math.max(0, math.floor(one.price)), one.note)
		table.insert(book.wraps, 2, new) -- right after "No wrap"
		if book.items then
			book.items[id] = new
		end
	end
end
Catalog.addPictures(CustomWraps)

for _, book in Catalog.books do
	book.items, book.slotOf = { [Catalog.mixer.id] = Catalog.mixer }, {}
	for name, slot in book.slots do
		for _, thing in slot.items do
			if thing.id ~= "" then
				book.items[thing.id] = thing
				book.slotOf[thing.id] = name
			end
		end
	end
	for _, list in { Catalog.finishes, book.wraps } do
		for _, thing in list do
			if thing.id ~= "" then
				book.items[thing.id] = thing
			end
		end
	end
end

function Catalog.book(car: string?): Book
	return Catalog.books[car or "coupe"] or coupe
end

-- What is bought once for every car: finishes, the colour mixer, toys, lights and the light trailers.
function Catalog.isShared(id: string): boolean
	return id == Catalog.mixer.id or string.find(id, "^finish%.") ~= nil or string.find(id, "^trailer%.") ~= nil or Mods.isShared(id)
end

local function copyOf(paint: Paint): Paint
	local new: any = {}
	for key, value in paint :: any do
		new[key] = if type(value) == "table" then table.clone(value) else value
	end
	return new
end

-- A car as it comes: plain, and a little tired.
function Catalog.new(car: string?): Garage
	local id = if car and Catalog.books[car] then car else "coupe"
	local book = Catalog.books[id]
	local parts = {}
	for name, slot in book.slots do
		parts[name] = slot.needed or ""
	end
	return { car = id, parts = parts, paint = copyOf(book.paint), owned = {}, passes = {}, wear = Wear.read(nil) }
end

function Catalog.find(garage: Garage, id: string): Item?
	return Catalog.book(garage.car).items[id]
end

function Catalog.owns(garage: Garage, id: string): boolean
	local thing = Catalog.find(garage, id)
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

local COLORS = { "body", "rims", "details", "glow", "under", "ink1", "ink2", "base" }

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
	local fresh: any = Catalog.book(garage.car).paint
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
function Catalog.read(saved: any, passes: any, car: string?): Garage
	local garage = Catalog.new(car)
	local book = Catalog.book(garage.car)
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
			if has == true and book.items[id] then
				garage.owned[id] = true
			end
		end
	end
	if type(saved.parts) == "table" then
		for name in book.slots do
			local id = saved.parts[name]
			if type(id) == "string" then
				Catalog.fit(garage, name, id)
			end
		end
	end
	garage.paint = Catalog.paint(garage, saved.paint)
	garage.setup = Setup.read(saved.setup)
	garage.wear = Wear.read(saved.wear)
	return garage
end

-- Everything that is on the car with these parts, with what comes along by itself.
function Catalog.mounted(car: string, parts: { [string]: string }): { [string]: boolean }
	local on = {}
	for _, id in parts do
		on[id] = true
	end
	Catalog.book(car).mounted(parts, on)
	return on
end

-- Takes off what cannot go together with what was put on last. slot: where that is.
function Catalog.settle(car: string, parts: { [string]: string }, slot: string)
	Catalog.book(car).settle(parts, slot)
end

-- Puts a part on, if it is owned and belongs there.
function Catalog.fit(garage: Garage, slot: string, id: string): boolean
	local book = Catalog.book(garage.car)
	local place = book.slots[slot]
	if not place or not Catalog.owns(garage, id) or (id == "" and place.needed) or (id ~= "" and book.slotOf[id] ~= slot) then
		return false
	end
	garage.parts[slot] = id
	book.settle(garage.parts, slot)
	return true
end

-- Returns whether it was bought, and what it cost.
function Catalog.buy(garage: Garage, cash: number, id: string): (boolean, number)
	local thing = Catalog.find(garage, id)
	if not thing or thing.pass or Catalog.owns(garage, id) or cash < thing.price then
		return false, 0
	end
	garage.owned[id] = true
	return true, thing.price
end

return Catalog

--!strict
-- What the garage does for the cars that came after the coupe and the pickup. Catalog reads it. They share many parts, so
-- each book only says which shelves it has and what is its own.
local FleetBooks = {}

type Item = { id: string, name: string, price: number, note: string?, pass: string? }
type Slot = { id: string, name: string, needed: string?, items: { Item } }

local function item(id: string, name: string, price: number, note: string?): Item
	return { id = id, name = name, price = price, note = note }
end
local function none(name: string): Item
	return item("", name, 0)
end
local function vip(id: string, name: string, note: string): Item
	return { id = id, name = name, price = 0, note = note, pass = "vip" }
end

local DARK, RED, GOLD, CREAM = { 28, 28, 30 }, { 196, 44, 36 }, { 204, 160, 72 }, { 214, 206, 188 }
local ORANGE, YELLOW = { 226, 102, 22 }, { 236, 184, 28 }

-- The same as LIST in tools/fleet_livery.py.
FleetBooks.inks = {
	["wrap.HatchTwoTone"] = { DARK, ORANGE }, ["wrap.HatchStripes"] = { DARK, RED }, ["wrap.HatchCheckers"] = { DARK, YELLOW }, ["wrap.HatchRally"] = { { 28, 72, 160 }, YELLOW }, ["wrap.HatchGold"] = { DARK, GOLD },
	["wrap.MuscleTwoTone"] = { CREAM, DARK }, ["wrap.MuscleHockey"] = { DARK, ORANGE }, ["wrap.MuscleCheckers"] = { DARK, RED }, ["wrap.MuscleGold"] = { DARK, GOLD },
	["wrap.SuperTwoTone"] = { DARK, { 104, 164, 206 } }, ["wrap.SuperStripes"] = { DARK, { 214, 62, 40 } }, ["wrap.SuperBlades"] = { DARK, { 226, 74, 128 } }, ["wrap.SuperRally"] = { DARK, { 142, 184, 40 } }, ["wrap.SuperGold"] = { DARK, GOLD },
	["wrap.OffroadTwoTone"] = { CREAM, DARK }, ["wrap.OffroadSafari"] = { DARK, DARK }, ["wrap.OffroadRally"] = { { 150, 68, 32 }, YELLOW }, ["wrap.OffroadStripes"] = { DARK, ORANGE }, ["wrap.OffroadGold"] = { DARK, GOLD },
	["wrap.VanTwoTone"] = { { 62, 63, 66 }, CREAM }, ["wrap.VanStripes"] = { DARK, RED }, ["wrap.VanCheckers"] = { DARK, YELLOW }, ["wrap.VanGold"] = { DARK, GOLD },
	["wrap.CruiserTwoTone"] = { CREAM, DARK }, ["wrap.CruiserHockey"] = { GOLD, CREAM }, ["wrap.CruiserStripes"] = { DARK, GOLD }, ["wrap.CruiserGold"] = { DARK, GOLD },
	["wrap.NeonTwoTone"] = { DARK, { 92, 48, 130 } }, ["wrap.NeonStripes"] = { DARK, { 60, 220, 230 } }, ["wrap.NeonRally"] = { DARK, { 142, 184, 40 } }, ["wrap.NeonGold"] = { DARK, GOLD },
	["wrap.KeiGold"] = { DARK, GOLD },
	["wrap.WagonGold"] = { DARK, GOLD },
	["wrap.RallyGold"] = { DARK, GOLD },
	["wrap.SedanGold"] = { DARK, GOLD },
	["wrap.RoadsterGold"] = { DARK, GOLD },
	["wrap.TaxiGold"] = { DARK, GOLD },
	["wrap.LorryTwoTone"] = { CREAM, DARK }, ["wrap.LorryHaul"] = { { 26, 32, 66 }, ORANGE }, ["wrap.LorryCheckers"] = { DARK, RED }, ["wrap.LorryStripes"] = { DARK, RED }, ["wrap.LorryGold"] = { DARK, GOLD },
} :: { [string]: { { number } } }

local WRAPS: { [string]: { Item } } = {
	hatch = { item("wrap.HatchTwoTone", "Blockout", 1400, "Tape still on"), item("wrap.HatchStripes", "Quick lines", 1500, "Worth a tenth, surely"), item("wrap.HatchCheckers", "Tape deck", 2600, "Rewind with a pencil"), item("wrap.HatchRally", "Gravel girl", 2700, "Pebbles in both shoes"), item("wrap.HatchAnime", "Backstreet boy", 2800, "He knows every shortcut"), item("wrap.HatchCute", "Frog pond", 2200, "Ribbit means go") },
	muscle = { item("wrap.MuscleTwoTone", "Smoke show", 1400, "It is only paint. Mostly"), item("wrap.MuscleStripes", "Blackout", 1500, "Two stripes, one opinion"), item("wrap.MuscleHockey", "Thunder girl", 2600, "You see her first, then you hear her"), item("wrap.MuscleCheckers", "Wall of noise", 1700, "The quiet version was not available"), item("wrap.MuscleAnime", "Red devil", 2800, "Horns on, gloves off"), item("wrap.MuscleCute", "Teddy tough", 2200, "Soft inside") },
	super = { item("wrap.SuperTwoTone", "Aero lines", 1400, "This is what air looks like"), item("wrap.SuperStripes", "Shock wave", 1500, "It starts at the front wheels"), item("wrap.SuperBlades", "Cyber blade", 2600, "She sheathed it for the photo"), item("wrap.SuperRally", "Paint storm", 1700, "Do not lean on it"), item("wrap.SuperAnime", "Star pilot", 2800, "Cleared for takeoff"), item("wrap.SuperCute", "Unicorn dash", 2200, "Runs on glitter") },
	offroad = { item("wrap.OffroadTwoTone", "High ground", 1400, "You are here"), item("wrap.OffroadSafari", "Jungle run", 1500, "Something is looking back"), item("wrap.OffroadRally", "Mud monster", 2600, "He only wants a hug"), item("wrap.OffroadStripes", "Trail girl", 2700, "Turn left at the big pine"), item("wrap.OffroadAnime", "Forest spirit", 2800, "He moved in with the car"), item("wrap.OffroadCute", "Mushroom camp", 2200, "Tents for two centimetres") },
	van = { item("wrap.VanTwoTone", "Night bus", 1400, "Last stop, everybody"), item("wrap.VanPanelled", "Snack run", 2500, "Extra dumplings"), item("wrap.VanStripes", "School of speed", 1600, "Seat belts, children"), item("wrap.VanCheckers", "Live tour", 2700, "She is with the van"), item("wrap.VanAnime", "Magic hour", 2800, "Sparkles are standard"), item("wrap.VanCute", "Penguin school", 2200, "Everybody holds hands") },
	cruiser = { item("wrap.CruiserTwoTone", "Velvet night", 1400, "Please do not touch"), item("wrap.CruiserHockey", "Midnight lady", 2500, "She does not wait for lights"), item("wrap.CruiserStripes", "Silver wave", 1600, "Money, in a line"), item("wrap.CruiserPanelled", "Koi pond", 2700, "They swim faster on the highway"), item("wrap.CruiserAnime", "Vampire count", 2800, "Invites himself in"), item("wrap.CruiserCute", "Tea party", 2200, "Little finger out") },
	neon = { item("wrap.NeonBlades", "Data stream", 1400, "Buffering is over"), item("wrap.NeonTwoTone", "Android", 2500, "She read the manual"), item("wrap.NeonStripes", "Pulse", 1600, "It goes with the bass"), item("wrap.NeonRally", "Glitch tag", 1700, "Not a bug"), item("wrap.NeonAnime", "Night signal", 2800, "She answers in light"), item("wrap.NeonCute", "Pixel pets", 2200, "Feed them twice a day") },
	kei = { item("wrap.KeiTwoTone", "Bento", 2400, "Lunch is on the move"), item("wrap.KeiPanelled", "Cat shop", 2500, "Closed for naps"), item("wrap.KeiStripes", "Candy pop", 1600, "Zero grams of sense"), item("wrap.KeiCheckers", "Pocket racer", 2700, "Small car, big plans"), item("wrap.KeiAnime", "Corner bakery", 2800, "Up since four"), item("wrap.KeiCute", "Chick parade", 2200, "Peep if you love speed") },
	wagon = { item("wrap.WagonTwoTone", "Wave rider", 1400, "Boards go on the rails"), item("wrap.WagonPanelled", "Dog day", 2500, "Head out of the window"), item("wrap.WagonStripes", "Night mission", 1600, "Nobody suspects a wagon"), item("wrap.WagonHockey", "Wolf girl", 2700, "The heater is broken, she is fine"), item("wrap.WagonAnime", "Long way home", 2800, "Somebody left the light on"), item("wrap.WagonCute", "Otter river", 2200, "Never let go") },
	rally = { item("wrap.RallyRally", "Stage hero", 1400, "Mud not included"), item("wrap.RallyTwoTone", "Snow stage", 1500, "Studs recommended"), item("wrap.RallyBlades", "Co-driver", 2600, "She said left"), item("wrap.RallyStripes", "Flying mud", 1700, "Wash it and it stays"), item("wrap.RallyAnime", "Snow fox", 2800, "Faster than her tracks"), item("wrap.RallyCute", "Hamster power", 2200, "One hamster, all wheels") },
	sedan = { item("wrap.SedanTwoTone", "Mountain ghost", 2400, "First at every hairpin"), item("wrap.SedanBlades", "Drift queen", 2500, "She has not looked ahead in years"), item("wrap.SedanHockey", "Sideways", 1600, "Best read at an angle"), item("wrap.SedanStripes", "Tagged", 1700, "Nobody saw who did it"), item("wrap.SedanAnime", "Moon blade", 2800, "He only drives at night"), item("wrap.SedanCute", "Panda nap", 2200, "Five more minutes") },
	roadster = { item("wrap.RoadsterTwoTone", "Sea breeze", 1400, "Smells of salt"), item("wrap.RoadsterStripes", "Summer drive", 2500, "The long way round"), item("wrap.RoadsterRally", "Old school", 1600, "Your uncle nods"), item("wrap.RoadsterBlades", "Splash", 1700, "Freshly squeezed"), item("wrap.RoadsterAnime", "Sun chaser", 2800, "She is winning"), item("wrap.RoadsterCute", "Ice cream sea", 2200, "Melts at sixty") },
	taxi = { item("wrap.TaxiTwoTone", "Rush hour", 1400, "Everybody goes at once"), item("wrap.TaxiStripes", "Dispatch", 2500, "Two minutes away, always"), item("wrap.TaxiHockey", "Fare play", 2600, "Exact change only"), item("wrap.TaxiPanelled", "City map", 1700, "She knows a shortcut"), item("wrap.TaxiAnime", "Last fare", 2800, "He never asks where to"), item("wrap.TaxiCute", "Duck taxi", 2200, "Quack once for the airport") },
	lorry = { item("wrap.LorryTwoTone", "Long haul", 1400, "Coast to coast"), item("wrap.LorryHaul", "Highway queen", 2500, "Eighteen wheels in spirit"), item("wrap.LorryStripes", "Overnight express", 1700, "There by breakfast"), item("wrap.LorryCheckers", "Street freight", 1600, "Handle with style"), item("wrap.LorryAnime", "Iron captain", 2800, "He brakes for nobody"), item("wrap.LorryCute", "Sleepy whale", 2200, "Quiet, he is on the night shift") },
}

local FRONT = {
	bar = { id = "bar", name = "Push bar", items = { none("No bar"), item("bar.hoop", "Hoop bar", 450, "One loop and a rail"), item("bar.lamps", "Lamp bar", 1100, "A wide loop with two spots") } },
	splitter = { id = "splitter", name = "Splitter", items = { none("No splitter"), item("splitter.lip", "Chin lip", 300), item("splitter.race", "Race splitter", 900, "A flat blade on two rods") } },
	hood = { id = "hood", name = "Hood", items = { none("Flat hood"), item("hood.vents", "Vents", 350), item("hood.scoop", "Scoop", 800) } },
	fenders = { id = "fenders", name = "Fenders", items = { none("Stock fenders"), item("fenders.flares", "Bolt-on flares", 1400, "Cut, drilled and bolted") } },
	skirts = { id = "skirts", name = "Side skirts", items = { none("No skirts"), item("skirts.street", "Street skirts", 700) } },
	steps = { id = "steps", name = "Steps", items = { none("No steps"), item("steps.tube", "Side tubes", 450) } },
	spoiler = { id = "spoiler", name = "Spoiler", items = { none("No spoiler"), item("spoiler.lip", "Lip", 500, "Painted with the body"), item("spoiler.street", "Street wing", 900), item("spoiler.gt", "GT wing", 2200, "Wide, with end plates") } },
	diffuser = { id = "diffuser", name = "Diffuser", items = { none("Stock panel"), item("diffuser.race", "Finned tray", 850) } },
	tow = { id = "tow", name = "Tow bar", items = { none("No tow bar"), item("tow.ball", "Tow ball", 350, "Hitch up a trailer at the workshop") } },
	roof = { id = "roof", name = "Roof", items = { none("Bare roof"), item("roof.rack", "Roof rack", 600), item("roof.box", "Roof box", 750, "For skis, or so they say"), item("roof.bar", "Light bar", 900, "One long lamp across the roof") } },
	cage = { id = "cage", name = "Roll cage", items = { none("No cage"), item("cage.half", "Half cage", 950) } },
	harness = { id = "harness", name = "Belts", items = { none("Stock belts"), item("harness.race", "Race harness", 350) } },
	plush = { id = "plush", name = "Passenger", items = { none("Nobody"), item("plush.dog", "Dashboard dog", 150, "Agrees with everything") } },
	ride = { id = "ride", name = "Height", needed = "ride.stock", items = { item("ride.stock", "Stock height", 0), item("ride.low", "Lowered", 1100, "5 cm down and stiffer. Leans less"), item("ride.lift", "Lifted", 1300, "8 cm up") } },
} :: { [string]: Slot }

local function drives(own: string, name: string): Slot
	return { id = "drive", name = "Drive", needed = own, items = { item(own, name, 0), item("drive.all", "All four", 5200, "Pulls away harder and holds on longer") } }
end

local function exhaust(...: Item): Slot
	return { id = "exhaust", name = "Exhaust", needed = "exhaust.stock", items = { item("exhaust.stock", "Stock pipes", 0), ... } }
end

type Row = { glow: { number }?, isMid: boolean?, hasNoRoof: boolean?, slots: { [string]: Slot }, front: { string }, sides: { string }, rear: { string }, roof: { string }?, chassis: { string }, body: { number }, engine: string, rims: string }

local ROWS: { [string]: Row } = {
	hatch = {
		engine = "coupe", rims = "coupe", body = { 226, 102, 22 },
		front = { "bar", "splitter", "hood", "roof" }, sides = { "fenders", "skirts" }, rear = { "spoiler", "diffuser", "tow", "trailer" }, chassis = { "drive", "ride", "nitro" },
		slots = { drive = drives("drive.front", "Front wheels"), exhaust = exhaust(item("exhaust.sport", "Centre twins", 800), item("exhaust.big", "Cannon", 1100, "One very big pipe")) },
	},
	muscle = {
		engine = "truck", rims = "coupe", body = { 28, 72, 160 },
		front = { "bar", "splitter", "hood" }, sides = { "fenders", "skirts" }, rear = { "spoiler", "louvers", "diffuser", "tow", "trailer" }, chassis = { "drive", "ride", "nitro" },
		slots = {
			drive = drives("drive.rear", "Rear wheels"), louvers = { id = "louvers", name = "Louvers", items = { none("Bare window"), item("louvers.rear", "Window slats", 750, "You did not need to see behind you") } },
			exhaust = exhaust(item("exhaust.dual", "Dual twins", 1000), item("exhaust.side", "Side pipes", 2300, "Along the sills, right by your feet")),
		},
	},
	cruiser = {
		engine = "truck", rims = "coupe", body = { 46, 14, 34 },
		front = { "bar", "splitter", "hood" }, sides = { "fenders", "skirts" }, rear = { "spoiler", "diffuser", "tow", "trailer" }, chassis = { "drive", "ride", "nitro" },
		slots = { drive = drives("drive.rear", "Rear wheels"), exhaust = exhaust(item("exhaust.dual", "Dual twins", 1000), item("exhaust.side", "Side pipes", 2300, "Chrome, along the sills")) },
	},
	neon = {
		engine = "truck", rims = "coupe", body = { 24, 24, 34 }, glow = { 60, 220, 230 }, isMid = true,
		front = { "splitter", "hood" }, sides = { "fenders", "skirts" }, rear = { "spoiler", "diffuser" }, chassis = { "drive", "ride", "nitro" },
		slots = { drive = drives("drive.rear", "Rear wheels"), exhaust = exhaust(item("exhaust.center", "Centre three", 1900), item("exhaust.high", "High twins", 2600, "Up between the lamps, burnt blue")) },
	},
	super = {
		isMid = true, engine = "truck", rims = "coupe", body = { 178, 26, 26 },
		front = { "splitter", "hood", "roof" }, sides = { "fenders", "skirts" }, rear = { "spoiler", "diffuser" }, chassis = { "drive", "ride", "nitro" },
		slots = {
			drive = drives("drive.rear", "Rear wheels"), roof = { id = "roof", name = "Roof", items = { none("Bare roof"), item("roof.scoop", "Roof scoop", 1800, "Feeds the engine behind you") } },
			exhaust = exhaust(item("exhaust.center", "Centre three", 1900), item("exhaust.high", "High twins", 2600, "Up between the lamps, burnt blue")),
		},
	},
	offroad = {
		engine = "truck", rims = "truck", body = { 104, 98, 72 },
		front = { "bar", "hood", "roof" }, sides = { "fenders", "steps" }, rear = { "spoiler", "tow", "trailer" }, chassis = { "ride", "nitro" },
		slots = { exhaust = exhaust(item("exhaust.dual", "Twins", 900), item("exhaust.side", "Side pipes", 1900, "Out in front of the rear wheels")) },
	},
	van = {
		engine = "coupe", rims = "coupe", body = { 150, 160, 170 },
		front = { "bar", "splitter", "hood", "roof" }, sides = { "fenders", "skirts" }, rear = { "spoiler", "diffuser", "tow", "trailer" }, chassis = { "drive", "ride", "nitro" },
		slots = { drive = drives("drive.front", "Front wheels"), exhaust = exhaust(item("exhaust.sport", "Side twins", 800), item("exhaust.big", "Cannon", 1100, "The school run will never be the same")) },
	},
	kei = {
		engine = "coupe", rims = "coupe", body = { 142, 202, 178 },
		front = { "bar", "splitter", "hood", "roof" }, sides = { "fenders", "skirts" }, rear = { "spoiler", "diffuser", "tow", "trailer" }, chassis = { "drive", "ride", "nitro" },
		slots = { drive = drives("drive.front", "Front wheels"), exhaust = exhaust(item("exhaust.sport", "Centre twins", 600), item("exhaust.big", "Cannon", 900, "Wider than the engine")) },
	},
	wagon = {
		engine = "truck", rims = "coupe", body = { 24, 74, 50 },
		front = { "bar", "splitter", "hood" }, sides = { "fenders", "skirts" }, rear = { "spoiler", "diffuser", "tow", "trailer" }, chassis = { "ride", "nitro" },
		slots = { exhaust = exhaust(item("exhaust.dual", "Dual twins", 1000), item("exhaust.big", "Cannon", 1200, "There goes the disguise")) },
	},
	rally = {
		engine = "coupe", rims = "coupe", body = { 28, 72, 160 },
		front = { "pod", "splitter", "hood", "top" }, sides = { "fenders", "skirts" }, rear = { "spoiler", "diffuser", "tow", "trailer" }, chassis = { "ride", "nitro" },
		slots = {
			pod = { id = "pod", name = "Lamp pod", needed = "pod.four", items = { item("pod.four", "Four lamps", 0, "For stages at night"), item("pod.none", "No lamps", 0) } },
			top = { id = "top", name = "Roof scoop", needed = "top.scoop", items = { item("top.scoop", "Roof scoop", 0, "Fresh air for the driver"), item("top.none", "Bare roof", 0) } },
			exhaust = exhaust(item("exhaust.sport", "Centre twins", 800), item("exhaust.big", "Cannon", 1100, "Pops when you lift")),
		},
	},
	sedan = {
		engine = "coupe", rims = "coupe", body = { 208, 206, 200 },
		front = { "bar", "splitter", "hood" }, sides = { "fenders", "skirts" }, rear = { "spoiler", "diffuser", "tow", "trailer" }, chassis = { "drive", "ride", "nitro" },
		slots = { drive = drives("drive.rear", "Rear wheels"), exhaust = exhaust(item("exhaust.sport", "Side twins", 800), item("exhaust.big", "Cannon", 1100, "The neighbours know when you are home")) },
	},
	roadster = {
		engine = "coupe", rims = "coupe", body = { 178, 26, 26 }, hasNoRoof = true,
		front = { "bar", "splitter", "hood" }, sides = { "fenders", "skirts" }, rear = { "spoiler", "diffuser", "tow", "trailer" }, chassis = { "ride", "nitro" },
		slots = { exhaust = exhaust(item("exhaust.sport", "Centre twins", 800), item("exhaust.big", "Cannon", 1100, "Nothing between you and it")) },
	},
	taxi = {
		engine = "truck", rims = "coupe", body = { 236, 184, 28 },
		front = { "bar", "splitter", "hood", "top" }, sides = { "band", "fenders", "skirts" }, rear = { "spoiler", "diffuser", "tow", "trailer" }, chassis = { "drive", "ride", "nitro" },
		slots = {
			drive = drives("drive.rear", "Rear wheels"),
			band = { id = "band", name = "Side band", needed = "band.squares", items = { item("band.squares", "Checkers", 0, "So they know what you are"), item("band.none", "Bare sides", 0, "For wraps with a picture on the doors") } },
			top = { id = "top", name = "Roof sign", needed = "top.taxi", items = { item("top.taxi", "Taxi sign", 0, "Somebody will wave"), item("top.none", "Bare roof", 0, "Off duty") } },
			exhaust = exhaust(item("exhaust.dual", "Duals", 900), item("exhaust.big", "Cannon", 1100, "Tips are down")),
		},
	},
	lorry = {
		engine = "truck", rims = "truck", body = { 178, 26, 26 },
		front = { "bar", "visor", "horns" }, sides = { "fairing", "roof" }, rear = { "trailer" }, chassis = { "nitro" },
		slots = {
			roof = { id = "roof", name = "Roof", items = { none("Bare roof"), item("fairing.roof", "Air deflector", 2400, "Painted with the cab"), item("roof.bar", "Light bar", 900) } },
			fairing = { id = "fairing", name = "Side panels", items = { none("Bare tanks"), item("fairing.side", "Side panels", 1600, "Over the tanks, painted with the cab") } },
			visor = { id = "visor", name = "Sun visor", items = { none("No visor"), item("visor.sun", "Sun visor", 600, "With five small lamps") } },
			horns = { id = "horns", name = "Horns", items = { none("Horn inside"), item("horns.air", "Roof horns", 700, "Two chrome trumpets") } },
			exhaust = exhaust(item("exhaust.stack", "One stack", 1500, "Up behind the cab"), item("exhaust.stacks", "Big twins", 3200, "Two chimneys, thicker than your leg")),
		},
	},
}

local TITLES = { front = "Front", sides = "Sides", rear = "Rear" }

-- coupe, truck: the books of the first two, for the wheels and engines they lend.
function FleetBooks.build(coupe: any, truck: any): { [string]: any }
	local books: { [string]: any } = {}
	for car, row in ROWS do
		local isV8 = row.engine == "truck"
		local lender = if isV8 then truck else coupe
		local slots: { [string]: Slot } = {}
		for _, list: { string } in { row.front, row.sides, row.rear, row.chassis } do
			for _, name in list do
				slots[name] = row.slots[name] or FRONT[name] -- trailers are added by the catalog
			end
		end
		slots.exhaust, slots.nitro = row.slots.exhaust, coupe.slots.nitro
		slots.wheels = (if row.rims == "truck" then truck else coupe).slots.wheels
		slots.harness, slots.plush = FRONT.harness, FRONT.plush
		if car ~= "lorry" and not row.hasNoRoof then
			slots.cage = FRONT.cage
		end
		slots.charger, slots.intake, slots.cooling, slots.tune = lender.slots.charger, lender.slots.intake, coupe.slots.cooling, coupe.slots.tune
		if isV8 then
			slots.intake = { id = "intake", name = "Intake", needed = "air.stock", items = { item("air.stock", "Round air box", 0), item("air.cold", "Cold air pipe", 500, "You will hear it breathe") } }
		end
		if car == "lorry" then
			slots.charger = { id = "charger", name = "Boost", items = { none("One turbo"), item("turbo.twins", "Twin turbos", 6500, "One small one on each side"), item("turbo.diesel", "Bucket turbo", 9000, "Slow to wake, then hold on") } }
		end
		local pages = { { id = "paint", name = "Paint", slots = {} :: { string } }, { id = "wraps", name = "Wraps", slots = {} :: { string } }, { id = "wheels", name = "Wheels", slots = { "wheels" } } }
		for _, id: string in { "front", "sides", "rear" } do
			table.insert(pages, { id = id, name = (if car == "lorry" and id == "rear" then "Trailer" else TITLES[id]) :: string, slots = (row :: any)[id] })
		end
		table.insert(pages, { id = "cabin", name = "Cabin", slots = if car == "lorry" or row.hasNoRoof then { "harness", "plush" } else { "cage", "harness", "plush" } })
		table.insert(pages, { id = "engine", name = "Engine", slots = { "charger", "intake", "exhaust", "cooling", "tune" } })
		table.insert(pages, { id = "chassis", name = "Chassis", slots = row.chassis })

		local title = string.upper(string.sub(car, 1, 1)) .. string.sub(car, 2)
		local wraps = { none("No wrap") }
		for _, one in WRAPS[car] do
			table.insert(wraps, one)
		end
		table.insert(wraps, vip(`wrap.{title}Gold`, "Gold leaf", "Fine lines, by hand"))
		books[car] = {
			slots = slots, pages = pages, wraps = wraps,
			unseen = { ["drive.rear"] = true, ["drive.front"] = true, ["ride.stock"] = true, ["ride.low"] = true, ["ride.lift"] = true, ["pod.none"] = true, ["top.none"] = true, ["band.none"] = true },
			derived = { ["panel.whole"] = true, ["panel.cut"] = true, ["plate.front"] = true },
			show = { wrap = `wrap.{title}Gold`, wheels = if row.rims == "truck" then "wheels.saw" else "wheels.crown" },
			paint = {
				body = row.body, rims = { 150, 151, 154 }, details = { 44, 44, 47 }, glow = row.glow or { 255, 176, 92 }, under = { 20, 20, 22 },
				finish = "finish.gloss", wrap = "", ink1 = { 28, 28, 30 }, ink2 = { 196, 44, 36 }, base = { 20, 20, 22 },
			},
			mounted = function(parts: { [string]: string }, on: { [string]: boolean })
				local isBlown = parts.charger == "blower.roots"
				on["plate.front"] = true
				on[if isBlown then "panel.cut" else "panel.whole"] = true
				if isBlown and isV8 then
					on[parts.intake or ""] = nil -- it sits where the air box was
				end
			end,
			settle = function(parts: { [string]: string }, slot: string)
				if slot == "charger" and parts.charger ~= "" then
					if parts.intake == "intake.trumpets" then
						parts.intake = "intake.stock"
					end
					-- Behind the seats it has nothing to do with the hood.
					if parts.charger == "blower.roots" and parts.hood == "hood.scoop" and not row.isMid then
						parts.hood = ""
					end
				elseif slot == "intake" and parts.intake == "intake.trumpets" then
					parts.charger = ""
				elseif slot == "hood" and parts.hood == "hood.scoop" and parts.charger == "blower.roots" and not row.isMid then
					parts.charger = ""
				elseif slot == "bar" and parts.bar ~= "" and parts.splitter == "splitter.race" then
					parts.splitter = ""
				elseif slot == "splitter" and parts.splitter == "splitter.race" and parts.bar then
					parts.bar = ""
				end
			end,
		}
	end
	return books
end

return FleetBooks

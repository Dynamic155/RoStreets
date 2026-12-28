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
	["wrap.MuscleTwoTone"] = { CREAM, DARK }, ["wrap.MuscleStripes"] = { { 208, 206, 200 }, { 178, 26, 26 } }, ["wrap.MuscleHockey"] = { DARK, ORANGE }, ["wrap.MuscleCheckers"] = { DARK, RED }, ["wrap.MuscleGold"] = { DARK, GOLD },
	["wrap.SuperTwoTone"] = { DARK, { 104, 164, 206 } }, ["wrap.SuperStripes"] = { DARK, { 214, 62, 40 } }, ["wrap.SuperBlades"] = { DARK, { 226, 74, 128 } }, ["wrap.SuperRally"] = { DARK, { 142, 184, 40 } }, ["wrap.SuperGold"] = { DARK, GOLD },
	["wrap.OffroadTwoTone"] = { CREAM, DARK }, ["wrap.OffroadSafari"] = { DARK, DARK }, ["wrap.OffroadRally"] = { { 150, 68, 32 }, YELLOW }, ["wrap.OffroadStripes"] = { DARK, ORANGE }, ["wrap.OffroadGold"] = { DARK, GOLD },
	["wrap.VanTwoTone"] = { { 62, 63, 66 }, CREAM }, ["wrap.VanPanelled"] = { { 92, 48, 30 }, { 150, 92, 52 } }, ["wrap.VanStripes"] = { DARK, RED }, ["wrap.VanCheckers"] = { DARK, YELLOW }, ["wrap.VanGold"] = { DARK, GOLD },
	["wrap.CruiserTwoTone"] = { CREAM, DARK }, ["wrap.CruiserHockey"] = { GOLD, CREAM }, ["wrap.CruiserStripes"] = { DARK, GOLD }, ["wrap.CruiserPanelled"] = { { 92, 48, 30 }, { 150, 92, 52 } }, ["wrap.CruiserGold"] = { DARK, GOLD },
	["wrap.NeonBlades"] = { { 60, 220, 230 }, { 226, 74, 128 } }, ["wrap.NeonTwoTone"] = { DARK, { 92, 48, 130 } }, ["wrap.NeonStripes"] = { DARK, { 60, 220, 230 } }, ["wrap.NeonRally"] = { DARK, { 142, 184, 40 } }, ["wrap.NeonGold"] = { DARK, GOLD },
	["wrap.KeiTwoTone"] = { { 214, 206, 188 }, { 150, 92, 52 } }, ["wrap.KeiPanelled"] = { { 92, 48, 30 }, { 150, 92, 52 } }, ["wrap.KeiStripes"] = { { 226, 74, 128 }, { 214, 206, 188 } }, ["wrap.KeiCheckers"] = { { 28, 28, 30 }, { 226, 74, 128 } }, ["wrap.KeiGold"] = { DARK, GOLD },
	["wrap.WagonTwoTone"] = { { 28, 28, 30 }, { 204, 160, 72 } }, ["wrap.WagonPanelled"] = { { 92, 48, 30 }, { 150, 92, 52 } }, ["wrap.WagonStripes"] = { { 208, 206, 200 }, { 28, 28, 30 } }, ["wrap.WagonHockey"] = { { 28, 28, 30 }, { 226, 102, 22 } }, ["wrap.WagonGold"] = { DARK, GOLD },
	["wrap.RallyRally"] = { { 236, 184, 28 }, { 214, 206, 188 } }, ["wrap.RallyTwoTone"] = { { 214, 206, 188 }, { 196, 44, 36 } }, ["wrap.RallyBlades"] = { { 28, 28, 30 }, { 236, 184, 28 } }, ["wrap.RallyStripes"] = { { 208, 206, 200 }, { 178, 26, 26 } }, ["wrap.RallyGold"] = { DARK, GOLD },
	["wrap.SedanTwoTone"] = { { 28, 28, 30 }, { 196, 44, 36 } }, ["wrap.SedanBlades"] = { { 28, 28, 30 }, { 226, 74, 128 } }, ["wrap.SedanHockey"] = { { 28, 28, 30 }, { 104, 164, 206 } }, ["wrap.SedanStripes"] = { { 28, 28, 30 }, { 196, 44, 36 } }, ["wrap.SedanGold"] = { DARK, GOLD },
	["wrap.RoadsterTwoTone"] = { { 214, 206, 188 }, { 28, 28, 30 } }, ["wrap.RoadsterStripes"] = { { 208, 206, 200 }, { 214, 206, 188 } }, ["wrap.RoadsterRally"] = { { 28, 28, 30 }, { 214, 206, 188 } }, ["wrap.RoadsterBlades"] = { { 28, 28, 30 }, { 226, 102, 22 } }, ["wrap.RoadsterGold"] = { DARK, GOLD },
	["wrap.TaxiTwoTone"] = { { 28, 28, 30 }, { 214, 206, 188 } }, ["wrap.TaxiStripes"] = { { 28, 28, 30 }, { 196, 44, 36 } }, ["wrap.TaxiHockey"] = { { 28, 28, 30 }, { 214, 206, 188 } }, ["wrap.TaxiPanelled"] = { { 92, 48, 30 }, { 150, 92, 52 } }, ["wrap.TaxiGold"] = { DARK, GOLD },
	["wrap.LorryTwoTone"] = { CREAM, DARK }, ["wrap.LorryHaul"] = { { 26, 32, 66 }, ORANGE }, ["wrap.LorryCheckers"] = { DARK, RED }, ["wrap.LorryStripes"] = { DARK, RED }, ["wrap.LorryGold"] = { DARK, GOLD },
} :: { [string]: { { number } } }

local WRAPS: { [string]: { Item } } = {
	hatch = { item("wrap.HatchTwoTone", "Two-tone", 700), item("wrap.HatchStripes", "Twin stripes", 700), item("wrap.HatchCheckers", "Checkers", 1200), item("wrap.HatchRally", "Rally eleven", 1600, "Mud not included") },
	muscle = { item("wrap.MuscleTwoTone", "Two-tone", 800), item("wrap.MuscleStripes", "Twin stripes", 900, "Nose to tail, the only right way"), item("wrap.MuscleHockey", "Shoulder stroke", 1400, "Turns down behind the door"), item("wrap.MuscleCheckers", "Checkers", 1200) },
	super = { item("wrap.SuperTwoTone", "Two-tone", 900), item("wrap.SuperStripes", "Twin stripes", 900), item("wrap.SuperBlades", "Blades", 1900, "Looks quick standing still"), item("wrap.SuperRally", "Number eleven", 1700) },
	offroad = { item("wrap.OffroadTwoTone", "Two-tone", 700), item("wrap.OffroadSafari", "Tall grass", 1500, "Nobody will see you coming"), item("wrap.OffroadRally", "Rally eleven", 1600), item("wrap.OffroadStripes", "Twin stripes", 700) },
	van = { item("wrap.VanTwoTone", "Two-tone", 600), item("wrap.VanPanelled", "Wood panels", 1300, "Not real wood"), item("wrap.VanStripes", "Twin stripes", 700, "They do nothing"), item("wrap.VanCheckers", "Checkers", 1200) },
	cruiser = { item("wrap.CruiserTwoTone", "Two-tone", 900, "The way they left the factory"), item("wrap.CruiserHockey", "Gold stroke", 1500), item("wrap.CruiserStripes", "Twin stripes", 900, "Slightly inappropriate"), item("wrap.CruiserPanelled", "Wood panels", 1300, "Walnut, said the brochure") },
	neon = { item("wrap.NeonBlades", "Blades", 1900, "Looks quick standing still"), item("wrap.NeonTwoTone", "Two-tone", 900), item("wrap.NeonStripes", "Twin stripes", 900), item("wrap.NeonRally", "Number eleven", 1700) },
	kei = { item("wrap.KeiTwoTone", "Two-tone", 500, "Like a biscuit tin"), item("wrap.KeiPanelled", "Wood panels", 1100, "Off to the seaside"), item("wrap.KeiStripes", "Twin stripes", 600, "Worth five horses, surely"), item("wrap.KeiCheckers", "Checkers", 1000) },
	wagon = { item("wrap.WagonTwoTone", "Two-tone", 800), item("wrap.WagonPanelled", "Wood panels", 1300, "It distracts from the exhaust"), item("wrap.WagonStripes", "Twin stripes", 900), item("wrap.WagonHockey", "Shoulder stroke", 1400) },
	rally = { item("wrap.RallyRally", "Number eleven", 1600, "Mud not included"), item("wrap.RallyTwoTone", "Two-tone", 800), item("wrap.RallyBlades", "Blades", 1900), item("wrap.RallyStripes", "Twin stripes", 900) },
	sedan = { item("wrap.SedanTwoTone", "Two-tone", 800, "Panda, more or less"), item("wrap.SedanBlades", "Blades", 1900, "Best seen from the side, as will happen"), item("wrap.SedanHockey", "Shoulder stroke", 1400), item("wrap.SedanStripes", "Twin stripes", 900) },
	roadster = { item("wrap.RoadsterTwoTone", "Two-tone", 700), item("wrap.RoadsterStripes", "Twin stripes", 800, "Faster in every photograph"), item("wrap.RoadsterRally", "Number eleven", 1500), item("wrap.RoadsterBlades", "Blades", 1700) },
	taxi = { item("wrap.TaxiTwoTone", "Two-tone", 700, "The old company colours"), item("wrap.TaxiStripes", "Twin stripes", 800), item("wrap.TaxiHockey", "Shoulder stroke", 1300), item("wrap.TaxiPanelled", "Wood panels", 1300, "Family business") },
	lorry = { item("wrap.LorryTwoTone", "Two-tone", 900), item("wrap.LorryHaul", "Haulage firm", 1800, "SST, night and day"), item("wrap.LorryStripes", "Twin stripes", 900), item("wrap.LorryCheckers", "Checkers", 1300) },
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
		front = { "bar", "splitter", "hood", "top" }, sides = { "fenders", "skirts" }, rear = { "spoiler", "diffuser", "tow", "trailer" }, chassis = { "drive", "ride", "nitro" },
		slots = {
			drive = drives("drive.rear", "Rear wheels"),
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
			unseen = { ["drive.rear"] = true, ["drive.front"] = true, ["ride.stock"] = true, ["ride.low"] = true, ["ride.lift"] = true, ["pod.none"] = true, ["top.none"] = true },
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

--!strict
-- Parts that every car can have, on top of what its own book sells: toys, more wheels, tyre stripes, wings, stickers, and
-- colours for lamps, flames and smoke. Catalog adds them to each book. The meshes are made by tools/extras.py.
local Mods = {}

type Item = { id: string, name: string, price: number, note: string?, pass: string? }
type Slot = { id: string, name: string, needed: string?, items: { Item } }
type Rgb = { number }

local function item(id: string, name: string, price: number, note: string?, pass: string?): Item
	return { id = id, name = name, price = price, note = note, pass = pass }
end
local function none(name: string): Item
	return { id = "", name = name, price = 0 }
end

-- More for shelves that are there already. Only where a car has that shelf.
local MORE: { [string]: { Item } } = {
	wheels = {
		item("wheels.star", "Star five", 1400, "One big star"), item("wheels.wire", "Wires", 1800, "36 of them, laced by hand"), item("wheels.moon", "Moon disc", 900, "You can see yourself in it"),
		item("wheels.heart", "Hearts", 1300, "Six of them, coloured with the details"), item("wheels.paw", "Paw prints", 1300, "The cat insisted"), item("wheels.blade", "Blades", 2400, "Seven, swept, with a coloured edge"),
	},
	spoiler = {
		item("spoiler.fins", "Three fins", 700, "Like a fish, but faster"), item("spoiler.swoop", "Swoop", 1300, "One bent piece from side to side, painted"), item("spoiler.double", "Double decker", 1900, "Two wings, one over the other"),
		item("spoiler.drag", "Drag wing", 2800, "Tall, wide and not shy"),
	},
	skirts = { item("skirts.race", "Race blades", 1100, "With three teeth in front of the rear wheels") },
	diffuser = { item("diffuser.glow", "Glow tray", 1500, "A light in every channel, in the colour of the cabin glow") },
	plush = { item("plush.ghost", "Little ghost", 200, "Friend of a friend"), item("plush.frog", "Frog", 200, "Never blinks"), item("plush.bee", "Bee", 200, "Hums along"), item("plush.octo", "Octopus", 250, "Eight arms, no licence") },
}

-- Shelves of their own. page: which one they are on. seen: whether there is a model of it.
type Own = { slot: Slot, page: string, isSeen: boolean }
local OWN: { Own } = {
	{ page = "wheels", isSeen = true, slot = { id = "tires", name = "Tire sides", items = {
		none("Plain black"), item("tires.white", "Whitewalls", 300), item("tires.red", "Red line", 250), item("tires.pink", "Pink band", 250), item("tires.letters", "Letters", 400, "It says slipstream, twice"), item("tires.glow", "Glow band", 900, "In the colour of the cabin glow"),
	} } },
	{ page = "front", isSeen = true, slot = { id = "canards", name = "Dive planes", items = {
		none("Clean corners"), item("canards.one", "One pair", 300), item("canards.two", "Two pairs", 550, "They hold the nose down, or so it says on the box"),
	} } },
	{ page = "sides", isSeen = true, slot = { id = "flaps", name = "Mud flaps", items = { none("No flaps"), item("flaps.rally", "Rally flaps", 250, "In the colour of the details") } } },
	{ page = "toys", isSeen = true, slot = { id = "topper", name = "Roof toy", items = {
		none("Bare roof"), item("topper.ears", "Cat ears", 500, "It hears you coming"), item("topper.bunny", "Bunny ears", 600, "Mind low bridges"), item("topper.horns", "Little horns", 500), item("topper.bow", "Big bow", 600, "A present for the road"),
		item("topper.halo", "Halo", 900, "In the colour of the cabin glow"), item("topper.duck", "Rubber duck", 1200, "Wide awake and very yellow"), item("topper.mushroom", "Mushroom", 700, "Do not eat"), item("topper.sign", "Night Shift sign", 800, "The company car"),
		item("topper.crown", "Crown", 0, "Heavy is the roof", "vip"),
	} } },
	{ page = "toys", isSeen = true, slot = { id = "antenna", name = "Aerial", items = {
		none("No aerial"), item("antenna.ball", "Orange ball", 100, "So you find it in a car park"), item("antenna.star", "Star", 150), item("antenna.heart", "Heart", 150), item("antenna.flag", "Pennant", 200, "In the colour of the details"), item("antenna.fox", "Fluffy tail", 300, "Not a real one"),
	} } },
	{ page = "toys", isSeen = true, slot = { id = "tail", name = "Tail", items = { none("No tail"), item("tail.cat", "Cat tail", 500), item("tail.devil", "Pointy tail", 500, "Goes with the horns"), item("tail.key", "Wind-up key", 900, "So that is how it works") } } },
	{ page = "toys", isSeen = true, slot = { id = "mascot", name = "Nose", items = { none("Bare nose"), item("mascot.cat", "Chrome cat", 400, "It looks where you are going"), item("mascot.longhorn", "Longhorns", 700, "Yee and haw"), item("mascot.rocket", "Rocket", 450) } } },
	{ page = "toys", isSeen = true, slot = { id = "lashes", name = "Lashes", items = { none("No lashes"), item("lashes.short", "Lashes", 300, "Bats them at nobody in particular"), item("lashes.long", "Long lashes", 450, "Dramatic") } } },
	{ page = "toys", isSeen = true, slot = { id = "charm", name = "Mirror charm", items = { none("No charm"), item("charm.dice", "Fluffy dice", 150), item("charm.star", "Stars", 150), item("charm.paw", "Lucky paw", 150, "Lucky for whom") } } },
	{ page = "toys", isSeen = true, slot = { id = "sticker", name = "Sticker", items = {
		none("No sticker"), item("sticker.boost", "Baby on boost", 80), item("sticker.honk", "Honk", 80, "If parts fall off"), item("sticker.cat", "My cat paid", 80, "For this car"), item("sticker.slow", "Slow", 80, "Is a speed too"), item("sticker.draft", "Draft me", 80),
	} } },
	{ page = "lights", isSeen = false, slot = { id = "lamps", name = "Headlights", items = {
		none("White"), item("lamps.amber", "Amber", 300, "Like the old rally cars"), item("lamps.ice", "Ice blue", 400), item("lamps.pink", "Pink", 500), item("lamps.green", "Green", 500), item("lamps.purple", "Purple", 500), item("lamps.red", "Red", 600, "Not suspicious at all"),
	} } },
	{ page = "lights", isSeen = false, slot = { id = "underfx", name = "Underglow", items = {
		none("Steady"), item("underfx.breathe", "Breathing", 0, "Slowly in and out", "glow"), item("underfx.chase", "Chase", 0, "Round and round the car", "glow"), item("underfx.speed", "Heartbeat", 0, "Quicker the faster you go", "glow"), item("underfx.rainbow", "Rainbow", 0, "All of them", "glow"),
	} } },
	{ page = "lights", isSeen = false, slot = { id = "flame", name = "Flames", items = {
		none("Blue"), item("flame.pink", "Pink", 600), item("flame.green", "Green", 600), item("flame.purple", "Purple", 600), item("flame.gold", "Gold", 800), item("flame.ice", "White hot", 800), item("flame.rainbow", "Rainbow", 1800, "Every bottle a party"),
	} } },
	{ page = "lights", isSeen = false, slot = { id = "smoke", name = "Tire smoke", items = {
		none("White"), item("smoke.pink", "Pink", 500), item("smoke.blue", "Blue", 500), item("smoke.purple", "Purple", 500), item("smoke.green", "Green", 500), item("smoke.gold", "Gold", 700), item("smoke.red", "Red", 500), item("smoke.black", "Black", 500, "Somebody burnt the toast"), item("smoke.rainbow", "Rainbow", 1500, "Drift for it"),
	} } },
}

-- What a car cannot have. The same as NOTES in tools/extras.py.
local WITHOUT: { [string]: { [string]: boolean } } = {
	truck = { canards = true, tail = true },
	lorry = { canards = true, tail = true, sticker = true, mascot = true, flaps = true, lashes = true },
	offroad = { canards = true },
	roadster = { topper = true }, -- nothing to stand on
	rally = { flaps = true }, -- it comes with some
}

-- How they look. Where one says rainbow, it runs through all colours.
Mods.RAINBOW = "rainbow"
Mods.lamps = {
	["lamps.amber"] = { 255, 196, 74 }, ["lamps.ice"] = { 150, 205, 255 }, ["lamps.pink"] = { 255, 140, 200 }, ["lamps.green"] = { 130, 255, 140 }, ["lamps.purple"] = { 190, 130, 255 }, ["lamps.red"] = { 255, 80, 64 },
} :: { [string]: Rgb }
Mods.flames = {
	["flame.pink"] = { { 255, 90, 190 }, { 255, 190, 220 } }, ["flame.green"] = { { 90, 255, 110 }, { 210, 255, 120 } }, ["flame.purple"] = { { 150, 80, 255 }, { 230, 150, 255 } }, ["flame.gold"] = { { 255, 190, 60 }, { 255, 110, 30 } },
	["flame.ice"] = { { 235, 245, 255 }, { 150, 200, 255 } }, ["flame.rainbow"] = Mods.RAINBOW,
} :: { [string]: any }
Mods.smokes = {
	["smoke.pink"] = { 255, 150, 205 }, ["smoke.blue"] = { 110, 170, 255 }, ["smoke.purple"] = { 180, 120, 255 }, ["smoke.green"] = { 130, 230, 130 }, ["smoke.gold"] = { 255, 205, 90 }, ["smoke.red"] = { 240, 80, 70 }, ["smoke.black"] = { 46, 46, 50 },
	["smoke.rainbow"] = Mods.RAINBOW,
} :: { [string]: any }

-- Bought once for every car.
local SHARED = { topper = true, antenna = true, tail = true, mascot = true, lashes = true, charm = true, sticker = true, tires = true, lamps = true, underfx = true, flame = true, smoke = true }
function Mods.isShared(id: string): boolean
	local kind = string.match(id, "^(%a+)%.")
	return kind ~= nil and SHARED[kind] == true
end

-- Whether something is for fun, and not worth saving up for.
function Mods.isToy(id: string): boolean
	return Mods.isShared(id) or string.find(id, "^plush%.") ~= nil
end

-- Puts all of it into the book of one car.
function Mods.add(car: string, book: any)
	for name, more in MORE do
		local slot: Slot? = book.slots[name]
		-- A pickup's own shelves have the same names, but not these goods.
		if slot and not (name == "spoiler" and car == "lorry") then
			-- Books share shelves with each other, so this one gets its own.
			local items = table.clone(slot.items)
			for _, one in more do
				table.insert(items, one)
			end
			book.slots[name] = { id = slot.id, name = slot.name, needed = slot.needed, items = items }
		end
	end
	local without = WITHOUT[car] or {}
	local extra: { [string]: { string } } = { toys = {}, lights = {} }
	for _, own in OWN do
		local name = own.slot.id
		if without[name] then
			continue
		end
		book.slots[name] = own.slot
		if not own.isSeen then
			for _, one in own.slot.items do
				book.unseen[one.id] = true
			end
		end
		if extra[own.page] then
			table.insert(extra[own.page], name)
			continue
		end
		for i, page in book.pages do
			if page.id == own.page then
				-- After what the car itself has there, but before anything that is towed.
				local list = table.clone(page.slots)
				table.insert(list, name)
				book.pages[i] = { id = page.id, name = page.name, slots = list }
			end
		end
	end
	table.insert(book.pages, { id = "toys", name = "Toys", slots = extra.toys })
	table.insert(book.pages, { id = "lights", name = "Lights", slots = extra.lights })

	-- What would stand in the same place.
	local settle = book.settle
	local hasLid = not table.find({ "hatch", "van", "offroad", "kei", "wagon", "rally" }, car)
	book.settle = function(parts: { [string]: string }, slot: string)
		settle(parts, slot)
		-- What came with the car makes room, and comes back when it is asked to.
		if slot == "topper" and parts.topper ~= "" and parts.top then
			parts.top = "top.none"
		elseif slot == "top" and parts.top ~= "top.none" then
			parts.topper = ""
		elseif slot == "mascot" and parts.mascot ~= "" and parts.pod then
			parts.pod = "pod.none"
		elseif slot == "pod" and parts.pod ~= "pod.none" then
			parts.mascot = ""
		end
		if slot == "topper" and parts.topper ~= "" and (parts.roof or "") ~= "" then
			parts.roof = ""
		elseif slot == "roof" and parts.roof ~= "" then
			parts.topper = ""
			if parts.roof == "roof.box" or parts.roof == "roof.rack" then
				parts.antenna = ""
				if not hasLid then
					parts.tail = ""
				end
			end
		elseif slot == "tail" and (parts.tail or "") ~= "" then
			if (parts.spoiler or "") ~= "" then
				parts.spoiler = ""
			end
			if not hasLid and (parts.roof or "") ~= "" then
				parts.roof = ""
			end
		elseif slot == "spoiler" and parts.spoiler ~= "" and parts.tail then
			parts.tail = ""
		elseif slot == "antenna" and parts.antenna ~= "" and (parts.roof == "roof.box" or parts.roof == "roof.rack") then
			parts.roof = ""
		end
	end
end

return Mods

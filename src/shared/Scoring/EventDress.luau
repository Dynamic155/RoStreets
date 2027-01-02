--!strict
-- What turns an ordinary van or saloon from traffic into the one everybody is after, put together from plain pieces.
-- Metres in the frame of the car: x to the right, y up from the ground, z to the back. No Roblox calls.
export type Bit = {
	shape: string, -- Block, Ball, Can (stands up), Roll (lies along x) or Drum (lies along z)
	size: { number }, -- width, height, length; of round ones: across, across, and how long or tall
	at: { number },
	color: { number },
	turn: { number }?, -- degrees about x, y, z
	material: string?,
	text: string?, -- written on its outer side
	part: string?, -- DoorLeft and DoorRight swing open, Beacon flashes, Loot is only there until it has been shaken off
}
export type Dress = { paint: { number }, cargo: { number }?, bits: { Bit }, fire: { number }, smoke: { number }, doors: { [string]: { number } } }

local STEEL, DARK, EDGE, GOLD, CREAM = { 70, 78, 80 }, { 30, 33, 34 }, { 112, 120, 122 }, { 226, 174, 62 }, { 236, 228, 206 }
local AMBER, GLOW, RED, SACK, CASH = { 255, 156, 30 }, { 255, 214, 110 }, { 208, 36, 30 }, { 176, 150, 104 }, { 112, 158, 104 }

local function bit(shape: string, size: { number }, at: { number }, color: { number }, more: any?): Bit
	local made: any = { shape = shape, size = size, at = at, color = color }
	for name, value in more or {} do
		made[name] = value
	end
	return made
end

local EventDress = {}

-- ---------------------------------------------------------------- The money truck
do
	local bits: { Bit } = {}
	local function add(...)
		table.insert(bits, bit(...))
	end
	local front, back, low, high = -1.46, 3.86, 1.02, 3.3
	local middle, long, tall = (front + back) / 2, back - front, high - low
	for _, side in { -1, 1 } do
		local x = side * 1.2
		-- Steel edges round the box, ribs between them, and a band with its name on.
		add("Block", { 0.07, 0.13, long + 0.06 }, { x, high - 0.05, middle }, EDGE, { material = "Metal" })
		add("Block", { 0.07, 0.16, long + 0.06 }, { x, low + 0.06, middle }, EDGE, { material = "Metal" })
		for i = 0, 6 do
			add("Block", { 0.06, tall - 0.2, if i % 6 == 0 then 0.12 else 0.07 }, { x, (low + high) / 2, front + 0.03 + (long - 0.06) * i / 6 }, if i % 6 == 0 then EDGE else STEEL, { material = "Metal" })
		end
		add("Block", { 0.10, 0.84, 3.5 }, { x, 2.2, middle }, DARK, { text = "SECURE CASH" })
		add("Block", { 0.085, 0.05, 3.66 }, { x, 2.66, middle }, GOLD, { material = "Metal" })
		add("Block", { 0.085, 0.05, 3.66 }, { x, 1.74, middle }, GOLD, { material = "Metal" })
		-- Slits to look out of, and a step under the cab door.
		for _, z in { front + 0.47, back - 0.47 } do
			add("Block", { 0.09, 0.20, 0.5 }, { x, 2.86, z }, DARK)
			add("Block", { 0.11, 0.04, 0.56 }, { x, 2.98, z }, EDGE, { material = "Metal" })
		end
		-- Fenders of plate over the rear wheels.
		add("Block", { 0.16, 0.07, 1.3 }, { side * 1.16, 1.03, 2.1 }, DARK)
	end
	-- The roof: edges, a hatch and two lamps that turn.
	add("Block", { 2.34, 0.06, 0.12 }, { 0, high + 0.01, front + 0.05 }, EDGE, { material = "Metal" })
	add("Block", { 2.34, 0.06, 0.12 }, { 0, high + 0.01, back - 0.05 }, EDGE, { material = "Metal" })
	add("Block", { 0.9, 0.10, 0.9 }, { 0, high + 0.05, 1.7 }, STEEL, { material = "Metal" })
	for _, x in { -0.8, 0.8 } do
		add("Can", { 0.24, 0.24, 0.07 }, { x, high + 0.05, front + 0.3 }, DARK)
		add("Can", { 0.19, 0.19, 0.17 }, { x, high + 0.16, front + 0.3 }, AMBER, { part = "Beacon" })
		add("Can", { 0.19, 0.19, 0.17 }, { x, high + 0.10, back - 0.3 }, AMBER, { part = "Beacon" })
	end
	-- Behind the doors: bars of gold and bundles of notes, and light on all of it.
	add("Block", { 2.0, 1.9, 0.04 }, { 0, 2.12, back - 0.02 }, GLOW, { material = "Neon" })
	for i = 0, 5 do
		add("Block", { 0.52, 0.26, 0.10 }, { -0.66 + i % 3 * 0.66, 1.3 + i // 3 * 0.29, back + 0.03 }, if i % 2 == 0 then CASH else GOLD)
	end
	-- The doors, each with its half of the wheel.
	for _, side in { -1, 1 } do
		local part = { part = if side < 0 then "DoorLeft" else "DoorRight" }
		local function on(shape: string, size: { number }, at: { number }, color: { number }, material: string?, turn: { number }?)
			add(shape, size, { side * at[1], at[2], back + at[3] }, color, { part = part.part, material = material or "Metal", turn = turn })
		end
		on("Block", { 1.12, 2.1, 0.09 }, { 0.57, 2.14, 0.12 }, STEEL)
		on("Block", { 0.94, 0.07, 0.03 }, { 0.57, 3.02, 0.18 }, EDGE)
		on("Block", { 0.94, 0.07, 0.03 }, { 0.57, 1.26, 0.18 }, EDGE)
		for _, y in { 1.5, 2.14, 2.78 } do
			on("Can", { 0.11, 0.11, 0.26 }, { 1.13, y, 0.15 }, EDGE)
		end
		-- The wheel on it: a hub, three bars and a rim of short pieces.
		on("Drum", { 0.16, 0.16, 0.12 }, { 0.44, 2.14, 0.22 }, GOLD)
		for i = 0, 2 do
			on("Block", { 0.56, 0.035, 0.03 }, { 0.44, 2.14, 0.26 }, GOLD, "Metal", { 0, 0, i * 60 })
		end
		for i = 0, 9 do
			local a = math.rad(i * 36)
			on("Block", { 0.05, 0.19, 0.05 }, { 0.44 + math.cos(a) * 0.28, 2.14 + math.sin(a) * 0.28, 0.26 }, GOLD, "Metal", { 0, 0, side * i * 36 })
		end
	end
	-- A bar at the front, and a visor over the glass.
	for _, x in { -0.72, 0.72 } do
		add("Block", { 0.1, 0.75, 0.1 }, { x, 0.85, -4.06 }, DARK, { material = "Metal" })
	end
	for _, y in { 0.62, 0.95 } do
		add("Roll", { 0.11, 0.11, 2.0 }, { 0, y, -4.10 }, DARK, { material = "Metal" })
	end
	EventDress.Money = {
		paint = { 52, 62, 58 }, cargo = { 58, 68, 64 }, bits = bits, fire = { 0, 1.1, -3.2 }, smoke = { 0, 1.5, -3.3 },
		doors = { DoorLeft = { -1.13, 2.14, back + 0.1 }, DoorRight = { 1.13, 2.14, back + 0.1 } },
	} :: Dress
end

-- ---------------------------------------------------------------- The runaway
do
	local bits: { Bit } = {}
	local function add(...)
		table.insert(bits, bit(...))
	end
	for _, side in { -1, 1 } do
		add("Block", { 0.05, 0.13, 2.55 }, { side * 0.90, 0.27, 0.02 }, DARK)
		add("Block", { 0.06, 0.035, 2.45 }, { side * 0.91, 0.345, 0.02 }, RED)
		-- A wing on two stays.
		add("Block", { 0.04, 0.24, 0.14 }, { side * 0.52, 1.13, 2.08 }, DARK)
		add("Block", { 0.03, 0.16, 0.36 }, { side * 0.80, 1.25, 2.12 }, RED)
		-- Bars of the rack.
		add("Block", { 0.04, 0.05, 1.3 }, { side * 0.48, 1.49, 0.25 }, DARK)
	end
	add("Block", { 1.6, 0.035, 0.34 }, { 0, 1.26, 2.12 }, DARK)
	for _, z in { -0.25, 0.25, 0.75 } do
		add("Roll", { 0.045, 0.045, 1.02 }, { 0, 1.49, z }, DARK)
	end
	add("Block", { 1.3, 0.05, 0.24 }, { 0, 0.20, -2.04 }, DARK)
	-- The loot: two sacks, a bag and a few bundles that did not fit anywhere else.
	local function loot(shape: string, size: { number }, at: { number }, color: { number }, more: any?)
		local all = more or {}
		all.part = "Loot"
		add(shape, size, at, color, all)
	end
	loot("Ball", { 0.62, 0.52, 0.62 }, { -0.25, 1.79, 0.1 }, SACK)
	loot("Can", { 0.16, 0.16, 0.16 }, { -0.25, 2.07, 0.1 }, SACK)
	loot("Can", { 0.19, 0.19, 0.04 }, { -0.25, 2.03, 0.1 }, RED)
	loot("Ball", { 0.52, 0.44, 0.52 }, { 0.30, 1.75, -0.12 }, { 160, 134, 90 })
	loot("Can", { 0.14, 0.14, 0.14 }, { 0.30, 1.98, -0.12 }, { 160, 134, 90 })
	loot("Roll", { 0.34, 0.34, 0.95 }, { 0, 1.72, 0.62 }, { 44, 48, 56 })
	loot("Roll", { 0.35, 0.35, 0.05 }, { -0.25, 1.72, 0.62 }, CREAM)
	loot("Roll", { 0.35, 0.35, 0.05 }, { 0.25, 1.72, 0.62 }, CREAM)
	for i, at in { { 0.33, 1.61, 0.3 }, { 0.05, 1.60, -0.28 }, { 0.36, 1.68, 0.28 } } do
		loot("Block", { 0.3, 0.09, 0.15 }, at, CASH, { turn = { 0, i * 34, 0 } })
		loot("Block", { 0.06, 0.095, 0.155 }, at, CREAM, { turn = { 0, i * 34, 0 } })
	end
	EventDress.Runner = { paint = { 24, 25, 29 }, bits = bits, fire = { 0, 0.8, -1.6 }, smoke = { 0, 0.95, -1.6 }, doors = {} } :: Dress
end

return EventDress

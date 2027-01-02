--!strict
-- Things along the road that are put together from plain blocks, balls and cans. They cost a device next to nothing: no
-- models have to be made for them, and there is little memory for those. Metres; x to the right, y up, z the way it faces.
export type Bit = {
	shape: string, -- Block, Ball, Can (stands up) or Roll (lies along x)
	size: { number }, -- of a Can: across, tall; of a Roll: long, across
	at: { number },
	color: { number },
	turn: { number }?, -- degrees about x, y, z
	material: string?,
	bit: number?, -- those with the same number fly off together
	glows: boolean?, -- shines at night
	isSmall: boolean?, -- phones do without
}
export type Break = { wide: number, long: number, weight: number, sound: string?, isWet: boolean?, isTall: boolean? } -- half its size, and what hitting it costs: a share of the speed

local Kit = {}
local props: { [string]: { Bit } } = {}
Kit.props = props

local WHITE, CREAM, DARK, STEEL = { 236, 234, 226 }, { 226, 212, 180 }, { 34, 34, 37 }, { 132, 136, 140 }
local RED, ORANGE, YELLOW, GREEN, TEAL, BLUE, PINK = { 190, 46, 38 }, { 236, 100, 30 }, { 238, 184, 44 }, { 70, 142, 72 }, { 38, 134, 128 }, { 44, 98, 168 }, { 224, 92, 140 }
local WOOD, CARD, STRAW = { 146, 106, 68 }, { 178, 138, 92 }, { 206, 172, 88 }

local function bit(shape: string, size: { number }, at: { number }, color: { number }, more: any?): Bit
	local made: any = { shape = shape, size = size, at = at, color = color }
	for name, value in more or {} do
		made[name] = value
	end
	return made
end

-- ---------------------------------------------------------------- On the pavement
local STALLS: { [string]: { { number } } } = { StallA = { RED, WHITE, ORANGE, GREEN }, StallB = { TEAL, CREAM, YELLOW, RED }, StallC = { BLUE, WHITE, PINK, YELLOW } }
for name, colors in STALLS do
	local list = {
		bit("Block", { 2.6, 0.08, 1.1 }, { 0, 0.86, 0 }, WOOD, { bit = 1, material = "WoodPlanks" }), bit("Block", { 2.5, 0.8, 0.06 }, { 0, 0.42, 0.5 }, colors[1], { bit = 1 }),
		bit("Block", { 0.07, 2.3, 0.07 }, { -1.3, 1.15, -0.6 }, STEEL, { bit = 2 }), bit("Block", { 0.07, 2.3, 0.07 }, { 1.3, 1.15, -0.6 }, STEEL, { bit = 3 }),
	}
	for i = 1, 6 do
		table.insert(list, bit("Block", { 0.5, 0.05, 1.9 }, { (i - 3.5) * 0.5, 2.28, 0.05 }, colors[1 + i % 2], { turn = { 14, 0, 0 }, bit = 4 + (i - 1) // 3, material = "Fabric" }))
	end
	for i = 1, 3 do
		table.insert(list, bit("Block", { 0.72, 0.24, 0.8 }, { (i - 2) * 0.82, 1.02, 0.05 }, CARD, { turn = { 12, 0, 0 }, bit = 5 + i, material = "Wood" }))
		for k = 1, 4 do
			table.insert(list, bit("Ball", { 0.2 }, { (i - 2) * 0.82 + (k - 2.5) * 0.17, 1.2 + (k % 2) * 0.05, 0.05 + (k % 2) * 0.22 - 0.1 }, colors[2 + i % 3], { bit = 8 + (i - 1) * 4 + k, isSmall = true }))
		end
	end
	props[name] = list
end
for name, color in { CafeA = RED, CafeB = TEAL, CafeC = YELLOW } :: { [string]: { number } } do
	props[name] = {
		bit("Can", { 0.07, 2.4 }, { 0, 1.2, 0 }, STEEL, { bit = 1 }), bit("Can", { 2.5, 0.1 }, { 0, 2.3, 0 }, color, { bit = 1, material = "Fabric" }), bit("Can", { 1.5, 0.12 }, { 0, 2.4, 0 }, WHITE, { bit = 1, material = "Fabric" }), bit("Can", { 0.6, 0.12 }, { 0, 2.51, 0 }, color, { bit = 1, material = "Fabric" }),
		bit("Can", { 0.9, 0.05 }, { 0, 0.74, 0 }, WHITE, { bit = 2 }),
		bit("Block", { 0.42, 0.06, 0.42 }, { -0.85, 0.45, 0 }, color, { bit = 3 }), bit("Block", { 0.06, 0.9, 0.42 }, { -1.05, 0.45, 0 }, color, { bit = 3 }),
		bit("Block", { 0.42, 0.06, 0.42 }, { 0.85, 0.45, 0 }, color, { bit = 4 }), bit("Block", { 0.06, 0.9, 0.42 }, { 1.05, 0.45, 0 }, color, { bit = 4 }),
	}
end
for name, color in { PaperStandA = RED, PaperStandB = BLUE, PaperStandC = YELLOW } :: { [string]: { number } } do
	props[name] = {
		bit("Block", { 0.5, 1.0, 0.42 }, { 0, 0.55, 0 }, color, { bit = 1 }), bit("Block", { 0.36, 0.4, 0.02 }, { 0, 0.72, 0.22 }, WHITE, { bit = 1 }),
		bit("Block", { 0.3, 0.05, 0.4 }, { 0, 1.08, 0 }, WHITE, { bit = 2, isSmall = true }), bit("Block", { 0.3, 0.04, 0.4 }, { 0.03, 1.13, 0 }, CREAM, { bit = 3, isSmall = true }),
	}
end
props.CrateStack = {
	bit("Block", { 0.7, 0.5, 0.5 }, { -0.38, 0.25, 0 }, WOOD, { bit = 1, material = "WoodPlanks" }), bit("Block", { 0.7, 0.5, 0.5 }, { 0.38, 0.25, 0.05 }, CARD, { bit = 2, material = "WoodPlanks" }),
	bit("Block", { 0.7, 0.5, 0.5 }, { 0, 0.75, 0 }, WOOD, { bit = 3, turn = { 0, 14, 0 }, material = "WoodPlanks" }), bit("Block", { 0.4, 0.34, 0.4 }, { 0.1, 1.17, 0 }, CARD, { bit = 4, turn = { 0, -20, 0 } }),
}
props.Mailbox = { bit("Block", { 0.09, 1.0, 0.09 }, { 0, 0.5, 0 }, WOOD, { bit = 1, material = "Wood" }), bit("Block", { 0.24, 0.26, 0.5 }, { 0, 1.1, 0.05 }, STEEL, { bit = 1 }), bit("Block", { 0.03, 0.2, 0.1 }, { 0.14, 1.24, -0.05 }, RED, { bit = 1 }) }

-- ---------------------------------------------------------------- Over the street and on the walls
do
	-- From wall to wall, hanging through a little.
	local half, list, colors = 13, {}, { RED, YELLOW, TEAL, WHITE, ORANGE, BLUE }
	local function sag(x: number): number
		return 7.6 - 1.1 * (1 - (x / half) ^ 2)
	end
	for i = 0, 3 do
		local a, b = -half + i * half / 2, -half + (i + 1) * half / 2
		local dx, dy = b - a, sag(b) - sag(a)
		table.insert(list, bit("Block", { math.sqrt(dx * dx + dy * dy), 0.03, 0.03 }, { (a + b) / 2, (sag(a) + sag(b)) / 2, 0 }, DARK, { turn = { 0, 0, math.deg(math.atan2(dy, dx)) } }))
	end
	for i = 1, 17 do
		local x = -half + i * (half * 2) / 18
		table.insert(list, bit("Block", { 0.42, 0.42, 0.02 }, { x, sag(x) - 0.22, 0 }, colors[i % #colors + 1], { turn = { 0, 0, 45 }, material = "Fabric" }))
	end
	props.Bunting = list
	-- The same with lamps on it, for the evening.
	local lamps = {}
	for i = 1, 4 do
		lamps[i] = table.clone(list[i])
	end
	for i = 1, 13 do
		local x = -half + i * (half * 2) / 14
		table.insert(lamps, bit("Ball", { 0.24 }, { x, sag(x) - 0.14, 0 }, { 255, 214, 150 }, { glows = true }))
	end
	props.LampString = lamps
end
for name, colors in { BladeA = { PINK, { 90, 230, 230 } }, BladeB = { { 90, 230, 230 }, YELLOW }, BladeC = { ORANGE, PINK }, BladeD = { { 120, 255, 140 }, WHITE } } :: { [string]: { { number } } } do
	props[name] = {
		-- Sticks out from the wall behind it.
		bit("Block", { 0.16, 3.4, 0.95 }, { 0, 5.4, 0.75 }, DARK), bit("Block", { 0.1, 0.1, 0.5 }, { 0, 6.7, 0.1 }, STEEL), bit("Block", { 0.1, 0.1, 0.5 }, { 0, 4.1, 0.1 }, STEEL),
		bit("Block", { 0.22, 3.1, 0.07 }, { 0, 5.4, 1.14 }, colors[1], { glows = true }), bit("Block", { 0.22, 3.1, 0.07 }, { 0, 5.4, 0.36 }, colors[1], { glows = true }),
		bit("Block", { 0.22, 0.4, 0.4 }, { 0, 6.4, 0.75 }, colors[2], { glows = true, turn = { 45, 0, 0 } }), bit("Block", { 0.22, 0.5, 0.42 }, { 0, 5.5, 0.75 }, colors[2], { glows = true }), bit("Block", { 0.22, 0.4, 0.4 }, { 0, 4.6, 0.75 }, colors[2], { glows = true, turn = { 45, 0, 0 } }),
	}
end

-- ---------------------------------------------------------------- Work, and what fell off a truck
props.Barrel = { bit("Can", { 0.58, 0.95 }, { 0, 0.475, 0 }, ORANGE, { bit = 1 }), bit("Can", { 0.6, 0.14 }, { 0, 0.68, 0 }, WHITE, { bit = 1 }), bit("Can", { 0.6, 0.14 }, { 0, 0.36, 0 }, WHITE, { bit = 1 }) }
props.Drum = { bit("Can", { 0.58, 0.88 }, { 0, 0.44, 0 }, BLUE, { bit = 1, material = "Metal" }), bit("Can", { 0.6, 0.05 }, { 0, 0.6, 0 }, STEEL, { bit = 1 }), bit("Can", { 0.6, 0.05 }, { 0, 0.28, 0 }, STEEL, { bit = 1 }) }
-- A cone of plain parts, for the courses.
props.CourseCone = {
	bit("Block", { 0.4, 0.04, 0.4 }, { 0, 0.02, 0 }, DARK, { bit = 1 }), bit("Can", { 0.28, 0.2 }, { 0, 0.14, 0 }, ORANGE, { bit = 1 }), bit("Can", { 0.21, 0.18 }, { 0, 0.33, 0 }, WHITE, { bit = 1 }),
	bit("Can", { 0.15, 0.18 }, { 0, 0.51, 0 }, ORANGE, { bit = 1 }), bit("Can", { 0.09, 0.12 }, { 0, 0.66, 0 }, ORANGE, { bit = 1 }),
}
-- Which way a corner goes, for whoever looks at its front.
for name, way in { TurnRight = -1, TurnLeft = 1 } :: { [string]: number } do
	local list = { bit("Block", { 0.07, 1.0, 0.07 }, { -0.5, 0.5, 0 }, STEEL, { bit = 1 }), bit("Block", { 0.07, 1.0, 0.07 }, { 0.5, 0.5, 0 }, STEEL, { bit = 1 }), bit("Block", { 1.9, 0.66, 0.05 }, { 0, 1.15, 0.03 }, DARK, { bit = 1 }) }
	for i = -1, 1 do
		for _, up in { -1, 1 } do
			table.insert(list, bit("Block", { 0.36, 0.11, 0.03 }, { i * 0.58, 1.15 + up * 0.11, 0.06 }, YELLOW, { bit = 1, turn = { 0, 0, -45 * up * way } }))
		end
	end
	props[name] = list
end
props.BoxA = { bit("Block", { 0.6, 0.45, 0.5 }, { 0, 0.225, 0 }, CARD, { bit = 1 }), bit("Block", { 0.61, 0.46, 0.08 }, { 0, 0.225, 0 }, CREAM, { bit = 1 }) }
props.BoxB = { bit("Block", { 0.85, 0.7, 0.7 }, { 0, 0.35, 0 }, { 164, 122, 78 }, { bit = 1 }), bit("Block", { 0.86, 0.71, 0.1 }, { 0, 0.35, 0 }, CREAM, { bit = 1 }) }
props.BoxC = { bit("Block", { 0.75, 0.6, 0.6 }, { 0, 0.3, 0 }, WOOD, { bit = 1, material = "WoodPlanks" }), bit("Block", { 0.78, 0.09, 0.63 }, { 0, 0.5, 0 }, { 104, 74, 46 }, { bit = 1 }), bit("Block", { 0.78, 0.09, 0.63 }, { 0, 0.1, 0 }, { 104, 74, 46 }, { bit = 1 }) }
props.ArrowBoard = {
	bit("Block", { 2.0, 1.1, 0.12 }, { 0, 2.0, 0 }, DARK, { bit = 1 }), bit("Block", { 1.2, 0.14, 0.05 }, { 0, 2.0, 0.09 }, YELLOW, { bit = 1, glows = true }), bit("Block", { 0.6, 0.14, 0.05 }, { -0.42, 2.18, 0.09 }, YELLOW, { bit = 1, glows = true, turn = { 0, 0, 42 } }),
	bit("Block", { 0.6, 0.14, 0.05 }, { -0.42, 1.82, 0.09 }, YELLOW, { bit = 1, glows = true, turn = { 0, 0, -42 } }), bit("Block", { 0.1, 1.5, 0.1 }, { 0, 0.75, 0 }, STEEL, { bit = 1 }), bit("Block", { 1.6, 0.35, 0.9 }, { 0, 0.35, 0 }, ORANGE, { bit = 2 }),
}
props.PalletStack = {}
for i = 1, 5 do
	table.insert(props.PalletStack, bit("Block", { 1.2, 0.13, 1.0 }, { (i % 2) * 0.06, 0.08 + (i - 1) * 0.16, 0 }, WOOD, { bit = i, material = "WoodPlanks", turn = { 0, i * 5 - 12, 0 } }))
end

-- ---------------------------------------------------------------- Out in the country
props.Post = { bit("Block", { 0.11, 1.0, 0.11 }, { 0, 0.5, 0 }, WHITE, { bit = 1 }), bit("Block", { 0.12, 0.2, 0.12 }, { 0, 0.82, 0 }, DARK, { bit = 1 }), bit("Block", { 0.07, 0.12, 0.13 }, { 0, 0.82, 0 }, { 255, 176, 60 }, { bit = 1, glows = true }) }
props.HayRoll = { bit("Roll", { 1.25, 1.5 }, { 0, 0.74, 0 }, STRAW, { bit = 1, material = "Grass" }), bit("Roll", { 1.27, 0.9 }, { 0, 0.74, 0 }, { 186, 150, 74 }, { bit = 1, material = "Grass" }) }
props.HayStack = {}
for i, at in { { -0.62, 0.25, 0 }, { 0.62, 0.25, 0 }, { -0.62, 0.25, 0.62 }, { 0.62, 0.25, 0.62 }, { 0, 0.75, 0.3 }, { 0, 0.75, -0.1 }, { 0.1, 1.25, 0.1 } } do
	props.HayStack[i] = bit("Block", { 1.15, 0.48, 0.55 }, at, if i % 2 == 0 then STRAW else { 192, 158, 78 }, { bit = i, material = "Grass" })
end
props.Scarecrow = {
	bit("Block", { 0.08, 1.9, 0.08 }, { 0, 0.95, 0 }, WOOD, { bit = 1 }), bit("Block", { 1.5, 0.08, 0.08 }, { 0, 1.45, 0 }, WOOD, { bit = 1 }), bit("Block", { 0.5, 0.75, 0.25 }, { 0, 1.25, 0 }, { 66, 92, 130 }, { bit = 1, material = "Fabric" }), bit("Block", { 1.3, 0.2, 0.2 }, { 0, 1.47, 0 }, { 150, 60, 50 }, { bit = 1, material = "Fabric" }),
	bit("Ball", { 0.34 }, { 0, 1.85, 0 }, STRAW, { bit = 2 }), bit("Can", { 0.6, 0.05 }, { 0, 1.98, 0 }, { 110, 82, 50 }, { bit = 2 }), bit("Can", { 0.32, 0.22 }, { 0, 2.1, 0 }, { 110, 82, 50 }, { bit = 2 }),
}
props.SmallBoard = { bit("Block", { 1.5, 0.9, 0.07 }, { 0, 1.25, 0 }, { 88, 62, 42 }, { bit = 1, material = "WoodPlanks" }), bit("Block", { 0.1, 1.6, 0.1 }, { -0.55, 0.8, -0.06 }, WOOD, { bit = 1 }), bit("Block", { 0.1, 1.6, 0.1 }, { 0.55, 0.8, -0.06 }, WOOD, { bit = 1 }) }
do
	-- Carries the wires across the country.
	local list = {}
	for _, side in { -1, 1 } do
		table.insert(list, bit("Block", { 0.35, 25, 0.35 }, { side * 1.9, 12, 0 }, STEEL, { turn = { 0, 0, side * 7 }, material = "Metal" }))
	end
	for i = 0, 3 do
		local y = 3.5 + i * 5.4
		local wide = 6.4 - y * 0.24
		table.insert(list, bit("Block", { math.sqrt(wide ^ 2 + 25), 0.18, 0.18 }, { 0, y, 0 }, STEEL, { turn = { 0, 0, (if i % 2 == 0 then 1 else -1) * math.deg(math.atan2(5, wide)) }, material = "Metal" }))
	end
	for i, y in { 19, 22.5, 26 } do
		table.insert(list, bit("Block", { 11 - i * 1.6, 0.3, 0.3 }, { 0, y, 0 }, STEEL, { material = "Metal" }))
	end
	table.insert(list, bit("Block", { 0.3, 5, 0.3 }, { 0, 25.5, 0 }, STEEL, { material = "Metal" }))
	props.Pylon = list
end
props.Mast = {
	bit("Block", { 0.5, 34, 0.5 }, { 0, 17, 0 }, { 200, 60, 48 }), bit("Block", { 0.54, 6, 0.54 }, { 0, 8, 0 }, WHITE), bit("Block", { 0.54, 6, 0.54 }, { 0, 20, 0 }, WHITE), bit("Block", { 0.54, 5, 0.54 }, { 0, 31, 0 }, WHITE),
	bit("Ball", { 0.9 }, { 0, 34.3, 0 }, { 255, 50, 40 }, { glows = true }), bit("Ball", { 0.7 }, { 0.3, 17, 0.3 }, { 255, 50, 40 }, { glows = true }), bit("Can", { 1.4, 0.5 }, { 0.8, 28, 0 }, WHITE, { turn = { 0, 0, 90 } }),
}

-- Names that only say where something comes out of the ground.

-- What gives way when a car runs into it: these, and some of the modelled things. Nothing here stops anybody.
Kit.breaks = {
	StallA = { wide = 1.4, long = 0.9, weight = 0.03 }, StallB = { wide = 1.4, long = 0.9, weight = 0.03 }, StallC = { wide = 1.4, long = 0.9, weight = 0.03 },
	CafeA = { wide = 1.1, long = 0.6, weight = 0.015 }, CafeB = { wide = 1.1, long = 0.6, weight = 0.015 }, CafeC = { wide = 1.1, long = 0.6, weight = 0.015 },
	PaperStandA = { wide = 0.25, long = 0.25, weight = 0.008 }, PaperStandB = { wide = 0.25, long = 0.25, weight = 0.008 }, PaperStandC = { wide = 0.25, long = 0.25, weight = 0.008 },
	CrateStack = { wide = 0.75, long = 0.3, weight = 0.015 }, Mailbox = { wide = 0.2, long = 0.25, weight = 0.006 }, PalletStack = { wide = 0.6, long = 0.5, weight = 0.02 },
	Barrel = { wide = 0.3, long = 0.3, weight = 0.006 }, Drum = { wide = 0.3, long = 0.3, weight = 0.012 }, BoxA = { wide = 0.3, long = 0.25, weight = 0.002 }, BoxB = { wide = 0.42, long = 0.35, weight = 0.003 }, BoxC = { wide = 0.38, long = 0.3, weight = 0.006 }, ArrowBoard = { wide = 1, long = 0.4, weight = 0.02 },
	CourseCone = { wide = 0.18, long = 0.18, weight = 0.001 }, TurnRight = { wide = 0.95, long = 0.08, weight = 0.01 }, TurnLeft = { wide = 0.95, long = 0.08, weight = 0.01 },
	Post = { wide = 0.06, long = 0.06, weight = 0.002 }, HayRoll = { wide = 0.65, long = 0.75, weight = 0.03 }, HayStack = { wide = 1.2, long = 0.6, weight = 0.03 }, Scarecrow = { wide = 0.7, long = 0.15, weight = 0.008 }, SmallBoard = { wide = 0.75, long = 0.1, weight = 0.01 },
	Cone = { wide = 0.18, long = 0.18, weight = 0.001 }, Bin = { wide = 0.25, long = 0.25, weight = 0.012 }, Hydrant = { wide = 0.15, long = 0.15, weight = 0.02, isWet = true }, Bench = { wide = 0.9, long = 0.3, weight = 0.02 }, Planter = { wide = 0.9, long = 0.4, weight = 0.03 },
	-- These are seen from afar, and stay up until somebody comes along.
	StreetLamp = { wide = 0.12, long = 0.12, weight = 0.03, isTall = true }, TrafficLight = { wide = 0.15, long = 0.15, weight = 0.03, isTall = true }, TrafficLightLeft = { wide = 0.15, long = 0.15, weight = 0.03, isTall = true },
	TreeSmall = { wide = 0.2, long = 0.2, weight = 0.03, isTall = true }, TreeBloom = { wide = 0.2, long = 0.2, weight = 0.03, isTall = true }, BusStop = { wide = 2, long = 0.5, weight = 0.05, isTall = true }, Bush = { wide = 0.5, long = 0.5, weight = 0.003 },
	Fence = { wide = 2, long = 0.06, weight = 0.008 }, SpeedSign = { wide = 0.3, long = 0.06, weight = 0.008 }, StopSign = { wide = 0.3, long = 0.06, weight = 0.008 }, WarnSign = { wide = 0.3, long = 0.06, weight = 0.008 }, Chevron = { wide = 0.4, long = 0.06, weight = 0.008 }, ChevronLeft = { wide = 0.4, long = 0.06, weight = 0.008 },
} :: { [string]: Break }

-- Points for running one of them over.
function Kit.worth(name: string): number
	local kind = Kit.breaks[name]
	return if kind then math.floor((20 + kind.weight * 7000) / 10 + 0.5) * 10 else 0
end

return Kit

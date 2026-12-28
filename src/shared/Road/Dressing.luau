--!strict
-- Decides what stands beside a piece of road and what lies on it. Same piece, same result.
local Buildings = require("./Buildings")
local Life = require("./Life")
local Profiles = require("./Profiles")
local Rng = require("./Rng")
local Route = require("./Route")
local Scenery = require("./Scenery")
local Shapes = require("./Shapes")
local Surface = require("./Surface")

-- Everything is in the piece's own frame, in metres. A prop's front looks along its heading.
export type Prop = { name: string, x: number, y: number, z: number, heading: number, tint: number?, arm: number? }
export type Mark = { name: string, x: number, z: number, heading: number, width: number, length: number }
export type Sign = { x: number, y: number, z: number, heading: number, width: number, height: number, text: string, dark: boolean, font: string?, isSmall: boolean? }
export type Dressing = { props: { Prop }, marks: { Mark }, signs: { Sign }, features: { Surface.Feature } }

local Dressing = {}
local PI = math.pi

local BUILDINGS = Buildings
Dressing.BUILDINGS = BUILDINGS

-- Nobody's real shops. The typeface goes with the kind of business.
local NAMES = {
	{ "Kofi & Sons", "Oswald" }, { "LUMA BOOKS", "Merriweather" }, { "Noodle No. 9", "FredokaOne" }, { "24H LAUNDRY", "Oswald" }, { "Mama Ruta", "Kalam" }, { "Zamani Hardware", "Oswald" },
	{ "The Quiet Barber", "Merriweather" }, { "PIXEL ARCADE", "Arcade" }, { "Fern & Salt", "Merriweather" }, { "Half Moon Cafe", "Kalam" }, { "Corner Deli", "FredokaOne" }, { "RECORDS", "Oswald" },
	{ "Olive Street Shoes", "Merriweather" }, { "Sparks Electrical", "Oswald" }, { "Bao House", "FredokaOne" }, { "Second Life Clothes", "Kalam" }, { "PHARMACY", "Oswald" }, { "Dusk Till Dawn", "Kalam" },
	{ "Bright Keys & Locks", "Oswald" }, { "Tin Roof Kitchen", "Kalam" }, { "Paper Boat Toys", "FredokaOne" }, { "GYM", "Oswald" }, { "Old Dog Tattoo", "Kalam" }, { "Marrow & Co.", "Merriweather" },
}

local POSTERS = { "SLIPSTREAM FM\n99.5", "SLOW DOWN\nLIVE LONGER", "DAWN PATROL\nCOFFEE", "GRIPWELL\nTIRES", "NIGHT OWL\nDINER  NEXT EXIT", "YOUR AD HERE" }
-- What it says on the places one can stop at, and where things are made.
local OWN: { [string]: { string } } = {
	Diner = { "NIGHT OWL DINER", "SUNNY SIDE UP", "LAST STOP DINER", "BLUE PLATE DINER" }, Motel = { "THE WAYSIDE", "STARLIGHT MOTEL", "PILLOW & KEY", "ROOMS 24H" },
	Warehouse = { "DOCK SIX STORAGE", "HEAVY & SONS", "COLD CHAIN CO.", "NORTH FREIGHT", "PALLET HOUSE" }, Factory = { "ROCHE & VALE WORKS", "OLD TOWN FOUNDRY", "SPRING & COIL", "THE BISCUIT WORKS" }, Stadium = { "SLIPSTREAM ARENA" },
}
local PLACES = { "City Centre", "Harbour", "Airport", "Old Town", "North Ridge", "Stadium", "Riverside", "Hill Park" }

-- How likely each thing on the road is, per 100 m.
type Wear = { [string]: number }
local WEAR: { [string]: Wear } = {
	City = { Crack = 3, Alligator = 1.2, Patch = 2.2, Pothole = 0.7, Oil = 2.6, Puddle = 0.8, WetLeaves = 1.6, Dirt = 1.6, Grit = 0.8, Skid = 0.5, Litter = 0.8, Manhole = 1.6 },
	Rural = { Crack = 3.5, Alligator = 2, Patch = 1.6, Pothole = 1.4, Oil = 0.3, Puddle = 0.9, WetLeaves = 3, Dirt = 3.2, Grit = 2.2, Skid = 0.4, Branch = 0.5, Litter = 0.2 },
	Highway = { Crack = 2.4, Alligator = 0.7, Patch = 1.6, Pothole = 0.3, Oil = 1, Skid = 1.6, Grit = 1.4, Dirt = 1, TireScrap = 0.6, WetLeaves = 0.4 },
	Ramp = { Crack = 1.5, Grit = 2, Dirt = 1.5, Skid = 0.6, Oil = 0.5 },
}

-- What a wheel feels: radius as a share of the mark's size, depth in metres, grip.
local FEEL: { [string]: { radius: number, depth: number, grip: number } } = {
	Pothole = { radius = 0.40, depth = 0.07, grip = 0.9 },
	Alligator = { radius = 0.42, depth = 0.008, grip = 0.95 },
	Patch = { radius = 0.45, depth = -0.012, grip = 1 },
	Oil = { radius = 0.34, depth = 0, grip = 0.5 },
	Puddle = { radius = 0.42, depth = 0.006, grip = 0.6 },
	WetLeaves = { radius = 0.45, depth = 0, grip = 0.62 },
	Grit = { radius = 0.45, depth = 0, grip = 0.68 },
	Dirt = { radius = 0.42, depth = 0, grip = 0.82 },
	Branch = { radius = 0.5, depth = -0.03, grip = 0.9 },
}

function Dressing.build(piece: Route.Piece, leftHand: boolean, isStart: boolean?): Dressing
	local out: Dressing = { props = {}, marks = {}, signs = {}, features = {} }
	local rng = Rng.new(piece.seed, 11)
	local path, profile = piece.path, Profiles.list[piece.profile]
	local asphalt, outer = Profiles.asphalt(profile), Profiles.outer(profile)
	local hand = if leftHand then -1 else 1 -- the side the player drives on

	local function height(x: number, z: number): number
		local s = Surface.sample(piece, x, z)
		return if s then s.height - piece.frame.y else 0
	end
	local function put(name: string, x: number, z: number, heading: number, tint: number?, y: number?): Prop
		local prop: Prop = { name = name, x = x, y = y or height(x, z), z = z, heading = heading, tint = tint }
		table.insert(out.props, prop)
		return prop
	end
	-- Beside the road at s, d; faces the road unless told otherwise.
	local function beside(name: string, s: number, d: number, turn: number?, tint: number?): Prop
		local x, _, z, h = Shapes.at(path, s, d)
		return put(name, x, z, h + (turn or (if d > 0 then -PI / 2 else PI / 2)), tint)
	end
	local function sign(s: number, d: number, y: number, forward: number, width: number, high: number, text: string, dark: boolean)
		local x, base, z, h = Shapes.at(path, s, d)
		local heading = h
		table.insert(out.signs, {
			x = x + math.sin(heading) * forward, y = base + y, z = z + math.cos(heading) * forward,
			heading = heading + PI, width = width, height = high, text = text, dark = dark,
		})
	end
	-- Signs face the driver coming towards them, on the driver's own side.
	local function speedSign(s: number, limit: number)
		beside("SpeedSign", s, hand * (asphalt + 0.9), PI)
		local x, base, z = Shapes.at(path, s, hand * (asphalt + 0.9))
		local y = height(x, z) - base
		sign(s, hand * (asphalt + 0.9), y + 2.35, -0.06, 0.5, 0.36, tostring(limit), false)
	end
	local function isClear(x: number, z: number, room: number): boolean
		for _, o in { { 0, 0 }, { room, 0 }, { -room, 0 }, { 0, room }, { 0, -room } } do
			local s = Surface.sample(piece, x + o[1], z + o[2])
			if s and s.isRoad then
				return false
			end
		end
		return true
	end

	-- Names over the shops of a building.
	local function nameShops(base: Prop, kind: string)
		for _, spot in BUILDINGS[kind].names do
			local pick = NAMES[rng:int(1, #NAMES)]
			local own = OWN[kind]
			local x, z = spot[1], spot[3] + 0.012
			local sin, cos = math.sin(base.heading), math.cos(base.heading)
			table.insert(out.signs, {
				x = base.x + x * cos + z * sin, y = base.y + spot[2], z = base.z - x * sin + z * cos, heading = base.heading,
				width = spot[4], height = spot[5], text = if own then own[rng:int(1, #own)] elseif kind == "Glass" then "ONE MERIDIAN" else pick[1], dark = kind ~= "Factory", font = if own then "Oswald" else pick[2], isSmall = kind ~= "Stadium",
			})
		end
	end

	-- Trees, bushes and grass over open ground.
	local function plant(from: number, to: number, perSide: number, nearest: number, keepOut: { { number } }?)
		for _, side in { -1, 1 } do
			local limit = Profiles.EDGE - 2
			if piece.besideHighway == side then
				limit = nearest + 5 -- the highway is just over there
			end
			for _ = 1, math.floor(perSide * (to - from) / 100 + rng:next()) do
				local s = rng:range(from, to)
				local d = nearest + (limit - nearest) * rng:next() ^ 1.3
				local x, _, z = Shapes.at(path, s, side * d)
				local ok = isClear(x, z, 3)
				if piece.side and side == hand and s > 135 then
					ok = false -- the slip road carries on through here
				end
				for _, k in keepOut or {} do
					if math.abs(s - k[1]) < k[2] and side == k[3] and d < k[4] then
						ok = false
					end
				end
				if ok then
					local pick = rng:next()
					local kind = if pick < 0.22 then "TreeRound" elseif pick < 0.36 then "TreeWide" elseif pick < 0.50 then "Pine" elseif pick < 0.60 then "PineTall" elseif pick < 0.64 then "TreeBloom" elseif pick < 0.73 then "TreeSmall" else "Bush"
					put(kind, x, z, rng:range(0, 2 * PI), rng:int(1, 4))
				end
			end
			for _ = 1, math.floor((to - from) / 14) do
				local x, _, z = Shapes.at(path, rng:range(from, to), side * (nearest - 2 + rng:next() * 5))
				if isClear(x, z, 0.5) then
					put("GrassTuft", x, z, rng:range(0, 6))
				end
			end
		end
	end

	if isStart then
		-- The world begins here.
		for i = -3, 3 do
			beside("RoadClosed", 1.2, i * 3.1, 0)
		end
	end

	if piece.scene then
		Scenery.build({ rng = rng, hand = hand, put = put, beside = beside, height = height, nameIt = nameShops, sign = sign, plant = plant }, piece)
	elseif piece.kind == "Cross" then
		local half = piece.half
		for k = 0, 3 do
			local arm = k * PI / 2 -- the way this arm leads out
			local function spot(a: number, b: number): (number, number)
				for _ = 1, k do
					a, b = b, -a
				end
				return a, b + half
			end
			-- Traffic comes in on the right of the arm as seen from the middle when it keeps left.
			local inward = if leftHand then 1 else -1
			if piece.profile == "City" then
				local x, z = spot(inward * (asphalt + 0.75), half - 0.8)
				put(if leftHand then "TrafficLightLeft" else "TrafficLight", x, z, arm).arm = k
				for _, side in { -1, 1 } do
					local tx, tz = spot(side * (half - 1.6), half - 1.6)
					if side > 0 then
						put(rng:pick({ "Bin", "Planter", "TreeSmall", "Hydrant" }), tx, tz, arm + PI / 4)
					end
				end
				if rng:chance(0.8) then
					local mx, mz = spot(rng:range(-5, 5), rng:range(2, 8))
					put("Manhole", mx, mz, rng:range(0, 6))
				end
			elseif k % 2 == 1 then
				local x, z = spot(inward * (asphalt + 1.0), half - 0.8)
				put("StopSign", x, z, arm)
				local tx, _ = spot(inward * (asphalt + 1.0), half - 0.8)
				table.insert(out.signs, {
					x = tx + math.sin(arm) * 0.06, y = 2.3, z = z + math.cos(arm) * 0.06, heading = arm, width = 0.66, height = 0.3, text = "STOP", dark = true,
				})
			end
		end
	elseif piece.zone == "Works" and piece.profile == "City" and piece.kind == "Road" then
		-- Sheds, chimneys and tanks behind the pavement, with room to turn a lorry between them.
		for _, side in { -1, 1 } do
			local s, last = if piece.isCorner then 22 else 2, ""
			while true do
				local kind = rng:pick({ "Warehouse", "Warehouse", "Factory", "Tanks", "ContainersA", "ContainersA" })
				if kind == last and kind ~= "ContainersA" then
					kind = if kind == "Warehouse" then "ContainersA" else "Warehouse"
				end
				local style = BUILDINGS[kind]
				local deep = outer + 3 + style.depth / 2
				local span = style.width / math.max(1 - side * (path.bend * 2 / path.length) * deep, 0.5)
				if s + span > path.length - 1 then
					break
				end
				last = kind
				local base = beside(kind, s + span / 2, side * deep, nil, rng:int(1, 4))
				nameShops(base, kind)
				if kind == "ContainersA" and rng:chance(0.7) then
					beside("ContainersB", s + span / 2, side * (deep + 11), nil)
				end
				s += span + rng:range(3, 9)
			end
			for at = if side > 0 then 6 else 18, path.length - 2, 25 do
				beside("StreetLamp", at, side * (asphalt + 0.7))
			end
			for at = 12, path.length - 5, 32 do
				beside("Drain", at, side * (asphalt - 0.35), 0)
			end
		end
	elseif piece.profile == "City" and piece.kind == "Road" then
		-- Buildings shoulder to shoulder, with a gap now and then for a tree.
		for _, side in { -1, 1 } do
			local s = if piece.isCorner then 17 else 0.6
			local last = ""
			local hasStation = rng:chance(0.55) -- one is plenty, and not in every street
			while s < path.length - 10 do
				local kind = rng:pick({ "Brick", "Brick", "Stone", "Glass", "Flats", "Slab", "Shop", "Narrow", "Narrow", "Station" })
				if kind == last or (kind == "Station" and (hasStation or not path.straight)) then
					kind = if last == "Brick" then "Narrow" else "Brick"
				end
				local style = BUILDINGS[kind]
				-- The inside of a bend has less room than the road is long.
				local tight = 1 - side * (path.bend * 2 / path.length) * (outer + style.depth / 2)
				local span = style.width / math.max(tight, 0.5)
				if s + span > path.length - 0.4 then
					style, kind = BUILDINGS.Narrow, "Narrow"
					span = style.width / math.max(tight, 0.5)
					if s + span > path.length - 0.4 then
						break
					end
				end
				last = kind
				hasStation = hasStation or kind == "Station"
				local d = side * (outer + 0.4 + style.depth / 2)
				local tint = rng:int(1, 4)
				local base = beside(if kind == "Station" then kind else kind .. "Ground", s + span / 2, d, nil, tint)
				nameShops(base, kind)
				local floors = if style.most == 0 then 0 else rng:int(1, style.most)
				for i = 1, floors do
					put(kind .. "Middle", base.x, base.z, base.heading, tint, base.y + style.ground + (i - 1) * style.middle)
				end
				if kind ~= "Station" then
					put(kind .. "Roof", base.x, base.z, base.heading, tint, base.y + style.ground + floors * style.middle)
				end
				s += span + (if rng:chance(0.18) then rng:range(4, 7) else 0.15)
			end
			-- A taller one behind, so the skyline has depth.
			if path.straight and rng:chance(0.8) then
				local kind = rng:pick({ "Glass", "Slab", "Stone" })
				local style = BUILDINGS[kind]
				local tint = rng:int(1, 4)
				local base = beside(kind .. "Ground", rng:range(46, path.length - 42), side * (outer + 46), nil, tint)
				local floors = rng:int(3, 6)
				for i = 1, floors do
					put(kind .. "Middle", base.x, base.z, base.heading, tint, base.y + style.ground + (i - 1) * style.middle)
				end
				put(kind .. "Roof", base.x, base.z, base.heading, tint, base.y + style.ground + floors * style.middle)
			end

			local offset = if side > 0 then 6 else 18
			for at = offset, path.length - 2, 25 do
				beside("StreetLamp", at, side * (asphalt + 0.7))
			end
			for at = 3, path.length - 3, 8 do
				if math.abs((at - offset) % 25) > 2.5 and math.abs((at - offset) % 25) < 22.5 then
					local pick = rng:next()
					if pick < 0.42 then
						beside(if path.length > 1 and piece.seed % 3 == 0 then "TreeBloom" else "TreeSmall", at, side * (asphalt + 1.2), rng:range(0, 6), rng:int(1, 4))
					elseif pick < 0.50 then
						beside("Bin", at, side * (asphalt + 0.8))
					elseif pick < 0.56 then
						beside("Hydrant", at, side * (asphalt + 0.6))
					elseif pick < 0.64 then
						beside("Bench", at, side * (outer - 0.7))
					elseif pick < 0.72 then
						beside("Planter", at, side * (asphalt + 1.0))
					end
				end
			end
			for at = 12, path.length - 5, 32 do
				beside("Drain", at, side * (asphalt - 0.35), 0)
			end
		end
		if rng:chance(0.4) then
			beside("BusStop", rng:range(30, path.length - 20), hand * (outer - 1.0))
		end
		if rng:chance(0.35) then
			speedSign(12, profile.speed)
		end
	elseif piece.profile == "Highway" and piece.kind ~= "Change" then
		for at = 25, path.length - 5, 50 do
			beside("HighwayLamp", at, 0, 0)
		end
		local isExit = piece.kind == "Exit"
		local keepOut: { { number } } = {}
		if not isExit and path.straight and path.rise == 0 and piece.frame.y < 0.5 and piece.besideHighway == 0 and rng:chance(0.16) then
			local side, s = rng:side(), path.length / 2
			local room = Scenery.stop({ beside = beside, nameIt = nameShops } :: any, piece, rng:pick(Scenery.stops), s, side)
			table.insert(keepOut, { s, room, side, outer + 26 })
		end
		plant(3, path.length - 3, 9, outer + 6, keepOut)
		if isExit or rng:chance(0.22) then
			local s = if isExit then 6 else path.length * 0.5
			local x, y, z, h = Shapes.at(path, s, hand * 7.9)
			put("Gantry", x, z, h + PI, nil, y)
			local near = if isExit then "EXIT" else `{rng:int(2, 9)} km`
			for i, text in { `{rng:pick(PLACES)}\n{near}`, `{rng:pick(PLACES)}\n{rng:int(10, 48)} km` } do
				-- The exit's own sign hangs over the outer lanes.
				local over = if i == 1 then hand * 3.9 else -hand * 3.9
				sign(s, hand * 7.9 + over, 6.9, -0.53, 6.0, 2.4, text, true)
			end
		elseif rng:chance(0.4) and #keepOut == 0 then
			local side = rng:side()
			local s, d = rng:range(20, path.length - 20), side * (outer + 9)
			local prop = beside("Billboard", s, d, PI)
			local _, base = Shapes.at(path, s, d)
			sign(s, d, prop.y - base + 5.9, -0.17, 8.6, 3.2, rng:pick(POSTERS), true)
		end
		if rng:chance(0.3) then
			speedSign(20, profile.speed)
		end
	else
		-- Open country, slip roads and places where one road turns into another.
		local keepOut: { { number } } = {}
		if piece.profile == "Rural" and piece.kind == "Road" then
			if path.rise == 0 and piece.frame.y < 0.5 then
				for _, side in { -1, 1 } do
					local from = if piece.isCorner then 45 else 18
					if path.straight and from == 18 and piece.besideHighway == 0 and rng:chance(0.13) then
						-- Somewhere to stop, or to get married.
						local kind = rng:pick({ "Diner", "Motel", "Station", "Church" })
						local s = path.length / 2
						if kind == "Church" then
							beside(kind, s, side * (outer + 14)).y = 0
							table.insert(keepOut, { s, 10, side, outer + 30 })
						else
							table.insert(keepOut, { s, Scenery.stop({ beside = beside, nameIt = nameShops } :: any, piece, kind, s, side), side, outer + 26 })
						end
						continue
					elseif rng:chance(0.05) then
						beside("WindTurbine", path.length * 0.5, side * (outer + 30), rng:range(0, 6))
					end
					if rng:chance(0.45) and path.length - 18 > from then
						local s = rng:range(from, path.length - 18)
						beside(rng:pick({ "HouseA", "HouseB", "HouseC" }), s, side * (outer + rng:range(13, 18)), nil, rng:int(1, 4))
						table.insert(keepOut, { s, 15, side, outer + 26 })
					elseif rng:chance(0.3) and path.length - 24 > from + 6 then
						local s = rng:range(from + 6, path.length - 24)
						beside(rng:pick({ "Barn", "Barn", "WaterTower" }), s, side * (outer + rng:range(20, 26)), nil, 1)
						table.insert(keepOut, { s, 12, side, outer + 36 })
					end
					if rng:chance(0.5) and path.straight then
						for at = 4, path.length - 4, 4 do
							beside("Fence", at, side * (outer + 5.5))
						end
					end
				end
			end
			-- Poles keep to one side all along a road.
			local wires = if piece.exits[1].plan.seed % 2 == 0 then -1 else 1
			if path.rise == 0 then
				for at = 10, path.length, 50 do
					beside("PowerPole", at, wires * (outer + 2.6), 0)
				end
			end
			if math.abs(path.bend) > 0.6 then
				local outside = -math.sign(path.bend)
				for t = 0.32, 0.72, 0.1 do
					-- Faces back along the road, its arrow pointing into the bend for the player.
					local prop = beside("Chevron", path.length * t, outside * (outer + 0.8), PI)
					if path.bend > 0 then
						prop.name = "ChevronLeft"
					end
				end
				beside("WarnSign", 8, hand * (asphalt + 0.9), PI)
			elseif rng:chance(0.3) then
				speedSign(15, profile.speed)
			end
		end
		local nearest = math.max(outer, Profiles.outer(Profiles.list[piece.toProfile])) + 4
		local isStreet = piece.toProfile == "City" or piece.profile == "City"
		plant(2, path.length - 2, if isStreet then 7 elseif piece.profile == "Rural" then 15 else 10, nearest, keepOut)
		if piece.kind == "Change" and piece.toProfile ~= "Rural" then
			for _, side in { -1, 1 } do
				beside("StreetLamp", path.length - 2, side * (Profiles.asphalt(Profiles.list[piece.toProfile]) + 0.9))
			end
		end
	end

	Life.build({ hand = hand, put = put, beside = beside, height = height, sign = sign }, piece, out.props, isStart)

	-- Wear and dirt. Some stretches are looked after better than others.
	local wear = WEAR[piece.profile] or WEAR.Rural
	local condition = rng:range(0.35, 1.7)
	local names = {}
	for name in wear do
		table.insert(names, name)
	end
	table.sort(names) -- dictionaries have no fixed order, and every device must agree
	for _, name in names do
		local expected = wear[name] * condition * path.length / 100
		for _ = 1, math.floor(expected + rng:next()) do
			local s, d = rng:range(3, path.length - 3), rng:range(-asphalt + 1, asphalt - 1)
			-- Loose stuff gathers at the edges, damage in the wheel tracks.
			if (name == "WetLeaves" or name == "Grit" or name == "Dirt" or name == "Litter") and rng:chance(0.75) then
				d = rng:side() * (asphalt - rng:range(0.5, 2))
			end
			local isMedian = profile.median > 0 and math.abs(d) < profile.median / 2 + 0.8
			local isSpawn = isStart and s < 35
			if isMedian or isSpawn then
				continue
			end
			local x, _, z, h = Shapes.at(path, s, d)
			local spin = rng:range(0, 2 * PI)
			local size = rng:range(1.4, 3.2)
			local width, length, heading = size, size, spin
			if name == "Manhole" or name == "Litter" or name == "Branch" or name == "TireScrap" then
				put(name, x, z, spin)
				size = 1
			else
				if name == "Pothole" then
					size = rng:range(0.9, 2.0)
					width, length = size, size
					put("Rubble", x, z, spin)
				elseif name == "Patch" then
					width, length, heading = rng:range(1.6, 3.2), rng:range(2, 7), h
				elseif name == "Crack" then
					width, length, heading = rng:range(1.5, 2.5), rng:range(4, 9), h + rng:range(-0.35, 0.35) + (if rng:chance(0.3) then PI / 2 else 0)
				elseif name == "Skid" then
					width, length, heading = 2.1, rng:range(9, 20), h + rng:range(-0.12, 0.12)
				elseif name == "Dirt" then
					width, length, heading = rng:range(1.5, 3), rng:range(3, 8), h
				elseif name == "WetLeaves" then
					put(if size > 2.2 then "LeavesA" else "LeavesB", x, z, spin)
				elseif name == "Grit" then
					put("Grit", x, z, spin)
				end
				table.insert(out.marks, { name = name, x = x, z = z, heading = heading, width = width, length = length })
			end
			local feel = FEEL[name]
			if feel then
				table.insert(out.features, { x = x, z = z, radius = math.min(width, length) * feel.radius, depth = feel.depth, grip = feel.grip })
			end
		end
	end
	return out
end

return Dressing

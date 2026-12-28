--!strict
-- What makes a road look lived in: stalls and cafe tables, lights across the street, hay in the fields, pylons, road works,
-- and now and then a load that somebody lost. Dressing asks for it after everything else, with dice of its own, so that
-- the rest of the road stays as it was. All of it comes from Kit.
local Profiles = require("./Profiles")
local Rng = require("./Rng")
local Route = require("./Route")
local Shapes = require("./Shapes")

local Life = {}
local PI = math.pi

export type Tools = {
	hand: number,
	put: (name: string, x: number, z: number, heading: number, tint: number?, y: number?) -> any,
	beside: (name: string, s: number, d: number, turn: number?, tint: number?) -> any,
	height: (x: number, z: number) -> number,
	sign: (s: number, d: number, y: number, forward: number, width: number, high: number, text: string, dark: boolean) -> (),
}

local STALLS, CAFES, STANDS = { "StallA", "StallB", "StallC" }, { "CafeA", "CafeB", "CafeC" }, { "PaperStandA", "PaperStandB", "PaperStandC" }
local BLADES, BOXES = { "BladeA", "BladeB", "BladeC", "BladeD" }, { "BoxA", "BoxA", "BoxB", "BoxB", "BoxC", "Drum" }
local FARM = { "FRESH EGGS", "HONEY\n200 m", "FIREWOOD", "PICK YOUR OWN", "WARM PIES", "POTATOES" }
local POSTERS = { "SLIPSTREAM FM\n99.5", "NIGHT OWL\nDINER", "GRIPWELL\nTIRES", "ARE WE\nTHERE YET?", "YOUR AD HERE", "HONK IF\nYOU BRAKE" }
-- Takes room of its own, so that nothing is put into it.
local BIG: { [string]: number } = { Diner = 14, Motel = 19, Station = 13, Church = 12, HouseA = 10, HouseB = 9, HouseC = 9, Barn = 10, WaterTower = 5, WindTurbine = 5, Billboard = 6, FerrisWheel = 10, Factory = 20, Warehouse = 17, ContainersA = 9, ContainersB = 9, Tanks = 10, BusStop = 3, Gantry = 2 }

-- The hard shoulder of a highway is where things are left behind. Whoever dares to go there may knock them over.
local function shoulders(tools: Tools, piece: Route.Piece, isStart: boolean?)
	local rng = Rng.new(piece.seed, 31)
	local asphalt, long = Profiles.asphalt(Profiles.list[piece.profile]), piece.path.length
	for _, side in { -1, 1 } do
		local s = (if isStart then 45 else 8) + rng:range(0, 14)
		while s < long - 22 do
			local what, d = rng:int(1, 7), side * (asphalt - 1.25)
			if what == 1 then
				for i = 0, 6 do
					tools.beside("Cone", s + i * 2.6, d - side * 0.7, 0)
				end
			elseif what == 2 then
				for i = 0, 4 do
					tools.beside("Barrel", s + i * 3, d, 0)
				end
			elseif what == 3 then
				for _ = 1, 6 do
					tools.beside(rng:pick(BOXES), s + rng:range(0, 7), d + rng:range(-0.8, 0.8), rng:range(0, 6))
				end
			elseif what == 4 then
				for i = 0, 2 do
					tools.beside("CrateStack", s + i * 2.4, d, nil)
				end
			elseif what == 5 then
				for i = 0, 5 do
					tools.beside("Drum", s + (i // 2) * 1.1, d + (i % 2 - 0.5) * 1.1, 0)
				end
			elseif what == 6 then
				tools.beside("PalletStack", s, d, nil)
				tools.beside("PalletStack", s + 2.4, d, nil)
			else
				tools.beside("ArrowBoard", s + 9, d, PI)
				for i = 0, 2 do
					tools.beside("Cone", s + i * 2.6, d - side * 0.5, 0)
				end
			end
			s += rng:range(24, 48)
		end
	end
end

function Life.build(tools: Tools, piece: Route.Piece, props: { any }, isStart: boolean?)
	if piece.profile == "Highway" and piece.kind == "Road" then
		shoulders(tools, piece, isStart)
	end
	if piece.scene or piece.kind == "Cross" or piece.kind == "Change" or piece.profile == "Ramp" then
		return
	end
	local rng = Rng.new(piece.seed, 29)
	local path, profile = piece.path, Profiles.list[piece.profile]
	local asphalt, outer, long = Profiles.asphalt(profile), Profiles.outer(profile), path.length
	local first = #props -- what stood there before
	local from = if isStart then 45 elseif piece.isCorner then 20 else 6

	local function isFree(s: number, d: number, room: number): boolean
		local x, _, z = Shapes.at(path, s, d)
		for i = 1, first do
			local p = props[i]
			local reach = (BIG[p.name] or 0.6) + room
			if (p.x - x) ^ 2 + (p.z - z) ^ 2 < reach * reach then
				return false
			end
		end
		return true
	end
	-- Beside the road, unless something is there already.
	local function add(name: string, s: number, d: number, room: number, turn: number?): any
		-- A little further on will do as well.
		for _ = 1, 4 do
			if s >= from and s <= long - 4 and isFree(s, d, room) then
				return tools.beside(name, s, d, turn)
			end
			s += 1.1
		end
		return nil
	end

	if piece.profile == "City" then
		if piece.zone == "Works" then
			for _, side in { -1, 1 } do
				for _ = 1, rng:int(2, 4) do
					local s, kind = rng:range(from, long - 6), rng:pick({ "Drum", "CrateStack", "PalletStack", "BoxB" })
					for i = 0, rng:int(0, 2) do
						add(kind, s + i * 1.4, side * (outer - rng:range(0.6, 1.4)), 0.4, rng:range(0, 6))
					end
				end
			end
		else
			for _, side in { -1, 1 } do
				if rng:chance(0.8) then
					local s, kind = rng:range(from, long - 18), rng:int(1, 3)
					for i = 0, rng:int(1, 3) do
						add(STALLS[(kind + i) % 3 + 1], s + i * 4.4, side * (outer - 1.15), 0.2)
					end
				end
				if rng:chance(0.8) then
					local s, kind = rng:range(from, long - 14), rng:pick(CAFES)
					for i = 0, rng:int(1, 3) do
						add(kind, s + i * 3.4, side * (outer - 1.3), 0.3)
					end
				end
				for _ = 1, 3 do
					if rng:chance(0.7) then
						add(rng:pick(STANDS), rng:range(from, long - 5), side * (outer - 0.45), 0.2)
					end
					if rng:chance(0.45) then
						add("CrateStack", rng:range(from, long - 5), side * (outer - 0.5), 0.3)
					end
				end
				for at = from + rng:range(0, 8), long - 6, 13 do
					if rng:chance(0.75) then
						tools.beside(rng:pick(BLADES), at, side * (outer + 0.35)).y = 0
					end
				end
			end
			local lit = rng:chance(0.5)
			for at = from + 12, long - 10, rng:range(26, 40) do
				if rng:chance(0.8) then
					local x, y, z, h = Shapes.at(path, at, 0)
					tools.put(if lit then "LampString" else "Bunting", x, z, h, nil, y)
				end
			end
		end
		for _ = 1, rng:int(0, 2) do
			local x, y, z = Shapes.at(path, rng:range(from, long - 5), rng:range(-asphalt + 2, asphalt - 2))
			tools.put("Steam", x, z, 0, nil, y)
		end
	else
		-- Posts along the edge: they show how fast one goes, and where the road turns.
		for at = 12.5, long - 2, 25 do
			for _, side in { -1, 1 } do
				if not (piece.side and side == tools.hand) then
					add("Post", at, side * (outer - 0.25), 0.1, 0)
				end
			end
		end
		local isFlat = path.rise == 0 and piece.frame.y < 0.5
		if piece.profile == "Rural" then
			for _, side in { -1, 1 } do
				if isFlat and piece.besideHighway ~= side then
					if rng:chance(0.55) then
						-- A field that has been mown.
						local s = rng:range(from, long - 22)
						for _ = 1, rng:int(3, 6) do
							add(if rng:chance(0.75) then "HayRoll" else "HayStack", s + rng:range(0, 20), side * (outer + rng:range(3, 22)), 1.5, rng:range(0, 6))
						end
					end
					if rng:chance(0.14) then
						add("Scarecrow", rng:range(from, long - 6), side * (outer + rng:range(3, 8)), 1)
					end
					if rng:chance(0.3) then
						local s, d = rng:range(from + 6, long - 8), side * (outer + 1.3)
						local board = add("SmallBoard", s, d, 0.8, PI)
						if board then
							local _, base = Shapes.at(path, s, d)
							tools.sign(s, d, board.y - base + 1.25, -0.05, 1.35, 0.75, rng:pick(FARM), true)
						end
					end
					if rng:chance(0.4) then
						add("Mailbox", rng:range(from, long - 6), side * (outer + 0.5), 0.4)
					end
					if rng:chance(0.1) then
						add("Mast", long * 0.4, side * (outer + 27), 6)
					end
				end
			end
		else
			if piece.besideHighway == 0 and isFlat then
				-- Always on the same side, one for every stretch, so that they march along.
				add("Pylon", long / 2, -tools.hand * (outer + 25), 6, 0)
				if rng:chance(0.12) then
					add("Mast", long * 0.25, tools.hand * (outer + 24), 6)
				end
			end
			if piece.kind == "Road" and rng:chance(0.5) then
				local s, d = rng:range(24, long - 24), -tools.hand * (outer + rng:range(8, 11))
				local board = add("Billboard", s, d, 6, PI)
				if board then
					local _, base = Shapes.at(path, s, d)
					tools.sign(s, d, board.y - base + 5.9, -0.17, 8.6, 3.2, rng:pick(POSTERS), true)
				end
			end
		end
	end

	local isPlain = piece.kind == "Road" and not isStart
	-- Work on the edge of the road. It is all outside the lanes.
	if isPlain and piece.profile ~= "City" and rng:chance(0.13) and long > 70 then
		local side, s = rng:side(), rng:range(14, long - 48)
		local edge = asphalt + 0.35
		tools.beside("ArrowBoard", s + 2, side * (edge + 0.9), PI)
		for i = 0, 9 do
			tools.beside(if i % 2 == 0 then "Barrel" else "Cone", s + 4 + i * 3.2, side * edge, 0)
		end
		tools.beside("PalletStack", s + 16, side * (edge + 1.3))
		tools.beside("CrateStack", s + 22, side * (edge + 1.2))
	end
	-- Somebody lost a load. It lies all over the road, and it is only cardboard.
	if isPlain and rng:chance(if piece.profile == "City" then 0.1 else 0.13) then
		local s = rng:range(math.max(from, 20), long - 22)
		for _ = 1, rng:int(10, 18) do
			local d = rng:range(-asphalt + 0.8, asphalt - 0.8)
			if math.abs(d) > profile.median / 2 + 0.6 then
				local x, _, z = Shapes.at(path, s + rng:range(-9, 14), d)
				tools.put(rng:pick(BOXES), x, z, rng:range(0, 6))
			end
		end
	end
end

return Life

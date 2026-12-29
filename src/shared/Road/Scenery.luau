--!strict
-- What stands along the scenic stretches: boats and lighthouses by the sea, cranes at the docks, pines on the mountain,
-- lamps in the tunnels, and a place to stop here and there. Dressing asks for it and does the rest.
local Buildings = require("./Buildings")
local Lays = require("./Lays")
local Profiles = require("./Profiles")
local Rng = require("./Rng")
local Route = require("./Route")
local Shapes = require("./Shapes")

local Scenery = {}
local PI = math.pi

-- What Dressing lends: ways to put things down.
export type Tools = {
	rng: Rng.Rng, hand: number,
	put: (name: string, x: number, z: number, heading: number, tint: number?, y: number?) -> any,
	beside: (name: string, s: number, d: number, turn: number?, tint: number?) -> any,
	height: (x: number, z: number) -> number,
	nameIt: (base: any, kind: string) -> (),
	sign: (s: number, d: number, y: number, forward: number, width: number, high: number, text: string, dark: boolean) -> (),
	plant: (from: number, to: number, perSide: number, nearest: number, keepOut: { { number } }?) -> (),
}

local TUNNELS = { "NORTH RIDGE TUNNEL", "OLD KING TUNNEL", "SALTPAN TUNNEL", "HALF MOON TUNNEL" }
Scenery.stops = { "Diner", "Diner", "Motel", "Station" }

-- A building with its own ground round it, its front to the road. Returns how much of the road it takes.
function Scenery.stop(tools: Tools, piece: Route.Piece, kind: string, s: number, side: number): number
	local style = Buildings[kind]
	local d = side * (Profiles.outer(Profiles.list[piece.profile]) + 2.5 + (if kind == "Station" then 11 else style.depth / 2))
	local base = tools.beside(kind, s, d)
	base.y = Shapes.height(piece.path, s) + 0.02
	tools.nameIt(base, kind)
	return style.width / 2 + 3
end

-- Trees and rocks on whatever slope there is. low, high: metres from the road's edge.
local function wild(tools: Tools, piece: Route.Piece, side: number, count: number, low: number, high: number, kinds: { string })
	local rng, path = tools.rng, piece.path
	local outer = Profiles.outer(Profiles.list[piece.profile])
	for _ = 1, math.floor(count * path.length / 100 + rng:next()) do
		local s = rng:range(2, path.length - 2)
		local most = math.min(high, Lays.reach(path, s, side) - outer - 2)
		if most > low then
			local x, _, z = Shapes.at(path, s, side * (outer + rng:range(low, most)))
			local kind = rng:pick(kinds)
			local prop = tools.put(kind, x, z, rng:range(0, 2 * PI), rng:int(1, 4))
			if string.sub(kind, 1, 4) ~= "Rock" then
				prop.y -= 0.35 -- the roots of a tree on a slope
			end
		end
	end
end

local PINES = { "Pine", "PineTall", "Pine", "Bush", "RockA" }
local COASTAL = { "Pine", "TreeSmall", "Bush", "Bush", "GrassTuft" }

local function coast(tools: Tools, piece: Route.Piece)
	local rng, path, side = tools.rng, piece.path, piece.sceneSide
	local outer = Profiles.outer(Profiles.list[piece.profile])
	local room = Profiles.EDGE - outer
	local water = Lays.SEA - piece.frame.y
	local part = piece.part
	local inner = if side < 0 then piece.right :: Lays.Side else piece.left :: Lays.Side
	local shore = if side < 0 then piece.left :: Lays.Side else piece.right :: Lays.Side
	local function afloat(name: string, s: number, out: number, turn: number, tint: number?): any
		local x, _, z, h = Shapes.at(path, s, side * (outer + out))
		return tools.put(name, x, z, h + turn, tint, water)
	end

	if inner.from == "Wall" or inner.to == "Wall" then
		wild(tools, piece, -side, 9, 6.5, 6 + (room - 6) * 0.5, COASTAL)
		wild(tools, piece, -side, 2.5, 0.8, 1.6, { "RockA", "GrassTuft", "Bush" })
	end
	if part == "Shore" or part == "ShoreEnd" then
		return
	end

	if part == "Port" then
		-- Containers on one side of the road; on the other the quay, with a crane over a ship.
		local quay = 6 + (room - 6) * 0.6
		afloat("Ship", 50, quay + (room - 6) * 0.1 + 9.6, if rng:chance(0.5) then PI / 2 else -PI / 2)
		tools.beside("Crane", rng:range(22, 40), side * (outer + quay - 9.2))
		if room > 32 then
			tools.beside("Crane", rng:range(64, 84), side * (outer + quay - 9.2))
			for at = 10, 95, 28 do
				tools.beside(rng:pick({ "ContainersB", "ContainersB", "ContainersA" }), at, side * (outer + 6.5))
			end
		end
		for at = 5, 95, 10 do
			tools.beside("Bollard", at, side * (outer + quay - 0.6), 0)
		end
		for at = 10, 95, 16 do
			for _, d in { 7, 17 } do
				if rng:chance(0.8) and d + 5 < 6 + (room - 6) * 0.7 then
					tools.beside(rng:pick({ "ContainersA", "ContainersA", "ContainersB" }), at + rng:range(-1, 1), -side * (outer + d))
				end
			end
		end
	elseif part == "Dock" then
		for at = 12, 90, 26 do
			tools.beside("StreetLamp", at, -side * (outer + 0.9))
		end
	elseif part == "Stop" then
		local kind = rng:pick(Scenery.stops)
		local s = if rng:chance(0.45) then 68 else 50
		Scenery.stop(tools, piece, kind, s, -side)
		if s > 60 then
			local wheel = tools.beside("FerrisWheel", 22, -side * (outer + 12), 0)
			wheel.y = 0
		end
		for at = 4, 96, 23 do
			tools.beside("StreetLamp", at, -side * (outer + 0.7))
		end
	elseif inner.from == "Shelf" or inner.to == "Shelf" then
		local flat = if inner.to == "Shelf" then 78 else 22
		for _ = 1, 2 do
			tools.beside("Bench", flat + rng:range(-8, 8), -side * (outer + 3), if side > 0 then -PI / 2 else PI / 2)
		end
	end

	-- Out on the water.
	if shore.to == "Sea" or shore.from == "Sea" then
		if rng:chance(0.45) then
			local s, out = rng:range(20, path.length - 20), rng:range(34, 60)
			afloat("SeaRock", s, out, rng:range(0, 6))
			if rng:chance(0.5) then
				afloat("Lighthouse", s, out, if side < 0 then PI / 2 else -PI / 2).y = water + 3.4
			end
		end
		for _ = 1, rng:int(0, 2) do
			afloat("SailBoat", rng:range(0, path.length), rng:range(80, 260), rng:range(0, 6))
		end
		if rng:chance(0.12) then
			afloat("Ship", path.length / 2, rng:range(240, 330), rng:pick({ PI / 2, -PI / 2 }) + rng:range(-0.4, 0.4))
		end
	end
end

local function pass(tools: Tools, piece: Route.Piece)
	local rng, path = tools.rng, piece.path
	local outer = Profiles.outer(Profiles.list[piece.profile])
	for _, side in { -1, 1 } do
		local lay = if side < 0 then piece.left :: Lays.Side else piece.right :: Lays.Side
		local isInside = piece.part == "Hairpin" and side * path.bend > 0
		if isInside then
			wild(tools, piece, side, 7, 3, 24, PINES)
		elseif lay.from == "Shelf" or lay.to == "Shelf" then
			if piece.part ~= "Summit" then
				wild(tools, piece, side, 6, 5, 26, PINES)
			end
		else
			local isRock = lay.from == "Wall" or lay.to == "Wall"
			wild(tools, piece, side, 13, if isRock then 6.5 else 2.5, 34, PINES)
			if isRock then
				wild(tools, piece, side, 3, 0.8, 1.5, { "RockA", "GrassTuft" })
			end
		end
	end
	if piece.part == "Hairpin" then
		local out = -math.sign(path.bend)
		for t = 0.22, 0.79, 0.07 do
			local prop = tools.beside("Chevron", path.length * t, out * (outer - 0.35), PI)
			if path.bend > 0 then
				prop.name = "ChevronLeft"
			end
		end
	elseif piece.part == "Summit" then
		local side = if (piece.left :: Lays.Side).to == "Shelf" then -1 else 1
		local kind = rng:pick({ "HouseC", "Church", "Diner", "Motel" })
		if Buildings[kind] then
			Scenery.stop(tools, piece, kind, 52, side)
		else
			tools.beside(kind, 52, side * (outer + 13), nil, rng:int(1, 4)).y = 0
		end
		for at = 8, 92, 28 do
			tools.beside("StreetLamp", at, side * (outer + 0.7))
		end
		-- With its back to the road, for the view.
		tools.beside("Bench", 18, -side * (outer - 0.8), if side > 0 then -PI / 2 else PI / 2)
		tools.beside("Bench", 84, side * (outer + 2.5), if side > 0 then PI / 2 else -PI / 2)
		tools.beside("WindTurbine", 14, side * (outer + 25), if side > 0 then PI / 2 else -PI / 2)
	elseif math.abs(path.rise) > 5 then
		tools.beside("WarnSign", path.length - 14, tools.hand * (outer - 0.5), PI)
	end
end

local function tunnel(tools: Tools, piece: Route.Piece)
	local path, part = piece.path, piece.part
	local outer = Profiles.outer(Profiles.list[piece.profile])
	local s0, s1 = if part == "TunnelIn" then path.length * 0.66 else 0, if part == "TunnelOut" then path.length * 0.34 else path.length
	local isWide = outer > 10
	for at = s0 + 6, s1 - 2, 13 do
		for _, d in if isWide then { -8.2, 8.2 } else { 0 } do
			local x, y, z, h = Shapes.at(path, at, d)
			tools.put("TunnelLight", x, z, h, nil, y + (if isWide then 7.35 else 7.56))
		end
	end
	for at = s0 + 30, s1 - 10, 52 do
		local x, y, z, h = Shapes.at(path, at, if isWide then 3.5 else 1.6)
		tools.put("TunnelFan", x, z, h, nil, y + 6.55)
	end
	if s0 > 0 or s1 < path.length then
		for _, side in { -1, 1 } do
			local rng = tools.rng
			for _ = 1, 9 do
				local s = if s0 > 0 then rng:range(4, path.length) else rng:range(0, path.length - 4)
				local x, _, z = Shapes.at(path, s, side * (outer + rng:range(8, 26)))
				tools.put(rng:pick(PINES), x, z, rng:range(0, 6), rng:int(1, 4))
			end
		end
		local name = TUNNELS[piece.exits[1].plan.seed % #TUNNELS + 1]
		if s0 > 0 then
			tools.sign(s0, 0, 10.2, -0.62, 12, 1.5, name, false)
		end
	else
		wild(tools, piece, -1, 5, 8, 24, PINES)
		wild(tools, piece, 1, 5, 8, 24, PINES)
	end
end

function Scenery.build(tools: Tools, piece: Route.Piece)
	local rng, path = tools.rng, piece.path
	local outer = Profiles.outer(Profiles.list[piece.profile])
	local part = piece.part or ""
	if piece.profile == "Highway" and string.sub(part, 1, 6) ~= "Tunnel" then
		for at = 25, path.length - 5, 50 do
			tools.beside("HighwayLamp", at, 0, 0)
		end
	end
	if piece.scene == "Coast" then
		coast(tools, piece)
	elseif piece.scene == "Pass" then
		pass(tools, piece)
	elseif piece.scene == "Tunnel" then
		tunnel(tools, piece)
	elseif string.sub(part, 1, 6) == "Bridge" then
		if piece.profile ~= "Highway" then
			for at = 15, path.length - 5, 30 do
				tools.beside("StreetLamp", at, (if at % 60 == 15 then 1 else -1) * (outer + 0.35))
			end
		end
		for _ = 1, if piece.isLaid then 0 else rng:int(1, 4) do
			local x, _, z = Shapes.at(path, rng:range(50, path.length - 50), rng:side() * rng:range(45, 260))
			tools.put("SailBoat", x, z, rng:range(0, 6), nil, Lays.SEA - piece.frame.y)
		end
	elseif part == "Stadium" then
		local side = piece.sceneSide
		local x, _, z, h = Shapes.at(path, 50, side * 108)
		local base = tools.put("Stadium", x, z, h - side * PI / 2, nil, Profiles.PLAIN)
		tools.nameIt(base, "Stadium")
		for at = 10, 90, 20 do
			tools.beside("StreetLamp", at, side * (outer + 6))
		end
		tools.plant(3, path.length - 3, 6, outer + 8)
	else
		tools.plant(3, path.length - 3, if piece.profile == "Rural" then 13 else 8, outer + 5)
	end
end

return Scenery

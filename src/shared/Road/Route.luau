--!strict
-- Plans the road. A piece is a stretch of road with one way in and one or more ways out; asking for the next piece
-- from the same exit always gives the same answer, so nothing has to be stored or sent.
local Lays = require("./Lays")
local Profiles = require("./Profiles")
local Rng = require("./Rng")
local Scenes = require("./Scenes")
local Shapes = require("./Shapes")

export type Frame = { x: number, y: number, z: number, heading: number } -- world metres and radians

-- Carried from piece to piece along one road.
type Plan = {
	seed: number,
	index: number,
	axis: number, -- the way this road heads in the long run; it never strays far from it
	left: number, -- pieces before the next kind of road
	last: string,
	scene: Scenes.State?, -- the sight this road is in the middle of
	zone: string?, -- Works for a part of town where things are made
	only: string?, -- this kind of road and no other, without crossings and exits
	laid: Laid?, -- a road that was drawn by hand: what comes next on it
	quiet: number?, -- pieces to go without a crossing, where turning off would lead back into the mountain
}

-- One piece of a road that was drawn by hand, for the opening film, and what follows: straight on, to the left, to the right.
export type Laid = {
	kind: string, profile: string, to: string?, length: number?, degrees: number?, scene: string?, part: string?, zone: string?, seed: number, isCorner: boolean?,
	left: Lays.Side?, right: Lays.Side?, next: { [number]: Laid }?,
}

export type Exit = { frame: Frame, profile: string, plan: Plan, isSide: boolean }

export type Piece = {
	id: number,
	kind: string, -- Road, Change, Cross or Exit
	profile: string,
	toProfile: string, -- differs in a Change
	path: Shapes.Path,
	side: Shapes.Path?, -- the slip road of an Exit
	half: number, -- half the size of a Cross
	corner: number, -- its corner radius
	frame: Frame,
	exits: { Exit },
	reach: number, -- no part of the asphalt is further from the middle than this
	middleX: number,
	middleZ: number,
	isCorner: boolean, -- the first piece of a side street, right behind the houses of the main one
	besideHighway: number, -- 1 or -1 when the highway runs close on that side, else 0
	seed: number, -- for whatever stands along it
	key: string, -- pieces with the same key share their meshes
	scene: string?, -- what there is to see here
	part: string?, -- which part of that this is, such as a bridge or a hairpin
	sceneSide: number, -- the side of it the sea is on, or the inside of the first hairpin
	left: Lays.Side?, right: Lays.Side?, -- how the land lies, where it is not as usual
	zone: string?,
	isLaid: boolean?, -- by hand
}

local Route = {}

Route.HILL = 7
Route.EXIT_START = 25 -- m into an Exit piece where the slip road leaves
Route.EXIT_SPREAD = 0.42 -- rad between the highway and the end of the slip road

local MAX_STRAY = { City = 0.42, Rural = 0.85, Highway = 0.5 }
local paths: { [string]: Shapes.Path } = {}

local function path(length: number, bend: number, rise: number): Shapes.Path
	local key = `{length}/{math.round(math.deg(bend))}/{rise}`
	local found = paths[key]
	if not found then
		found = Shapes.new(length, bend, rise)
		paths[key] = found
	end
	return found
end

function Route.toWorld(frame: Frame, x: number, y: number, z: number, heading: number): Frame
	local s, c = math.sin(frame.heading), math.cos(frame.heading)
	return {
		x = frame.x + x * c + z * s,
		y = frame.y + y,
		z = frame.z - x * s + z * c,
		heading = frame.heading + heading,
	}
end

function Route.toLocal(frame: Frame, x: number, z: number): (number, number)
	local s, c = math.sin(frame.heading), math.cos(frame.heading)
	local dx, dz = x - frame.x, z - frame.z
	return dx * c - dz * s, dx * s + dz * c
end

local function stay(rng: Rng.Rng, profile: string): number
	return if profile == "City" then rng:int(7, 12) elseif profile == "Rural" then rng:int(6, 10) else rng:int(8, 13)
end

local function finish(piece: any, frame: Frame, plan: Plan): Piece
	piece.frame = frame
	piece.half = piece.half or 0
	piece.corner = piece.corner or 0
	piece.toProfile = piece.toProfile or piece.profile
	piece.id = Rng.hash(plan.seed, plan.index, 7)
	piece.seed = piece.id
	piece.isCorner = plan.index == 0 and plan.last == "Cross"
	piece.sceneSide = piece.sceneSide or 1
	piece.zone = plan.zone
	piece.besideHighway = if plan.index == 0 and plan.last == "ExitLeft" then 1 elseif plan.index == 0 and plan.last == "ExitRight" then -1 else 0

	local nextPlan: Plan = {
		seed = plan.seed, index = plan.index + 1, axis = plan.axis, left = plan.left - (if piece.scene or plan.only then 0 else 1), last = piece.kind,
		scene = piece.nextScene, zone = plan.zone, only = plan.only,
		quiet = if piece.scene then 4 elseif plan.quiet and plan.quiet > 1 then plan.quiet - 1 else nil,
	}
	if piece.kind == "Change" then
		local rng = Rng.new(plan.seed, plan.index, 3)
		nextPlan.left = stay(rng, piece.toProfile)
		nextPlan.zone = if piece.toProfile == "City" and rng:chance(0.4) then "Works" else nil
	end
	local p: Shapes.Path = piece.path
	local ex, ey, ez, eh = Shapes.at(p, p.length, 0)
	local exits: { Exit } = {
		{ frame = Route.toWorld(frame, ex, ey, ez, eh), profile = piece.toProfile, plan = nextPlan, isSide = false },
	}
	local function sideRoad(n: number, x: number, z: number, heading: number, profile: string, last: string)
		local f = Route.toWorld(frame, x, 0, z, heading)
		local seed = Rng.hash(plan.seed, plan.index, 100 + n)
		local left = stay(Rng.new(seed), if profile == "Ramp" then "Rural" else profile)
		local axis = f.heading
		table.insert(exits, {
			frame = f, profile = profile, isSide = true,
			-- Turning off twice in a row would lead back over the road that was left.
			plan = { seed = seed, index = 0, axis = axis, left = left, last = last, quiet = if profile == "Rural" then 4 else nil },
		})
	end
	if piece.kind == "Cross" then
		sideRoad(1, -piece.half, piece.half, -math.pi / 2, piece.profile, "Cross")
		sideRoad(2, piece.half, piece.half, math.pi / 2, piece.profile, "Cross")
	elseif piece.side then
		local side: Shapes.Path = piece.side
		local x, _, z, h = Shapes.at(side, side.length, 0)
		sideRoad(1, x + piece.sideX, z + Route.EXIT_START, h, "Ramp", if h < 0 then "ExitLeft" else "ExitRight")
	end
	piece.exits = exits

	local mx, _, mz = Shapes.at(p, p.length / 2, 0)
	local middle = Route.toWorld(frame, mx, 0, mz, 0)
	piece.middleX, piece.middleZ = middle.x, middle.z
	piece.reach = p.length / 2 + Profiles.outer(Profiles.list[piece.profile]) + 8
	return piece
end

-- The next piece of a sight.
local function onward(scene: Scenes.State, frame: Frame, profile: string, plan: Plan): Piece
	local steps = Scenes.steps(scene.name, scene.seed, profile)
	local step = steps[scene.at]
	local side = scene.side
	local degrees = if step.degrees then step.degrees * side else 0
	if step.free then
		local rng = Rng.new(plan.seed, plan.index, 5)
		local stray, most = frame.heading - plan.axis, MAX_STRAY[profile]
		degrees = rng:side() * step.free
		if math.abs(stray + math.rad(degrees)) > most then
			degrees = (if stray > 0 then -1 else 1) * step.free
		end
		if math.abs(stray + math.rad(degrees)) > most then
			degrees = 0
		end
	end
	local rise = step.rise or 0
	local left = { from = scene.left, to = if side < 0 then step.a else step.b }
	local right = { from = scene.right, to = if side > 0 then step.a else step.b }
	local isLast = scene.at >= #steps
	return finish({
		kind = "Road", profile = profile, path = path(step.length, math.rad(degrees), rise), scene = scene.name, part = step.part, sceneSide = side, left = left, right = right,
		nextScene = if isLast then nil else { name = scene.name, seed = scene.seed, at = scene.at + 1, side = side, left = left.to, right = right.to },
		key = `{profile}/{step.length}/{degrees}/{rise}/{left.from}{left.to}/{right.from}{right.to}/{step.part or ""}`,
	}, frame, plan)
end

-- The first piece of a world. only: a road that stays of one kind for good, such as Highway.
function Route.start(seed: number, only: string?): Piece
	local plan: Plan = { seed = Rng.hash(seed), index = 0, axis = 0, left = 9, last = "Road", only = only }
	if only then
		return finish({ kind = "Road", profile = only, path = path(100, 0, 0), key = `{only}/100/0/0` }, { x = 0, y = 0, z = 0, heading = 0 }, plan)
	end
	return finish({ kind = "Road", profile = "City", path = path(100, 0, 0), key = "City/100/0/0" },
		{ x = 0, y = 0, z = 0, heading = 0 }, plan)
end

-- Exactly the piece that was asked for. Exits that lead nowhere are left out.
local function lay(laid: Laid, frame: Frame): Piece
	local plan: Plan = { seed = laid.seed, index = 1, axis = 0, left = 9, last = "Road", zone = laid.zone }
	local made: any = { kind = laid.kind, profile = laid.profile, toProfile = laid.to, scene = laid.scene, part = laid.part, left = laid.left, right = laid.right, isLaid = true }
	if laid.kind == "Cross" then
		made.half, made.corner = Profiles.asphalt(Profiles.list.City) + 5 + 5, 5
		made.path, made.key = path(made.half * 2, 0, 0), "Cross/City"
	else
		local sides = if laid.left and laid.right then `{laid.left.from}{laid.left.to}/{laid.right.from}{laid.right.to}` else ""
		made.path = path(laid.length or 100, math.rad(laid.degrees or 0), 0)
		made.key = `Laid/{laid.kind}/{laid.profile}/{laid.to or ""}/{laid.length}/{laid.degrees or 0}/{laid.part or ""}/{sides}`
	end
	local piece = finish(made, frame, plan)
	piece.isCorner = laid.isCorner == true
	local exits = {}
	for i, exit in piece.exits do
		local after = if laid.next then laid.next[i] else nil
		if after then
			exit.plan.laid = after
			table.insert(exits, exit)
		end
	end
	piece.exits = exits
	return piece
end

-- Where such a road begins, for World.new.
function Route.film(first: Laid, frame: Frame): Exit
	return { frame = frame, profile = first.profile, isSide = false, plan = { seed = first.seed, index = 0, axis = 0, left = 9, last = "Road", laid = first } }
end

-- leftHand: traffic keeps left, so slip roads leave on the left.
function Route.next(exit: Exit, leftHand: boolean): Piece
	local plan, frame, profile = exit.plan, exit.frame, exit.profile
	if plan.laid then
		return lay(plan.laid, frame)
	end
	local rng = Rng.new(plan.seed, plan.index)
	local stray = frame.heading - plan.axis

	if profile == "Ramp" then
		return finish({ kind = "Change", profile = "Ramp", toProfile = "Rural", path = path(80, 0, 0), key = "Change/Ramp/Rural" }, frame, plan)
	end

	if plan.scene then
		return onward(plan.scene :: Scenes.State, frame, profile, plan)
	end

	local isHigh = frame.y > 1
	if plan.left <= 0 and not isHigh then
		local to = if profile == "City" then rng:pick({ "Rural", "Highway", "Highway" })
			elseif profile == "Rural" then rng:pick({ "City", "City", "Highway" })
			else rng:pick({ "City", "City", "Rural" })
		return finish({ kind = "Change", profile = profile, toProfile = to, path = path(80, 0, 0), key = `Change/{profile}/{to}` }, frame, plan)
	end

	-- Every now and then something worth the drive.
	if profile ~= "City" and not isHigh and plan.index > 0 and plan.last == "Road" and not plan.quiet and plan.left >= 2 and rng:chance(if profile == "Highway" then 0.24 else 0.26) then
		-- The first hairpin turns away from where the road has come from.
		local side = if stray > 0.02 then -1 elseif stray < -0.02 then 1 else rng:side()
		return onward({ name = Scenes.pick(rng, profile), seed = Rng.hash(plan.seed, plan.index, 23), at = 1, side = side, left = "Fall", right = "Fall" }, frame, profile, plan)
	end

	-- Hills belong to open country. They end before the road turns into a street.
	if profile ~= "City" then
		local mustDescend = isHigh and plan.left <= 2
		local rise = if isHigh and (mustDescend or rng:chance(0.4)) then -Route.HILL
			elseif not isHigh and plan.left >= 4 and rng:chance(0.22) then Route.HILL
			else 0
		if rise ~= 0 then
			return finish({ kind = "Road", profile = profile, path = path(140, 0, rise), key = `{profile}/140/0/{rise}` }, frame, plan)
		end
	end

	if not plan.only and not isHigh and not plan.quiet and plan.last ~= "Cross" and plan.last ~= "Exit" and plan.left >= 1 then
		if profile == "City" and rng:chance(0.62) then
			local half = Profiles.asphalt(Profiles.list.City) + 5 + 5
			return finish({ kind = "Cross", profile = "City", half = half, corner = 5, path = path(half * 2, 0, 0), key = "Cross/City" }, frame, plan)
		elseif profile == "Rural" and rng:chance(0.2) then
			local half = Profiles.asphalt(Profiles.list.Rural) + 7 + 4
			return finish({ kind = "Cross", profile = "Rural", half = half, corner = 7, path = path(half * 2, 0, 0), key = "Cross/Rural" }, frame, plan)
		elseif profile == "Highway" and rng:chance(0.24) then
			local hand = if leftHand then -1 else 1
			local highway, ramp = Profiles.list.Highway, Profiles.list.Ramp
			-- Leaves along the outer lane and ends well clear of the guard rail.
			local sideX = hand * (Profiles.asphalt(highway) - highway.shoulder - 1.4)
			return finish({
				kind = "Exit", profile = "Highway", path = path(180, 0, 0), sideX = sideX,
				side = Shapes.new(150, hand * Route.EXIT_SPREAD, 0),
				key = `Exit/{hand}`, ramp = ramp,
			}, frame, plan)
		end
	end

	-- A bend, turning back whenever the road has strayed.
	if plan.last ~= "Cross" or profile ~= "City" then
		local most = MAX_STRAY[profile]
		local degrees, length = 20, 100
		if profile == "Rural" then
			degrees, length = rng:pick({ 22, 40 }), 110
		elseif profile == "Highway" then
			degrees, length = 22, 180
		end
		if rng:chance(if profile == "Rural" then 0.62 elseif profile == "City" then 0.3 else 0.45) then
			local angle = math.rad(degrees)
			local side = rng:side()
			if math.abs(stray + side * angle) > most then
				side = if stray > 0 then -1 else 1
			end
			if math.abs(stray + side * angle) <= most then
				return finish({ kind = "Road", profile = profile, path = path(length, side * angle, 0), key = `{profile}/{length}/{side * degrees}/0` }, frame, plan)
			end
		end
	end
	return finish({ kind = "Road", profile = profile, path = path(100, 0, 0), key = `{profile}/100/0/0` }, frame, plan)
end

return Route

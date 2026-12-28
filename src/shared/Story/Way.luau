--!strict
-- Finds a road for a job: of the right kind, and with the right thing at the end of it. The same number always gives the
-- same road, so it is only a matter of looking through numbers. No Roblox calls.
local Route = require("../Road/Route")

local Way = {}

local TRIES, PIECES = 400, 60

-- How far it is to where a sight begins to be seen, if that is the first one on the road. Nil if it is not.
local function reach(seed: number, road: string, sight: string, leftHand: boolean, most: number): number?
	local piece, way = Route.start(seed, road), 0
	for _ = 1, PIECES do
		if piece.scene then
			return if piece.scene == sight then way else nil
		end
		way += piece.path.length
		if way > most then
			return nil
		end
		piece = Route.next(piece.exits[1], leftHand)
	end
	return nil
end

-- pick: a number to begin looking at. Returns the number of the road and how far it is, m.
function Way.find(road: string, sight: string?, metres: number, leftHand: boolean, pick: number): (number, number)
	if not sight then
		return pick, metres
	end
	local best, off, far = pick, math.huge, metres
	for i = 0, TRIES - 1 do
		local at = reach(pick + i, road, sight, leftHand, metres * 1.4)
		if at then
			-- A little way in, so that it lies there in front of the windscreen.
			local whole = at + 260
			if math.abs(whole - metres) < off then
				best, off, far = pick + i, math.abs(whole - metres), whole
				if off < metres * 0.2 then
					break
				end
			end
		end
	end
	return best, far
end

return Way

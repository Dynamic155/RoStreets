--!strict
-- What the parts bolted to an engine do to it. No Roblox calls. Blowing is torque on top, 0 to 1 of `gain`.
local Settings = require("./Settings")

-- gain: extra torque at full boost. from, to: rpm where the boost begins and where it is all there. lag: s to build up.
export type Charger = { gain: number, from: number, to: number, lag: number, kind: string }
export type Tune = { power: number, revs: number, charger: Charger?, pops: number }

local Tune = {}

local CHARGERS: { [string]: Charger } = {
	["turbo.street"] = { gain = 0.24, from = 1800, to = 3400, lag = 0.22, kind = "turbo" },
	["turbo.big"] = { gain = 0.48, from = 2900, to = 5000, lag = 0.55, kind = "turbo" },
	["turbo.twins"] = { gain = 0.34, from = 1500, to = 2900, lag = 0.25, kind = "turbo" },
	["turbo.diesel"] = { gain = 0.62, from = 2100, to = 3700, lag = 0.7, kind = "turbo" },
	["blower.roots"] = { gain = 0.36, from = -4000, to = 2600, lag = 0.04, kind = "blower" },
}
-- Extra torque, extra revs, and how much more the pipe crackles.
local EXTRAS: { [string]: { power: number, revs: number?, pops: number? } } = {
	["intake.cone"] = { power = 0.03 }, ["intake.trumpets"] = { power = 0.09 },
	["exhaust.cannon"] = { power = 0.04, pops = 1 }, ["exhaust.titan"] = { power = 0.07, pops = 2 },
	["air.cold"] = { power = 0.03 }, ["air.snorkel"] = { power = 0.05 },
	["pipes.twin"] = { power = 0.04, pops = 1 }, ["pipes.side"] = { power = 0.07, pops = 2 }, ["pipes.stacks"] = { power = 0.06, pops = 2 },
	["exhaust.sport"] = { power = 0.03, pops = 1 }, ["exhaust.big"] = { power = 0.05, pops = 2 }, ["exhaust.dual"] = { power = 0.04, pops = 1 }, ["exhaust.side"] = { power = 0.07, pops = 2 },
	["exhaust.center"] = { power = 0.05, pops = 1 }, ["exhaust.high"] = { power = 0.07, pops = 2 }, ["exhaust.stack"] = { power = 0.03 }, ["exhaust.stacks"] = { power = 0.06, pops = 1 },
	["roof.scoop"] = { power = 0.02 },
	["cooling.race"] = { power = 0.03 },
	["tune.street"] = { power = 0.05, revs = 200 }, ["tune.race"] = { power = 0.10, revs = 600 },
}

function Tune.of(parts: { [string]: string }): Tune
	local tune: Tune = { power = 1, revs = 0, charger = CHARGERS[parts.charger or ""], pops = 0 }
	for _, id in parts do
		local extra = EXTRAS[id]
		if extra then
			tune.power += extra.power
			tune.revs += extra.revs or 0
			tune.pops += extra.pops or 0
		end
	end
	return tune
end

-- How far the boost could come up at these revs, 0 to 1.
function Tune.reach(charger: Charger, rpm: number): number
	local t = math.clamp((rpm - charger.from) / (charger.to - charger.from), 0, 1)
	return t * t * (3 - 2 * t)
end

-- Horsepower at the best revs, for the price tag.
function Tune.horsepower(engine: Settings.Engine, tune: Tune): number
	local best, top = 0, engine.maxRpm + tune.revs
	for rpm = engine.idleRpm, top, 100 do
		local torque = engine.torqueCurve:evaluate((rpm - engine.idleRpm) / (top - engine.idleRpm)) * engine.maxTorque * tune.power
		if tune.charger then
			torque *= 1 + tune.charger.gain * Tune.reach(tune.charger, rpm)
		end
		best = math.max(best, torque * rpm * math.pi / 30 / 745.7)
	end
	return math.floor(best + 0.5)
end

return Tune

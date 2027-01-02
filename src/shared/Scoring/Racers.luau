--!strict
-- Other racers who are out on the road, and the rules of a race with one of them. No Roblox calls; client/Racers puts
-- them on the road, and the server looks here for what a win pays.
export type Racer = {
	id: string, name: string, car: string, wrap: string, plate: string,
	pace: number, -- km/h they race at
	cash: number, -- for beating them
	meet: string, won: string, lost: string, -- what they say, and when they have won or lost
}

local Racers = {}

Racers.list = {
	{ id = "Pip", name = "Pip", car = "kei", wrap = "wrap.KeiStripes", plate = "PIP 660", pace = 118, cash = 300, meet = "Small car, big plans", won = "All three cylinders!", lost = "Downhill I would have had you" },
	{ id = "Juno", name = "Juno", car = "roadster", wrap = "wrap.RoadsterBlades", plate = "JUNO", pace = 136, cash = 400, meet = "Try to keep up with my hair", won = "Lovely breeze up here", lost = "Something in my eye" },
	{ id = "Moth", name = "Moth", car = "hatch", wrap = "wrap.HatchCheckers", plate = "MOTH", pace = 146, cash = 450, meet = "I go where the lights are", won = "Too slow for the lights", lost = "You burn bright" },
	{ id = "Reva", name = "Reva", car = "sedan", wrap = "wrap.SedanBlades", plate = "REVA", pace = 158, cash = 550, meet = "First to the gate. No excuses", won = "No excuses, remember?", lost = "Fine. Good drive" },
	{ id = "Duke", name = "Duke", car = "muscle", wrap = "wrap.MuscleStripes", plate = "DUKE V8", pace = 170, cash = 650, meet = "Eight cylinders say hello", won = "And eight say goodbye", lost = "She was not even warm" },
	{ id = "Koa", name = "Koa", car = "rally", wrap = "wrap.RallyBlades", plate = "KOA", pace = 180, cash = 750, meet = "Flat out, over crest. Coming?", won = "Should have brought notes", lost = "I want your notes" },
	{ id = "Vesper", name = "Vesper", car = "super", wrap = "wrap.SuperBlades", plate = "VESPER", pace = 196, cash = 1000, meet = "You may look at my tail lights", won = "As expected", lost = "That never happened" },
} :: { Racer }

Racers.SHORT, Racers.LONG = 1500, 2200 -- m a race is long
Racers.COUNT = 3 -- s before it begins, while both are rolling
Racers.GONE = 260 -- m ahead, and the other one gives up
Racers.EVERY = 32 -- s of a run that a race takes at least
Racers.MOST = 15 -- races that one run is paid for

function Racers.find(id: any): Racer?
	for _, racer in Racers.list do
		if racer.id == id then
			return racer
		end
	end
	return nil
end

-- Somebody worth meeting: about as fast as this player has been so far. best: km/h. dice: 0 to 1. taken: who is out already.
function Racers.pick(best: number, dice: number, taken: { [string]: any }): Racer?
	local fit: { Racer } = {}
	for i, racer in Racers.list do
		if not taken[racer.id] and (racer.pace <= best * 1.2 + 6 and racer.pace >= best * 0.62 or i == 1 and best < 110) then
			table.insert(fit, racer)
		end
	end
	if #fit == 0 then
		return nil
	end
	return fit[math.clamp(math.floor(dice * #fit) + 1, 1, #fit)]
end

-- What the races of one run pay, by what the player's device says it has won. Nil if that cannot be.
function Racers.pay(beaten: any, seconds: number, metres: number): (number?, number)
	if beaten == nil then
		return 0, 0
	elseif type(beaten) ~= "table" then
		return nil, 0
	end
	local cash, count = 0, #beaten
	if count > Racers.MOST or count * Racers.EVERY > seconds or count * 800 > metres then
		return nil, 0
	end
	for i = 1, count do
		local racer = Racers.find(beaten[i])
		if not racer then
			return nil, 0
		end
		cash += racer.cash
	end
	return cash, count
end

-- One race. mine, theirs: m along the road at the beginning.
function Racers.race(mine: number, metres: number)
	return setmetatable({ count = Racers.COUNT, from = mine, goal = mine + metres, metres = metres, result = nil :: string?, seconds = 0 }, { __index = Racers.rules })
end

Racers.rules = {}
export type Race = { count: number, from: number, goal: number, metres: number, result: string?, seconds: number, step: (Race, number, number, number) -> string? }

-- Returns Won or Lost once it is decided. Until the flag falls the goal stays as far away as it was.
function Racers.rules.step(self: any, dt: number, mine: number, theirs: number): string?
	if self.result then
		return self.result
	elseif self.count > 0 then
		self.count -= dt
		self.from, self.goal = mine, mine + self.metres
		return nil
	end
	self.seconds += dt
	-- Whoever is over the line by more in the same frame was there first.
	if mine >= self.goal or theirs >= self.goal then
		self.result = if mine >= theirs then "Won" else "Lost"
	elseif mine - theirs > Racers.GONE then
		self.result = "Won"
	elseif theirs - mine > Racers.GONE then
		self.result = "Lost"
	end
	return self.result
end

return Racers

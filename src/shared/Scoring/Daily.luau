--!strict
-- Three small jobs a day, the same for everybody, and something for coming back. A day is a day at Greenwich.
-- No Roblox calls.
export type Task = { id: string, key: string, name: string, goal: number, cash: number, isMost: boolean? } -- isMost: in one run
export type State = { day: number, done: { number }, isPaid: { boolean } }

local Daily = {}

-- One of each group a day: something for the whole day, something daring, and something for one good run.
local GROUPS: { { Task } } = {
	{
		{ id = "far", key = "metres", name = "Drive 12 km", goal = 12000, cash = 400 },
		{ id = "runs", key = "runs", name = "Finish 4 runs", goal = 4, cash = 400 },
		{ id = "time", key = "seconds", name = "Drive for 10 minutes", goal = 600, cash = 400 },
	},
	{
		{ id = "near", key = "misses", name = "Squeeze past 25 cars", goal = 25, cash = 500 },
		{ id = "sling", key = "slings", name = "Pull off 6 slingshots", goal = 6, cash = 500 },
		{ id = "side", key = "sideways", name = "Go sideways for 25 seconds", goal = 25, cash = 500 },
		{ id = "wrong", key = "against", name = "45 seconds on the wrong side", goal = 45, cash = 500 },
	},
	{
		{ id = "score", key = "total", name = "12,000 points in one run", goal = 12000, cash = 600, isMost = true },
		{ id = "combo", key = "combo", name = "A combo of x5", goal = 5, cash = 600, isMost = true },
		{ id = "long", key = "metres", name = "5 km in one run", goal = 5000, cash = 600, isMost = true },
	},
}
Daily.ALL = 1000 -- on top for all three
local GIFTS = { 250, 400, 600, 800, 1000, 1300, 2000 } -- for the first day in a row to the seventh, and every one after

function Daily.day(now: number): number
	return math.floor(now / 86400)
end

-- s until there are new ones.
function Daily.left(now: number): number
	return 86400 - now % 86400
end

function Daily.tasks(day: number): { Task }
	local list = {}
	for i, group in GROUPS do
		-- Steps through each group in its own rhythm, so that no two days in a row are the same.
		table.insert(list, group[(day + (day // #group) * (i - 1)) % #group + 1])
	end
	return list
end

function Daily.fresh(day: number): State
	return { day = day, done = { 0, 0, 0 }, isPaid = { false, false, false } }
end

-- What was saved, or a new sheet if that is broken or from another day.
function Daily.read(saved: any, day: number): State
	local state = Daily.fresh(day)
	if type(saved) == "table" and saved.day == day and type(saved.done) == "table" and type(saved.isPaid) == "table" then
		for i = 1, 3 do
			local n = saved.done[i]
			state.done[i] = if type(n) == "number" and n == n and n > 0 then n else 0
			state.isPaid[i] = saved.isPaid[i] == true
		end
	end
	return state
end

-- Counts a run. happened: numbers by the keys above. Returns the tasks that this finished.
function Daily.count(state: State, happened: { [string]: number }): { Task }
	local finished = {}
	for i, task in Daily.tasks(state.day) do
		local n = happened[task.key]
		if n and not state.isPaid[i] then
			state.done[i] = math.min(if task.isMost then math.max(state.done[i], n) else state.done[i] + n, task.goal)
			if state.done[i] >= task.goal then
				state.isPaid[i] = true
				table.insert(finished, task)
			end
		end
	end
	return finished
end

function Daily.isAll(state: State): boolean
	return state.isPaid[1] and state.isPaid[2] and state.isPaid[3]
end

-- Somebody has come. last: the day of their last gift, streak: how many in a row that was. Returns the new streak and
-- the gift, or nil if they had one today.
function Daily.gift(last: number, streak: number, day: number): (number, number?)
	if day <= last then
		return streak, nil
	end
	local new = if day == last + 1 then streak + 1 else 1
	return new, GIFTS[math.min(new, #GIFTS)]
end

return Daily

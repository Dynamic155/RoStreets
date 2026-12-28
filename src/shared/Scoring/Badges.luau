--!strict
-- What there is to be proud of. Each counts something that is saved anyway, pays once, and can have a badge on Roblox:
-- its number goes behind badge (docs/BADGES.md says how). While that is 0 it is still in the game itself.
local Cars = require("../Garage/Cars")
local Owner = require("./Owner")

export type Badge = { id: string, name: string, about: string, key: string, goal: number, cash: number, badge: number }

local Badges = {}

-- The numbers from the Creator Hub. 0: not on Roblox yet. See docs/BADGES.md.
local IDS: { [string]: number } = {
	first = 333130317962982,
	carrier = 2026195706381282,
	pair = 3704226165893690,
	winner = 348063431152195,
	shave = 3500099062619240,
	sling = 631929636647698,
	combo = 4090986499799487,
	drift = 2403969545712636,
	rain = 2082625129962126,
	wrong = 0,
	fifty = 0,
	far = 0,
	week = 0,
	haulier = 0,
	collector = 0,
	owner = 1847114141135901,
}

local function one(id: string, name: string, about: string, key: string, goal: number, cash: number): Badge
	return { id = id, name = name, about = about, key = key, goal = goal, cash = cash, badge = IDS[id] or 0 }
end

Badges.list = {
	one("first", "First drive", "Finish your first run", "runs", 1, 250),
	one("shave", "Close shave", "Squeeze past 100 cars", "misses", 100, 750),
	one("sling", "Slingshot", "Pull out of 25 slipstreams", "slings", 25, 750),
	one("combo", "On a roll", "Reach a combo of x8", "combo", 8, 1000),
	one("fifty", "Fifty thousand", "50,000 points in one run", "best", 50000, 1500),
	one("far", "Long haul", "20 km in one run", "farthest", 20000, 1500),
	one("drift", "Sideways", "One drift of 8 seconds", "drift", 8, 1000),
	one("wrong", "Wrong way", "5 minutes on the wrong side", "against", 300, 1000),
	one("rain", "Rain dance", "10 minutes in the rain", "rain", 600, 1000),
	one("carrier", "Signed for", "Deliver a load", "deliveries", 1, 500),
	one("haulier", "Haulier", "Deliver 25 loads", "deliveries", 25, 3000),
	one("winner", "First past the post", "Win a race against somebody", "wins", 1, 1000),
	one("pair", "Two sets of keys", "Own two cars", "cars", 2, 500),
	one("collector", "Full garage", "Own every car that is for sale", "cars", 14, 10000),
	one("owner", "Met the owner", `Be on the same server as {Owner.name}`, "met", 1, 2500),
	one("week", "Regular", "Come back 7 days in a row", "streak", 7, 2000),
} :: { Badge }

-- How far somebody is, as saved. cars is counted here.
function Badges.progress(badge: Badge, record: any): number
	if badge.key == "cars" then
		local n = 0
		for id in record.garages do
			-- Those that come with a pass are extra.
			n += if Cars.find(id).pass then 0 else 1
		end
		return n
	end
	return record[badge.key] or 0
end

-- What has been earned but not yet handed out.
function Badges.due(record: any): { Badge }
	local due = {}
	for _, badge in Badges.list do
		if not record.badges[badge.id] and Badges.progress(badge, record) >= badge.goal then
			table.insert(due, badge)
		end
	end
	return due
end

return Badges

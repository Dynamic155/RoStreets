--!strict
-- What turns up now and then during a run, for a short time only. No Roblox calls; client/Events puts it on the road.
export type Event = {
	id: string, title: string, call: string, -- what is written over the road, and under it
	seconds: number, points: number,
	won: string, lost: string,
	goal: number, -- things to do; for somebody to be stopped, m/s of knocks they can take
	isHunt: boolean, -- there is somebody to be stopped
	hurry: number?, -- how fast they go, as a share of the limit
	share: number, -- how often it comes
}

local Events = {}

Events.FIRST_FROM, Events.FIRST_TO = 25, 40 -- s into a run
Events.FROM, Events.TO = 40, 75 -- s between two

Events.list = {
	{ id = "Money", title = "MONEY TRUCK", call = "Ram it until it bursts", seconds = 70, points = 8000, won = "Money truck", lost = "The money got away", goal = 32, isHunt = true, hurry = 0.95, share = 4 },
	{ id = "Runner", title = "RUNAWAY", call = "Catch that car and take it out", seconds = 60, points = 6000, won = "Runaway", lost = "They got away", goal = 18, isHunt = true, hurry = 1.25, share = 3 },
	{ id = "Smash", title = "DEMOLITION", call = "Wreck 12 things beside the road", seconds = 40, points = 4000, won = "Demolition", lost = "Not enough broken", goal = 12, isHunt = false, share = 2 },
	{ id = "Close", title = "CLOSE CALLS", call = "Squeeze past 8 cars", seconds = 40, points = 4000, won = "Close calls", lost = "Not close enough", goal = 8, isHunt = false, share = 2 },
} :: { Event }

function Events.find(id: string): Event?
	for _, event in Events.list do
		if event.id == id then
			return event
		end
	end
	return nil
end

-- One of them, but not the same twice running. dice: 0 to 1.
function Events.pick(dice: number, last: string?): Event
	local total = 0
	for _, event in Events.list do
		total += if event.id == last then 0 else event.share
	end
	local at = dice * total
	for _, event in Events.list do
		if event.id ~= last then
			at -= event.share
			if at < 0 then
				return event
			end
		end
	end
	return if last == Events.list[1].id then Events.list[2] else Events.list[1]
end

return Events

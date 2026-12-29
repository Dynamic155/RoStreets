--!strict
-- The music: what plays in the main menu, and the stations of the car radio. id is the number Roblox gave the song when
-- it was uploaded (0: not there yet, and it is left out), seconds how long it is. No Roblox calls.
export type Song = { name: string, id: number, seconds: number, loud: number? }
export type Station = { name: string, short: string, songs: { Song } }

local Songs = {}

Songs.menu = { name = "Slipstream", id = 110359656634919, seconds = 72.45 } :: Song

Songs.stations = {
	{ name = "Night Drive", short = "NIGHT", songs = {
		{ name = "Neon Exit", id = 101271679305374, seconds = 176.82 }, { name = "Harbour Lights", id = 139404493966481, seconds = 146 }, { name = "Last Train Home", id = 136449065585048, seconds = 180.36 },
	} },
	{ name = "Drift FM", short = "DRIFT", songs = {
		{ name = "Sideways", id = 78421152821548, seconds = 95.86 }, { name = "Tunnel Vision", id = 133530069911905, seconds = 178.25 }, { name = "Red Line", id = 112314119842117, seconds = 142.47 },
	} },
	{ name = "Plush Radio", short = "PLUSH", songs = {
		{ name = "Bubble Boost", id = 87418467384953, seconds = 79.16 }, { name = "Plushie Parade", id = 111540060586551, seconds = 100.84 }, { name = "Strawberry Signal", id = 137580253926307, seconds = 112.77 },
	} },
	{ name = "Slow Lane", short = "SLOW", songs = {
		{ name = "Rain on the Roof", id = 112258580222943, seconds = 135.45 }, { name = "Two AM Noodles", id = 102844644161968, seconds = 189.25 }, { name = "Slow Lane", id = 86758685857342, seconds = 182.08 },
	} },
} :: { Station }

local GAP = 1.5 -- s of nothing between two songs

-- What is on a station at a time of the server, and how far into it. Everybody hears the same, and it goes on while
-- nobody listens. nil if none of its songs is there.
function Songs.at(station: number, time: number): (Song?, number)
	local one = Songs.stations[station]
	if not one then
		return nil, 0
	end
	local all = 0
	for _, song in one.songs do
		all += if song.id > 0 then song.seconds + GAP else 0
	end
	if all == 0 then
		return nil, 0
	end
	-- Each begins somewhere else in its day.
	local t = (time + station * 97) % all
	for _, song in one.songs do
		if song.id > 0 then
			if t < song.seconds + GAP then
				return song, t
			end
			t -= song.seconds + GAP
		end
	end
	return nil, 0
end

-- The next station that has something to play, or 0 for off. from: the one it is now.
function Songs.next(from: number, time: number): number
	for i = from + 1, #Songs.stations do
		if Songs.at(i, time) then
			return i
		end
	end
	return 0
end

return Songs

--!strict
-- The sums behind what one hears. No Roblox calls.
local Mix = {}

export type Band = { name: string, rpm: number }
Mix.on = { { name = "on1", rpm = 1000 }, { name = "on2", rpm = 2200 }, { name = "on3", rpm = 3600 }, { name = "on4", rpm = 5000 }, { name = "on5", rpm = 6500 } } :: { Band }
Mix.off = { { name = "off1", rpm = 1000 }, { name = "off2", rpm = 2600 }, { name = "off3", rpm = 4600 } } :: { Band }

-- How loud each recording of an engine is at this speed, and how fast it plays. Neighbours fade into each other at
-- equal power. has: whether a sound is there at all.
function Mix.engine(bands: { Band }, rpm: number, has: (string) -> boolean, out: { [string]: { volume: number, speed: number } }, gain: number)
	local low: Band?, high: Band? = nil, nil
	for _, band in bands do
		if has(band.name) then
			if band.rpm <= rpm then
				low = band
			elseif not high then
				high = band
			end
		end
	end
	for _, band in bands do
		local share = 0
		if band == low then
			share = if high then math.cos(math.log(rpm / band.rpm) / math.log(high.rpm / band.rpm) * math.pi / 2) else 1
		elseif band == high then
			share = if low then math.sin(math.log(rpm / low.rpm) / math.log(band.rpm / low.rpm) * math.pi / 2) else 1
		end
		out[band.name] = { volume = share * gain, speed = math.clamp(rpm / band.rpm, 0.35, 3) }
	end
end

-- How much higher something sounds that comes nearer at this speed in m/s. A little more than in life.
function Mix.doppler(closing: number): number
	return math.clamp(343 / (343 - math.clamp(closing * 1.4, -200, 200)), 0.6, 1.7)
end

-- Picks the best of what the library found. tracks: as from AssetService:SearchAudioAsync.
function Mix.choose(tracks: { any }, find: any): any
	local best: any, most = nil, 0
	for place, track in tracks do
		local title = string.lower(tostring(track.Title or ""))
		local length = tonumber(track.Duration) or 0
		local isOut = length < find.from or length > find.to
		for _, word in find.bad or {} do
			isOut = isOut or string.find(title, word, 1, true) ~= nil
		end
		if not isOut then
			local score = 1 - place * 0.05
			for _, word in find.words do
				if string.find(title, word, 1, true) then
					score += 1
				end
			end
			if track.IsEndorsed then
				score += 2.5
			end
			if score > most then
				best, most = track, score
			end
		end
	end
	return best
end

return Mix

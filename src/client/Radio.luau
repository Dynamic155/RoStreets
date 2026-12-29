--!strict
-- Music. A theme in the garage, and in the car a radio with a few stations, which go on whether anybody listens or not:
-- everybody in a room hears the same song at the same moment. Which songs there are is in Shared/Sounds/Songs.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Songs = require(ReplicatedStorage:WaitForChild("Shared").Sounds.Songs)
local Motion = require("./Motion")
local Sounds = require("./Sounds")
local Style = require("./Style")

local Radio = { station = 0, isMuted = false }

local THEME, CAR = 0.42, 0.40 -- how loud
local STAYS = 3.6 -- s the name of a song is shown
local W = 300

local tone: Sounds.Tone? = nil
local theme: Sound? = nil
local set: Sound? = nil -- the radio
local playing: Songs.Song? = nil
local level, themeLevel, dip, tuneFor, shownFor = 0, 0, 0, 0, 0
local isListening = false -- just now
local gui: any, tag: any, name: any, song: any, home: UDim2 = nil, nil, nil, nil, UDim2.new()

local function sound(): Sound
	local new = Instance.new("Sound")
	new.Volume = 0
	new.Parent = game:GetService("SoundService")
	return new
end

local function build()
	tone = Sounds.tone("Radio", "Music")
	local themes = sound()
	themes.Name, themes.Looped = "Theme", true
	themes.SoundGroup = (tone :: Sounds.Tone).group
	theme = themes
	local radio = sound()
	radio.Name = "Radio"
	radio.SoundGroup = (tone :: Sounds.Tone).group
	set = radio
	-- The tag with what is on: over the dials, or between the thumbs on a phone.
	local isTouch = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
	gui = Style.screen("Radio", 3)
	local corner = Style.corner(gui, if isTouch then 0.5 else 1, 1, W + 40, if isTouch then 70 else 262)
	tag = Style.make("Frame", corner, { BackgroundColor3 = Style.ink, BackgroundTransparency = 0.25, Size = UDim2.fromOffset(W, 52), Visible = false })
	home = UDim2.fromOffset(20, 0)
	Style.make("UICorner", tag, { CornerRadius = UDim.new(0, 8) })
	Style.make("Frame", tag, { Position = UDim2.fromOffset(0, 9), Size = UDim2.fromOffset(4, 34), BackgroundColor3 = Style.accent })
	name = Style.words(tag, "", 17, Style.bold, Style.accent, 16, 4, W - 60)
	song = Style.words(tag, "", 21, Style.bold, Style.chalk, 16, 23, W - 30, { TextTruncate = Enum.TextTruncate.AtEnd })
	if not isTouch then
		Style.words(tag, "Z", 17, Style.bold, Style.grey, W - 40, 4, 28, { TextXAlignment = Enum.TextXAlignment.Right })
	end
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
end

local function show(title: string, what: string)
	name.Text, song.Text = title:upper(), what
	local isNew = shownFor <= 0
	shownFor = STAYS
	tag.Visible = true
	if isNew and not Motion.isCalm then
		tag.Position = home + UDim2.fromOffset(60, 0)
		Style.move(tag, 0.28, { Position = home })
	else
		tag.Position = home
	end
end

-- Whether there is any music at all.
function Radio.has(): boolean
	for i in Songs.stations do
		if Songs.at(i, 0) then
			return true
		end
	end
	return false
end

-- station: 0 is off.
function Radio.tune(station: number)
	if station == Radio.station then
		return
	end
	Radio.station = station
	if isListening and gui then
		tuneFor = 0.4
		Sounds.play("station", nil, 0.5)
		if station == 0 then
			show("Radio", "Off")
		end
	end
	playing = nil
end

-- Turns the knob by one, and returns where it is now.
function Radio.turn(): number
	Radio.tune(Songs.next(Radio.station, workspace:GetServerTimeNow()))
	return Radio.station
end

-- For a moment there is something else to listen to. seconds: until it is back.
function Radio.dip(seconds: number)
	dip = math.max(dip, seconds)
end

-- Every frame. where: "menu" for the theme, "road" for the radio, anything else for neither. isInside: in the car.
function Radio.update(dt: number, where: string, isInside: boolean?)
	if not gui then
		build()
	end
	local on, radio = theme :: Sound, set :: Sound
	dip, tuneFor = math.max(dip - dt, 0), math.max(tuneFor - dt, 0)
	isListening = where == "road"

	-- The theme. It stops when it is not heard any more, and begins from the start the next time.
	local wanted = if where == "menu" and Songs.menu.id > 0 then THEME * (Songs.menu.loud or 1) else 0
	themeLevel += (wanted - themeLevel) * (1 - math.exp(-(if wanted > themeLevel then 1.6 else 4.5) * dt))
	if wanted > 0 and not on.Playing then
		on.SoundId = `rbxassetid://{Songs.menu.id}`
		on.TimePosition = 0
		on:Play()
	elseif wanted == 0 and themeLevel < 0.004 and on.Playing then
		on:Stop()
	end
	on.Volume = themeLevel

	-- The radio.
	local now, at = nil :: Songs.Song?, 0
	if isListening and Radio.station > 0 then
		now, at = Songs.at(Radio.station, workspace:GetServerTimeNow())
	end
	if now and now ~= playing and tuneFor <= 0 then
		playing = now
		radio.SoundId = `rbxassetid://{now.id}`
		radio.TimePosition = at
		radio:Play()
		level = 0
		show(Songs.stations[Radio.station].name, now.name)
	elseif now and radio.Playing and radio.IsLoaded and at < now.seconds - 3 and math.abs(radio.TimePosition - at) > 2.5 then
		radio.TimePosition = at -- it took a while to arrive
	end
	local loud = if now and tuneFor <= 0 then CAR * (now.loud or 1) * (if isInside then 1 else 0.82) * (if dip > 0 then 0.25 else 1) else 0
	level += (loud - level) * (1 - math.exp(-(if loud > level then 3 else 7) * dt))
	if not now and level < 0.004 and radio.Playing then
		radio:Stop()
		playing = nil
	end
	radio.Volume = level
	-- From outside one hears it through the doors.
	local eq = (tone :: Sounds.Tone).eq
	eq.HighGain = if where == "road" then (if dip > 0 then -18 elseif isInside then 0 else -3) else 0

	if shownFor > 0 then
		shownFor -= dt
		if not isListening then
			shownFor, tag.Visible = 0, false
		elseif shownFor <= 0 then
			if Motion.isCalm then
				tag.Visible = false
			else
				Style.move(tag, 0.2, { Position = home + UDim2.fromOffset(80, 0) }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
				task.delay(0.2, function()
					if shownFor <= 0 then
						tag.Visible = false
					end
				end)
			end
		end
	end
end

return Radio

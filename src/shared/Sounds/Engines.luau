--!strict
-- Which engine each car has, how it is tuned, and what its horn is like. No Roblox calls.
-- An engine is a voice: a set of recordings at different turns, made by tools/engines.py. Until those are uploaded, the
-- first engine we had stands in for them, played higher or lower and with a tone of its own.
local Mix = require("./Mix")
local Voices = require("./Voices")

export type Tone = { number } -- dB: low, middle, high
export type Voice = { on: { Mix.Band }, off: { Mix.Band }, start: string, tone: Tone }
export type Car = { voice: string, pitch: number, loud: number, tone: Tone, horn: string, hornSpeed: number }

local Engines = {}

Engines.voices = {
	-- The one we began with: a lively four.
	four = { on = Mix.on, off = Mix.off, start = "start", tone = { 0, 0, 0 } },
} :: { [string]: Voice }

-- What the first engine has to do to pass for another: how fast it plays, and its tone.
local STAND: { [string]: { pitch: number, tone: Tone } } = {
	kei = { pitch = 1.32, tone = { -9, 3, 3 } }, hot = { pitch = 1.10, tone = { -3, 2, 4 } }, boxer = { pitch = 0.80, tone = { 4, -2, -3 } }, six = { pitch = 1.24, tone = { -2, -2, 5 } },
	vee = { pitch = 0.66, tone = { 6, 1, -5 } }, flat = { pitch = 1.48, tone = { -5, 4, 5 } }, future = { pitch = 1.70, tone = { -7, -3, 6 } }, vsix = { pitch = 0.90, tone = { 3, 1, -4 } }, diesel = { pitch = 1.25, tone = { 5, -3, -8 } },
}

-- For Finds: which sound of ours stands in for which, and how fast it plays.
Engines.made = {} :: { [string]: { name: string, speed: number, volume: number } }
for name, turns in Voices do
	local stand = STAND[name]
	local voice: Voice = { on = {}, off = {}, start = `{name}start`, tone = stand.tone }
	for kind, list in { on = turns.on, off = turns.off } :: { [string]: { number } } do
		local bands = if kind == "on" then voice.on else voice.off
		for i, rpm in list do
			local own = `{name}{kind}{i}`
			local old = (if kind == "on" then Mix.on else Mix.off)[i]
			bands[i] = { name = own, rpm = rpm }
			Engines.made[own] = { name = old.name, speed = rpm * stand.pitch / old.rpm, volume = 0.78 }
		end
	end
	Engines.voices[name] = voice
	Engines.made[voice.start] = { name = "start", speed = math.clamp(stand.pitch, 0.75, 1.3), volume = 1 }
end

-- pitch and tone make two cars with the same engine two cars.
local function car(voice: string, pitch: number, loud: number, tone: Tone, horn: string, hornSpeed: number): Car
	return { voice = voice, pitch = pitch, loud = loud, tone = tone, horn = horn, hornSpeed = hornSpeed }
end
Engines.cars = {
	coupe = car("four", 1, 1, { 0, 0, 0 }, "horn1", 1),
	truck = car("vee", 0.90, 1.05, { 3, 0, -3 }, "horn5", 0.92),
	kei = car("kei", 1, 0.85, { 0, 0, 0 }, "horn4", 1.08),
	van = car("vsix", 0.95, 0.85, { 0, -2, -5 }, "horn2", 1),
	taxi = car("vee", 0.82, 0.85, { 2, -3, -6 }, "horn2", 0.90),
	hatch = car("hot", 1, 1, { 0, 0, 0 }, "horn4", 0.90),
	roadster = car("hot", 1.13, 0.95, { -3, 1, 4 }, "horn1", 1.12),
	sedan = car("six", 1, 1, { 0, 0, 0 }, "horn1", 0.94),
	offroad = car("vsix", 0.86, 1.1, { 4, 1, -1 }, "horn5", 1.05),
	muscle = car("vee", 1, 1.15, { 2, 1, 1 }, "horn5", 1),
	wagon = car("vee", 1.10, 1, { 0, 0, 2 }, "horn1", 0.88),
	rally = car("boxer", 1, 1.1, { 2, 0, 0 }, "horn4", 0.84),
	lorry = car("diesel", 1, 1.15, { 2, 0, 0 }, "horn3", 1),
	super = car("flat", 1, 1.05, { 0, 0, 0 }, "horn1", 1.06),
	cruiser = car("vee", 0.86, 0.75, { 2, -3, -8 }, "horn3", 1.30),
	neon = car("future", 1, 0.95, { 0, 0, 0 }, "horn4", 1.2),
} :: { [string]: Car }

function Engines.of(id: string?): Car
	return Engines.cars[id or "coupe"] or Engines.cars.coupe
end

-- Those in traffic, by the name of their kind: which loop, how fast, how loud, and which horn.
export type Common = { loop: string, speed: number, loud: number, horn: string, hornSpeed: number }
local function common(loop: string, speed: number, loud: number, horn: string, hornSpeed: number): Common
	return { loop = loop, speed = speed, loud = loud, horn = horn, hornSpeed = hornSpeed }
end
Engines.traffic = {
	Hatch = common("small", 1, 0.9, "horn4", 1), Sedan = common("car", 1, 1, "horn1", 1), Suv = common("car", 0.84, 1.05, "horn2", 0.95), Pickup = common("burble", 1, 1.1, "horn5", 0.95),
	Van = common("clatter", 1.25, 0.85, "horn2", 1.05), Taxi = common("car", 0.92, 1, "horn2", 1.12), Truck = common("truck", 1, 1.3, "horn3", 1), Bus = common("clatter", 0.72, 1.3, "horn3", 1.14),
	Police = common("sport", 0.95, 1.2, "horn1", 0.9), Money = common("truck", 1.12, 1.3, "horn3", 1.08), Runner = common("sport", 1.12, 1.3, "horn1", 1.15), Guide = common("truck", 0.95, 1.3, "horn3", 0.95),
} :: { [string]: Common }

return Engines

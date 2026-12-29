--!strict
-- The sound of one engine: a handful of recordings that fade into each other as it turns faster, and into others when the
-- foot comes off. Which engine a car has is in Shared/Sounds/Engines.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Engines = require(Shared.Sounds.Engines)
local Mix = require(Shared.Sounds.Mix)
local Sounds = require("./Sounds")

local EngineVoice = {}
EngineVoice.__index = EngineVoice

-- kind: of volume. where: a part it comes from, or nil for all around. isSimple: fewer recordings, for somebody else's car.
function EngineVoice.new(kind: string, where: Instance?, near: number?, far: number?, isSimple: boolean?)
	return setmetatable({
		kind = kind, where = where, near = near, far = far, isSimple = isSimple == true, id = "", tone = Sounds.tone("Car", kind),
		loops = {} :: { [string]: any }, on = {} :: { Mix.Band }, off = {} :: { Mix.Band }, mix = {}, car = Engines.of(nil), voice = Engines.voices.four, open = 0,
	}, EngineVoice)
end

-- Some of the recordings are enough from a few metres away.
local function pick(bands: { Mix.Band }, isSimple: boolean): { Mix.Band }
	if not isSimple then
		return bands
	end
	return if #bands > 3 then { bands[1], bands[3], bands[5] } else { bands[2] }
end

-- Another engine. id: of the car. open: 0 to 1, how little is left of the silencer.
function EngineVoice.take(self: any, id: string, open: number?)
	self.open = math.clamp(open or 0, 0, 1)
	if self.id ~= id then
		self.id = id
		self.car = Engines.of(id)
		local voice = Engines.voices[self.car.voice]
		if self.voice ~= voice or next(self.loops) == nil then
			for _, loop in self.loops do
				loop.sound:Destroy()
			end
			table.clear(self.loops)
			table.clear(self.mix)
			self.voice, self.on, self.off = voice, pick(voice.on, self.isSimple), pick(voice.off, self.isSimple)
			for _, bands in { self.on, self.off } do
				for _, band in bands do
					self.loops[band.name] = Sounds.loop(band.name, self.tone.group, self.where, self.near, self.far)
				end
			end
		end
	end
	-- A stand-in needs more help to sound like somebody else.
	local own, base = self.car.tone, if Sounds.isOwn(self.on[1].name) then { 0, 0, 0 } else self.voice.tone
	local eq = self.tone.eq
	eq.LowGain = math.clamp(own[1] + base[1] + self.open * 1.5, -20, 10)
	eq.MidGain = math.clamp(own[2] + base[2] + self.open * 2, -20, 10)
	eq.HighGain = math.clamp(own[3] + base[3] + self.open * 4, -20, 10)
	self.tone.group.Volume = self.car.loud * (1 + 0.12 * self.open)
end

-- load: 0 to 1, how hard it works. gain: how loud. shift: how much higher, for somebody who comes nearer.
function EngineVoice.set(self: any, rpm: number, load: number, gain: number, shift: number?)
	local mix, on, off = self.mix, math.sin(load * math.pi / 2), math.cos(load * math.pi / 2)
	local louder = if self.voice == Engines.voices.four then 1 else 1.3
	Mix.engine(self.on, rpm, Sounds.has, mix, on * 0.95 * gain * louder)
	Mix.engine(self.off, rpm, Sounds.has, mix, off * 0.80 * gain * louder)
	-- Either kind alone will do if the other is missing.
	if not Sounds.has(self.off[1].name) then
		Mix.engine(self.on, rpm, Sounds.has, mix, (0.35 + 0.65 * on) * gain)
	end
	local pitch = self.car.pitch * (shift or 1)
	for name, loop in self.loops do
		loop:set(mix[name].volume, mix[name].speed * pitch)
	end
end

function EngineVoice.quiet(self: any)
	for _, loop in self.loops do
		loop:set(0)
	end
end

-- skip: s of its beginning to leave out.
function EngineVoice.start(self: any, volume: number?, skip: number?)
	Sounds.play(self.voice.start, self.tone.group, volume or 0.7, if skip then 1 else math.clamp(self.car.pitch, 0.85, 1.15), self.where, nil, skip)
end

function EngineVoice.die(self: any)
	Sounds.play("die", self.tone.group, 0.7, math.clamp(self.car.pitch * (if self.car.voice == "vee" or self.car.voice == "diesel" then 0.75 else 1), 0.6, 1.2), self.where)
end

function EngineVoice.destroy(self: any)
	for _, loop in self.loops do
		loop.sound:Destroy()
	end
	table.clear(self.loops)
	self.tone.group:Destroy()
end

return EngineVoice

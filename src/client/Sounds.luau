--!strict
-- Plays every sound of the game by its name. Ours if they have been uploaded, borrowed ones until then, and nothing at
-- all for what is neither: a missing sound never stops the game.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Finds = require(Shared.Sounds.Finds)
local Ids = require(Shared.Sounds.Ids)
local Pack = require(Shared.Sounds.Pack)

local Sounds = {}

local SILENT = 0.004
local VOICES = 6 -- of one single sound at a time

type Source = { id: string, from: number?, to: number?, speed: number, volume: number }
export type Loop = { name: string, sound: Sound, source: Source?, volume: number, set: (Loop, number, number?) -> () }

local groups: { [string]: SoundGroup } = {}
local muffles: { EqualizerSoundEffect } = {}
local found: Instance? = nil
local voices: { [string]: { Sound } } = {}
local turn: { [string]: number } = {}

local function group(name: string, volume: number, isMuffled: boolean): SoundGroup
	local g = Instance.new("SoundGroup")
	g.Name = name
	g.Volume = volume
	if isMuffled then
		local eq = Instance.new("EqualizerSoundEffect")
		eq.HighGain, eq.MidGain, eq.LowGain = 0, 0, 0
		eq.Parent = g
		table.insert(muffles, eq)
	end
	g.Parent = SoundService
	return g
end
groups.Engine = group("Engine", 1, true)
groups.World = group("World", 1, true)
groups.Screens = group("Screens", 1, false)
groups.Music = group("Music", 1, false)

-- A group inside one of those, with a tone of its own: an engine, or a radio.
export type Tone = { group: SoundGroup, eq: EqualizerSoundEffect }
function Sounds.tone(name: string, kind: string): Tone
	local inner = Instance.new("SoundGroup")
	inner.Name, inner.Volume = name, 1
	local eq = Instance.new("EqualizerSoundEffect")
	eq.LowGain, eq.MidGain, eq.HighGain = 0, 0, 0
	eq.Parent = inner
	inner.Parent = groups[kind]
	return { group = inner, eq = eq }
end

local function sourceOf(name: string): Source?
	local made = Finds.made[name]
	if made and Ids[Pack[name].file] == 0 then
		local source = sourceOf(made.name)
		if source then
			source.speed *= made.speed
			source.volume *= made.volume
		end
		return source
	end
	local own = Pack[name]
	local id = if own then Ids[own.file] else 0
	if own and id and id > 0 then
		return { id = `rbxassetid://{id}`, from = own.from, to = own.to, speed = 1, volume = 1 }
	end
	if not found then
		found = ReplicatedStorage:FindFirstChild("FoundSounds")
	end
	if found then
		for _, key in { name, Finds.same[name] or name } do
			local other = found:GetAttribute(key) :: number?
			if other then
				local find = Finds.list[key]
				return { id = `rbxassetid://{other}`, speed = find.speed or 1, volume = find.volume or 1 }
			end
		end
	end
	return nil
end

local function dress(sound: Sound, name: string): Source?
	local source = sourceOf(name)
	if not source then
		return nil
	end
	sound.SoundId = source.id
	if source.from and source.to then
		local region = NumberRange.new(source.from, source.to)
		sound.PlaybackRegionsEnabled = true
		sound.PlaybackRegion, sound.LoopRegion = region, region
	end
	return source
end

-- Our own files, to be fetched ahead of time.
function Sounds.files(): { any }
	local all = {}
	for _, id in Ids do
		if id > 0 then
			local sound = Instance.new("Sound")
			sound.SoundId = `rbxassetid://{id}`
			table.insert(all, sound)
		end
	end
	return all
end

-- Whether a sound of ours has been uploaded, or something else stands in for it.
function Sounds.isOwn(name: string): boolean
	local own = Pack[name]
	return own ~= nil and (Ids[own.file] or 0) > 0
end

-- Whether there is anything to hear under this name yet.
function Sounds.has(name: string): boolean
	return sourceOf(name) ~= nil
end

-- A sound that goes on for as long as its volume is not 0. where: a part or attachment, or nil for all around.
-- kind: one of the groups by its name, or a tone's own.
function Sounds.loop(name: string, kind: string | SoundGroup, where: Instance?, near: number?, far: number?): Loop
	local sound = Instance.new("Sound")
	sound.Name = name
	sound.Looped = true
	sound.Volume = 0
	sound.SoundGroup = if type(kind) == "string" then groups[kind] else kind
	if where then
		sound.RollOffMode = Enum.RollOffMode.InverseTapered
		sound.RollOffMinDistance, sound.RollOffMaxDistance = near or 12, far or 260
	end
	sound.Parent = where or SoundService
	local loop: any = { name = name, sound = sound, source = nil, volume = 0 }
	function loop.set(self: any, volume: number, speed: number?)
		if volume < SILENT then
			if sound.Playing then
				sound.Playing = false
			end
			self.volume = 0
			return
		end
		local source = self.source
		if not source then
			-- Borrowed sounds arrive one by one after the start.
			if (self.askIn or 0) > os.clock() then
				return
			end
			self.askIn = os.clock() + 1
			source = dress(sound, name)
			self.source = source
			if not source then
				return
			end
		end
		self.volume = volume
		sound.Volume = volume * source.volume
		sound.PlaybackSpeed = math.clamp((speed or 1) * source.speed, 0.05, 6)
		if not sound.Playing then
			sound:Play()
		end
	end
	return loop
end

-- Plays once. where: a part, an attachment, or nil for right here. skip: s of its beginning to leave out.
function Sounds.play(name: string, kind: (string | SoundGroup)?, volume: number?, speed: number?, where: Instance?, near: number?, skip: number?)
	local source = sourceOf(name)
	if not source or (volume or 1) < SILENT then
		return
	end
	local list = voices[name] or {}
	voices[name] = list
	local at = (turn[name] or 0) % VOICES + 1
	turn[name] = at
	local sound = list[at]
	if not sound or not sound.Parent then
		sound = Instance.new("Sound")
		sound.Name = name
		list[at] = sound
	end
	dress(sound, name)
	if skip and source.from and source.to then
		sound.PlaybackRegion = NumberRange.new(source.from + skip, source.to)
	end
	sound.SoundGroup = if kind == nil then groups.Screens elseif type(kind) == "string" then groups[kind] else kind
	sound.Volume = (volume or 1) * source.volume
	sound.PlaybackSpeed = (speed or 1) * source.speed
	if where then
		sound.RollOffMode = Enum.RollOffMode.InverseTapered
		sound.RollOffMinDistance, sound.RollOffMaxDistance = near or 25, 600
	end
	sound.Parent = where or SoundService
	sound:Play()
end

-- all, engine, music: 0 to 1, as set by the player.
function Sounds.setVolumes(all: number, engine: number, music: number?)
	SoundService.AmbientReverb = Enum.ReverbType.NoReverb
	groups.Engine.Volume = all * engine
	groups.World.Volume = all
	groups.Screens.Volume = all
	groups.Music.Volume = all * (music or 0.7)
end

-- 0 outside, 1 behind closed windows.
function Sounds.muffle(share: number)
	for _, eq in muffles do
		eq.HighGain, eq.MidGain = -16 * share, -4 * share
	end
end

function Sounds.room(isInside: boolean)
	SoundService.AmbientReverb = if isInside then Enum.ReverbType.Room else Enum.ReverbType.NoReverb
end

return Sounds

--!strict
-- The opening film: the player's own car, out of the garage, through the city and home again, in one take that ends as the
-- main menu. It is played by the game itself, not a video. This part only keeps the time; who drives where, how the camera
-- goes, what the light does and what is in the air are each in a file of their own. What can be changed is in
-- Shared/Film/Config. Nothing of it reaches the server, the player's money, records or cars.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")
local UserInputService = game:GetService("UserInputService")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Updates = require(Shared.Updates)
local Cast = require(Shared.Film.Cast)
local Config = require(Shared.Film.Config)
local Shots = require(Shared.Film.Shots)
local Timeline = require(Shared.Film.Timeline)
local Track = require(Shared.Film.Track)
local Garage = require("../Garage")
local Lamps = require("../Lamps")
local Quality = require("../Quality")
local Actors = require("./Actors")
local Fx = require("./Fx")
local Light = require("./Light")
local Set = require("./Set")
local Sound = require("./Sound")
local Title = require("./Title")

local Film = {}
Film.__index = Film

local M = 0.28
local DRAWN = 19.5 -- s it is drawn for
local LONGEST = 1 / 20 -- s one picture may take before the film waits for the device instead of jumping

-- The doors: how far up, in metres.
local outward = Timeline.line({ { Cast.DOOR, 0.05 }, { 2.75, Garage.doorway.h - 0.02 } })
local homeward = Timeline.line({ { 16.62, Garage.doorway.h - 0.02 }, { 17.24, Garage.AJAR } })
local dusk = Timeline.line({ { 16.98, 0 }, { 17.24, 1 } })
local rim = Timeline.line({ { 0.05, 0 }, { 0.8, 2.2 }, { 2.4, 1.2 }, { 3.2, 0 } })

local function amountFor(): Config.Amount
	local isPhone = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
	local isLight = Config.quality == 2 or Config.quality == 0 and (isPhone or Quality.share < 0.5)
	return if isLight then Config.light else Config.full
end

-- Whether it should play by itself. seen: the number of the update this player saw it for last, from the settings.
function Film.isDue(seen: number): boolean
	return Config.playsByItself and seen < Updates.number
end
Film.version = Updates.number

-- rig: the player's car, as Main has it: chassis, visuals, vehicle, panels, spec. camera: the ChaseCamera. onEnd: the main
-- menu is to come up; isCut: at once, because it was skipped. Yields until everything is built. onProgress: 0 to 1.
function Film.new(rig: any, camera: any, onEnd: (isCut: boolean) -> (), onProgress: ((number) -> ())?)
	local report: (number) -> () = onProgress or function(_share: number) end
	local amount = amountFor()
	local spec = rig.spec
	Garage.open("Main")
	local far = spec.far
	-- Where the menu shows this car, and from where.
	local stage = Garage.stage("Main", far) :: CFrame
	local base = Garage.main().base
	local on = base:ToObjectSpace(stage)
	local look = on.LookVector
	local track = Track.new({ x = on.X * M, z = on.Z * M, turn = math.deg(math.atan2(-look.X, -look.Z)) % 360 }, amount.arms)
	local frame, share = Garage.shot("Main", nil, nil, far)
	local eye = base:PointToObjectSpace(frame.Position) * M
	local at = eye + base:VectorToObjectSpace(frame.LookVector) * 5.8 -- some way ahead of it
	local half, wide = spec.shell.z, spec.wide
	local tall = spec.middle.y + spec.shell.y + 0.1
	local cast = Cast.new(track, half)
	local shots = Shots.new(cast, { eye = vector.create(eye.X, eye.Y, -eye.Z), look = vector.create(at.X, at.Y, -at.Z), lens = Garage.lens(Garage.shots.Main.fov, share) }, half, wide, tall, { shake = Config.shake * (camera.shaking or 1), lag = Config.lag })
	local self: any = setmetatable({
		isOn = false, time = 0, rig = rig, camera = camera, amount = amount, track = track, cast = cast, shots = shots, onEnd = onEnd, frame = frame,
		set = nil :: any, actors = nil :: any, fx = nil :: any, title = nil :: any, sound = nil :: any, cues = Timeline.cues(), core = {} :: { [any]: boolean }, isOver = false,
	}, Film)
	self.set = Set.new(track, amount, function(done: number)
		report(done * 0.6)
	end)
	self.actors = Actors.new(rig, self.set, cast, amount, function(done: number)
		report(0.6 + done * 0.38)
	end)
	self.fx = Fx.new(track, cast, rig, self.set.glints, amount)
	self.sound = Sound.new(rig, self.actors)
	report(1)
	return self
end

-- The first picture is there from here on. The clock starts with play.
function Film.start(self: any)
	self.isOn, self.time, self.isWaiting = true, 0, true
	self.title = Title.new(function()
		self:skip()
	end)
	self.actors:begin()
	-- Nothing of Roblox's own over it.
	for _, kind in { Enum.CoreGuiType.PlayerList, Enum.CoreGuiType.Chat, Enum.CoreGuiType.Backpack, Enum.CoreGuiType.EmotesMenu, Enum.CoreGuiType.Health } do
		pcall(function()
			self.core[kind] = StarterGui:GetCoreGuiEnabled(kind)
			StarterGui:SetCoreGuiEnabled(kind, false)
		end)
	end
	-- Small things that happen once.
	local cues, visuals = self.cues, self.rig.visuals
	cues:on(Cast.TAIL + 0.04, function()
		visuals:backfire()
	end)
	cues:on(Cast.TEAR + 0.12, function()
		visuals:backfire()
	end)
	cues:on(Cast.TEAR2 + 0.2, function()
		visuals:backfire()
	end)
	self.sound:mark(cues)
	cues:on(Title.MENU, function()
		self:finish(false)
	end)
	self:update(0)
end

function Film.play(self: any)
	self.isWaiting = false
end

-- Every frame while it is on.
function Film.update(self: any, dt: number)
	if not self.isOn then
		return
	end
	if self.isWaiting then
		dt = 0
	end
	dt = math.min(dt, LONGEST) * DRAWN / Config.seconds
	self.time += dt
	local t = self.time
	local cast, set = self.cast, self.set
	local u, rate = cast:clock(t), cast:rate(t)
	-- Nobody drives any more once the title is up, so all of it can stand still.
	self.actors:update(u, dt * rate, if t > 15.6 then 0 else 1)
	local hero = self.actors.now
	set.world:update(hero.x, hero.z)
	set:update(u)
	Set.openDoor(set.copy, outward(t), 0)
	Set.openDoor(set.main, homeward(t), dusk(t))
	set.rim.Brightness = rim(t)
	for _, glow in set.bounce do
		glow.Brightness = 0.9 * outward(t) / Garage.doorway.h
	end
	Lamps.update(dt, Set.frame(hero.x, 0, hero.z, 0).Position)
	Light.update(t)

	local eye, look, lens, lean = self.shots:at(t)
	self.fx:update(t, dt, u, rate, eye, look, self.actors)
	if not self.isWaiting then
		self.sound:update(t, dt, u, rate, eye, look)
	end
	local view = workspace.CurrentCamera
	if view then
		view.CameraType = Enum.CameraType.Scriptable
		if t >= Cast.END then
			-- The very place the menu has, to the last digit.
			view.CFrame, view.FieldOfView = self.frame, self.shots.keys[#self.shots.keys].lens
		else
			view.CFrame = CFrame.lookAt(Set.point(eye), Set.point(look)) * CFrame.Angles(0, 0, lean)
			view.FieldOfView = lens
		end
	end
	self.title:update(t, Config.skipAfter)
	self.cues:reach(t)
end

-- Gives everything back and calls for the menu. The title stands where the menu has its own, so nobody sees the change.
function Film.finish(self: any, isCut: boolean)
	if self.isOver then
		return
	end
	self.isOver, self.isOn = true, false
	local function change()
		-- Whatever goes wrong here, the menu has to come.
		pcall(self.fx.destroy, self.fx, self.rig)
		pcall(self.sound.destroy, self.sound)
		pcall(self.actors.destroy, self.actors)
		local camera = self.camera
		-- The camera of the menu takes over from exactly here.
		camera.push, camera.drift, camera.sway = 0, 0, Vector2.zero
		for kind, isOn in self.core do
			pcall(function()
				StarterGui:SetCoreGuiEnabled(kind, isOn)
			end)
		end
		self.onEnd(isCut)
	end
	if isCut then
		self.title:cut(change)
	else
		change()
		self.title:destroy()
	end
	task.spawn(self.set.destroy, self.set)
end

-- Whether the name of the game is up already, and the music of the menu may begin.
function Film.isTitled(self: any): boolean
	return self.time > Title.FIRST
end

-- Straight to the menu.
function Film.skip(self: any)
	if self.isOn then
		self:finish(true)
	end
end

-- For one that could not be played: takes away whatever was built of it.
function Film.clear()
	if Set.last then
		pcall(Set.last.destroy, Set.last, true)
	end
	for _, name in { "Film", "FilmCars", "FilmFx" } do
		local left = workspace:FindFirstChild(name)
		if left then
			left:Destroy()
		end
	end
	local gui = Players.LocalPlayer:WaitForChild("PlayerGui"):FindFirstChild("Film")
	if gui then
		gui:Destroy()
	end
end

return Film

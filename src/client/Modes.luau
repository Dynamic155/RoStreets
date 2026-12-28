--!strict
-- Runs with a twist, alone: against the clock from gate to gate, or away from the police. The rules are in
-- Shared/Scoring/Modes and Shared/Traffic/Chase; this gives them the road, the screen and the sound.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Rules = require(Shared.Scoring.Modes)
local Chase = require(Shared.Traffic.Chase)
local ModeHud = require("./ModeHud")
local Sounds = require("./Sounds")
local Style = require("./Style")

local Modes = {}
Modes.__index = Modes

local M = 0.28
local isPhone = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
local NEAR, VERY_NEAR, SLING = 1, 2, 2 -- s that tricks give on the clock
local HEARD = 220 -- m

-- parts: hud, runs.
function Modes.new(parts: any)
	return setmetatable({
		hud = parts.hud,
		runs = parts.runs,
		board = ModeHud.new(),
		kind = Rules.ENDLESS,
		onGate = function(_place: CFrame, _half: number) end, -- driven through
		score = nil :: any, -- of the run that this belongs to
		clock = nil :: Rules.Clock?,
		chase = nil :: any,
		view = nil :: any,
		gate = nil :: any,
		siren = nil :: any,
		wail = 0,
	}, Modes)
end

function Modes.set(self: any, kind: string)
	self:quit()
	self.kind = kind
	self.runs.kind = kind
end

-- Off the road, or the end of a run.
function Modes.quit(self: any)
	if self.chase then
		self.chase:clear()
		self.chase = nil
	end
	self.clock, self.score = nil, nil
	if self.gate then
		self.gate.folder.Parent = nil
		self.gate.at = -1
	end
	if self.siren then
		self.siren:set(0)
	end
	self.board:hide()
end

-- What the police add to the pay.
function Modes.pay(self: any): number
	return if self.chase and self.chase.heat > 0 then 1.2 + 0.1 * self.chase.heat else 1
end

function Modes.near(self: any, gap: number)
	if self.clock and self.runs.state == "Driving" then
		local more = if gap < 0.45 then VERY_NEAR else NEAR
		self.clock:add(more)
		self.board:more(more)
	end
end
function Modes.sling(self: any, charge: number)
	if self.clock and charge > 0.5 then
		self.clock:add(SLING)
		self.board:more(SLING)
	end
end

-- Two posts and a strip across the road, where the next gate is.
local function gateOf(self: any): any
	if self.gate then
		return self.gate
	end
	local folder = Instance.new("Folder")
	folder.Name = "Gate"
	local function part(name: string, size: Vector3, color: Color3, material: Enum.Material): Part
		local p = Instance.new("Part")
		p.Name, p.Size, p.Color, p.Material = name, size, color, material
		p.Anchored = true
		p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = false, false, false, false
		p.Parent = folder
		return p
	end
	self.gate = {
		folder = folder, at = -1,
		left = part("Post", Vector3.new(0.8, 24, 0.8), Style.ink, Enum.Material.SmoothPlastic), right = part("Post", Vector3.new(0.8, 24, 0.8), Style.ink, Enum.Material.SmoothPlastic),
		strip = part("Strip", Vector3.new(1, 3.4, 0.5), Style.tape, Enum.Material.Neon), line = part("Line", Vector3.new(1, 0.08, 2.2), Style.tape, Enum.Material.Neon),
	}
	return self.gate
end

local function stand(self: any, world: any, at: number)
	local gate = gateOf(self)
	local place, wide = world:along(at)
	if not place then
		gate.folder.Parent = nil
		return
	end
	local half = wide / 2 / M
	gate.left.CFrame, gate.right.CFrame = place * CFrame.new(-half, 12, 0), place * CFrame.new(half, 12, 0)
	gate.strip.Size, gate.line.Size = Vector3.new(half * 2, 3.4, 0.5), Vector3.new(half * 2, 0.08, 2.2)
	gate.strip.CFrame, gate.line.CFrame = place * CFrame.new(0, 22.3, 0), place * CFrame.new(0, 0.1, 0)
	gate.folder.Parent = workspace
end

Modes.stand = stand

-- The gate that has just been driven through goes off.
function Modes.boom(self: any)
	local gate = self.gate
	if gate and gate.folder.Parent then
		self.onGate(gate.line.CFrame, gate.line.Size.X / 2)
	end
end

local function beat(self: any, dt: number, world: any, progress: number)
	local clock = self.clock :: Rules.Clock
	local before = clock.left
	local given, points = clock:step(dt, progress)
	if given and points then
		self.board:more(given)
		self.runs.score:bonus("Checkpoint", points)
		self:boom()
		Sounds.play("buy", nil, 0.7)
	elseif clock.left < 10 and math.ceil(clock.left) < math.ceil(before) then
		Sounds.play("tick", nil, 1, if clock.left < 4 then 1.25 else 1)
	end
	if clock.isOver then
		self.runs:over("Out of time")
		Sounds.play("no")
		self:quit()
		return
	end
	local goal = clock:nextGate()
	stand(self, world, goal)
	self.board:time(clock.left, clock.gates + 1, math.max(goal - clock.far, 0), 1 - (goal - clock.far) / Rules.EVERY, self.runs.board.isMph)
end

local SAID: { [string]: string } = {
	Police = "You have company", Star = "They are sending more",
}

local function flee(self: any, dt: number, world: any, view: any, me: any)
	local chase = self.chase
	if not chase then
		chase = Chase.new(view.traffic, function(x: number, z: number): (number, boolean)
			local height, _, rolling = world:ground(x - world.originX, z - world.originZ)
			return height, rolling > 0.005
		end, if isPhone then 2 else 4)
		self.chase = chase
	end
	chase:step(dt, me)
	for _, unit in chase.units do
		if unit.car.state == "Chase" and unit.car.v > 3 then
			view:ram(unit.car, math.min(dt, 0.1) + 1 / 60)
		end
	end
	local runs = self.runs
	for _, event in chase.events do
		if event.points > 0 then
			runs.score:bonus(event.kind, event.points)
			runs.escapes += if event.kind == "Got away" then 1 else 0
			Sounds.play("buy", nil, 0.7)
		elseif event.kind == "Busted" then
			runs:over("Busted")
			Sounds.play("no")
			break
		end
		if SAID[event.kind] then
			self.hud:say(SAID[event.kind], 2.5)
		end
	end
	table.clear(chase.events)
	self.board:chase(dt, chase.heat, chase.lost, chase.caught)
	-- One siren, of whoever is nearest, going up and down.
	self.siren = self.siren or Sounds.loop("siren", "World")
	self.wail += dt
	local slow = 0.5 - 0.5 * math.cos(self.wail * (if self.wail % 14 > 9 then 9 else 1.7))
	local near = if chase.heat > 0 then math.clamp(1 - chase.nearest / HEARD, 0, 1) else 0
	self.siren:set(near * near * 0.5, 0.78 + 0.62 * slow)
end

-- Every frame on the road alone. progress: how far along the road the car is.
function Modes.update(self: any, dt: number, world: any, view: any, me: any, progress: number)
	if self.kind == Rules.ENDLESS or self.kind == Rules.HIGHWAY or self.kind == Rules.STORY then
		return
	end
	local runs = self.runs
	if self.score ~= runs.score or self.view ~= view then
		-- Another run.
		self:quit()
		self.score, self.view = runs.score, view
	end
	if runs.isEnded or runs.isWreck then
		if self.siren then
			self.siren:set(0)
		end
		self.board:hide()
		if self.chase then
			self.chase.isCaught = true
			self.chase:step(dt, me)
		end
		return
	elseif self.kind == Rules.CLOCK then
		if runs.state == "Waiting" then
			self.board:time(Rules.clock(0).left, 1, Rules.EVERY, 0, runs.board.isMph)
			return
		end
		self.clock = self.clock or Rules.clock(progress)
		beat(self, dt, world, progress)
	elseif view and view.isReady then
		if runs.state == "Driving" then
			flee(self, dt, world, view, me)
		else
			self.board:chase(dt, 0, 0, 0)
		end
	end
end

return Modes

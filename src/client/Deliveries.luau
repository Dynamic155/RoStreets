--!strict
-- Work for whoever has a trailer on: an offer on a bit of tape, then how far it still is and how the load is doing.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Jobs = require(Shared.Scoring.Jobs)
local Controls = require("./Controls")
local Sounds = require("./Sounds")
local Style = require("./Style")

local Deliveries = {}
Deliveries.__index = Deliveries

local FIRST, NEXT = 5, 9 -- s of driving before somebody asks
local WIDE = 460

-- parts: hud, onPaid (with the new balance).
function Deliveries.new(parts: any)
	local isTouch = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
	local gui = Style.screen("Deliveries", 4)
	-- On a phone the dials are at the top.
	local card = Style.corner(gui, 0.5, 0, WIDE, if isTouch then 290 else 110, "TextButton")
	card.Text = ""
	local top = if isTouch then 196 else 18
	local tape = Style.strip(card, Style.tape, 12, { Position = UDim2.fromOffset(0, top), Size = UDim2.fromOffset(WIDE, 38), Rotation = -0.6 })
	local title = Style.words(card, "", 23, Style.marker, Style.ink, 14, top + 3, WIDE - 28, { ZIndex = 2, TextXAlignment = Enum.TextXAlignment.Center })
	local note = Style.words(card, "", 18, Style.bold, Style.chalk, 0, top + 44, WIDE, { TextXAlignment = Enum.TextXAlignment.Center })
	Style.edge(note)
	local back = Style.make("Frame", card, { Position = UDim2.fromOffset(WIDE / 2 - 110, top + 72), Size = UDim2.fromOffset(220, 7), BackgroundColor3 = Style.ink, BackgroundTransparency = 0.35 })
	local fill = Style.make("Frame", back, { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Style.chalk, ZIndex = 2 })
	gui.Enabled = false
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	local self: any = setmetatable({
		hud = parts.hud, onPaid = parts.onPaid or function() end,
		remote = ReplicatedStorage:WaitForChild("Job") :: RemoteFunction,
		isTouch = isTouch, isMph = false,
		gui = gui, card = card, tape = tape, title = title, note = note, back = back, fill = fill,
		state = "Idle", -- then Offered, then Driving
		waitFor = FIRST,
		offer = nil :: any,
		job = nil :: any,
		spec = nil :: any,
		isAsking = false,
		asked = 0, -- so that an answer that comes too late changes nothing
	}, Deliveries)
	card.Activated:Connect(function()
		self:take()
	end)
	return self
end

-- Yields.
local function ask(self: any, action: string, value: any?): any
	local ok, answer = pcall(function()
		return self.remote:InvokeServer(action, value)
	end)
	return if ok then answer else nil
end

local function far(self: any, metres: number): string
	return if self.isMph then string.format("%.1f mi", metres / 1609.344) else string.format("%.1f km", metres / 1000)
end

-- Says yes to what is offered.
function Deliveries.take(self: any)
	if self.state ~= "Offered" or self.isAsking then
		return
	end
	self.isAsking = true
	local mine = self.asked
	task.spawn(function()
		local ok = ask(self, "take")
		self.isAsking = false
		if self.asked ~= mine then
			return
		end
		if ok then
			self.state, self.job = "Driving", Jobs.new(self.offer.metres)
			Sounds.play("click")
			self.hud:say("It is on. Keep it in one piece", 2.5)
		else
			self:drop()
		end
	end)
end

-- It is over, one way or another. why: what to say if a load was on its way.
function Deliveries.drop(self: any, why: string?)
	if self.state == "Driving" and why then
		self.hud:say(why, 3)
	end
	self.asked += 1
	self.state, self.job, self.offer, self.waitFor = "Idle", nil, nil, NEXT
	self.gui.Enabled = false
end

-- The load has felt something. strength: 0 to 1.
function Deliveries.knock(self: any, strength: number)
	if self.job then
		self.job:knock(strength)
	end
end

local function deliver(self: any)
	local job, spec = self.job, self.spec
	self:drop()
	local mine = self.asked
	task.spawn(function()
		local answer = ask(self, "done", job.good)
		if type(answer) == "table" then
			self.onPaid(answer.cash)
			if self.asked == mine then
				self.hud:say(`Delivered {spec.what}, {math.floor(job.good * 100 + 0.5)}% of it   +${Style.count(answer.earned)}`, 4)
			end
			Sounds.play("buy")
		elseif self.asked == mine then
			self.hud:say("Nobody there would sign for it", 3)
		end
	end)
end

-- Every frame. trailer: the TrailerView. isDriving: on a run, in a mode that leaves time for this.
function Deliveries.update(self: any, dt: number, trailer: any, isDriving: boolean)
	local towing, spec = trailer.towing, trailer.spec
	if not towing or spec ~= self.spec then
		if self.state ~= "Idle" then
			self:drop()
		end
		self.spec, self.waitFor = spec, FIRST
		self.gui.Enabled = false
		return
	end
	if not isDriving then
		self.gui.Enabled = false
		return
	end
	if self.state == "Idle" then
		self.waitFor -= if towing.along > 3 then dt else 0
		if self.waitFor <= 0 and not self.isAsking then
			self.isAsking, self.waitFor = true, NEXT
			local mine = self.asked
			task.spawn(function()
				local offer = ask(self, "offer")
				self.isAsking = false
				if type(offer) == "table" and self.asked == mine and self.state == "Idle" then
					self.state, self.offer = "Offered", offer
					self.title.Text = `Take {spec.what} {far(self, offer.metres)}`
					self.note.Text = `${Style.count(offer.worth)} if nothing breaks   {if self.isTouch then "Tap" else Controls.shown("job")} to take it`
					self.back.Visible = false
				end
			end)
		end
	elseif self.state == "Driving" then
		local job = self.job
		if job:step(dt, towing.along, towing.side, towing.slide, towing.jolt) then
			deliver(self)
			return
		end
		self.title.Text = `{string.upper(string.sub(spec.what, 1, 1))}{string.sub(spec.what, 2)}, {far(self, job.left)} to go`
		self.note.Text = `{math.floor(job.good * 100 + 0.5)}% in one piece`
		self.back.Visible = true
		self.fill.Size = UDim2.fromScale(job.good, 1)
		self.fill.BackgroundColor3 = if job.good < 0.5 then Style.red else Style.chalk
	end
	self.gui.Enabled = self.state ~= "Idle"
end

function Deliveries.hide(self: any)
	self.gui.Enabled = false
end

return Deliveries

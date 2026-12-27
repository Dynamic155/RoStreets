--!strict
-- The driving lesson: a few words at a time, each when it can be tried. It is the first drive of whoever is new, with
-- money at the end, and the book in the menu starts it again. By day and in the dry.
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local Sounds = require("./Sounds")
local Style = require("./Style")

local FirstDrive = {}
FirstDrive.__index = FirstDrive

local FAST, SLOW = 70 / 3.6, 25 / 3.6 -- m/s: what counts as moving along, and as slow
local ENOUGH = 1500 -- points for the last one
local GIVES_UP = 60 -- s until a trick that will not come is left out

-- step: as in Metrics on the server. keys, pad and touch: what to do, on each of them.
type Now = { speed: number, misses: number, tucked: number, slings: number, points: number, sideways: number, against: number, seconds: number }
type Step = { step: string?, title: string, keys: string, pad: string?, touch: string?, share: (Now, Now) -> number }
local STEPS: { Step } = {
	{
		step = "Set off", title = "Get going", keys = "W is the gas, A and D steer", pad = "Right trigger is the gas, left stick steers", touch = "Hold Gas, and steer with your left thumb",
		share = function(now)
			return now.speed / FAST
		end,
	},
	{
		title = "Now slow down", keys = "S brakes. Standing still, it backs you up", pad = "Left trigger brakes. Standing still, it backs you up", touch = "Hold Brake. Standing still, it backs you up",
		share = function(now)
			return (FAST - now.speed) / (FAST - SLOW)
		end,
	},
	{
		step = "Close pass", title = "Squeeze past a car", keys = "The closer you pass, the more it pays",
		share = function(now, was)
			return now.misses - was.misses
		end,
	},
	{
		step = "Slipstream", title = "Tuck in behind somebody", keys = "Follow closely, then pull out for a slingshot",
		share = function(now, was)
			return math.max((now.tucked - was.tucked) / 2, now.slings - was.slings)
		end,
	},
	{
		title = "Throw the back out", keys = "Steer into a bend and tap Space", pad = "Steer into a bend and tap A", touch = "Steer into a bend and tap Drift",
		share = function(now, was)
			return (now.sideways - was.sideways) / 0.8
		end,
	},
	{
		title = "Dare the wrong side", keys = "Every metre there pays. Look far ahead",
		share = function(now, was)
			return (now.against - was.against) / 2.5
		end,
	},
	{
		title = "Keep the combo alive", keys = "Tricks in a row multiply everything. A knock ends it",
		share = function(now, was)
			return (now.points - was.points) / ENOUGH
		end,
	},
	{
		title = "Ten points are a dollar", keys = "A crash, R or M ends the run and pays you out", pad = "A crash or Select ends the run and pays you out", touch = "A crash, New run or Garage pays you out",
		share = function(now, was)
			return (now.seconds - was.seconds) / 6
		end,
	},
}

-- tell: lets the server know of a step.
function FirstDrive.new(tell: (string) -> ())
	local gui = Style.screen("FirstDrive", 6)
	local isTouch = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
	local card = Style.make("Frame", gui, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.03), Size = UDim2.fromOffset(470, 92), BackgroundTransparency = 1, Rotation = -0.8 })
	Style.fit(gui, card)
	local back = Style.strip(card, Style.tape, 15, { Size = UDim2.fromScale(1, 1) })
	local title = Style.words(card, "", 32, Style.marker, Style.ink, 28, 8, 380, { ZIndex = 2 })
	local note = Style.words(card, "", 19, Style.bold, Style.ink, 28, 48, 420, { ZIndex = 2 })
	local count = Style.words(card, "", 17, Style.marker, Style.red, 28, 12, 414, { ZIndex = 2, TextXAlignment = Enum.TextXAlignment.Right })
	local line = Style.make("Frame", card, { Position = UDim2.fromOffset(28, 76), Size = UDim2.fromOffset(414, 5), BackgroundColor3 = Style.ink, BackgroundTransparency = 0.75, ZIndex = 2 })
	local fill = Style.make("Frame", line, { Size = UDim2.fromScale(0, 1), BackgroundColor3 = Style.red, ZIndex = 3 })
	local skip = Style.make("TextButton", card, { Position = UDim2.fromOffset(372, 94), Size = UDim2.fromOffset(98, 32), Text = "Skip this", TextSize = 17, FontFace = Style.bold })
	Style.edge(skip)
	gui.Enabled = false
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	local self: any = setmetatable({
		gui = gui, back = back, count = count, title = title, note = note, fill = fill, card = card,
		tell = tell, isTouch = isTouch, at = 0, was = nil :: Now?, forSeconds = 0, rest = 1.2, isOver = false, tucked = 0, seconds = 0,
	}, FirstDrive)
	skip.Activated:Connect(function()
		self:finish("Skipped")
	end)
	return self
end

function FirstDrive.finish(self: any, how: string)
	if not self.isOver then
		self.isOver = true
		self.gui:Destroy()
		self.tell(how)
	end
end

local function show(self: any)
	local step = STEPS[self.at]
	local last = UserInputService:GetLastInputType()
	self.title.Text = step.title
	self.note.Text = (if self.isTouch then step.touch elseif last == Enum.UserInputType.Gamepad1 then step.pad else nil) or step.keys
	self.count.Text = `{self.at} / {#STEPS}`
	self.fill.Size = UDim2.fromScale(0, 1)
	Style.paint(self.back, Style.tape)
	self.gui.Enabled = true
	Sounds.play("swipe", nil, 0.6)
end

-- Every frame on the road. speed: m/s, score: of the run, wake: how deep in a slipstream.
function FirstDrive.update(self: any, dt: number, speed: number, score: any, wake: number)
	if self.isOver then
		return
	end
	self.tucked += if wake > 0.3 then dt else 0
	self.seconds += dt
	local now: Now = { speed = speed, misses = score.misses, tucked = self.tucked, slings = score.slings, points = score.total, sideways = score.sideways, against = score.against, seconds = self.seconds }
	local was = self.was
	if was and (now.misses < was.misses or now.points < was.points) then
		-- A new run has begun in the meantime.
		was.misses, was.slings, was.points, was.sideways, was.against = 0, 0, 0, 0, 0
	end
	if self.rest > 0 then
		self.rest -= dt
		if self.rest <= 0 then
			self.at += 1
			if self.at > #STEPS then
				self:finish("First drive done")
				return
			end
			self.was, self.forSeconds = now, 0
			show(self)
		end
		return
	end
	self.forSeconds += dt
	local step = STEPS[self.at]
	local share = math.clamp(step.share(now, was :: Now), 0, 1)
	self.fill.Size = UDim2.fromScale(share, 1)
	if share >= 1 or self.forSeconds > GIVES_UP then
		if share >= 1 then
			if step.step then
				self.tell(step.step)
			end
			self.title.Text = "That's it"
			Style.paint(self.back, Style.chalk)
			Sounds.play("bank", nil, 0.7)
		end
		self.rest = 1.4
	end
end

function FirstDrive.hide(self: any)
	self.gui.Enabled = false
end

function FirstDrive.unhide(self: any)
	if not self.isOver and self.at > 0 then
		self.gui.Enabled = true
	end
end

return FirstDrive

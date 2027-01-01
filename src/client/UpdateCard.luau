--!strict
-- What is new, on a card at the right of the main menu. It comes by itself after a big update, once, and again from
-- Settings, Help. What it says is in Shared/Updates.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Updates = require(ReplicatedStorage:WaitForChild("Shared").Updates)
local Kit = require("./Kit")
local Motion = require("./Motion")
local Sounds = require("./Sounds")
local Style = require("./Style")

local UpdateCard = {}
UpdateCard.__index = UpdateCard

local W, H, LINES, STEP = 408, 478, 7, 47
local HOME, AWAY = UDim2.fromOffset(16, 180), UDim2.fromOffset(520, 180)

-- place: a corner of the main menu, at its right. under: what it lies on, and which is not shown meanwhile.
function UpdateCard.new(place: any, under: any)
	local card = Kit.panel(place, 16, 180, W, H, { ZIndex = 8, Visible = false, Active = true })
	local self: any = setmetatable({ card = card, under = under, isOpen = false, at = 1, turns = 0 }, UpdateCard)
	Style.words(card, "WHAT'S NEW", 18, Style.bold, Style.accent, 24, 14, 200, { ZIndex = 10 })
	self.name = Style.heavy(Style.words(card, "", 33, Style.bold, Style.chalk, 24, 32, W - 110, { ZIndex = 10 }), 0.7)
	-- Older ones, and back.
	self.arrows = {}
	for i, way in { 1, -1 } do
		local press = Style.make("TextButton", card, { Position = UDim2.fromOffset(W - 92 + (i - 1) * 38, 26), Size = UDim2.fromOffset(36, 36), ZIndex = 10 })
		self.arrows[i] = Kit.icon(press, if way > 0 then "left" else "right", 9, 9, 18, Style.chalk, { ZIndex = 11 })
		press.Activated:Connect(function()
			if Updates.list[self.at + way] then
				Sounds.play("click", nil, 0.8)
				self:turn(self.at + way)
			end
		end)
	end
	Kit.rule(card, 24, 78, W - 48)
	self.lines = {}
	for i = 1, LINES do
		local y = 84 + (i - 1) * STEP
		self.lines[i] = {
			mark = Kit.icon(card, "slash", 24, y + 7, 1, Style.accent, { Size = UDim2.fromOffset(6, 30), ZIndex = 10 }),
			title = Style.words(card, "", 21, Style.bold, Style.chalk, 42, y, W - 66, { ZIndex = 10 }),
			text = Style.words(card, "", 16, Style.text, Style.grey, 42, y + 23, W - 60, { ZIndex = 10, TextTruncate = Enum.TextTruncate.AtEnd }),
		}
	end
	Kit.button(card, "Got it", 24, H - 60, W - 48, 42, "main", function()
		self:close()
	end, { ZIndex = 10 })
	return self
end

function UpdateCard.turn(self: any, i: number)
	self.at = i
	local update = Updates.list[i]
	self.name.Text = `{update.version}  {update.name:upper()}`
	for k, line in self.lines do
		local one = update.lines[k]
		line.mark.Visible, line.title.Visible, line.text.Visible = one ~= nil, one ~= nil, one ~= nil
		if one then
			line.title.Text, line.text.Text = one[1], one[2]
		end
	end
	self.arrows[1].ImageTransparency = if Updates.list[i + 1] then 0 else 0.75
	self.arrows[2].ImageTransparency = if Updates.list[i - 1] then 0 else 0.75
end

-- isBig: begins with the newest big one rather than the newest.
function UpdateCard.show(self: any, isBig: boolean?)
	local first = 1
	for i, update in Updates.list do
		if isBig and update.number == Updates.number then
			first = i
			break
		end
	end
	self:turn(first)
	self.isOpen = true
	self.turns += 1
	self.card.Visible, self.under.Visible = true, false
	if Motion.isCalm then
		self.card.Position = HOME
		return
	end
	self.card.Position = AWAY
	Style.move(self.card, 0.36, { Position = HOME }, Enum.EasingStyle.Back)
	task.delay(0.2, function()
		Sounds.play("drop", nil, 0.3, 0.8)
	end)
end

function UpdateCard.close(self: any)
	if not self.isOpen then
		return
	end
	self.isOpen = false
	self.turns += 1
	local mine = self.turns
	Sounds.play("back")
	if Motion.isCalm then
		self.card.Visible, self.under.Visible = false, true
		return
	end
	Style.move(self.card, 0.2, { Position = AWAY }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	task.delay(0.22, function()
		if self.turns == mine then
			self.card.Visible, self.under.Visible = false, true
		end
	end)
end

return UpdateCard

--!strict
-- Asked after a wreck, before the job card: carry on, or call it a run.
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local Sounds = require("./Sounds")
local Style = require("./Style")

local ChanceCard = {}
ChanceCard.__index = ChanceCard

local W = 400

function ChanceCard.new(onCarryOn: () -> (), onFinish: () -> ())
	local isTouch = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
	local gui = Style.screen("Chance", 6, { Enabled = false })
	local card = Style.make("Frame", gui, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(W + 60, 300), BackgroundTransparency = 1 })
	Style.fit(gui, card)
	Style.sheet(card)
	Style.words(card, "Wrecked", 40, Style.black, Style.chalk, 30, 14, 240)
	local points = Style.words(card, "", 30, Style.marker, Style.accent, 30, 22, W, { TextXAlignment = Enum.TextXAlignment.Right })
	Style.make("Frame", card, { Position = UDim2.fromOffset(30, 70), Size = UDim2.fromOffset(W, 2), BackgroundColor3 = Style.line })
	Style.words(card, "Carry on with a fresh car and keep your points?", 19, Style.text, Style.chalk, 30, 82, W)
	Style.words(card, "The combo starts again. Once a run.", 19, Style.text, Style.chalk, 30, 106, W, { TextTransparency = 0.3 })
	local function button(text: string, y: number, color: Color3, key: string, run: () -> ()): TextLabel
		local b = Style.make("TextButton", card, { Position = UDim2.fromOffset(30, y), Size = UDim2.fromOffset(W, 56) })
		Style.strip(b, color, y, { Size = UDim2.fromScale(1, 1) })
		local label = Style.words(b, text, 25, Style.black, if color == Style.accent then Style.ink else Style.chalk, 22, 11, W - 90, { ZIndex = 2 })
		Style.words(b, if isTouch then "" else key, 19, Style.bold, if color == Style.accent then Style.ink else Style.chalk, 22, 16, W - 44, { ZIndex = 2, TextXAlignment = Enum.TextXAlignment.Right })
		b.Activated:Connect(function()
			Sounds.play("click", nil, 0.8)
			run()
		end)
		return label
	end
	local carry = button("", 146, Style.accent, "C", onCarryOn)
	button("Finish the run", 214, Style.metal, "R", onFinish)
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	return setmetatable({ gui = gui, card = card, points = points, carry = carry }, ChanceCard)
end

function ChanceCard.show(self: any, total: number, text: string)
	self.points.Text = `{Style.count(total)} points`
	self.carry.Text = text
	self.gui.Enabled = true
	self.card.Position = UDim2.fromScale(0.5, 1.5)
	Style.move(self.card, 0.45, { Position = UDim2.fromScale(0.5, 0.5) })
end

function ChanceCard.say(self: any, text: string)
	self.carry.Text = text
end

function ChanceCard.hide(self: any)
	self.gui.Enabled = false
end

return ChanceCard

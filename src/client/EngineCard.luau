--!strict
-- Asked before somebody sets off with an engine that is nearly done for: what is wrong, and what can be done about it.
-- Without it a slow, coughing car looks like a game that is broken.
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local Kit = require("./Kit")
local Motion = require("./Motion")
local Sounds = require("./Sounds")
local Style = require("./Style")

local EngineCard = {}
EngineCard.__index = EngineCard

local Key = Enum.KeyCode
local W = 460
local isTouch = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled

-- repair: for money, or for nothing. Yields, and returns whether it is done.
function EngineCard.new(repair: (boolean) -> boolean)
	local gui = Style.screen("EngineCard", 20, { Enabled = false })
	-- Nothing behind it can be pressed meanwhile.
	local shade = Style.make("TextButton", gui, { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Style.ink, BackgroundTransparency = 0.45, Text = "", AutoButtonColor = false })
	local card = Style.make("Frame", shade, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(W + 60, 424), BackgroundTransparency = 1 })
	Style.fit(gui, card)
	Style.sheet(card)
	Style.words(card, "Drive with this engine?", 36, Style.black, Style.chalk, 30, 16, W)
	Style.make("Frame", card, { Position = UDim2.fromOffset(30, 70), Size = UDim2.fromOffset(W, 2), BackgroundColor3 = Style.line })
	local state = Style.words(card, "", 24, Style.bold, Style.tape, 30, 82, W)
	Style.words(card, "Hard knocks have damaged it. The car will be slow and", 19, Style.text, Style.chalk, 30, 116, W)
	Style.words(card, "will cough until the engine is repaired.", 19, Style.text, Style.chalk, 30, 140, W)
	local self: any = nil
	local pay = Kit.button(card, "", 30, 180, W, 52, "main", function()
		self:mend(false)
	end)
	local free = Kit.button(card, "", 30, 242, W, 46, "quiet", function()
		self:mend(true)
	end)
	Kit.button(card, if isTouch then "Drive anyway" else "Drive anyway   E", 30, 298, W - 170, 46, "quiet", function()
		self:leave(true)
	end)
	Kit.button(card, if isTouch then "Back" else "Back   B", 30 + W - 158, 298, 158, 46, "quiet", function()
		self:leave(false)
	end)
	Style.words(card, "No fun? Turn Engine damage off under Settings, Driving.", 17, Style.text, Style.grey, 30, 366, W)
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	self = setmetatable({ gui = gui, card = card, state = state, pay = pay, free = free, repair = repair, isOpen = false, isBusy = false, go = nil :: (() -> ())?, canPay = false, canPatch = false }, EngineCard)
	return self
end

-- offer: cost, canPay, isPoor, health (what is left of the engine, 0 to 1). go: what happens once they are sure.
function EngineCard.ask(self: any, offer: any, go: () -> ())
	if self.isOpen then
		return
	end
	self.isOpen, self.go, self.canPay, self.canPatch = true, go, offer.canPay, offer.isPoor
	self.state.Text = `{math.ceil(offer.health * 100)}% of the engine is left`
	self.pay.set(`Repair everything ${Style.count(offer.cost)}{if isTouch or not offer.canPay then "" else "   F"}`, offer.canPay)
	self.free.press.Visible = offer.isPoor
	self.free.set(`Quick fix, free{if isTouch then "" else "   Q"}`, true)
	self.gui.Enabled = true
	Motion.land(self.card)
	Sounds.play("no", nil, 0.5)
end

function EngineCard.leave(self: any, isSure: boolean)
	if not self.isOpen or self.isBusy then
		return
	end
	local go = self.go
	self.isOpen, self.go = false, nil
	self.gui.Enabled = false
	Sounds.play(if isSure then "click" else "back", nil, 0.8)
	if isSure and go then
		go()
	end
end

-- Repairs it and sets off. Yields.
function EngineCard.mend(self: any, isFree: boolean)
	if not self.isOpen or self.isBusy then
		return
	elseif if isFree then not self.canPatch else not self.canPay then
		Sounds.play("no", nil, 0.5)
		return
	end
	self.isBusy = true
	local isDone = self.repair(isFree)
	self.isBusy = false
	Sounds.play(if isDone then "fit" else "no", nil, 0.7)
	if isDone then
		self:leave(true)
	else
		self.state.Text = "That did not work. Try again"
	end
end

function EngineCard.key(self: any, key: Enum.KeyCode)
	if key == Key.E or key == Key.ButtonX then
		self:leave(true)
	elseif key == Key.B or key == Key.Backspace or key == Key.ButtonB then
		self:leave(false)
	elseif key == Key.F or key == Key.Return or key == Key.ButtonA then
		-- Whichever can be had.
		task.spawn(self.mend, self, not self.canPay and self.canPatch)
	elseif key == Key.Q or key == Key.ButtonY then
		task.spawn(self.mend, self, true)
	end
end

return EngineCard

--!strict
-- What the driver needs to see: speed, gear, revs and nitrous, a key list, and on-screen pedals for touch.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Draft = require(ReplicatedStorage:WaitForChild("Shared").Scoring.Draft)
local Motion = require("./Motion")
local Shapes = require("./Shapes")
local Sounds = require("./Sounds")
local Style = require("./Style")

local Hud = {}
Hud.__index = Hud

local FONT, WHITE = Style.text, Style.chalk
local NITRO = Color3.fromRGB(84, 176, 255) -- what is in the bottle
local REDLINE = 0.86 -- share of the revs
local WIDE = 264

-- The keys by their names in Shared/Garage/Keys, or "=" and a word as it is.
local HELP: { { any } } = {
	{ { "gas", "brake" }, "gas, brake" }, { { "left", "right" }, "steer" }, { { "handbrake" }, "handbrake, drift" }, { { "nitro" }, "nitrous" }, { { "gearUp", "gearDown" }, "gears, with a manual box" },
	{ { "=Tuck in" }, "follow close, then pull out for a slingshot" }, { { "view" }, "camera" }, { { "lights" }, "lights" }, { { "signalLeft", "signalRight", "hazard" }, "signals" },
	{ { "horn" }, "horn. Slow ones move over" }, { { "radio" }, "radio" }, { { "time" }, "time of day" }, { { "photo" }, "photo mode" }, { { "doorLeft", "doorRight", "hood", "boot" }, "doors, hood, boot" },
	{ { "job" }, "take a delivery, with a trailer" }, { { "again" }, "new run" }, { { "bug" }, "report a bug" }, { { "garage" }, "garage" }, { { "hints" }, "hide this" },
}

local function label(parent: Instance, text: string, size: number, font: Font, position: UDim2, box: UDim2): TextLabel
	return Style.make("TextLabel", parent, { FontFace = font, Text = text, TextSize = size, Position = position, Size = box })
end

function Hud.new(touch: { [string]: boolean }, changeGear: (number) -> (), buttons: { { text: string, run: () -> () } })
	local gui = Style.screen("DriveHud", 1)
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	local isTouch = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled

	-- On a phone the thumbs are at the bottom, so the dials go to the top.
	local dash = Style.corner(gui, if isTouch then 0.5 else 1, if isTouch then 0 else 1, WIDE + 80, 190)
	local x = 40
	local speed = Style.words(dash, "0", 104, Style.black, Style.chalk, x, 14, 196, { TextXAlignment = Enum.TextXAlignment.Right })
	Style.edge(speed, 2)
	local unit = Style.words(dash, "km/h", 20, Style.bold, Style.chalk, x + 206, 92, 70)
	Style.edge(unit)
	-- The gear, written on a bit of tape.
	local plate = Style.strip(dash, Style.tape, 3, { Position = UDim2.fromOffset(x + 206, 46), Size = UDim2.fromOffset(46, 42) })
	local gear = Style.words(plate, "1", 30, Style.marker, Style.ink, 0, 2, 46, { TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 2 })
	local function gauge(y: number, h: number): (Frame, Frame)
		local back = Style.make("Frame", dash, { Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(WIDE, h), BackgroundColor3 = Style.ink, BackgroundTransparency = 0.35 })
		return back, Style.make("Frame", back, { Size = UDim2.fromScale(0, 1), BackgroundColor3 = Style.chalk, ZIndex = 2 })
	end
	local revBack, revs = gauge(136, 12)
	Style.make("Frame", revBack, { Position = UDim2.fromScale(REDLINE, 0), Size = UDim2.fromScale(1 - REDLINE, 1), BackgroundColor3 = Style.red, BackgroundTransparency = 0.35 })
	local tank, left = gauge(153, 7)
	left.BackgroundColor3 = NITRO
	tank.Visible = false
	-- The boost: a thin line over the revs, there only with something to make it.
	local blow, blown = gauge(130, 4)
	blown.BackgroundColor3 = Style.tape
	blow.Visible = false
	local status = Style.words(dash, "", 17, Style.bold, Style.tape, x, if isTouch then 164 else 2, WIDE)
	Style.edge(status)

	local side = Style.corner(gui, 0, 1, 420, 320)
	local help = Style.make("Frame", side, { BackgroundTransparency = 1, Position = UDim2.fromOffset(40, 320 - 30 - #HELP * 23), Size = UDim2.fromOffset(360, #HELP * 23), Visible = not isTouch })
	local helpLines = {}
	for i, line in HELP do
		local cap = Style.words(help, "", 17, Style.black, Style.chalk, 0, (i - 1) * 23, 80)
		Style.edge(cap)
		Style.edge(Style.words(help, line[2], 17, Style.text, Style.chalk, 84, (i - 1) * 23, 330))
		helpLines[i] = cap
	end

	local pads, padBy = {}, {}
	local shifters = {} -- on a phone, for those who change gear themselves
	if isTouch then
		local function pad(text: string, name: string, px: number, fromRight: boolean, y: number): TextButton
			local b = Style.make("TextButton", gui, {
				Text = text, FontFace = Style.black, TextSize = 20, BackgroundColor3 = Style.ink, BackgroundTransparency = 0.45, AnchorPoint = Vector2.new(if fromRight then 1 else 0, 1),
				Position = UDim2.new(if fromRight then 1 else 0, if fromRight then -px else px, 1, -y), Size = UDim2.fromOffset(88, 88),
			})
			local rim = Style.make("UIStroke", b, { Color = Style.chalk, Thickness = 2, Transparency = 0.5, ApplyStrokeMode = Enum.ApplyStrokeMode.Border, LineJoinMode = Enum.LineJoinMode.Miter })
			b.InputBegan:Connect(function(input: InputObject)
				if input.UserInputType ~= Enum.UserInputType.Touch then
					return
				end
				touch[name] = true
				b.BackgroundColor3, b.TextColor3 = Style.tape, Style.ink
				-- Follow this finger, so sliding off the button still releases it.
				local changed: RBXScriptConnection
				changed = input.Changed:Connect(function()
					if input.UserInputState == Enum.UserInputState.End or input.UserInputState == Enum.UserInputState.Cancel then
						touch[name] = false
						b.BackgroundColor3, b.TextColor3 = Style.ink, Style.chalk
						changed:Disconnect()
					end
				end)
			end)
			table.insert(pads, b)
			padBy[name] = { button = b, rim = rim }
			return b
		end
		-- Small buttons down the left edge for everything that is not driving.
		for i, button in buttons do
			local b = Style.make("TextButton", gui, {
				Text = button.text, FontFace = Style.bold, TextSize = 15, BackgroundColor3 = Style.ink, BackgroundTransparency = 0.5, Position = UDim2.fromOffset(24 + (i - 1) % 2 * 74, 50 + (i - 1) // 2 * 40), Size = UDim2.fromOffset(68, 34),
			})
			b.Activated:Connect(function()
				button.run()
			end)
		end
		pad("Left", "left", 24, false, 28)
		pad("Right", "right", 124, false, 28)
		pad("Gas", "gas", 24, true, 28)
		pad("Brake", "brake", 124, true, 28)
		pad("Drift", "handbrake", 24, true, 128)
		for i, way in { 1, -1 } do
			local b = Style.make("TextButton", gui, {
				Text = if way > 0 then "Gear +" else "Gear -", FontFace = Style.black, TextSize = 18, BackgroundColor3 = Style.ink, BackgroundTransparency = 0.45, AnchorPoint = Vector2.new(1, 1),
				Position = UDim2.new(1, -224, 1, if i == 1 then -76 else -28), Size = UDim2.fromOffset(76, 40), Visible = false,
			})
			b.Activated:Connect(function()
				changeGear(way)
			end)
			table.insert(shifters, b)
		end
		tank:SetAttribute("Button", true)
		local push = pad("Nitro", "nitro", 124, true, 128)
		push.Visible = false
		tank:GetPropertyChangedSignal("Visible"):Connect(function()
			push.Visible = tank.Visible
		end)
	end
	-- One card per wheel, laid out like the car seen from above.
	local telemetry = Instance.new("Frame")
	telemetry.BackgroundTransparency = 1
	telemetry.Position = UDim2.new(1, -420, 0, 40)
	telemetry.Size = UDim2.fromOffset(380, 300)
	telemetry.Visible = false
	telemetry.Parent = gui
	local cards = {}
	for i = 1, 4 do
		local card = Instance.new("Frame")
		card.BackgroundColor3 = Style.ink
		card.BackgroundTransparency = 0.3
		card.Position = UDim2.fromOffset((i - 1) % 2 * 190, (i - 1) // 2 * 128)
		card.Size = UDim2.fromOffset(182, 120)
		card.Parent = telemetry
		-- Fills up with the tire's grip in use: white below the peak, orange at it, red when it slides.
		local use = Instance.new("Frame")
		use.BorderSizePixel = 0
		use.Position = UDim2.fromOffset(10, 104)
		use.Size = UDim2.fromOffset(0, 6)
		use.Parent = card
		local text = label(card, "", 14, FONT, UDim2.fromOffset(10, 8), UDim2.fromOffset(166, 94))
		text.TextXAlignment = Enum.TextXAlignment.Left
		text.TextYAlignment = Enum.TextYAlignment.Top
		text.LineHeight = 1.1
		cards[i] = { text = text, use = use }
	end
	local bodyText = label(telemetry, "", 14, FONT, UDim2.fromOffset(2, 260), UDim2.fromOffset(380, 40))
	bodyText.TextXAlignment = Enum.TextXAlignment.Left
	bodyText.TextYAlignment = Enum.TextYAlignment.Top
	-- The slipstream: a bar that fills while the car hides behind another. From the bright part on it is time to pull out.
	local tow = Style.make("Frame", gui, { BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, if isTouch then 0.62 else 0.76), Size = UDim2.fromOffset(300, 52), Visible = false })
	Style.fit(gui, tow)
	local towText = Style.words(tow, "", 26, Style.marker, Style.chalk, 0, 0, 300, { TextXAlignment = Enum.TextXAlignment.Center })
	Style.edge(towText, 2)
	local towBack = Style.make("Frame", tow, { Position = UDim2.fromOffset(0, 36), Size = UDim2.fromOffset(300, 13), BackgroundColor3 = Style.ink, BackgroundTransparency = 0.3 })
	local towZone = Style.make("Frame", towBack, { Position = UDim2.fromScale(Draft.READY, 0), Size = UDim2.fromScale(1 - Draft.READY, 1), BackgroundColor3 = Style.tape, BackgroundTransparency = 0.65 })
	Style.make("Frame", towBack, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(Draft.READY, 0, 0, -4), Size = UDim2.new(0, 3, 1, 8), BackgroundColor3 = Style.chalk, ZIndex = 3 })
	local towWays = {}
	for i, way in { -1, 1 } do
		towWays[i] = Shapes.image(tow, if way < 0 then "left" else "right", Style.tape, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(if way < 0 then -34 else 334, 34), Size = UDim2.fromOffset(46, 46), Visible = false })
	end
	local towFill = Style.make("Frame", towBack, { Size = UDim2.fromScale(0, 1), BackgroundColor3 = Style.tape, ZIndex = 2 })
	local message = Style.words(gui, "", 26, Style.marker, Style.chalk, 0, 0, 700, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.26), TextXAlignment = Enum.TextXAlignment.Center, TextTransparency = 1, Rotation = -1 })
	local edge = Style.edge(message, 2)
	return setmetatable({
		tow = tow, towText = towText, towFill = towFill, towZone = towZone, towWays = towWays, isReady = false, time = 0,
		padBy = padBy, wants = nil :: { [string]: boolean }?, -- buttons that somebody should find now
		touch = touch, pads = pads, -- the buttons held on a phone, and what they look like
		gui = gui, message = message, edge = edge, messageFor = 0, telemetry = telemetry, cards = cards, bodyText = bodyText,
		speed = speed, unit = unit, gear = gear, plate = plate, revs = revs, tank = tank, left = left, blow = blow, blown = blown, status = status, help = help, helpLines = helpLines, shifters = shifters, isMph = false,
	}, Hud)
end

-- A short message that fades by itself.
function Hud.say(self: any, text: string, seconds: number?)
	self.message.Text = text
	self.messageFor = seconds or 1.8
end

function Hud.hide(self: any, isHidden: boolean)
	self.gui.Enabled = not isHidden
	if isHidden then
		-- A button that goes away under a finger never hears that it was let go. The handbrake would stay on.
		for name in self.touch do
			self.touch[name] = false
		end
		for _, pad in self.pads do
			pad.BackgroundColor3, pad.TextColor3 = Style.ink, Style.chalk
		end
	end
end

-- Writes the keys as they are set on the list. controls: client/Controls.
function Hud.setKeys(self: any, controls: any, isManual: boolean)
	for i, line in HELP do
		local names = {}
		for _, id in line[1] do
			table.insert(names, if #id > 1 and id:sub(1, 1) == "=" then id:sub(2) else controls.shown(id))
		end
		self.helpLines[i].Text = table.concat(names, " ")
	end
	for _, button in self.shifters do
		button.Visible = isManual
	end
end

function Hud.toggleTelemetry(self: any)
	self.telemetry.Visible = not self.telemetry.Visible
end

local NAMES = { "Front left", "Front right", "Rear left", "Rear right" }

local function updateTelemetry(self: any, vehicle: any)
	for i, wheel in vehicle.wheels do
		local tire = wheel.tire
		self.cards[i].text.Text = string.format(
			"%s\nLoad  %.1f kN\nSlip  %d %%   Angle  %.1f°\n%.2f bar   %d °C\nStrut  %d mm   Wear  %d %%",
			NAMES[i], wheel.load / 1000, math.round(wheel.slipRatio * 100), wheel.slipAngle,
			tire.pressure, tire.temperature, math.round((wheel.axle.longest - wheel.springLength) * 1000), math.round(tire.wear * 100)
		)
		local use = if wheel.isGrounded then wheel.slip else 0
		self.cards[i].use.Size = UDim2.fromOffset(162 * math.clamp(use / 1.5, 0, 1), 6)
		self.cards[i].use.BackgroundColor3 = if use > 1.3 then Color3.fromRGB(255, 50, 45) elseif use > 0.85 then Style.accent else WHITE
	end
	local settings, v = vehicle.settings, vehicle.speedForward
	local press = 0.5 * 1.225 * v * math.abs(v)
	self.bodyText.Text = string.format(
		"Downforce  %d kg     Drag  %d N     Slide  %.1f°     Stability  %d %%",
		math.max(0, press * (settings.frontDownforce + settings.rearDownforce) / 9.81), math.abs(press * settings.dragArea),
		vehicle.slideAngle, vehicle.stability * 100
	)
end

-- nitro: the tank, or one that holds nothing. draft: the slipstream, if there is traffic.
function Hud.update(self: any, vehicle: any, dt: number, nitro: any, draft: any?)
	self.time += dt
	for name, pad in self.padBy do
		-- A button that is to be pressed now glows until it is.
		local isWanted = self.wants ~= nil and self.wants[name] == true and not self.touch[name]
		if isWanted or pad.isLit then
			pad.isLit = isWanted
			local beat = 0.5 + 0.5 * math.sin(self.time * 9)
			pad.rim.Color, pad.rim.Thickness, pad.rim.Transparency = if isWanted then Style.accent else Style.chalk, if isWanted then 3 + beat * 4 else 2, if isWanted then 0 else 0.5
		end
	end
	local isSling = draft ~= nil and draft.sling > 0
	self.tow.Visible = draft ~= nil and (isSling or draft.charge > 0.04)
	if draft and self.tow.Visible then
		local isReady = not isSling and draft.charge >= Draft.READY and draft.lead ~= nil
		if isReady and not self.isReady then
			Sounds.play("ready", nil, 0.8)
		end
		self.isReady = isReady
		local beat = 0.5 + 0.5 * math.sin(self.time * 12)
		self.towText.Text = if isSling then "SLINGSHOT!" elseif isReady then "PULL OUT!" elseif draft.lead then "STAY BEHIND" else "SLIPSTREAM"
		self.towText.TextSize = if isReady then 28 + math.floor(beat * 4 + 0.5) else 26
		self.towText.TextColor3 = if isReady then Style.tape:Lerp(Style.chalk, beat) else Style.chalk
		self.towFill.Size = UDim2.fromScale(if isSling then draft.sling else draft.charge, 1)
		self.towFill.BackgroundColor3 = if isSling then Style.chalk elseif isReady then Style.tape:Lerp(Style.chalk, beat) else Style.tape
		self.towZone.BackgroundTransparency = if isReady then 1 else 0.65
		-- Arrows beside it, once somebody has seen which side is free.
		for i, side in { -1, 1 } do
			local way = self.towWays[i]
			way.Visible = isReady and draft.side == side
			way.Position = UDim2.fromOffset(if side < 0 then -30 - beat * 16 else 330 + beat * 16, 34)
		end
	end
	self.messageFor = math.max(0, self.messageFor - dt)
	local shown = math.min(self.messageFor * 2.5, 1)
	self.message.TextTransparency = 1 - shown
	self.edge.Transparency = 1 - shown * 0.75
	if self.telemetry.Visible then
		updateTelemetry(self, vehicle)
	end
	local rate = if self.isMph then 2.236936 else 3.6
	self.speed.Text = tostring(math.floor(vector.magnitude(vehicle.body:read().velocity) * rate + 0.5))
	self.unit.Text = if self.isMph then "mph" else "km/h"
	local drive = vehicle.drive
	local gear = if drive.gear < 0 then "R" else tostring(drive.gear)
	if gear ~= self.gear.Text then
		self.gear.Text = gear
		-- The plate is knocked by every shift.
		Motion.bolt(self.plate)
	end
	local share = math.clamp(drive.rpm / drive.engine.maxRpm, 0, 1)
	self.revs.Size = UDim2.fromScale(share, 1)
	-- Time to shift: it blinks for whoever has to do that.
	local isCalling = drive.isManual and share > 0.94 and self.time * 9 % 1 < 0.5
	self.revs.BackgroundColor3 = if isCalling then Style.tape elseif share > REDLINE then Style.red else Style.chalk
	self.blow.Visible = drive.charger ~= nil
	self.blown.Size = UDim2.fromScale(drive.boost, 1)
	if self.tank.Visible ~= (nitro.seconds > 0) then
		self.tank.Visible = nitro.seconds > 0
	end
	self.left.Size = UDim2.fromScale(nitro.left, 1)
	self.left.BackgroundColor3 = if nitro.wasEmptied then Style.grey elseif nitro.isOpen then Style.chalk else NITRO
	local lines = {}
	local worn = 0
	for _, wheel in vehicle.wheels do
		worn = math.max(worn, wheel.tire.wear)
	end
	if worn > 0.3 then
		table.insert(lines, `Tires {math.ceil((1 - worn) * 100)}%`)
	end
	if drive.health < 0.97 then
		table.insert(lines, `Engine {math.ceil(drive.health * 100)}%`)
	end
	if vehicle.assists.steering == 0 then
		table.insert(lines, "Helpers off")
	end
	for _, wheel in vehicle.wheels do
		if wheel.isAntiLockActive then
			table.insert(lines, "ABS")
			break
		end
	end
	if vehicle.slideAngle > 12 and vehicle.speedForward > 5 then
		table.insert(lines, `Sideways {math.floor(vehicle.slideAngle)}°`)
	end
	self.status.Text = table.concat(lines, "   ")
end

return Hud

--!strict
-- Speed, gear and revs, a key list, and on-screen pedals for touch.
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")

local Hud = {}
Hud.__index = Hud

local FONT = Font.fromEnum(Enum.Font.GothamMedium)
local BOLD = Font.fromEnum(Enum.Font.GothamBold)
local WHITE = Color3.fromRGB(245, 245, 245)
local ACCENT = Color3.fromRGB(255, 126, 40)
local SEGMENTS = 24

local HELP = "W S  drive, brake, reverse\nA D  steer\nSpace  handbrake\nW + S  burnout\nL  lights    Q E  indicators    X  hazards\n1 2  doors    3  hood    4  boot\nG  telemetry    V  traffic    C  camera    N  time of day    R  new run    T  assists    H  hide"

local function label(parent: Instance, text: string, size: number, font: Font, position: UDim2, box: UDim2): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.FontFace = font
	l.Text = text
	l.TextSize = size
	l.TextColor3 = WHITE
	l.TextStrokeTransparency = 0.75
	l.Position = position
	l.Size = box
	l.Parent = parent
	return l
end

function Hud.new(touch: { [string]: boolean }, buttons: { { text: string, run: () -> () } })
	local gui = Instance.new("ScreenGui")
	gui.Name = "DriveHud"
	gui.ResetOnSpawn = false
	gui.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	local isTouch = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled

	local dash = Instance.new("Frame")
	dash.BackgroundTransparency = 1
	dash.AnchorPoint = if isTouch then Vector2.new(0.5, 0) else Vector2.new(1, 1)
	dash.Position = if isTouch then UDim2.new(0.5, 0, 0, 8) else UDim2.new(1, -28, 1, -24)
	dash.Size = UDim2.fromOffset(260, 118)
	dash.Parent = gui
	local speed = label(dash, "0", 72, BOLD, UDim2.fromOffset(0, 0), UDim2.fromOffset(180, 72))
	speed.TextXAlignment = Enum.TextXAlignment.Right
	local unit = label(dash, "km/h", 18, FONT, UDim2.fromOffset(190, 42), UDim2.fromOffset(70, 22))
	unit.TextXAlignment = Enum.TextXAlignment.Left
	local gear = label(dash, "1", 28, BOLD, UDim2.fromOffset(190, 10), UDim2.fromOffset(70, 30))
	gear.TextXAlignment = Enum.TextXAlignment.Left
	gear.TextColor3 = ACCENT

	local bars = {}
	for i = 1, SEGMENTS do
		local bar = Instance.new("Frame")
		bar.BorderSizePixel = 0
		bar.Position = UDim2.fromOffset((i - 1) * 260 / SEGMENTS, 82)
		bar.Size = UDim2.fromOffset(260 / SEGMENTS - 3, 14)
		bar.Parent = dash
		bars[i] = bar
	end
	local status = label(dash, "", 14, FONT, UDim2.fromOffset(0, 100), UDim2.fromOffset(260, 18))
	status.TextXAlignment = Enum.TextXAlignment.Right

	local help = label(gui, HELP, 15, FONT, UDim2.new(0, 24, 1, -168), UDim2.fromOffset(420, 144))
	help.TextXAlignment = Enum.TextXAlignment.Left
	help.TextYAlignment = Enum.TextYAlignment.Bottom
	help.LineHeight = 1.15
	help.Visible = not isTouch

	if isTouch then
		local function pad(text: string, name: string, x: number, fromRight: boolean, y: number)
			local b = Instance.new("TextButton")
			b.Text = text
			b.FontFace = BOLD
			b.TextSize = 18
			b.TextColor3 = WHITE
			b.BackgroundColor3 = Color3.fromRGB(20, 20, 24)
			b.BackgroundTransparency = 0.45
			b.AutoButtonColor = false
			b.AnchorPoint = Vector2.new(if fromRight then 1 else 0, 1)
			b.Position = UDim2.new(if fromRight then 1 else 0, if fromRight then -x else x, 1, -y)
			b.Size = UDim2.fromOffset(88, 88)
			b.Parent = gui
			local corner = Instance.new("UICorner")
			corner.CornerRadius = UDim.new(0, 18)
			corner.Parent = b
			b.InputBegan:Connect(function(input)
				if input.UserInputType ~= Enum.UserInputType.Touch then
					return
				end
				touch[name] = true
				b.BackgroundTransparency = 0.15
				-- Follow this finger, so sliding off the button still releases it.
				local changed: RBXScriptConnection
				changed = input.Changed:Connect(function()
					if input.UserInputState == Enum.UserInputState.End or input.UserInputState == Enum.UserInputState.Cancel then
						touch[name] = false
						b.BackgroundTransparency = 0.45
						changed:Disconnect()
					end
				end)
			end)
		end
		-- Small buttons down the left edge for everything that is not driving.
		for i, button in buttons do
			local b = Instance.new("TextButton")
			b.Text = button.text
			b.FontFace = FONT
			b.TextSize = 14
			b.TextColor3 = WHITE
			b.BackgroundColor3 = Color3.fromRGB(20, 20, 24)
			b.BackgroundTransparency = 0.5
			b.Position = UDim2.fromOffset(24 + (i - 1) % 2 * 70, 60 + (i - 1) // 2 * 42)
			b.Size = UDim2.fromOffset(64, 36)
			b.Parent = gui
			local corner = Instance.new("UICorner")
			corner.CornerRadius = UDim.new(0, 10)
			corner.Parent = b
			b.Activated:Connect(function()
				button.run()
			end)
		end
		pad("Left", "left", 24, false, 28)
		pad("Right", "right", 124, false, 28)
		pad("Gas", "gas", 24, true, 28)
		pad("Brake", "brake", 124, true, 28)
		pad("Drift", "handbrake", 24, true, 128)
	end
	-- One card per wheel, laid out like the car seen from above.
	local telemetry = Instance.new("Frame")
	telemetry.BackgroundTransparency = 1
	telemetry.Position = UDim2.fromOffset(24, 60)
	telemetry.Size = UDim2.fromOffset(380, 300)
	telemetry.Visible = false
	telemetry.Parent = gui
	local cards = {}
	for i = 1, 4 do
		local card = Instance.new("Frame")
		card.BackgroundColor3 = Color3.fromRGB(16, 16, 20)
		card.BackgroundTransparency = 0.3
		card.Position = UDim2.fromOffset((i - 1) % 2 * 190, (i - 1) // 2 * 128)
		card.Size = UDim2.fromOffset(182, 120)
		card.Parent = telemetry
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0, 8)
		corner.Parent = card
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
	local message = label(gui, "", 22, BOLD, UDim2.new(0.5, -240, 0.3, 0), UDim2.fromOffset(480, 30))
	message.TextTransparency = 1
	return setmetatable({ gui = gui, message = message, messageFor = 0, telemetry = telemetry, cards = cards, bodyText = bodyText, speed = speed, gear = gear, bars = bars, status = status, help = help }, Hud)
end

-- A short message that fades by itself.
function Hud.say(self: any, text: string, seconds: number?)
	self.message.Text = text
	self.messageFor = seconds or 1.8
end

function Hud.hide(self: any, isHidden: boolean)
	self.gui.Enabled = not isHidden
end

function Hud.toggleTelemetry(self: any)
	self.telemetry.Visible = not self.telemetry.Visible
end

local NAMES = { "Front left", "Front right", "Rear left", "Rear right" }

local function updateTelemetry(self: any, vehicle: any)
	for i, wheel in vehicle.wheels do
		local tire = wheel.tire
		self.cards[i].text.Text = string.format(
			"%s\nLoad  %.1f kN\nSlip  %d %%   Angle  %.1f°\n%.2f bar   %d °C\nStrut  %d mm",
			NAMES[i], wheel.load / 1000, math.round(wheel.slipRatio * 100), wheel.slipAngle,
			tire.pressure, tire.temperature, math.round((wheel.axle.longest - wheel.springLength) * 1000)
		)
		local use = if wheel.isGrounded then wheel.slip else 0
		self.cards[i].use.Size = UDim2.fromOffset(162 * math.clamp(use / 1.5, 0, 1), 6)
		self.cards[i].use.BackgroundColor3 = if use > 1.3 then Color3.fromRGB(255, 50, 45) elseif use > 0.85 then ACCENT else WHITE
	end
	local settings, v = vehicle.settings, vehicle.speedForward
	local press = 0.5 * 1.225 * v * math.abs(v)
	self.bodyText.Text = string.format(
		"Downforce  %d kg     Drag  %d N     Slide  %.1f°     Stability  %d %%",
		math.max(0, press * (settings.frontDownforce + settings.rearDownforce) / 9.81), math.abs(press * settings.dragArea),
		vehicle.slideAngle, vehicle.stability * 100
	)
end

function Hud.update(self: any, vehicle: any, dt: number)
	self.messageFor = math.max(0, self.messageFor - dt)
	self.message.TextTransparency = 1 - math.min(self.messageFor * 2.5, 1)
	self.message.TextStrokeTransparency = 1 - math.min(self.messageFor * 2.5, 1) * 0.3
	if self.telemetry.Visible then
		updateTelemetry(self, vehicle)
	end
	self.speed.Text = tostring(math.floor(vector.magnitude(vehicle.body:read().velocity) * 3.6 + 0.5))
	local drive = vehicle.drive
	self.gear.Text = if drive.gear < 0 then "R" else tostring(drive.gear)
	local share = drive.rpm / drive.engine.maxRpm
	for i, bar in self.bars do
		local lit = i / SEGMENTS <= share
		bar.BackgroundColor3 = if i > SEGMENTS * 0.88 then Color3.fromRGB(255, 50, 45) elseif i > SEGMENTS * 0.7 then ACCENT else WHITE
		bar.BackgroundTransparency = if lit then 0 else 0.8
	end
	local lines = {}
	if vehicle.assists.steering == 0 then
		table.insert(lines, "Assists off")
	end
	for _, wheel in vehicle.wheels do
		if wheel.isAntiLockActive then
			table.insert(lines, "ABS")
			break
		end
	end
	if vehicle.slideAngle > 12 and vehicle.speedForward > 5 then
		table.insert(lines, `Drift {math.floor(vehicle.slideAngle)}°`)
	end
	self.status.Text = table.concat(lines, "   ")
end

return Hud

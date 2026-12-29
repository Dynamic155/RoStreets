--!strict
-- Scraps of coloured paper that fly across the screen when something is worth it: a purchase, a record, a star. A few
-- frames that are used over and over.
local Players = game:GetService("Players")
local Style = require("./Style")

local Burst = {}

local MOST = 60
local COLORS = { Style.chalk, Color3.fromRGB(255, 112, 98), Color3.fromRGB(84, 176, 255), Style.accents[1], Color3.fromRGB(238, 176, 52) }
type Scrap = { frame: any, x: number, y: number, vx: number, vy: number, spin: number, turn: number, age: number, lasts: number, wide: number, high: number }
local scraps: { Scrap } = {}
local nextOne = 1
local gui: any = nil
local isRunning = false

local function run()
	isRunning = true
	local last = os.clock()
	while true do
		task.wait()
		local now = os.clock()
		local dt = math.min(now - last, 0.05)
		last = now
		local isAny = false
		for _, s in scraps do
			if s.age < s.lasts then
				s.age += dt
				isAny = true
				local drag = math.exp(-2.6 * dt)
				s.vx *= drag
				s.vy = s.vy * drag + 1.9 * dt
				s.x += s.vx * dt
				s.y += s.vy * dt
				s.turn += s.spin * dt
				-- Paper turns over as it falls: it gets thin and wide again.
				local flat = math.abs(math.cos(s.age * 7 + s.spin))
				s.frame.Position = UDim2.fromScale(s.x + math.sin(s.age * 5 + s.spin) * 0.006, s.y)
				s.frame.Size = UDim2.fromOffset(s.wide, math.max(2, s.high * flat))
				s.frame.Rotation = s.turn
				s.frame.BackgroundTransparency = math.clamp((s.age / s.lasts - 0.7) / 0.3, 0, 1)
				if s.age >= s.lasts then
					s.frame.Visible = false
				end
			end
		end
		if not isAny then
			isRunning = false
			gui.Enabled = false
			return
		end
	end
end

-- x, y: where from, 0 to 1 of the screen.
function Burst.play(x: number, y: number, count: number)
	if not gui then
		gui = Style.screen("Burst", 60, { IgnoreGuiInset = true })
		gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	end
	gui.Enabled = true
	for _ = 1, math.min(count, MOST) do
		local s = scraps[nextOne]
		if not s then
			s = { frame = Style.make("Frame", gui, { AnchorPoint = Vector2.new(0.5, 0.5), ZIndex = 30 }), x = 0, y = 0, vx = 0, vy = 0, spin = 0, turn = 0, age = 1, lasts = 1, wide = 8, high = 12 }
			scraps[nextOne] = s
		end
		nextOne = nextOne % MOST + 1
		local way, fast = math.random() * 2 * math.pi, 0.25 + math.random() * 0.75
		s.x, s.y = x, y
		s.vx, s.vy = math.cos(way) * fast * 0.62, math.sin(way) * fast - 0.45
		s.spin, s.turn = (math.random() - 0.5) * 700, math.random(0, 360)
		s.age, s.lasts = 0, 1.1 + math.random() * 0.9
		s.wide, s.high = math.random(7, 13), math.random(9, 18)
		s.frame.BackgroundColor3 = COLORS[math.random(1, #COLORS)]
		s.frame.Visible = true
	end
	if not isRunning then
		task.spawn(run)
	end
end

return Burst

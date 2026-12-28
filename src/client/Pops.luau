--!strict
-- Points that hang in the air where they were made: they jump up, float and fade. A few labels are used over and over.
local Style = require("./Style")

local Pops = {}

local MOST, LASTS = 14, 1.15
type Pop = { part: Part, gui: any, label: any, edge: any, age: number, at: Vector3, size: number }
local pops: { Pop } = {}
local nextOne = 1
local folder: Folder? = nil

local function make(): Pop
	local part = Instance.new("Part")
	part.Name = "Pop"
	part.Anchored, part.Transparency, part.Size = true, 1, Vector3.one * 0.2
	part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = false, false, false, false
	local gui = Style.make("BillboardGui", part, { AlwaysOnTop = true, LightInfluence = 0, MaxDistance = 700, Size = UDim2.fromOffset(260, 60), Enabled = false })
	local label = Style.make("TextLabel", gui, { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, FontFace = Style.black, TextSize = 30 })
	local edge = Style.edge(label, 2.5)
	part.Parent = folder
	return { part = part, gui = gui, label = label, edge = edge, age = LASTS, at = Vector3.zero, size = 30 }
end

-- at: studs. size: of the letters, 30 for something ordinary.
function Pops.show(at: Vector3, text: string, color: Color3?, size: number?)
	if not folder then
		local made = Instance.new("Folder")
		made.Name = "Pops"
		made.Parent = workspace
		folder = made
	end
	local pop: Pop = pops[nextOne] or make()
	pops[nextOne] = pop
	nextOne = nextOne % MOST + 1
	pop.age, pop.at, pop.size = 0, at, size or 30
	pop.label.Text = text
	pop.label.TextColor3 = color or Style.chalk
	pop.part.CFrame = CFrame.new(at)
	pop.gui.Enabled = true
end

-- Every frame. drift: how fast they are carried along, studs/s, so that they can be read from a fast car.
function Pops.update(dt: number, drift: Vector3)
	for _, pop in pops do
		if pop.age < LASTS then
			pop.age += dt
			local t = math.min(pop.age / LASTS, 1)
			pop.at += drift * dt
			pop.part.CFrame = CFrame.new(pop.at + Vector3.new(0, 3 + 7 * (1 - (1 - t) ^ 3), 0))
			-- Too big at first, then just right.
			local grow = if t < 0.12 then 0.4 + 1.1 * t / 0.12 elseif t < 0.25 then 1.5 - 0.5 * (t - 0.12) / 0.13 else 1
			pop.label.TextSize = math.floor(pop.size * grow + 0.5)
			local fade = math.clamp((t - 0.6) / 0.4, 0, 1)
			pop.label.TextTransparency, pop.edge.Transparency = fade, 0.25 + 0.75 * fade
			if t >= 1 then
				pop.gui.Enabled = false
			end
		end
	end
end

function Pops.shift(move: Vector3)
	for _, pop in pops do
		pop.at += move
	end
end

function Pops.clear()
	for _, pop in pops do
		pop.age, pop.gui.Enabled = LASTS, false
	end
end

return Pops

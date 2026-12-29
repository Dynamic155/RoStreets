--!strict
-- The look every screen shares: dark panels with cut corners, slanted buttons, square letters that lean, and one colour
-- that says what is chosen. Which colour that is, the player decides in the settings.
local TweenService = game:GetService("TweenService")
local Shapes = require("./Shapes")

local Style = {}
local rgb = Color3.fromRGB

Style.ink = rgb(20, 20, 20) -- asphalt
Style.panel = rgb(24, 24, 24) -- what lies on it
Style.metal = rgb(52, 52, 52) -- gunmetal
Style.line = rgb(104, 103, 98) -- around panels
Style.chalk = rgb(245, 239, 223) -- ivory
Style.paper = Style.chalk
Style.shade = rgb(208, 202, 186) -- ivory in the shade, for lines on it
Style.grey = rgb(166, 163, 153)
Style.red = rgb(222, 58, 44) -- only for what is wrong or cannot be undone
Style.blue = rgb(84, 82, 76) -- quiet writing on ivory

-- The colours to choose from, in the order of the setting. All of them carry dark letters.
Style.accents = { rgb(217, 246, 74), rgb(255, 128, 200), rgb(96, 200, 255), rgb(255, 166, 64), rgb(186, 158, 255), rgb(255, 112, 98), rgb(92, 232, 170), rgb(255, 255, 250) }
Style.accent = Style.accents[1]
Style.tape = Style.accent -- what the accent is called on the road

local TYPE = "rbxasset://fonts/families/TitilliumWeb.json"
local LEANS = Enum.FontStyle.Italic
Style.text = Font.new(TYPE, Enum.FontWeight.SemiBold, LEANS)
Style.bold = Font.new(TYPE, Enum.FontWeight.Bold, LEANS)
Style.black = Style.bold
Style.marker = Style.bold

type Props = { [string]: any }

-- An instance with its properties, inside a parent.
function Style.make(class: string, parent: Instance?, props: Props): any
	local made: any = Instance.new(class :: any)
	if made:IsA("GuiObject") then
		made.BorderSizePixel = 0
	end
	if made:IsA("TextLabel") or made:IsA("TextButton") or made:IsA("TextBox") then
		made.TextColor3 = Style.chalk
		made.FontFace = Style.text
		made.TextSize = 18
		made.Text = ""
		made.BackgroundTransparency = 1
	end
	if made:IsA("GuiButton") then
		made.AutoButtonColor = false
	end
	for name, value in props do
		made[name] = value
	end
	made.Parent = parent
	return made
end

-- Words, from the left unless told otherwise.
function Style.words(parent: Instance, text: string, size: number, font: Font, color: Color3, x: number, y: number, w: number, props: Props?): TextLabel
	local label = Style.make("TextLabel", parent, {
		Text = text, TextSize = size, FontFace = font, TextColor3 = color, Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, math.ceil(size * 1.25)), TextXAlignment = Enum.TextXAlignment.Left,
	})
	for name, value in props or {} do
		label[name] = value
	end
	return label
end

-- Makes words readable over whatever is behind them: a hard dark edge, not a glow.
function Style.edge(label: Instance, width: number?): UIStroke
	return Style.make("UIStroke", label, { Color = Style.ink, Thickness = width or 1.5, Transparency = 0.25 })
end

-- Thicker letters than the typeface has, for titles.
function Style.heavy(label: any, width: number?): any
	Style.make("UIStroke", label, { Color = label.TextColor3, Thickness = width or 1 })
	return label
end

-- How wide each letter of the typeface is, in hundredths of its size, from the space on. tools: fontTools, advance widths.
local WIDE = { 22,16,31,56,56,56,64,14,23,24,42,56,18,27,15,47,56,56,56,56,56,56,56,56,56,56,16,18,56,56,56,43,96,55,57,49,60,50,48,57,62,27,28,54,42,79,65,62,55,62,56,50,46,60,56,86,52,50,49,25,48,24,56,48,52,53,53,41,53,48,33,48,51,24,24,47,24,78,51,50,53,53,33,43,33,51,46,76,43,46,41,29,34,29,56 }

-- How much room words take, px. Roblox counts the size of letters with the space above and below them.
function Style.wide(text: string, size: number): number
	local sum = 0
	for i = 1, #text do
		sum += WIDE[string.byte(text, i) - 31] or 56
	end
	return sum / 100 * size * 0.80
end

-- A slanted bar behind words or a button. Not to be made higher or lower later.
function Style.strip(parent: Instance, color: Color3, _seed: number?, props: Props): any
	local size: UDim2 = props.Size
	local tall = size.Y.Offset
	if size.Y.Scale > 0 then
		local around: any = parent
		tall += (if around:IsA("GuiObject") then around.Size.Y.Offset elseif around:IsA("SurfaceGui") then around.CanvasSize.Y else 0) * size.Y.Scale
	end
	return Shapes.slant(parent, color, tall, props)
end

-- The dark panel behind a card: cut corners and a thin edge.
function Style.sheet(card: Instance, z: number?)
	Shapes.panel(card, Style.ink, 20, { Size = UDim2.fromScale(1, 1), ZIndex = z or 1 })
	Shapes.panel(card, Style.line, 20, { Size = UDim2.fromScale(1, 1), ZIndex = z or 1 }, 1.5)
end

function Style.paint(shape: Instance, color: Color3)
	Shapes.paint(shape, color)
end

local COLORED = { "BackgroundColor3", "TextColor3", "ImageColor3", "ScrollBarImageColor3", "Color", "PlaceholderColor3" }

-- Another accent, 0 for the first. Whatever shows the old one inside root changes at once. Returns whether it is new.
function Style.setAccent(i: number, root: Instance?): boolean
	local old, new = Style.accent, Style.accents[i + 1] or Style.accents[1]
	if new == old then
		return false
	end
	Style.accent, Style.tape = new, new
	for _, thing: any in if root then root:GetDescendants() else {} do
		for _, name in COLORED do
			local ok, color = pcall(function()
				return thing[name]
			end)
			if ok and color == old then
				thing[name] = new
			end
		end
	end
	return true
end

function Style.move(target: Instance, seconds: number, goal: Props, style: Enum.EasingStyle?, way: Enum.EasingDirection?, wait: number?): Tween
	local tween = TweenService:Create(target, TweenInfo.new(seconds, style or Enum.EasingStyle.Quint, way or Enum.EasingDirection.Out, 0, false, wait or 0), goal)
	tween:Play()
	return tween
end

-- 1234567 as 1,234,567.
function Style.count(value: number): string
	local text = string.format("%d", math.floor(value + 0.5))
	while true do
		local new, n = text:gsub("^(-?%d+)(%d%d%d)", "%1,%2")
		text = new
		if n == 0 then
			return text
		end
	end
end

function Style.time(seconds: number): string
	return string.format("%d:%02d", seconds // 60, seconds % 60)
end

-- A corner of the screen that grows and shrinks with it, so that a phone shows the same picture as a monitor.
-- ax, ay: which corner, 0 to 1. The size is for a screen 720 high.
function Style.corner(gui: ScreenGui, ax: number, ay: number, w: number, h: number, class: string?): any
	local corner = Style.make(class or "Frame", gui, {
		BackgroundTransparency = 1, AnchorPoint = Vector2.new(ax, ay), Position = UDim2.fromScale(ax, ay), Size = UDim2.fromOffset(w, h),
	})
	corner:SetAttribute("Side", Vector2.new(ax, ay)) -- where it is mounted, for Motion
	Style.fit(gui, corner)
	return corner
end

function Style.fit(gui: ScreenGui, target: GuiObject)
	local scale = Style.make("UIScale", target, {})
	local function update()
		local size = gui.AbsoluteSize
		scale.Scale = math.clamp(math.min(size.X / 1180, size.Y / 720), 0.5, 1.8)
	end
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(update)
	update()
	return scale
end

function Style.screen(name: string, order: number, props: Props?): any
	local gui = Style.make("ScreenGui", nil, { Name = name, ResetOnSpawn = false, DisplayOrder = order, ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets })
	for key, value in props or {} do
		gui[key] = value
	end
	return gui
end

return Style

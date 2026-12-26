--!strict
-- The look every screen shares. Everything is something that lies about in the workshop: masking tape, paper tags,
-- a job card, a marker pen. Two typefaces, square corners, no glow.
local TweenService = game:GetService("TweenService")

local Style = {}
local rgb = Color3.fromRGB

Style.ink = rgb(24, 23, 21)
Style.paper = rgb(232, 226, 210)
Style.shade = rgb(198, 190, 170) -- paper in the shade, for lines on it
Style.tape = rgb(222, 194, 120)
Style.chalk = rgb(242, 239, 230)
Style.grey = rgb(166, 161, 150)
Style.red = rgb(190, 42, 30)
Style.blue = rgb(48, 116, 196)

local TYPE = "rbxasset://fonts/families/TitilliumWeb.json"
Style.text = Font.new(TYPE, Enum.FontWeight.SemiBold)
Style.bold = Font.new(TYPE, Enum.FontWeight.Bold)
Style.black = Font.new(TYPE, Enum.FontWeight.Heavy)
Style.marker = Font.new("rbxasset://fonts/families/PermanentMarker.json", Enum.FontWeight.Regular)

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

-- A strip of masking tape, torn off at both ends. Goes behind what it marks.
function Style.strip(parent: Instance, color: Color3, seed: number, props: Props): any
	local strip = Style.make("Frame", parent, { BackgroundTransparency = 1 })
	for name, value in props do
		strip[name] = value
	end
	local slices, rng = 7, Random.new(seed)
	for i = 1, slices do
		local left, right = rng:NextNumber(0, 9), rng:NextNumber(0, 9)
		Style.make("Frame", strip, {
			BackgroundColor3 = color, ZIndex = strip.ZIndex,
			Position = UDim2.new(0, left, (i - 1) / slices, 0), Size = UDim2.new(1, -left - right, 1 / slices, 1),
		})
	end
	return strip
end

function Style.paint(strip: Instance, color: Color3)
	for _, slice in strip:GetChildren() do
		if slice:IsA("Frame") then
			slice.BackgroundColor3 = color
		end
	end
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

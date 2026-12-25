--!strict
-- The look every screen shares: colours, type and small building blocks.
local Style = {}

Style.ink = Color3.fromRGB(17, 16, 15)
Style.panel = Color3.fromRGB(27, 25, 23)
Style.line = Color3.fromRGB(64, 58, 52)
Style.white = Color3.fromRGB(244, 240, 233)
Style.dim = Color3.fromRGB(168, 160, 150)
Style.amber = Color3.fromRGB(255, 158, 44)
Style.red = Color3.fromRGB(240, 74, 58)
Style.green = Color3.fromRGB(126, 214, 122)

local FAMILY = "rbxasset://fonts/families/Montserrat.json"
Style.light = Font.new(FAMILY, Enum.FontWeight.Medium)
Style.bold = Font.new(FAMILY, Enum.FontWeight.Bold)
Style.heavy = Font.new(FAMILY, Enum.FontWeight.Heavy, Enum.FontStyle.Italic)

type Props = { [string]: any }

-- An instance with its properties, inside a parent.
function Style.make(class: string, parent: Instance?, props: Props): any
	local made: any = Instance.new(class :: any)
	if made:IsA("GuiObject") then
		made.BorderSizePixel = 0
	end
	if made:IsA("TextLabel") or made:IsA("TextButton") then
		made.TextColor3 = Style.white
		made.FontFace = Style.light
		made.Text = ""
	end
	if made:IsA("TextLabel") then
		made.BackgroundTransparency = 1
	end
	for name, value in props do
		made[name] = value
	end
	made.Parent = parent
	return made
end

function Style.round(target: Instance, radius: number)
	Style.make("UICorner", target, { CornerRadius = UDim.new(0, radius) })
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

-- Text that shrinks with the screen, so that a phone shows the same picture as a monitor.
function Style.fit(gui: ScreenGui, target: GuiObject)
	local scale = Style.make("UIScale", target, {})
	local function update()
		local size = gui.AbsoluteSize
		scale.Scale = math.clamp(math.min(size.X / 1280, size.Y / 720), 0.55, 1.5)
	end
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(update)
	update()
	return scale
end

return Style

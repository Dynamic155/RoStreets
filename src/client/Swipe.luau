--!strict
-- Three slanted bands that sweep over the screen, one after the other. Whatever has to change does so behind them.
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local Sounds = require("./Sounds")
local Style = require("./Style")

local Swipe = {}

local IN, OUT = 0.36, 0.40 -- s
-- The first band is the last to leave.
local BANDS: { { any } } = { { "accent", 0 }, { "chalk", 0.05 }, { "ink", 0.10 } }
local gui: ScreenGui? = nil
local bands: { Frame } = {}
local note: TextLabel? = nil
Swipe.isBusy = false

local function build()
	local screen = Style.make("ScreenGui", nil, {
		Name = "Swipe", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 100, Enabled = false,
	})
	for i, band in BANDS do
		-- Wide enough to cover the corners although it leans.
		bands[i] = Style.make("Frame", screen, {
			AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromScale(1.7, 1.9), Rotation = 12, BackgroundColor3 = (Style :: any)[band[1]], ZIndex = i,
		})
	end
	note = Style.words(screen, "", 34, Style.marker, Style.chalk, 0, 0, 700, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), TextXAlignment = Enum.TextXAlignment.Center, Rotation = -2, ZIndex = #BANDS + 1 })
	screen.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	gui = screen
end

local function sweep(to: number, seconds: number, way: Enum.EasingDirection, isLeaving: boolean)
	local last: Tween? = nil
	for i, band in bands do
		local wait = BANDS[if isLeaving then #BANDS + 1 - i else i][2] :: number
		local tween = TweenService:Create(band, TweenInfo.new(seconds, Enum.EasingStyle.Cubic, way, 0, false, wait), { Position = UDim2.fromScale(to, 0.5) })
		tween:Play()
		if wait == 0.10 then
			last = tween
		end
	end
	(last :: Tween).Completed:Wait()
end

-- What takes so long, for a change that does.
function Swipe.tell(text: string)
	if note then
		note.Text = text
	end
end

-- Covers the screen, runs change (which may yield) and uncovers it again. back: sweeps the other way. Yields.
function Swipe.run(change: () -> (), back: boolean?)
	if Swipe.isBusy then
		return
	end
	Swipe.isBusy = true
	if not gui then
		build()
	end
	local screen = gui :: ScreenGui
	local way = if back then -1 else 1
	for _, band in bands do
		band.Position = UDim2.fromScale(0.5 - 1.9 * way, 0.5)
		band.Rotation = 12 * way
	end
	screen.Enabled = true
	Sounds.play("swipe", nil, 0.8, 1)
	sweep(0.5, IN, Enum.EasingDirection.Out, false)
	local ok, problem = pcall(change)
	Swipe.tell("")
	-- A frame or two for the new picture to settle.
	task.wait(0.06)
	Sounds.play("swipe", nil, 0.5, 0.86)
	sweep(0.5 + 1.9 * way, OUT, Enum.EasingDirection.In, true)
	screen.Enabled = false
	Swipe.isBusy = false
	if not ok then
		warn(`Slipstream Streets: something went wrong between two screens. {problem}`)
	end
end

return Swipe

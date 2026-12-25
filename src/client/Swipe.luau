--!strict
-- A slanted panel that sweeps over the screen. Whatever has to change does so behind it.
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local Style = require("./Style")

local Swipe = {}

local IN, OUT = 0.34, 0.42 -- s
local gui: ScreenGui? = nil
local panel: Frame
Swipe.isBusy = false

local function build()
	local screen = Style.make("ScreenGui", nil, {
		Name = "Swipe", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 100, Enabled = false,
	})
	-- Wide enough to cover the corners although it leans.
	panel = Style.make("Frame", screen, {
		AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromScale(1.7, 1.9), Rotation = 14, BackgroundColor3 = Style.ink,
	})
	for _, edge in { { 0, 1, 26, Style.amber, 0 }, { 0, 1, 8, Style.white, 40 }, { 1, 0, 26, Style.amber, 0 }, { 1, 0, 8, Style.white, 40 } } do
		local side, anchor, width, color, away = edge[1] :: number, edge[2] :: number, edge[3] :: number, edge[4] :: Color3, edge[5] :: number
		Style.make("Frame", panel, {
			AnchorPoint = Vector2.new(anchor, 0), Position = UDim2.new(side, if side == 0 then -away else away, 0, 0),
			Size = UDim2.new(0, width, 1, 0), BackgroundColor3 = color,
		})
	end
	screen.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	gui = screen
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
	panel.Position = UDim2.fromScale(0.5 - 1.9 * way, 0.5)
	screen.Enabled = true
	local cover = TweenService:Create(panel, TweenInfo.new(IN, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), { Position = UDim2.fromScale(0.5, 0.5) })
	cover:Play()
	cover.Completed:Wait()
	local ok, problem = pcall(change)
	-- A frame or two for the new picture to settle.
	task.wait(0.08)
	local leave = TweenService:Create(panel, TweenInfo.new(OUT, Enum.EasingStyle.Quart, Enum.EasingDirection.In), { Position = UDim2.fromScale(0.5 + 1.9 * way, 0.5) })
	leave:Play()
	leave.Completed:Wait()
	screen.Enabled = false
	Swipe.isBusy = false
	if not ok then
		warn(`RoStreets: something went wrong between two screens. {problem}`)
	end
end

return Swipe

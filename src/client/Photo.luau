--!strict
-- Photo mode: everything stands still, the screens are gone, and the camera goes where one likes.
local CaptureService = game:GetService("CaptureService")
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local Sounds = require("./Sounds")
local Style = require("./Style")

local Photo = {}

local Key = Enum.KeyCode
local REACH = 120 -- studs from the car
local PACE, QUICK = 16, 48 -- studs/s

Photo.isOn = false
local gui: ScreenGui? = nil
local said: any = nil
local onDone: () -> () = function() end
local at, yaw, pitch, lens = Vector3.zero, 0, 0, 55
local center = Vector3.zero
local touches: { [InputObject]: Vector2 } = {}
local gap = 0
local isTaking = false

local function snap()
	if isTaking or not Photo.isOn or not gui then
		return
	end
	isTaking = true
	(gui :: ScreenGui).Enabled = false
	-- Two frames, so that the words are gone from the picture.
	task.wait()
	task.wait()
	local ok = pcall(function()
		CaptureService:CaptureScreenshot(function(content)
			Sounds.play("stamp", nil, 0.5, 1.6)
			pcall(function()
				CaptureService:PromptSaveCapturesToGallery({ content }, function() end)
			end)
		end)
	end)
	task.wait(0.15)
	isTaking = false
	if gui then
		gui.Enabled = Photo.isOn
	end
	if not ok then
		said.Text = "This device does not let the game take pictures"
	end
end

local function build()
	local screen = Style.screen("Photo", 30)
	local isTouch = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
	local low = Style.corner(screen, 0.5, 1, 760, 90)
	said = Style.words(low, "", 19, Style.text, Style.chalk, 0, 54, 760, { TextXAlignment = Enum.TextXAlignment.Center })
	Style.edge(said)
	for i, button in { { "Take it", snap }, { "Done", function() Photo.stop() end } } :: { any } do
		local b = Style.make("TextButton", low, { Position = UDim2.fromOffset(210 + (i - 1) * 180, 0), Size = UDim2.fromOffset(160, 48), Rotation = if i == 1 then -1 else 1 })
		Style.strip(b, if i == 1 then Style.tape else Style.red, 20 + i, { Size = UDim2.fromScale(1, 1) })
		Style.words(b, button[1], 25, Style.black, if i == 1 then Style.ink else Style.chalk, 0, 7, 160, { ZIndex = 2, TextXAlignment = Enum.TextXAlignment.Center })
		b.Activated:Connect(button[2])
	end
	screen:SetAttribute("Hint", if isTouch then "One finger: look     Two: closer and further" else "W A S D, Q E: move     Shift: faster     Right mouse: look     Wheel: zoom     Enter: take it     O: done")
	screen.Enabled = false
	screen.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	gui = screen
	UserInputService.InputChanged:Connect(function(input: InputObject)
		if Photo.isOn and input.UserInputType == Enum.UserInputType.MouseWheel then
			lens = math.clamp(lens - input.Position.Z * 4, 12, 90)
		end
	end)
	UserInputService.InputBegan:Connect(function(input: InputObject, handled: boolean)
		if Photo.isOn and not handled and input.UserInputType == Enum.UserInputType.Touch then
			touches[input] = Vector2.new(input.Position.X, input.Position.Y)
			gap = 0
		end
	end)
	UserInputService.InputEnded:Connect(function(input: InputObject)
		touches[input] = nil
		gap = 0
	end)
end

-- where: the car. done: called when it is over.
function Photo.start(where: Vector3, done: () -> ())
	local camera = workspace.CurrentCamera
	if Photo.isOn or not camera then
		return
	end
	if not gui then
		build()
	end
	local screen = gui :: ScreenGui
	Photo.isOn, onDone, center = true, done, where
	at, lens = camera.CFrame.Position, camera.FieldOfView
	pitch, yaw = camera.CFrame:ToEulerAnglesYXZ()
	said.Text = screen:GetAttribute("Hint") :: string
	screen.Enabled = true
end

function Photo.stop()
	if Photo.isOn and gui then
		Photo.isOn = false
		gui.Enabled = false
		table.clear(touches)
		UserInputService.MouseBehavior = Enum.MouseBehavior.Default
		onDone()
	end
end

local function down(key: Enum.KeyCode): number
	return if UserInputService:IsKeyDown(key) then 1 else 0
end

-- Every frame while it is on.
function Photo.update(dt: number)
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
	local turn = Vector2.zero
	if UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton2) then
		UserInputService.MouseBehavior = Enum.MouseBehavior.LockCurrentPosition
		turn = UserInputService:GetMouseDelta() * 0.004
	else
		UserInputService.MouseBehavior = Enum.MouseBehavior.Default
	end
	local x, y, z = down(Key.D) - down(Key.A), down(Key.E) - down(Key.Q), down(Key.S) - down(Key.W)
	local isQuick = down(Key.LeftShift) > 0
	for _, state in UserInputService:GetGamepadState(Enum.UserInputType.Gamepad1) do
		local p = state.Position
		if state.KeyCode == Key.Thumbstick1 and p.Magnitude > 0.15 then
			x, z = p.X, -p.Y
		elseif state.KeyCode == Key.Thumbstick2 and p.Magnitude > 0.15 then
			turn += Vector2.new(p.X, -p.Y) * 1.6 * dt
		elseif state.KeyCode == Key.ButtonR2 or state.KeyCode == Key.ButtonL2 then
			y += p.Z * (if state.KeyCode == Key.ButtonR2 then 1 else -1)
		end
	end
	local fingers: { { is: Vector2, was: Vector2 } } = {}
	for input, was in touches do
		local is = Vector2.new(input.Position.X, input.Position.Y)
		table.insert(fingers, { is = is, was = was })
		touches[input] = is
	end
	if #fingers == 1 then
		turn += (fingers[1].is - fingers[1].was) * 0.005
	elseif #fingers >= 2 then
		local wide = (fingers[1].is - fingers[2].is).Magnitude
		if gap > 0 then
			z -= (wide - gap) * 0.12
		end
		gap = wide
	end
	yaw -= turn.X * lens / 60
	pitch = math.clamp(pitch - turn.Y * lens / 60, -1.45, 1.45)
	local frame = CFrame.fromEulerAnglesYXZ(pitch, yaw, 0)
	local new = at + (frame.RightVector * x + Vector3.new(0, 1, 0) * y - frame.LookVector * z) * (if isQuick then QUICK else PACE) * dt
	local away = new - center
	if away.Magnitude > REACH then
		new = center + away.Unit * REACH
	end
	at = Vector3.new(new.X, math.max(new.Y, center.Y - 1.2), new.Z)
	camera.CameraType = Enum.CameraType.Scriptable
	camera.CFrame = CFrame.new(at) * frame
	camera.FieldOfView = lens
end

function Photo.key(key: Enum.KeyCode)
	if key == Key.Return or key == Key.ButtonA then
		task.spawn(snap)
	elseif key == Key.O or key == Key.Escape or key == Key.Backspace or key == Key.ButtonB then
		Photo.stop()
	end
end

return Photo

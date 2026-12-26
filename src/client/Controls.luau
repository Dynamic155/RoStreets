--!strict
-- Keyboard, gamepad and touch, read into one set of keys.
local GuiService = game:GetService("GuiService")
local UserInputService = game:GetService("UserInputService")
local Key = Enum.KeyCode

local Controls = {}

-- Held on-screen buttons, set by the HUD.
Controls.touch = { left = false, right = false, gas = false, brake = false, handbrake = false, nitro = false } :: { [string]: boolean }

local function down(...: Enum.KeyCode): number
	for _, key in { ... } do
		if UserInputService:IsKeyDown(key) then
			return 1
		end
	end
	return 0
end

local function flag(value: boolean): number
	return if value then 1 else 0
end

function Controls.read()
	if UserInputService:GetFocusedTextBox() or GuiService.MenuIsOpen then
		return { forward = 0, backward = 0, handbrake = 0, steer = 0, nitro = 0, analog = false }
	end
	local touch = Controls.touch
	local forward = math.max(down(Key.W, Key.Up), flag(touch.gas))
	local backward = math.max(down(Key.S, Key.Down), flag(touch.brake))
	local handbrake = math.max(down(Key.Space), flag(touch.handbrake))
	local steer = math.max(down(Key.D, Key.Right), flag(touch.right)) - math.max(down(Key.A, Key.Left), flag(touch.left))
	local nitro = math.max(down(Key.LeftShift, Key.RightShift), flag(touch.nitro))
	local analog = false

	for _, state in UserInputService:GetGamepadState(Enum.UserInputType.Gamepad1) do
		if state.KeyCode == Key.ButtonR2 and state.Position.Z > 0.05 then
			forward, analog = state.Position.Z, true
		elseif state.KeyCode == Key.ButtonL2 and state.Position.Z > 0.05 then
			backward, analog = state.Position.Z, true
		elseif state.KeyCode == Key.Thumbstick1 and math.abs(state.Position.X) > 0.12 then
			-- Squared for fine control around the middle.
			local x = (math.abs(state.Position.X) - 0.12) / 0.88
			steer = math.sign(state.Position.X) * x * x
		elseif state.KeyCode == Key.ButtonA and state.UserInputState == Enum.UserInputState.Begin then
			handbrake = 1
		elseif state.KeyCode == Key.ButtonB and state.UserInputState == Enum.UserInputState.Begin then
			nitro = 1
		end
	end
	return { forward = forward, backward = backward, handbrake = handbrake, steer = steer, nitro = nitro, analog = analog }
end

return Controls

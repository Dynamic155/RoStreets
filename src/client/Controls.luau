--!strict
-- Keyboard, gamepad and touch, read into one set of keys.
local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Keys = require(ReplicatedStorage:WaitForChild("Shared").Garage.Keys)
local Key = Enum.KeyCode

local Controls = {}

-- Held on-screen buttons, set by the HUD.
Controls.touch = { left = false, right = false, gas = false, brake = false, handbrake = false, nitro = false } :: { [string]: boolean }

-- What the player has set, from Shared/Garage/Options: it says which key does what.
Controls.settings = {} :: { [string]: number }

local byNumber: { [number]: Enum.KeyCode } = {}
for _, key in Key:GetEnumItems() do
	byNumber[key.Value] = key
end

-- Whether the key for this is held, or the one that always does the same.
function Controls.isDown(id: string, always: Enum.KeyCode?): boolean
	local key = byNumber[Keys.of(Controls.settings, id)]
	return key ~= nil and UserInputService:IsKeyDown(key) or always ~= nil and UserInputService:IsKeyDown(always)
end

-- What a key that was pressed does, by its name in Keys, or nil.
function Controls.does(key: Enum.KeyCode): string?
	return Keys.does(Controls.settings, key.Value)
end

-- What is written on the key for it.
function Controls.shown(id: string): string
	return Keys.shown(Controls.settings, id)
end

local function down(id: string, always: Enum.KeyCode?): number
	return if Controls.isDown(id, always) then 1 else 0
end

local function flag(value: boolean): number
	return if value then 1 else 0
end

function Controls.read()
	if UserInputService:GetFocusedTextBox() or GuiService.MenuIsOpen then
		return { forward = 0, backward = 0, handbrake = 0, steer = 0, nitro = 0, analog = false }
	end
	local touch = Controls.touch
	local forward = math.max(down("gas", Key.Up), flag(touch.gas))
	local backward = math.max(down("brake", Key.Down), flag(touch.brake))
	local handbrake = math.max(down("handbrake"), flag(touch.handbrake))
	local steer = math.max(down("right", Key.Right), flag(touch.right)) - math.max(down("left", Key.Left), flag(touch.left))
	local nitro = math.max(down("nitro"), flag(touch.nitro))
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

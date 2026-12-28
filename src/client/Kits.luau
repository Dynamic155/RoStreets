--!strict
-- Builds the props of Shared/Road/Kit out of plain parts, for the road and for whatever is thrown about on it.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Kit = require(ReplicatedStorage:WaitForChild("Shared").Road.Kit)

local Kits = {}
local M = 0.28
local isPhone = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled

export type Item = { part: BasePart, offset: CFrame, bit: number, glows: boolean }
local known: { [string]: { Item } } = {}

function Kits.has(name: string): boolean
	return Kit.props[name] ~= nil
end

-- One part, as it stands in the prop's own frame. Not in the world yet.
function Kits.make(spec: any): (BasePart, CFrame)
	local size, at, turn = spec.size, spec.at, spec.turn or { 0, 0, 0 }
	local part = Instance.new("Part")
	part.Name = "Kit"
	local offset = CFrame.new(at[1] / M, at[2] / M, -at[3] / M) * CFrame.Angles(math.rad(turn[1]), -math.rad(turn[2]), math.rad(turn[3]))
	if spec.shape == "Ball" then
		part.Shape = Enum.PartType.Ball
		part.Size = Vector3.one * (size[1] / M)
	elseif spec.shape == "Can" then
		part.Shape = Enum.PartType.Cylinder
		part.Size = Vector3.new(size[2], size[1], size[1]) / M
		offset *= CFrame.Angles(0, 0, math.pi / 2)
	elseif spec.shape == "Roll" then
		part.Shape = Enum.PartType.Cylinder
		part.Size = Vector3.new(size[1], size[2], size[2]) / M
	else
		part.Size = Vector3.new(size[1], size[2], size[3]) / M
	end
	part.Color = Color3.fromRGB(spec.color[1], spec.color[2], spec.color[3])
	part.Material = if spec.material then (Enum.Material :: any)[spec.material] else Enum.Material.SmoothPlastic
	part.Anchored = true
	part.CanCollide, part.CanQuery, part.CanTouch = false, false, false
	-- Only what is large enough for a shadow that anybody sees.
	part.CastShadow = part.Size.X * part.Size.Y * part.Size.Z > 1.2
	return part, offset
end

-- The parts of a prop, to be cloned.
function Kits.of(name: string): { Item }
	if not known[name] then
		local list: { Item } = {}
		for _, spec in Kit.props[name] do
			if not (isPhone and spec.isSmall) then
				local part, offset = Kits.make(spec)
				table.insert(list, { part = part, offset = offset, bit = spec.bit or 1, glows = spec.glows == true })
			end
		end
		known[name] = list
	end
	return known[name]
end

return Kits

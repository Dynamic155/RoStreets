--!strict
-- Shows what lies in the bed of a pickup, and lets what falls out tumble down the road. How it moves: Shared/Vehicle/Cargo.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Meshes = Shared:WaitForChild("CargoMesh")
local Manifest = require(Meshes:WaitForChild("Manifest")) :: any
local MeshFactory = require("./MeshFactory")

local M = 0.28
local rgb = Color3.fromRGB
local Mat = Enum.Material
local LOOKS: { [string]: { color: Color3, material: Enum.Material } } = {
	Drum = { color = rgb(40, 82, 138), material = Mat.Metal }, Band = { color = rgb(214, 210, 198), material = Mat.SmoothPlastic }, Metal = { color = rgb(150, 152, 156), material = Mat.Metal },
	Wood = { color = rgb(176, 134, 86), material = Mat.WoodPlanks }, WoodDark = { color = rgb(134, 98, 60), material = Mat.Wood }, Bark = { color = rgb(92, 66, 46), material = Mat.Wood }, Stone = { color = rgb(128, 122, 114), material = Mat.Slate },
}
-- Every barrel has had another life.
local DRUMS = { rgb(40, 82, 138), rgb(156, 40, 32), rgb(206, 158, 38), rgb(52, 92, 66), rgb(132, 78, 48), rgb(74, 76, 80) }

local CargoView = {}
CargoView.__index = CargoView

type Model = { part: MeshPart, offset: Vector3 }
local models: { [string]: { Model } } = {} -- made once, then copied

-- Yields the first time.
local function modelOf(name: string): { Model }
	if not models[name] then
		local list = {}
		for _, entry in Manifest.meshes do
			if entry.group == name then
				local part, center = MeshFactory.fromText((require :: any)(Meshes:WaitForChild(entry.name)))
				local look = LOOKS[entry.material]
				part.Name, part.Color, part.Material = entry.material, look.color, look.material
				table.insert(list, { part = part, offset = center })
			end
		end
		models[name] = models[name] or list
	end
	return models[name]
end

function CargoView.new(parent: Instance, cargo: any)
	return setmetatable({ parent = parent, cargo = cargo, shown = {} :: { [any]: { Model } }, load = "", asked = 0 }, CargoView)
end

function CargoView.clear(self: any)
	for item, pieces in self.shown do
		for _, piece in pieces do
			piece.part:Destroy()
		end
		self.shown[item] = nil
	end
end

-- Puts a load in the bed, afresh. Yields the first time each kind of thing is needed.
function CargoView.fill(self: any, load: string)
	self.asked += 1
	local mine = self.asked
	for _, place in self.cargo.loads[load] or {} do
		modelOf(place[1])
	end
	if mine ~= self.asked then
		return -- something else has been chosen since
	end
	self.load = load
	self:clear()
	self.cargo:fill(load)
	for i, item in self.cargo.items do
		local pieces = {}
		for _, model in modelOf(item.name) do
			local part = model.part:Clone()
			part.Size *= item.size
			if part.Name == "Drum" then
				part.Color = DRUMS[(i - 1) % #DRUMS + 1]
			elseif part.Name == "Stone" then
				part.Color = LOOKS.Stone.color:Lerp(if i % 3 == 0 then rgb(150, 96, 76) else rgb(98, 98, 100), (i * 7 % 5) / 6)
			end
			part.Parent = self.parent
			table.insert(pieces, { part = part, offset = model.offset * item.size })
		end
		self.shown[item] = pieces
	end
end

local function flip(p: vector): Vector3
	return Vector3.new(p.x, p.y, -p.z)
end

local function frameOf(item: any): CFrame
	local up = flip(item.up)
	return CFrame.fromMatrix(flip(item.at) / M + up * (item.kind.shift / M), flip(item.right), up, -flip(item.ahead))
end

-- origin: of the car, on the ground under it.
function CargoView.place(self: any, origin: CFrame, parts: { BasePart }, frames: { CFrame })
	for item, pieces in self.shown do
		local frame = origin * frameOf(item)
		for _, piece in pieces do
			table.insert(parts, piece.part)
			table.insert(frames, frame * CFrame.new(piece.offset))
		end
	end
end

-- Hands whatever has left the bed over to the world. velocity: of the truck, studs/s. Returns how many there were.
function CargoView.shed(self: any, origin: CFrame, velocity: Vector3, effects: any): number
	local lost = self.cargo.lost
	local count = #lost
	for _, item in lost do
		local pieces = self.shown[item]
		self.shown[item] = nil
		if pieces then
			local frame = origin * frameOf(item)
			local meshes, frames = {}, {}
			for i, piece in pieces do
				meshes[i], frames[i] = piece.part, frame * CFrame.new(piece.offset)
			end
			effects:spill(meshes, frames, velocity + origin:VectorToWorldSpace(flip(item.velocity)) / M, origin:VectorToWorldSpace(-flip(item.spin)))
		end
	end
	table.clear(lost)
	return count
end

return CargoView

--!strict
-- The pictures on the cards in the booth: the part itself, turned a little, or the icon of its section when there is
-- nothing to model. A part is only made once somebody sees its card, one after the other, and then kept: the car wears the
-- same one. Phones have less room for models, so they show icons.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Catalog = require(Shared.Garage.Catalog)
local CarBody = require("./CarBody")
local Kit = require("./Kit")
local Style = require("./Style")
local WrapPictures = require("./WrapPictures")

local Thumbs = {}

local isPhone = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
local MOST = 14 -- meshes in one picture
local W, H = 140, 58 -- px, of the room for a picture
local SKIP = { Glass = true, Film = true }

type Job = { holder: any, key: string, spec: any, id: string }
local queue: { Job } = {}
local isWorking = false

-- The meshes of one option.
local function entriesOf(spec: any, id: string): { any }
	local manifest = (require :: any)(Shared:WaitForChild(spec.meshes):WaitForChild("Manifest"))
	local found = {}
	for _, entry in manifest.meshes do
		if entry.option == id and not SKIP[entry.material] then
			table.insert(found, entry)
		end
	end
	return found
end

local function draw(job: Job)
	local spec = job.spec
	local entries = entriesOf(spec, job.id)
	if #entries == 0 or #entries > MOST then
		return
	end
	local source = Shared:WaitForChild(spec.meshes)
	local model = Instance.new("Model")
	local low, high = Vector3.one * math.huge, Vector3.one * -math.huge
	for _, entry in entries do
		local ok, part, at = pcall(CarBody.shape, source, entry)
		if job.holder:GetAttribute("Shows") ~= job.key then
			model:Destroy() -- nobody is looking any more
			return
		end
		if ok then
			local look = CarBody.material(entry.material)
			part.Color = if entry.material == "Paint" then Style.chalk elseif look then look.color:Lerp(Color3.new(1, 1, 1), 0.2) else Style.grey
			part.Material = Enum.Material.SmoothPlastic
			part.CFrame = at
			part.Parent = model
			-- None of them lies askew.
			low, high = low:Min(at.Position - part.Size / 2) :: Vector3, high:Max(at.Position + part.Size / 2) :: Vector3
		end
	end
	if not model:FindFirstChildWhichIsA("BasePart") then
		return
	end
	local middle, size = (low + high) / 2, high - low
	local view = Style.make("ViewportFrame", nil, { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Ambient = Color3.fromRGB(196, 196, 200), LightColor = Color3.new(1, 1, 1), LightDirection = Vector3.new(-0.5, -1, 0.4), ZIndex = 5 })
	model.Parent = view
	local camera = Instance.new("Camera")
	camera.FieldOfView = 24
	-- From the front or the back, whichever end it sits at, and a little from above.
	local way = if middle.Z > 0.5 then 1 else -1
	local eye = if size.X < size.Z * 0.5 then Vector3.new(1, 0.25, 0.35 * way) else Vector3.new(0.45, 0.32, way)
	local radius = math.max(size.Magnitude / 2 * 0.86, 0.2)
	local far = radius / math.sin(math.rad(12))
	camera.CFrame = CFrame.lookAt(middle + eye.Unit * far, middle)
	camera.Parent = view
	view.CurrentCamera = camera
	for _, child in job.holder:GetChildren() do
		child:Destroy()
	end
	view.Parent = job.holder
end

local function work()
	if isWorking then
		return
	end
	isWorking = true
	task.spawn(function()
		while #queue > 0 do
			local job = table.remove(queue, 1) :: Job
			if job.holder.Parent and job.holder:GetAttribute("Shows") == job.key then
				local ok, problem = pcall(draw, job)
				if not ok then
					warn(`Slipstream Streets: a card has no picture. {problem}`)
				end
			end
		end
		isWorking = false
	end)
end

-- Puts the picture of a part on a card. slot: what kind of part. page: the section, for the icon.
function Thumbs.show(holder: any, spec: any, slot: string, id: string, page: string)
	local key = `{spec.id} {slot} {id}`
	if holder:GetAttribute("Shows") == key then
		return
	end
	holder:SetAttribute("Shows", key)
	for _, child in holder:GetChildren() do
		child:Destroy()
	end
	if slot == "wrap" and id ~= "" then
		if WrapPictures.show(holder, id, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(W - 8, H - 4), ZIndex = 5 }) then
			return
		end
		-- One in plain colours: its inks.
		local inks = Catalog.inks[id]
		if inks then
			for k, c in { inks[1], inks[2] } do
				Style.strip(holder, Color3.fromRGB(c[1], c[2], c[3]), 0, { Position = UDim2.fromOffset(22 + (k - 1) * 48, 10), Size = UDim2.fromOffset(48, 38), ZIndex = 5 })
			end
			return
		end
	end
	Kit.icon(holder, page, 0, 0, 1, if id == "" then Style.line else Style.grey, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(40, 40), ZIndex = 5 })
	if id == "" or isPhone or slot == "wrap" or slot == "finish" then
		return
	end
	-- The newest card first, because that is where somebody is looking.
	table.insert(queue, { holder = holder, key = key, spec = spec, id = id })
	work()
end

return Thumbs

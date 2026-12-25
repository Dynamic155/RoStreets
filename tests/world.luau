-- Drives a point through the real streaming code, with Roblox replaced by Lune's datatypes and a fake mesh maker.
-- Run from the repo root: lune run tests/world
local fs, luau, roblox, task = require("@lune/fs"), require("@lune/luau"), require("@lune/roblox"), require("@lune/task")
local Instance, CFrame, Vector3 = roblox.Instance, roblox.CFrame, roblox.Vector3

local workspace = Instance.new("Folder")
local world_ = { moved = 0 }
local fakeWorkspace = setmetatable({}, { __index = function(_, k)
	if k == "BulkMoveTo" then
		return function(_, parts, frames)
			for i, p in parts do p.CFrame = frames[i] end
			world_.moved += #parts
		end
	end
	return nil
end })
local Lighting = { ClockTime = 16, OutdoorAmbient = roblox.Color3.new(0.4, 0.4, 0.5) }

local cache = {}
local load
local function node(path: string): any
	return setmetatable({ __path = path }, { __index = function(_, k)
		if k == "WaitForChild" then return function(_, n) return node(path .. "/" .. n) end end
		return node(path .. "/" .. k)
	end })
end
local made = 0
local fakeInstance = { new = function(class: string)
	local i = Instance.new(class)
	return i
end }
local function fakeMesh()
	made += 1
	task.wait() -- the real one yields
	local p = Instance.new("MeshPart")
	p.Anchored = true
	return p, Vector3.new(0, 0, 0)
end
load = function(path: string): any
	if cache[path] ~= nil then return cache[path] end
	if path:find("MeshFactory$") then
		cache[path] = { fromText = fakeMesh, fromMesh = fakeMesh, decal = function() return Instance.new("Decal") end }
		return cache[path]
	end
	local env = {
		workspace = fakeWorkspace, Instance = fakeInstance, Vector3 = Vector3, CFrame = CFrame, Enum = roblox.Enum, Color3 = roblox.Color3,
		UDim2 = roblox.UDim2, Vector2 = roblox.Vector2, Font = roblox.Font, task = task, warn = function(m) error(m) end,
		game = { GetService = function(_, n) return if n == "Lighting" then Lighting elseif n == "UserInputService" then { TouchEnabled = false, KeyboardEnabled = true } else { WaitForChild = function() return node("src/shared") end } end },
		require = function(x) return if type(x) == "string" then load((path:match("^(.*)/") :: string) .. "/" .. x:gsub("^%./", "")) else load(x.__path) end,
	}
	local text = fs.readFile(path .. ".luau")
	if path:find("World$") then
		text = text:gsub("folder%.Parent = workspace", "folder.Parent = __root"):gsub("ground%.Parent = workspace", "ground.Parent = __root")
		;(env :: any).__root = workspace
	end
	cache[path] = luau.load(text, { debugName = path, environment = env :: any, injectGlobals = true })()
	return cache[path]
end

local World = load("src/client/World")
local Shapes = load("src/shared/Road/Shapes")
local Route = load("src/shared/Road/Route")
local Rng = load("src/shared/Road/Rng")

local worstGap, shifts, km, mostPieces, mostParts, holes, late, checked = 0, 0, 0, 0, 0, 0, 0, 0
for seed = 1, 3 do
	local w = World.new(seed * 1000, seed % 2 == 0)
	w:update(-1.7, 12)
	while not w:isReady() do task.wait() end
	local rng = Rng.new(seed, 1)
	local node, s = w.root, 12
	local turn = 1
	for _ = 1, 1500 do
		s += 12 -- about 200 km/h at four updates a second
		if s >= node.piece.path.length then
			s -= node.piece.path.length
			-- Sometimes follow a side road, from where it leaves the middle of the crossing or the highway.
			local exits = node.piece.exits
			turn = if #exits > 1 and rng:chance(0.25) then rng:int(2, #exits) else 1
			node = assert(node.children[turn], "the next piece was never planned")
			if turn > 1 then s = 6 end
		end
		local x, _, z = Shapes.at(node.piece.path, s, 0)
		local p = Route.toWorld(node.piece.frame, x, 0, z, 0)
		local px, pz = p.x - w.originX, p.z - w.originZ
		if w:shift(px, pz) then
			shifts += 1
			px, pz = p.x - w.originX, p.z - w.originZ
			assert(math.abs(px) < 2 and math.abs(pz) < 2)
		end
		w:update(px, pz)
		w:updateSignals(s)
		km += 0.012
		if not node.isReady then late += 1 end
		checked += 1
		assert(w.current == node or s < 0.1, `lost the car: on {node.piece.key}, thinks {w.current.piece.key}`)
		local _, grip, rolling = w:ground(px, pz)
		if grip < 0.45 or rolling > 0 then holes += 1 end
		-- Every part must still be where its piece is.
		local pieces, parts = 0, 0
		for n in w.active do
			pieces += 1
			if n.isReady then
				local first = n.folder:GetChildren()[1]
				parts += #n.folder:GetChildren()
				local want = w:frame(n.piece).Position
				worstGap = math.max(worstGap, (first.CFrame.Position - want).Magnitude)
			end
		end
		mostPieces, mostParts = math.max(mostPieces, pieces), math.max(mostParts, parts)
		for _ = 1, 4 do task.wait() end
	end
end
print(string.format("%.0f km driven, %d meshes made, %d shifts of the world", km, made, shifts))
print("most pieces at once", mostPieces, "most parts at once", mostParts)
print("moments off the asphalt", holes, " moments on an unfinished piece", late, "of", checked)
print("furthest a piece was from its place, studs", worstGap)
assert(holes == 0 and worstGap < 0.5 and late < checked / 500)
print("all checks passed")

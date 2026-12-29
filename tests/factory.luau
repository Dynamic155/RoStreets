-- Meshes are made in the end, even while the device has no room for them for a moment, and nothing is left open.
-- Run from the repo root: lune run tests/factory
local fs, luau, roblox, task = require("@lune/fs"), require("@lune/luau"), require("@lune/roblox"), require("@lune/task")
local fake = require("./fake")
local function check(name, ok, value) print((if ok then "ok   " else "FAIL ") .. name, if value == nil then "" else value) assert(ok, name) end
local open, full, refusing = 0, 0, 0
local asked, refused, fits = 0, 0, math.huge
local touch = false
local assets = {
	CreateEditableMesh = function()
		asked += 1
		if full > 0 then full -= 1 return nil end
		if open >= fits then refused += 1 return nil end
		open += 1
		return { BatchAdd = function(_, _, list) return list end, BatchSetFaceAttributes = function() end, Destroy = function() open -= 1 end }
	end,
	CreateDataModelContentAsync = function(_, content) return roblox.Enum.CreateContentResult.Success, content end,
	CreateMeshPartAsync = function() task.wait() if refusing > 0 then refusing -= 1 error("busy") end return roblox.Instance.new("MeshPart") end,
}
local env = {
	Vector3 = roblox.Vector3, Vector2 = roblox.Vector2, Color3 = roblox.Color3, Content = { fromObject = function(o) return o end }, task = task,
	Enum = setmetatable({ MeshAttribute = {}, CreateContentResult = { Success = 1 } }, { __index = roblox.Enum }), require = function() return {} end,
	game = { GetService = function(_, name) return if name == "AssetService" then assets elseif name == "UserInputService" then { TouchEnabled = touch, KeyboardEnabled = not touch } elseif name == "EncodingService" then { Base64Decode = function(_, b) return fake.decode(buffer.tostring(b)) end } else { WaitForChild = function() return { Damage = {} } end } end },
}
assets.CreateDataModelContentAsync = function(_, content) task.wait(0.02) return 1, content end
local factory = luau.load(fs.readFile("src/client/MeshFactory.luau"), { debugName = "MeshFactory", environment = env :: any, injectGlobals = true })()
local text = fake.load("src/shared/TrafficMesh/Hatch").Paint
check("a mesh is made and closed again", factory.fromText(text):IsA("MeshPart") and open == 0)
full = 8
check("without room for it at first as well", factory.fromText(text):IsA("MeshPart") and open == 0 and full == 0)
refusing = 3
check("and when the part is refused a few times", factory.fromText(text):IsA("MeshPart") and open == 0 and refusing == 0)
refusing = 99
check("in the end it says so, and leaves nothing open", not pcall(factory.fromText, text) and open == 0)
refusing = 0
-- Everything at once, as when a crash happens while a new stretch of road goes up: four builders, dents that stay open
-- for a while, and room for only so many. Every one has to be made.
local shape = { low = vector.zero, high = vector.one, faces = { { 1, 2, 3 } } }
local points = { vector.zero, vector.one, vector.create(1, 0, 0) }
local function crowd(own, builders: number): (number, number)
	local busy, done, kept = 0, 0, {}
	own.onPressure = function() local old = kept kept = {} for _, one in old do own.close(one.part, one.live) end end
	refused = 0
	for b = 1, builders do
		busy += 1
		task.spawn(function()
			for i = 1, 12 do
				if b % 3 == 0 then
					local part = roblox.Instance.new("MeshPart")
					part = setmetatable({ ApplyMesh = function() end }, { __index = {}, __newindex = function() end })
					local ok, live
					repeat ok, live = pcall(own.open, part, shape, points, points) if not ok then task.wait(0.1) end until ok
					table.insert(kept, { part = part, live = live })
					while #kept > math.min(4, own.spare()) do local one = table.remove(kept, 1) own.close(one.part, one.live) end
				else
					own.fromText(text)
				end
				done += 1
			end
			busy -= 1
		end)
	end
	local start = os.clock()
	while busy > 0 and os.clock() - start < 60 do task.wait() end
	own.onPressure()
	return done, refused
end
local source = fs.readFile("src/client/MeshFactory.luau")
assets.CreateEditableMesh = (function(old) return function(...) local mesh = old(...) if mesh then mesh.AddVertex = function() return 1 end mesh.AddTriangle = function() end end return mesh end end)(assets.CreateEditableMesh)
for _, case in { { "a computer with room for eight", 8, false, 0 }, { "a phone with room for five", 5, true, 0 }, { "a poor device with room for three", 3, true, 40 } } do
	fits, touch = case[2], case[3]
	local own = luau.load(source, { debugName = "MeshFactory", environment = env :: any, injectGlobals = true })()
	local done, times = crowd(own, 11)
	check("everything gets made on " .. case[1] .. ", turned away", done == 11 * 12 and times <= case[4], times)
	check("and nothing stays open behind it", open == 0, open)
end
print("all checks passed")

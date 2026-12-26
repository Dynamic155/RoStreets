-- Meshes are made in the end, even while the device has no room for them for a moment, and nothing is left open.
-- Run from the repo root: lune run tests/factory
local fs, luau, roblox, task = require("@lune/fs"), require("@lune/luau"), require("@lune/roblox"), require("@lune/task")
local fake = require("./fake")
local function check(name, ok, value) print((if ok then "ok   " else "FAIL ") .. name, if value == nil then "" else value) assert(ok, name) end
local open, full, refusing = 0, 0, 0
local assets = {
	CreateEditableMesh = function()
		if full > 0 then full -= 1 return nil end
		open += 1
		return { BatchAdd = function(_, _, list) return list end, BatchSetFaceAttributes = function() end, Destroy = function() open -= 1 end }
	end,
	CreateDataModelContentAsync = function(_, content) return roblox.Enum.CreateContentResult.Success, content end,
	CreateMeshPartAsync = function() if refusing > 0 then refusing -= 1 error("busy") end return roblox.Instance.new("MeshPart") end,
}
local env = {
	Vector3 = roblox.Vector3, Vector2 = roblox.Vector2, Color3 = roblox.Color3, Content = { fromObject = function(o) return o end }, task = task,
	Enum = setmetatable({ MeshAttribute = {}, CreateContentResult = { Success = 1 } }, { __index = roblox.Enum }), require = function() return {} end,
	game = { GetService = function(_, name) return if name == "AssetService" then assets elseif name == "EncodingService" then { Base64Decode = function(_, b) return fake.decode(buffer.tostring(b)) end } else { WaitForChild = function() return { Damage = {} } end } end },
}
assets.CreateDataModelContentAsync = function(_, content) return 1, content end
local factory = luau.load(fs.readFile("src/client/MeshFactory.luau"), { debugName = "MeshFactory", environment = env :: any, injectGlobals = true })()
local text = fake.load("src/shared/TrafficMesh/Hatch").Paint
check("a mesh is made and closed again", factory.fromText(text):IsA("MeshPart") and open == 0)
full = 8
check("without room for it at first as well", factory.fromText(text):IsA("MeshPart") and open == 0 and full == 0)
refusing = 3
check("and when the part is refused a few times", factory.fromText(text):IsA("MeshPart") and open == 0 and refusing == 0)
refusing = 99
check("in the end it says so, and leaves nothing open", not pcall(factory.fromText, text) and open == 0)
print("all checks passed")

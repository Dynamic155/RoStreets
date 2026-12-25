-- Enough of Roblox to run the client's code from the command line: Lune's datatypes and a fake mesh maker.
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
		UDim2 = roblox.UDim2, Vector2 = roblox.Vector2, PhysicalProperties = roblox.PhysicalProperties, Font = roblox.Font, task = task, warn = function(m) error(m) end,
		game = { GetService = function(_, n) return if n == "Lighting" then Lighting elseif n == "UserInputService" then { TouchEnabled = false, KeyboardEnabled = true } else { WaitForChild = function() return node("src/shared") end } end },
		require = function(x) return if type(x) == "string" then load((path:match("^(.*)/") :: string) .. "/" .. x:gsub("^%./", "")) else load(x.__path) end,
	}
	local text = fs.readFile(path .. ".luau")
	if path:find("World$") or path:find("TrafficView$") then
		text = text:gsub("folder%.Parent = workspace", "folder.Parent = __root"):gsub("ground%.Parent = workspace", "ground.Parent = __root")
		;(env :: any).__root = workspace
	end
	cache[path] = luau.load(text, { debugName = path, environment = env :: any, injectGlobals = true })()
	return cache[path]
end

return {
	load = load, roblox = roblox, task = task, Lighting = Lighting, root = workspace, workspace = fakeWorkspace,
	made = function() return made end, moved = function() return world_.moved end,
}

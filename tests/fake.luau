-- Enough of Roblox to run the client's code from the command line: Lune's datatypes and a fake mesh maker.
local fs, luau, roblox, task = require("@lune/fs"), require("@lune/luau"), require("@lune/roblox"), require("@lune/task")
local Instance, CFrame, Vector3 = roblox.Instance, roblox.CFrame, roblox.Vector3

-- Lune's lookAt leans to one side.
local RealFrame = CFrame
CFrame = setmetatable({ lookAt = function(from, to, upward)
	local back = (from - to).Unit
	local right = (upward or Vector3.new(0, 1, 0)):Cross(back)
	right = if right.Magnitude > 1e-5 then right.Unit else Vector3.new(1, 0, 0)
	return RealFrame.fromMatrix(from, right, back:Cross(right), back)
end }, { __index = RealFrame }) :: any

local workspace = Instance.new("Folder")
local world_ = { moved = 0 }
local exports: any = { heard = {} }
local fakeWorkspace = setmetatable({}, { __index = function(_, k)
	if k == "BulkMoveTo" then
		return function(_, parts, frames)
			for i, p in parts do p.CFrame = frames[i] end
			world_.moved += #parts
		end
	end
	if k == "Terrain" then return { FindFirstChildOfClass = function() return nil end } end
	if exports.world_ and exports.world_[k] ~= nil then return exports.world_[k] end
	if k == "GetServerTimeNow" then return function() return exports.now or 0 end end
	return nil
end })
local Lighting = { ClockTime = 16, Brightness = 3, OutdoorAmbient = roblox.Color3.new(0.4, 0.4, 0.5) }

-- What Lune does not know of parts. As in Roblox, whatever is anchored has an assembly that weighs infinitely much, and
-- a model moved by its pivot takes its parts along from wherever they are, even if that is nowhere.
local function massOf(part) return if type(part) == "table" then part.Mass else part.Size.X * part.Size.Y * part.Size.Z end
exports.massOf = massOf
local cache = {}
local fakeRandom = { new = function(seed)
	local state = (seed or 1) * 7919 % 2147483647
	local function next_() state = state * 48271 % 2147483647 return state / 2147483647 end
	return {
		NextNumber = function(_, a, b) return (a or 0) + next_() * ((b or 1) - (a or 0)) end,
		NextInteger = function(_, a, b) return a + math.floor(next_() * (b - a + 1)) end,
	}
end }
local services: { [string]: any } = {} -- a test may add its own
services.EncodingService = { Base64Decode = function(_, b) return require("./base64")(buffer.tostring(b)) end }
-- A field to type in: nobody ever does, and whoever listens to it hears nothing.
for name, what in { GetPropertyChangedSignal = { Connect = function() end }, IsFocused = false, CaptureFocus = false, ReleaseFocus = false } :: any do
	roblox.implementMethod("TextBox", name, function() return what end)
end
roblox.implementProperty("Frame", "InputChanged", function() return { Connect = function() end } end)
roblox.implementProperty("TextBox", "Focused", function() return { Connect = function() end } end)
local load
local fs = require("@lune/fs")
local function node(path: string): any
	return setmetatable({ __path = path }, { __index = function(_, k)
		if k == "WaitForChild" then return function(_, n) return node(path .. "/" .. n) end end
		if k == "FindFirstChild" then return function(_, n) return if fs.isFile(`{path}/{n}.luau`) then node(path .. "/" .. n) else nil end end
		return node(path .. "/" .. k)
	end })
end
local made = 0
local fakeInstance = { new = function(class: string)
	return (exports.newInstance and exports.newInstance(class)) or Instance.new(class)
end }
local decode = require("./base64")
local function fakeMesh()
	made += 1
	task.wait() -- the real one yields
	local p = Instance.new("MeshPart")
	p.Anchored = true
	return p, Vector3.new(0, 0, 0)
end
local bends = { opened = 0, bent = 0, worn = 0, failing = 0, closed = 0, cut = 0, open = 0, pictures = 0, written = 0 }
local function fakeShape(text) return load("src/shared/Damage/Shape").decode(decode(text)) end
local fakeAssets = { CreateEditableImage = function(_, options)
	bends.pictures += 1
	return { Size = options.Size, Destroy = function() bends.pictures -= 1 end, WritePixelsBuffer = function(_, at, size, data)
		assert(at.X >= 0 and at.Y >= 0 and at.X + size.X <= options.Size.X and at.Y + size.Y <= options.Size.Y, "drawn outside the picture")
		assert(buffer.len(data) == size.X * size.Y * 4, "wrong number of pixels")
		bends.written += 1
	end }
end }
-- Pictures that were uploaded: which there are, and how often they were asked for.
local uploads: { [number]: any } = {}
fakeAssets.CreateEditableImageAsync = function(_, id)
	bends.fetched = (bends.fetched or 0) + 1
	task.wait(0.05)
	local one = uploads[id] or error("not allowed to use this asset")
	return { Size = roblox.Vector2.new(one.wide, one.tall), Destroy = function() end, ReadPixelsBuffer = function() return one.pixels end }
end
local function fakeEditable()
	bends.open += 1
	return { Destroy = function() bends.open -= 1 end }
end
load = function(path: string): any
	if cache[path] ~= nil then return cache[path] end
	if path:find("client/Sounds$") then
		-- Nothing to hear on the command line; what was asked for is kept for the tests.
		local heard = exports.heard
		cache[path] = { heard = heard, has = function() return true end, play = function(name) heard[name] = (heard[name] or 0) + 1 end, setVolumes = function() end, muffle = function() end, room = function() end, isOwn = function() return true end,
			tone = function(name) return { group = { Volume = 1, Destroy = function() end }, eq = { LowGain = 0, MidGain = 0, HighGain = 0 } } end,
			loop = function(name) return { name = name, volume = 0, sound = { Destroy = function() end }, set = function(self, volume, speed) assert(volume == volume and (speed or 1) > 0, name) self.volume, self.speed = volume, speed end } end }
		return cache[path]
	end
	if path:find("MeshFactory$") then
		cache[path] = { shape = fakeShape,
			open = function(part, shape, positions) bends.opened += 1 task.wait() if bends.failing > 0 then bends.failing -= 1 error("no memory left for meshes") end part:SetAttribute("Shape", "bent") assert(#positions == #shape.positions) return { mesh = fakeEditable(), positions = positions } end,
			cut = function(positions, _, vertices, faces) bends.cut += 1 task.wait() local sum = vector.zero for _, i in vertices do sum += positions[i] end assert(#faces > 0) return Instance.new("MeshPart"), sum / #vertices end,
			bend = function(live, shape, positions) bends.bent += 1 assert(#positions == #shape.positions) end,
			close = function(_, live) bends.closed += 1 task.wait() live.mesh:Destroy() return true end,
			drop = function(live) live.mesh:Destroy() end, spare = function() return 4 end,
			wear = function(part, other) bends.worn += 1 part:SetAttribute("Shape", other:GetAttribute("Shape")) end,
			fromText = fakeMesh, fromMesh = fakeMesh, decal = function() return Instance.new("Decal") end }
		return cache[path]
	end
	local env = {
		workspace = fakeWorkspace, Instance = fakeInstance, Vector3 = Vector3, CFrame = CFrame, Enum = roblox.Enum, Color3 = roblox.Color3,
		UDim2 = roblox.UDim2, UDim = roblox.UDim, Random = fakeRandom, NumberSequenceKeypoint = roblox.NumberSequenceKeypoint, Rect = roblox.Rect, TweenInfo = { new = function() return {} end }, Vector2 = roblox.Vector2, PhysicalProperties = roblox.PhysicalProperties,
		NumberSequence = roblox.NumberSequence, NumberRange = roblox.NumberRange, ColorSequence = roblox.ColorSequence, ColorSequenceKeypoint = roblox.ColorSequenceKeypoint,
		Content = { fromObject = function(o) return o end, fromAssetId = function(id) return id end }, OverlapParams = { new = function() return {} end }, RaycastParams = { new = function() return {} end }, Font = roblox.Font, task = task, warn = function(m) if not exports.quiet then error(m) end end,
		game = { BindToClose = function() end, JobId = "here", PrivateServerId = "", PlaceId = 1, GameId = 1, GetService = function(_, n) return if services[n] then services[n] elseif n == "Lighting" then Lighting elseif n == "AssetService" then fakeAssets elseif n == "Debris" then { AddItem = function() end } elseif n == "UserInputService" then { TouchEnabled = false, KeyboardEnabled = true } else { WaitForChild = function() return node("src/shared") end } end },
		require = function(x)
			if type(x) ~= "string" then return load(x.__path) end
			local folder, name = path:match("^(.*)/") :: string, x:gsub("^%./", "")
			while name:sub(1, 3) == "../" do folder, name = folder:match("^(.*)/") :: string, name:sub(4) end
			return load(folder .. "/" .. name)
		end,
	}
	local text = fs.readFile(path .. ".luau")
	if path:find("Mesh/") or path:find("RoadMarks/") or path:find("^src/art/") then
		-- Nothing but numbers in letters: there is no code to look through.
		cache[path] = luau.load(text, { debugName = path })()
		return cache[path]
	end
	text = text:gsub("([%a_]+)%.AssemblyMass", "__whole(%1)"):gsub("([%a_]+)%.Mass%f[%W]", "__mass(%1)")
	;(env :: any).__mass, (env :: any).__whole = massOf, function(part) return if part.Anchored then math.huge else massOf(part) end
	-- Lune's labels do not take a picture that was drawn by the game.
	text = text:gsub("(%a+)%.ImageContent = [%w%.]+", "%1:SetAttribute('HasPicture', true)")
	-- Lune knows no screen size.
	if path:find("Loading.client$") then text = text:gsub("gui%.AbsoluteSize", "Vector2.new(1280, 720)") end
	if path:find("World$") or path:find("TrafficView$") or path:find("CrashEffects$") or path:find("Garage$") or path:find("TrafficSounds$") or path:find("ForceLines$") or path:find("Rain$") or path:find("client/Modes$") or path:find("Backdrop$") or path:find("Pops$") or path:find("Events$") or path:find("EventHud$") or path:find("Racers$") or path:find("Course$") or path:find("CourseHud$") or path:find("Night$") or path:find("Fx$") or path:find("Coach$") or path:find("client/Film/") or path:find("Main.client$") then
		text = text:gsub("Parent = workspace\n", if path:find("Backdrop$") or path:find("Fx$") or path:find("Pops$") or path:find("Events$") or path:find("EventHud$") or path:find("CourseHud$") then "Parent = __root\n" else "%0")
		text = text:gsub("folder%.Parent = workspace", "folder.Parent = __root"):gsub("cars%.Parent = workspace", "cars.Parent = __root"):gsub("ground%.Parent = workspace", "ground.Parent = __root"):gsub("glare%.Parent = Lighting", "glare.Parent = __root"):gsub("set%.folder%.Parent = workspace", "set.folder.Parent = __root")
		;(env :: any).__root = workspace
	end
	cache[path] = luau.load(text, { debugName = path, environment = env :: any, injectGlobals = true })()
	return cache[path]
end

-- What server/Art answers, straight from the files.
local art = { InvokeServer = function(_, name)
	local whole, text = load("src/art/" .. name), ""
	for i = 1, whole.pieces do text ..= load(`src/art/{name}{i}`) end
	assert(#text == whole.letters, name)
	return decode(text)
end }

for k, v in {
	art = art, node = node, heard = exports.heard, services = services, preset = function(path, module) cache[path] = module end, load = load, roblox = roblox, task = task, Lighting = Lighting, root = workspace, workspace = fakeWorkspace,
	uploads = uploads, shape = fakeShape, workspace_ = fakeWorkspace, bends = bends, decode = decode, made = function() return made end, moved = function() return world_.moved end,
} :: any do exports[k] = v end
return exports

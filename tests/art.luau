-- The server's side of the liveries: what it gives out, to whom, and how often. Run from the repo root: lune run tests/art
local fs = require("@lune/fs")
local fake = require("./fake")
local function check(name, ok, value)
	print((if ok then "ok   " else "FAIL ") .. name, if value == nil then "" else value)
	assert(ok, name)
end
local function file(path)
	return { __path = path, FindFirstChild = function(_, n) return if fs.isFile(`{path}/{n}.luau`) then { __path = `{path}/{n}` } else nil end }
end
fake.services.ServerStorage = { FindFirstChild = function(_, n) return if n == "LiveryArt" then file("src/art") else nil end }
fake.services.ReplicatedStorage = {}
fake.services.EncodingService = { Base64Decode = function(_, b) return fake.decode(buffer.tostring(b)) end }
local Art, Unpack = fake.load("src/server/Art"), fake.load("src/shared/Damage/Unpack")
local time = 0
Art.now = function() return time end
local one, two = {}, {}
local got = Art.give(one, "Sakura")
check("a livery comes whole", got ~= nil and buffer.len(Unpack.picture(got, 1024)) == 1024 * 1024 * 4, buffer.len(got))
check("a piece, a stranger or nonsense does not", Art.give(two, "Sakura1") == nil and Art.give(two, "Nobody") == nil and Art.give(two, "../x") == nil and Art.give(two, 5) == nil and Art.give(two, ("a"):rep(99)) == nil)
local many = 0
for _ = 1, 100 do if Art.give(one, "Neko") then many += 1 end end
check("nobody gets them without end", many >= 10 and many < 30, many)
check("others are not held up by that", Art.give(two, "Neko") ~= nil)
time += 10
check("and a moment later there is more", Art.give(one, "Neko") ~= nil)
Art.leave(one) Art.leave(two)
print("all checks passed")

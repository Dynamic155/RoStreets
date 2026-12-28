-- Bug reports against the real server code: what is taken, what is refused, and who may read them.
-- Run from the repo root: lune run tests/reports
local fake = require("./fake")
local load, task = fake.load, fake.task

local function check(name, ok, value)
	print((if ok then "ok   " else "FAIL ") .. name, value or "")
	assert(ok, name)
end

local stored, failing, isDown = {}, 0, false
fake.services.DataStoreService = { GetDataStore = function() return {
	GetAsync = function(_, key) if failing > 0 then failing -= 1 error("busy") end return stored[key] end,
	UpdateAsync = function(_, key, edit) if failing > 0 then failing -= 1 error("busy") end local new = edit(stored[key]) if new ~= nil then stored[key] = new end end,
} end }
local number = 0
fake.services.HttpService = { GenerateGUID = function() number += 1 return "id" .. number end }
fake.services.TextService = { FilterStringAsync = function(_, text) if isDown then error("down") end return { GetNonChatStringForBroadcastAsync = function() return (string.gsub(text, "rude", "####")) end } end }
fake.services.RunService = { IsStudio = function() return false end }
fake.services.Players = { GetPlayers = function() return {} end }
local storage = setmetatable({}, { __index = function(_, k)
	if k == "Shared" then return setmetatable({}, { __index = function(_, folder) return setmetatable({}, { __index = function(_, name) return { __path = `src/shared/{folder}/{name}` } end }) end }) end
	return nil
end })
rawset(storage, "WaitForChild", function(self) return self.Shared end)
fake.services.ReplicatedStorage = storage
fake.quiet = true
local remote = {}
fake.newInstance = function(class) return if class == "RemoteFunction" then remote else nil end
local Reports, Kinds = load("src/server/Reports"), load("src/shared/Scoring/Bugs")
Reports.start()
fake.newInstance = nil
local function person(id) return { UserId = id, Name = "Test" .. id } end
local boss = person(2026671852)
local function send(who, kind, text, facts) return remote.OnServerInvoke(who, "send", kind, text, facts) end

local one = person(1)
local answer = send(one, "Driving", "  The car slides like on ice, how rude  ", { car = "coupe", fps = 58, secret = "x", damage = "<b>90%</b>", at = {} })
check("a report is taken", answer.isFine, answer.said)
local kept = stored.inbox[1]
check("with the words checked by Roblox", kept.text == "The car slides like on ice, how ####", kept.text)
check("and only the facts that were asked for", kept.facts.car == "coupe" and kept.facts.fps == "58" and kept.facts.secret == nil and kept.facts.at == nil and not string.find(kept.facts.damage, "<", 1, true), kept.facts.damage)
check("the next one has to wait a minute", not send(one, "Driving", "Another one right away").isFine and #stored.inbox == 1)
local two = person(2)
for _, bad in { { "Nonsense", "long enough words" }, { "Driving", "short" }, { "Driving", string.rep("a", Kinds.MOST + 1) }, { "Driving", 5 }, { 5, "long enough words" }, { "Driving", "\255\254 broken words" }, { "Driving", "            " } } do
	assert(not send(two, bad[1], bad[2]).isFine)
end
check("nonsense is not", #stored.inbox == 1)
isDown = true
check("nor what Roblox could not check", not send(two, "Looks", "The wheels are square").isFine and #stored.inbox == 1)
isDown = false
failing = 1
check("a busy store is asked again", send(two, "Looks", "The wheels are square").isFine and #stored.inbox == 2 and stored.inbox[1].by == "Test2")
check("players cannot read them", remote.OnServerInvoke(one, "list") == nil and remote.OnServerInvoke(one, "drop", "id1") == nil and remote.OnServerInvoke(one, "x") == nil and #stored.inbox == 2)
local list = remote.OnServerInvoke(boss, "list").list
check("the owner can, newest first", #list == 2 and list[1].by == "Test2")
list = remote.OnServerInvoke(boss, "drop", "id1").list
check("and throw away what is done", #list == 1 and list[1].by == "Test2")
for i = 10, 330 do send(person(i), "Looks", "Report number " .. i) end
check("the pile does not grow for ever", #stored.inbox == 300 and stored.inbox[1].by == "Test330")
print("all checks passed")

-- A server and several players' devices in one place, with the line between them. For tests/rooms and tests/online.
local fake = require("./fake")
local task, roblox = fake.task, fake.roblox

local line = { players = {}, late = 0.04, loss = 0, sent = 0, now = function() return os.clock() + 1000 end }
local remotes, handlers = {}, {}

-- What crosses the line is a copy.
local function copy(value)
	if type(value) == "buffer" then
		line.sent += buffer.len(value)
		local new = buffer.create(buffer.len(value))
		buffer.copy(new, 0, value)
		return new
	elseif type(value) == "table" and getmetatable(value) == nil then
		local new = {}
		for k, v in value do
			assert(type(k) == "number" or type(k) == "string", "that key would not arrive")
			new[k] = copy(v)
		end
		return new
	end
	return value
end
local function pack(...)
	local list = { n = select("#", ...) }
	for i = 1, list.n do list[i] = copy((select(i, ...))) end
	return list
end

function line.instance(class)
	if class ~= "RemoteEvent" and class ~= "UnreliableRemoteEvent" and class ~= "RemoteFunction" then return nil end
	local remote = { listeners = {}, class = class }
	remote.OnServerEvent = { Connect = function(_, fn) table.insert(remote.listeners, fn) end }
	function remote:FireClient(player, ...)
		if class == "UnreliableRemoteEvent" and math.random() < line.loss then return end
		local list = pack(...)
		task.delay(line.late, function()
			for _, fn in (handlers[player] or {})[remote.Name] or {} do fn(table.unpack(list, 1, list.n)) end
		end)
	end
	return setmetatable({}, { __index = remote, __newindex = function(_, k, v) remote[k] = v if k == "Name" then remotes[v] = remote end end })
end

-- A remote as one player's device sees it.
function line.stub(player, name)
	return {
		OnClientEvent = { Connect = function(_, fn)
			handlers[player] = handlers[player] or {}
			handlers[player][name] = handlers[player][name] or {}
			table.insert(handlers[player][name], fn)
		end },
		FireServer = function(_, ...)
			local remote, list = remotes[name], pack(...)
			if not remote or (remote.class == "UnreliableRemoteEvent" and math.random() < line.loss) then return end
			task.delay(line.late, function()
				if player.Parent then for _, fn in remote.listeners do fn(player, table.unpack(list, 1, list.n)) end end
			end)
		end,
		InvokeServer = function(_, ...)
			local list = pack(...)
			task.wait(line.late)
			local answer = pack(remotes[name].OnServerInvoke(player, table.unpack(list, 1, list.n)))
			task.wait(line.late)
			return table.unpack(answer, 1, answer.n)
		end,
	}
end

function line.join(players, id, name)
	local player = { UserId = id, Name = name, DisplayName = name, Parent = players, data = {}, GetAttribute = function() return nil end, SetAttribute = function() end }
	function player.GetJoinData() return player.data end
	table.insert(line.players, player)
	return player
end
return line

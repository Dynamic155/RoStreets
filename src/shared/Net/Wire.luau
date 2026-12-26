--!strict
-- What devices in a room tell each other many times a second, packed as small as it can be. No Roblox calls.
-- Every packet starts with what it is, who sent it and when. The server writes the sender in, so nobody can pose as
-- somebody else. Reading never fails on nonsense: it returns nil.
local Wire = {}

Wire.CAR, Wire.TRAFFIC, Wire.WRECKS = 1, 2, 3
Wire.MOST = 860 -- bytes. Roblox drops unreliable messages of more than 900, with a few bytes of its own in them.
local HEAD = 11
local CAR_SIZE = HEAD + 48
local NEWS_SIZE, WRECK_SIZE = 19, 30

export type Quat = { x: number, y: number, z: number, w: number }
-- One player's car. Metres that never shift, in the car's own left-handed frame.
export type State = {
	time: number, serial: number,
	x: number, y: number, z: number, -- of the origin of the car, on the ground between its axles
	turn: Quat,
	vx: number, vy: number, vz: number, -- m/s
	yaw: number, -- rad/s
	steer: number, -- deg
	throttle: number, brake: number, -- 0 to 1
	rpm: number, gear: number,
	lights: boolean, left: boolean, right: boolean, horn: boolean, nitro: boolean, sliding: boolean, out: boolean, parked: boolean,
	springs: { number }, -- m, of the four wheels
	doors: { number }, -- how far they stand open, 0 to 1
	score: number, metres: number,
}

local function clean(value: number): number
	return if value == value then value else 0
end
local function whole(value: number, low: number, high: number): number
	return math.clamp(math.round(clean(value)), low, high)
end
local function sane(...: number): boolean
	for i = 1, select("#", ...) do
		local value = (select(i, ...))
		if value ~= value or math.abs(value) > 1e7 then
			return false
		end
	end
	return true
end

local function head(b: buffer, kind: number, serial: number, time: number)
	buffer.writeu8(b, 0, kind)
	buffer.writeu16(b, 1, serial)
	buffer.writef64(b, 3, time)
end

-- What a packet is, or nil if it cannot be one.
function Wire.kindOf(b: any): number?
	if type(b) ~= "buffer" then
		return nil
	end
	local size = buffer.len(b)
	if size < HEAD or size > Wire.MOST then
		return nil
	end
	local kind = buffer.readu8(b, 0)
	if kind == Wire.CAR then
		return if size == CAR_SIZE then kind else nil
	elseif kind == Wire.TRAFFIC then
		return if (size - HEAD) % NEWS_SIZE == 0 then kind else nil
	elseif kind == Wire.WRECKS then
		return if (size - HEAD) % WRECK_SIZE == 0 then kind else nil
	end
	return nil
end

function Wire.stamp(b: buffer, serial: number)
	buffer.writeu16(b, 1, serial)
end

-- Who and when.
function Wire.from(b: buffer): (number, number)
	return buffer.readu16(b, 1), buffer.readf64(b, 3)
end

local FLAGS = { "lights", "left", "right", "horn", "nitro", "sliding", "out", "parked" }

function Wire.car(s: State): buffer
	local b = buffer.create(CAR_SIZE)
	head(b, Wire.CAR, s.serial, s.time)
	buffer.writef32(b, 11, clean(s.x))
	buffer.writef32(b, 15, clean(s.y))
	buffer.writef32(b, 19, clean(s.z))
	for i, value in { s.turn.x, s.turn.y, s.turn.z, s.turn.w } do
		buffer.writei16(b, 21 + i * 2, whole(value * 32767, -32767, 32767))
	end
	for i, value in { s.vx * 200, s.vy * 200, s.vz * 200, s.yaw * 1000 } do
		buffer.writei16(b, 29 + i * 2, whole(value, -32767, 32767))
	end
	buffer.writei8(b, 39, whole(s.steer * 2, -127, 127))
	buffer.writeu8(b, 40, whole(s.throttle * 255, 0, 255))
	buffer.writeu8(b, 41, whole(s.brake * 255, 0, 255))
	buffer.writeu8(b, 42, whole(s.rpm / 40, 0, 255))
	buffer.writei8(b, 43, whole(s.gear, -1, 9))
	local flags = 0
	for i, name in FLAGS do
		flags += if (s :: any)[name] then 2 ^ (i - 1) else 0
	end
	buffer.writeu8(b, 44, flags)
	for i = 1, 4 do
		buffer.writeu8(b, 44 + i, whole((s.springs[i] or 0) * 400, 0, 255))
	end
	for i = 1, 2 do
		-- Two doors in one byte.
		local one, other = whole((s.doors[i * 2 - 1] or 0) * 15, 0, 15), whole((s.doors[i * 2] or 0) * 15, 0, 15)
		buffer.writeu8(b, 48 + i, one * 16 + other)
	end
	buffer.writeu32(b, 51, whole(s.score, 0, 4e9))
	buffer.writeu32(b, 55, whole(s.metres * 10, 0, 4e9))
	return b
end

function Wire.readCar(b: buffer): State?
	local serial, time = Wire.from(b)
	local x, y, z = buffer.readf32(b, 11), buffer.readf32(b, 15), buffer.readf32(b, 19)
	if not sane(x, y, z) or time ~= time or math.abs(time) > 1e11 then
		return nil
	end
	local q = {}
	local length = 0
	for i = 1, 4 do
		q[i] = buffer.readi16(b, 21 + i * 2) / 32767
		length += q[i] * q[i]
	end
	if length < 0.5 then
		return nil
	end
	length = math.sqrt(length)
	local flags = buffer.readu8(b, 44)
	local s: any = {
		time = time, serial = serial, x = x, y = y, z = z,
		turn = { x = q[1] / length, y = q[2] / length, z = q[3] / length, w = q[4] / length },
		vx = buffer.readi16(b, 31) / 200, vy = buffer.readi16(b, 33) / 200, vz = buffer.readi16(b, 35) / 200, yaw = buffer.readi16(b, 37) / 1000,
		steer = buffer.readi8(b, 39) / 2, throttle = buffer.readu8(b, 40) / 255, brake = buffer.readu8(b, 41) / 255,
		rpm = buffer.readu8(b, 42) * 40, gear = buffer.readi8(b, 43), springs = {}, doors = {},
		score = buffer.readu32(b, 51), metres = buffer.readu32(b, 55) / 10,
	}
	for i, name in FLAGS do
		s[name] = bit32.btest(flags, 2 ^ (i - 1))
	end
	for i = 1, 4 do
		s.springs[i] = buffer.readu8(b, 44 + i) / 400
	end
	for i = 1, 2 do
		local both = buffer.readu8(b, 48 + i)
		s.doors[i * 2 - 1], s.doors[i * 2] = (both // 16) / 15, both % 16 / 15
	end
	return s
end

-- As many packets as it takes for a list.
local function packets(list: { any }, size: number, kind: number, serial: number, time: number, write: (buffer, number, any) -> ()): { buffer }
	local each = (Wire.MOST - HEAD) // size
	local out = {}
	for first = 1, #list, each do
		local count = math.min(each, #list - first + 1)
		local b = buffer.create(HEAD + count * size)
		head(b, kind, serial, time)
		for i = 0, count - 1 do
			write(b, HEAD + i * size, list[first + i])
		end
		table.insert(out, b)
	end
	return out
end

-- Cars on their lanes; see News in Traffic.
function Wire.traffic(list: { any }, serial: number, time: number): { buffer }
	return packets(list, NEWS_SIZE, Wire.TRAFFIC, serial, time, function(b, at, n)
		buffer.writeu32(b, at, n.id)
		buffer.writeu32(b, at + 4, n.piece)
		buffer.writeu8(b, at + 8, n.kind)
		buffer.writeu8(b, at + 9, whole(n.tint % 256, 0, 255))
		buffer.writeu8(b, at + 10, n.lane)
		buffer.writeu8(b, at + 11, n.next)
		buffer.writeu16(b, at + 12, whole(n.s * 100, 0, 65535))
		buffer.writei8(b, at + 14, whole(n.side * 20, -127, 127))
		buffer.writeu16(b, at + 15, whole(n.v * 200, 0, 65535))
		buffer.writei8(b, at + 17, whole(n.a * 12, -127, 127))
		buffer.writeu8(b, at + 18, (if n.signal < 0 then 1 elseif n.signal > 0 then 2 else 0) + (if n.isBraking then 4 else 0)
			+ (if n.hazard then 8 else 0) + (if n.flash then 16 else 0) + (if n.granted then 32 else 0))
	end)
end

function Wire.readTraffic(b: buffer): { any }
	local list = {}
	for at = HEAD, buffer.len(b) - NEWS_SIZE, NEWS_SIZE do
		local flags = buffer.readu8(b, at + 18)
		table.insert(list, {
			id = buffer.readu32(b, at), piece = buffer.readu32(b, at + 4), kind = buffer.readu8(b, at + 8), tint = buffer.readu8(b, at + 9),
			lane = buffer.readu8(b, at + 10), next = buffer.readu8(b, at + 11), s = buffer.readu16(b, at + 12) / 100, side = buffer.readi8(b, at + 14) / 20,
			v = buffer.readu16(b, at + 15) / 200, a = buffer.readi8(b, at + 17) / 12,
			signal = if flags % 4 == 1 then -1 elseif flags % 4 == 2 then 1 else 0,
			isBraking = bit32.btest(flags, 4), hazard = bit32.btest(flags, 8), flash = bit32.btest(flags, 16), granted = bit32.btest(flags, 32),
		})
	end
	return list
end

-- Cars that have been hit; see Wreck in Traffic.
function Wire.wrecks(list: { any }, serial: number, time: number): { buffer }
	return packets(list, WRECK_SIZE, Wire.WRECKS, serial, time, function(b, at, n)
		local p = n.pose
		buffer.writeu32(b, at, n.id)
		buffer.writeu8(b, at + 4, n.kind)
		buffer.writeu8(b, at + 5, whole(n.tint % 256, 0, 255))
		buffer.writef32(b, at + 6, p.x)
		buffer.writef32(b, at + 10, p.y)
		buffer.writef32(b, at + 14, p.z)
		for i, value in { p.ahead.x, p.ahead.y, p.ahead.z, p.up.x, p.up.y, p.up.z } do
			buffer.writei8(b, at + 17 + i, whole(value * 127, -127, 127))
		end
		for i, value in { p.vx, p.vy, p.vz } do
			buffer.writei16(b, at + 22 + i * 2, whole(value * 200, -32767, 32767))
		end
	end)
end

function Wire.readWrecks(b: buffer, now: number): { any }
	local list = {}
	for at = HEAD, buffer.len(b) - WRECK_SIZE, WRECK_SIZE do
		local x, y, z = buffer.readf32(b, at + 6), buffer.readf32(b, at + 10), buffer.readf32(b, at + 14)
		local ahead = vector.create(buffer.readi8(b, at + 18), buffer.readi8(b, at + 19), buffer.readi8(b, at + 20))
		local up = vector.create(buffer.readi8(b, at + 21), buffer.readi8(b, at + 22), buffer.readi8(b, at + 23))
		if sane(x, y, z) and vector.magnitude(ahead) > 60 and vector.magnitude(up) > 60 then
			table.insert(list, {
				id = buffer.readu32(b, at), kind = buffer.readu8(b, at + 4), tint = buffer.readu8(b, at + 5),
				pose = {
					x = x, y = y, z = z, ahead = vector.normalize(ahead), up = vector.normalize(up), at = now,
					vx = buffer.readi16(b, at + 24) / 200, vy = buffer.readi16(b, at + 26) / 200, vz = buffer.readi16(b, at + 28) / 200,
				},
			})
		end
	end
	return list
end

return Wire

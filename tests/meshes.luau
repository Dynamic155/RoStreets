-- Reads the mesh of every vehicle back and checks it. Run from the repo root: lune run tests/meshes
local fs = require("@lune/fs")

local ALPHABET = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
local digit = {}
for i = 1, 64 do
	digit[ALPHABET:byte(i)] = i - 1
end
local function decode(text: string): buffer
	local body = text:gsub("=", "")
	local out = buffer.create(#body * 3 // 4)
	local bits, held, at = 0, 0, 0
	for i = 1, #body do
		held = bit32.bor(bit32.lshift(held, 6), digit[body:byte(i)])
		bits += 6
		if bits >= 8 then
			bits -= 8
			buffer.writeu8(out, at, bit32.extract(held, bits, 8))
			held = bit32.extract(held, 0, math.max(bits, 1)) * (if bits > 0 then 1 else 0)
			at += 1
		end
	end
	return out
end

local total, worst, low, high = 0, 1, vector.one * math.huge, -vector.one * math.huge
local count = 0
local meshes = {}
for _, file in fs.readDir("src/shared/CarMesh") do
	if file ~= "Manifest.luau" then
		table.insert(meshes, { file, (fs.readFile("src/shared/CarMesh/" .. file):match('"(.-)"')) })
	end
end
local coupe = #meshes
for _, file in fs.readDir("src/shared/TrafficMesh") do
	if file ~= "Manifest.luau" then
		for material, text in fs.readFile("src/shared/TrafficMesh/" .. file):gmatch('(%w+) = "(.-)"') do
			table.insert(meshes, { `{file} {material}`, text })
		end
	end
end
for index, mesh in meshes do
	local file: string, text: string = mesh[1], mesh[2]
	local data = decode(text)
	local corners, triangles = buffer.readu32(data, 0), buffer.readu32(data, 4)
	assert(buffer.len(data) == 32 + corners * 9 + triangles * 6, file .. " has the wrong length")
	assert(corners < 60000 and triangles <= 20000, file .. " is over Roblox's mesh limits")
	local function f32(i) return vector.create(buffer.readf32(data, i), buffer.readf32(data, i + 4), buffer.readf32(data, i + 8)) end
	local base, size = f32(8), f32(20)
	local p, n = {}, {}
	for i = 0, corners - 1 do
		local a, b = 32 + i * 6, 32 + corners * 6 + i * 3
		p[i] = base + size * vector.create(buffer.readu16(data, a), buffer.readu16(data, a + 2), buffer.readu16(data, a + 4)) / 65535
		n[i] = vector.create(buffer.readi8(data, b), buffer.readi8(data, b + 1), buffer.readi8(data, b + 2))
		assert(vector.magnitude(n[i]) > 100, file .. " has an empty normal")
		if index <= coupe and not file:find("^Wheel") and not file:find("^Caliper") and not file:find("^Steering") then
			low, high = vector.min(low, p[i]), vector.max(high, p[i])
		end
	end
	local good, area = 0, 0
	for i = 0, triangles - 1 do
		local at = 32 + corners * 9 + i * 6
		local a, b, c = buffer.readu16(data, at), buffer.readu16(data, at + 2), buffer.readu16(data, at + 4)
		local face = vector.cross(p[b] - p[a], p[c] - p[a])
		local s = vector.magnitude(face)
		area += s
		if vector.dot(face, n[a] + n[b] + n[c]) > 0 then good += s end
	end
	worst = math.min(worst, good / area)
	if good / area < 0.97 then print("inside out?", file, good / area) end
	total += triangles
	count += 1
	-- Lights must be at the right end: forward is -z in Roblox.
	if index > coupe and file:find("Headlight") then assert(base.z + size.z < 0, file .. " is at the wrong end") end
	if index > coupe and file:find("TailLight") then assert(base.z > 0, file .. " is at the wrong end") end
	if index > coupe and file:find("IndicatorLeft") then assert(base.x + size.x < 0, file .. " is on the wrong side") end
end
print(`{count} meshes, {total} triangles, body spans {low} to {high} m`)
assert(worst > 0.97, "some faces point the wrong way")
print("all checks passed")

-- What the camera has in focus: the garage, the road, and who gets none of it. Run from the repo root: lune run tests/lens
local fake = require("./fake")
local load, roblox = fake.load, fake.roblox
local Vector3 = roblox.Vector3
local function check(name, ok, value)
	print((if ok then "ok   " else "FAIL ") .. name, value or "")
	assert(ok, name)
end
fake.services.Lighting = roblox.Instance.new("Folder")
local Lens, Quality = load("src/client/Lens"), load("src/client/Quality")
local DT = 1 / 60
Lens.update(DT)
local depth, smear = fake.services.Lighting:FindFirstChild("Lens"), fake.services.Lighting:FindFirstChild("Smear")
local function run(seconds, ask) for _ = 1, seconds * 60 do if ask then ask() end Lens.update(DT) end end
Quality.share = 1
check("nothing to begin with", not depth.Enabled and not smear.Enabled)
run(2, function() Lens.look(Vector3.new(0, 0, 0), Vector3.new(0, 0, -20), 11, 0.45) end)
check("the garage is soft behind the car", depth.Enabled and math.abs(depth.FarIntensity - 0.45) < 0.01 and depth.FocusDistance == 20 and depth.InFocusRadius == 11)
run(2)
check("and sharp again when nobody asks", not depth.Enabled)
run(2, function() Lens.rush(12, 20, 0) end)
check("nothing smears in town", not depth.Enabled and not smear.Enabled)
run(2, function() Lens.rush(12, 70, 0) end)
check("it does at speed, but only this side of the car", depth.NearIntensity > 0.3 and depth.FarIntensity < 0.01 and depth.FocusDistance - depth.InFocusRadius == 12, depth.NearIntensity)
Lens.rush(12, 70, 1) Lens.update(DT)
check("nitrous smears everything", smear.Enabled and smear.Size > 2, smear.Size)
run(0.7, function() Lens.rush(12, 70, 1) end)
check("for a moment", not smear.Enabled)
Lens.amount = 0
run(2, function() Lens.rush(12, 70, 1) end) Lens.kick(1) Lens.update(DT)
check("none of that when it is off", not depth.Enabled and not smear.Enabled)
Lens.amount, Quality.share = 1, 0.35
run(2, function() Lens.look(Vector3.new(0, 0, 0), Vector3.new(0, 0, -20), 11, 0.45) end) Lens.kick(1) Lens.update(DT)
check("nor on a slow device", not depth.Enabled and not smear.Enabled)
-- The pictures: without numbers all is as before, with them they play.
local Pictures, Instance = load("src/shared/Interface/EffectPictures"), roblox.Instance
for name, id in Pictures do check(name .. " has a number", type(id) == "number" and id >= 0, id) end
for name in Pictures do if Pictures[name] == 0 then Pictures[name] = 7 end end
local Puffs = load("src/client/Puffs")
local s, f = Instance.new("ParticleEmitter"), Instance.new("ParticleEmitter")
Puffs.smoke(s) Puffs.flame(f)
check("smoke and fire have a picture", s.Size.Keypoints[3].Value == 9.5 and f.Rate == 75 and Puffs.core(Instance.new("Attachment")).Enabled == false)
print("all checks passed")

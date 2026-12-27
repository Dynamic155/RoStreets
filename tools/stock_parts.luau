-- What is fitted to a car as it comes, for tools/livery_kit.py. Run from the repo root: lune run tools/stock_parts hatch
local fake = require("../tests/fake")
local Catalog = fake.load("src/shared/Garage/Catalog")
local car = require("@lune/process").args[1]
for id in Catalog.mounted(car, Catalog.new(car).parts) do
	if id ~= "" then print(id) end
end

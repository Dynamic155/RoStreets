--!strict
return {
	-- "Road" is the game. "TestTrack" is the flat proving ground for tuning the car.
	map = "Road",
	-- A fixed number gives the same road every time; nil picks a new one for each server.
	seed = nil :: number?,
	-- Which side traffic keeps to. The host will choose this later.
	driveOnLeft = true,
	-- How busy the road is: 0 is empty, 1 normal, 2 heavy. Players can change it while driving.
	traffic = 1,
}
